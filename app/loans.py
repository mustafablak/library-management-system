"""Borrow and return system."""
from flask import Blueprint, flash, redirect, render_template, request, url_for

from . import db

bp = Blueprint("loans", __name__, url_prefix="/loans")

MAX_LOANS = 3

FILTERS = {
    "active": "WHERE l.return_date IS NULL",
    "overdue": "WHERE l.return_date IS NULL AND l.due_date < CURRENT_DATE",
    "all": "",
}


@bp.route("/")
def index():
    show = request.args.get("show", "active")
    if show not in FILTERS:
        show = "active"
    # The WHERE text comes from the fixed list above, never from the user
    loans = db.query(f"""
        SELECT l.*, m.first_name, m.last_name, b.title, c.barcode,
               GREATEST(DATEDIFF(COALESCE(l.return_date, CURRENT_DATE), l.due_date), 0)
                   AS days_late
        FROM loans l
        JOIN members m     ON m.member_id = l.member_id
        JOIN book_copies c ON c.copy_id = l.copy_id
        JOIN books b       ON b.book_id = c.book_id
        {FILTERS[show]}
        ORDER BY l.return_date IS NOT NULL, l.due_date, l.loan_id
    """)
    members = db.query("""
        SELECT m.member_id, m.first_name, m.last_name, COUNT(l.loan_id) AS active
        FROM members m
        LEFT JOIN loans l ON l.member_id = m.member_id AND l.return_date IS NULL
        GROUP BY m.member_id, m.first_name, m.last_name
        ORDER BY m.last_name, m.first_name
    """)
    copies = db.query("""
        SELECT c.copy_id, c.barcode, b.title
        FROM book_copies c JOIN books b ON b.book_id = c.book_id
        WHERE c.status = 'available' ORDER BY b.title, c.barcode
    """)
    return render_template("loans.html", loans=loans, members=members, copies=copies,
                           show=show, max_loans=MAX_LOANS)


def lend(member_id, copy_id):
    """Lend a copy. Returns an error message, or None if it worked."""
    # FOR UPDATE locks the rows, so two people cannot lend the same copy
    member = db.query_one(
        "SELECT member_id FROM members WHERE member_id = %s FOR UPDATE", (member_id,))
    copy = db.query_one(
        "SELECT copy_id, book_id, status FROM book_copies WHERE copy_id = %s FOR UPDATE",
        (copy_id,))
    if member is None or copy is None:
        return "Please choose a member and a book copy."
    if copy["status"] != "available":
        return "This copy is not available."

    active = db.query_one(
        "SELECT COUNT(*) AS n FROM loans WHERE member_id = %s AND return_date IS NULL",
        (member_id,))["n"]
    if active >= MAX_LOANS:
        return f"This member already has {MAX_LOANS} books."

    # Keep one available copy for each 'ready' reservation of other members.
    # A reservation is 'ready' for 3 hours; then the database cancels it.
    free = db.query_one("""
        SELECT (SELECT COUNT(*) FROM book_copies
                 WHERE book_id = %s AND status = 'available')
             - (SELECT COUNT(*) FROM reservations
                 WHERE book_id = %s AND status = 'ready' AND member_id <> %s) AS n
    """, (copy["book_id"], copy["book_id"], member_id))["n"]
    if free <= 0:
        return "This book is being kept for another member's reservation."

    # loan_date and due_date (14 days) are filled in by the table defaults
    db.execute("INSERT INTO loans (member_id, copy_id) VALUES (%s, %s)", (member_id, copy_id))
    db.execute("UPDATE book_copies SET status = 'on_loan' WHERE copy_id = %s", (copy_id,))
    db.execute("UPDATE reservations SET status = 'completed'"
               " WHERE member_id = %s AND book_id = %s AND status IN ('waiting', 'ready')",
               (member_id, copy["book_id"]))
    return None


@bp.route("/borrow", methods=["POST"])
def borrow():
    message = lend(request.form.get("member_id", type=int), request.form.get("copy_id", type=int))
    if message is None:
        db.commit()
        flash("Book lent. It is due in 14 days.", "success")
    else:
        db.rollback()
        flash(message, "error")
    return redirect(url_for("loans.index"))


@bp.route("/<int:loan_id>/return", methods=["POST"])
def return_book(loan_id):
    _, changed = db.execute(
        "UPDATE loans SET return_date = CURRENT_DATE"
        " WHERE loan_id = %s AND return_date IS NULL", (loan_id,))
    if changed == 0:
        db.rollback()
        flash("This loan was not found or is already returned.", "error")
        return redirect(url_for("loans.index"))

    db.execute("UPDATE book_copies SET status = 'available'"
               " WHERE copy_id = (SELECT copy_id FROM loans WHERE loan_id = %s)", (loan_id,))
    # The trigger trg_copy_available has now chosen the next reader
    db.commit()

    # The trigger trg_loans_late_return adds the fine; here we only read it
    fine = db.query_one("SELECT amount FROM fines WHERE loan_id = %s", (loan_id,))
    if fine:
        flash(f"Book returned late. Fine: {fine['amount']} TL.", "warning")
    else:
        flash("Book returned on time.", "success")
    waiting = db.query_one("""
        SELECT m.first_name, m.last_name, r.ready_until FROM loans l
        JOIN book_copies c  ON c.copy_id = l.copy_id
        JOIN reservations r ON r.book_id = c.book_id AND r.status = 'ready'
        JOIN members m      ON m.member_id = r.member_id
        WHERE l.loan_id = %s ORDER BY r.ready_until DESC LIMIT 1
    """, (loan_id,))
    if waiting:
        flash(f"Keep this book for {waiting['first_name']} {waiting['last_name']}"
              f" until {waiting['ready_until']:%H:%M}.", "warning")
    return redirect(url_for("loans.index"))
