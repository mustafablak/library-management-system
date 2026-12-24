"""Pages of a member: my shelf, books I have read, my fines.

Every query uses g.user["member_id"] from the session, never an id from the
page, so a member can see and change only their own rows.
"""
from flask import Blueprint, flash, g, redirect, render_template, request, url_for

from . import db

bp = Blueprint("my", __name__, url_prefix="/my")

RENEW_DAYS = 14

AUTHORS = """(SELECT GROUP_CONCAT(CONCAT(a.first_name, ' ', a.last_name) SEPARATOR ', ')
              FROM book_authors ba JOIN authors a ON a.author_id = ba.author_id
              WHERE ba.book_id = b.book_id)"""


@bp.route("/")
def shelf():
    me = g.user["member_id"]
    loans = db.query(f"""
        SELECT l.loan_id, l.due_date, b.book_id, b.title, {AUTHORS} AS authors,
               DATEDIFF(l.due_date, CURRENT_DATE) AS days_left,
               DATEDIFF(l.due_date, l.loan_date) > %s AS renewed
        FROM loans l
        JOIN book_copies c ON c.copy_id = l.copy_id
        JOIN books b       ON b.book_id = c.book_id
        WHERE l.member_id = %s AND l.return_date IS NULL
        ORDER BY l.due_date
    """, (RENEW_DAYS, me))
    # ROW_NUMBER gives the place in the queue of each book
    reservations = db.query("""
        SELECT r.reservation_id, r.status, r.ready_until, b.title, q.place
        FROM reservations r
        JOIN books b ON b.book_id = r.book_id
        LEFT JOIN (SELECT reservation_id,
                          ROW_NUMBER() OVER (PARTITION BY book_id
                                             ORDER BY reservation_date, reservation_id) AS place
                   FROM reservations WHERE status = 'waiting') AS q
               ON q.reservation_id = r.reservation_id
        WHERE r.member_id = %s AND r.status IN ('waiting', 'ready')
        ORDER BY r.status, r.reservation_date
    """, (me,))
    return render_template("my_shelf.html", loans=loans, reservations=reservations)


@bp.route("/loans/<int:loan_id>/renew", methods=["POST"])
def renew(loan_id):
    loan = db.query_one("""
        SELECT l.loan_id, c.book_id, l.due_date < CURRENT_DATE AS late,
               DATEDIFF(l.due_date, l.loan_date) > %s AS renewed
        FROM loans l JOIN book_copies c ON c.copy_id = l.copy_id
        WHERE l.loan_id = %s AND l.member_id = %s AND l.return_date IS NULL
        FOR UPDATE
    """, (RENEW_DAYS, loan_id, g.user["member_id"]))
    message = None
    if loan is None:
        message = "This loan was not found."
    elif loan["late"]:
        message = "This book is late. Please bring it back to the library."
    elif loan["renewed"]:
        message = "You can renew a book only once."
    elif db.query_one("SELECT 1 AS x FROM reservations"
                      " WHERE book_id = %s AND status = 'waiting' LIMIT 1", (loan["book_id"],)):
        message = "Another member is waiting for this book, so it cannot be renewed."
    if message:
        db.rollback()
        flash(message, "error")
    else:
        db.execute("UPDATE loans SET due_date = due_date + INTERVAL %s DAY WHERE loan_id = %s",
                   (RENEW_DAYS, loan_id))
        db.commit()
        flash(f"Renewed. You have {RENEW_DAYS} more days.", "success")
    return redirect(url_for("my.shelf"))


@bp.route("/reservations/<int:reservation_id>/cancel", methods=["POST"])
def cancel(reservation_id):
    row = db.query_one("""
        SELECT book_id, status FROM reservations
        WHERE reservation_id = %s AND member_id = %s AND status IN ('waiting', 'ready')
        FOR UPDATE
    """, (reservation_id, g.user["member_id"]))
    if row is None:
        db.rollback()
        flash("This reservation was not found.", "error")
        return redirect(url_for("my.shelf"))
    db.execute("UPDATE reservations SET status = 'cancelled' WHERE reservation_id = %s",
               (reservation_id,))
    if row["status"] == "ready":
        # The kept copy goes to the next person in the queue
        db.execute("UPDATE reservations SET status = 'ready'"
                   " WHERE book_id = %s AND status = 'waiting'"
                   " ORDER BY reservation_date, reservation_id LIMIT 1", (row["book_id"],))
    db.commit()
    flash("Reservation cancelled.", "success")
    return redirect(url_for("my.shelf"))


@bp.route("/read")
def read():
    me = g.user["member_id"]
    books = db.query(f"""
        SELECT b.book_id, b.title, {AUTHORS} AS authors,
               MAX(l.return_date) AS finished, COUNT(*) AS times,
               MAX(r.rating) AS rating, MAX(r.comment) AS comment
        FROM loans l
        JOIN book_copies c  ON c.copy_id = l.copy_id
        JOIN books b        ON b.book_id = c.book_id
        LEFT JOIN reviews r ON r.book_id = b.book_id AND r.member_id = l.member_id
        WHERE l.member_id = %s AND l.return_date IS NOT NULL
        GROUP BY b.book_id, b.title
        ORDER BY finished DESC
    """, (me,))
    return render_template("my_read.html", books=books)


@bp.route("/read/<int:book_id>/review", methods=["POST"])
def review(book_id):
    me = g.user["member_id"]
    rating = request.form.get("rating", type=int)
    comment = request.form.get("comment", "").strip()[:300] or None
    returned = db.query_one("""
        SELECT 1 AS x FROM loans l JOIN book_copies c ON c.copy_id = l.copy_id
        WHERE l.member_id = %s AND c.book_id = %s AND l.return_date IS NOT NULL LIMIT 1
    """, (me, book_id))
    if returned is None:
        flash("You can review only books that you have read.", "error")
    elif rating not in (1, 2, 3, 4, 5):
        flash("Please choose 1 to 5 stars.", "error")
    else:
        # One review per member and book: a second one replaces the first
        db.execute("""
            INSERT INTO reviews (member_id, book_id, rating, comment)
            VALUES (%s, %s, %s, %s) AS new
            ON DUPLICATE KEY UPDATE rating = new.rating, comment = new.comment
        """, (me, book_id, rating, comment))
        db.commit()
        flash("Your review is saved.", "success")
    return redirect(url_for("my.read"))


@bp.route("/fines")
def fines():
    me = g.user["member_id"]
    rows = db.query("""
        SELECT f.amount, f.paid_date, b.title, l.return_date,
               DATEDIFF(l.return_date, l.due_date) AS days_late
        FROM fines f
        JOIN loans l       ON l.loan_id = f.loan_id
        JOIN book_copies c ON c.copy_id = l.copy_id
        JOIN books b       ON b.book_id = c.book_id
        WHERE l.member_id = %s
        ORDER BY f.paid_date IS NOT NULL, f.fine_id DESC
    """, (me,))
    growing = db.query(
        "SELECT title, days_late, current_fine FROM overdue_loans WHERE member_id = %s", (me,))
    unpaid = sum(row["amount"] for row in rows if row["paid_date"] is None)
    return render_template("my_fines.html", fines=rows, growing=growing, unpaid=unpaid)
