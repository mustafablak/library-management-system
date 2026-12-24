"""Reservations: list, create and cancel."""
from flask import Blueprint, flash, redirect, render_template, request, url_for
from mysql.connector import IntegrityError, errorcode

from . import db

bp = Blueprint("reservations", __name__, url_prefix="/reservations")

# Copies on the shelf that are not being kept for a 'ready' reservation
FREE_COPIES = """
    (SELECT COUNT(*) FROM book_copies c
      WHERE c.book_id = b.book_id AND c.status = 'available')
  - (SELECT COUNT(*) FROM reservations r
      WHERE r.book_id = b.book_id AND r.status = 'ready')
"""


@bp.route("/")
def index():
    show = "all" if request.args.get("show") == "all" else "active"
    where = "" if show == "all" else "WHERE r.status IN ('waiting', 'ready')"
    # place: position in the waiting line of the same book, oldest first
    # copy_id: a copy on the shelf that can be lent to a 'ready' member
    reservations = db.query(f"""
        SELECT r.*, m.first_name, m.last_name, b.title,
               ROW_NUMBER() OVER (PARTITION BY r.book_id, r.status
                                  ORDER BY r.reservation_date, r.reservation_id) AS place,
               (SELECT MIN(c.copy_id) FROM book_copies c
                 WHERE c.book_id = r.book_id AND c.status = 'available') AS copy_id
        FROM reservations r
        JOIN members m ON m.member_id = r.member_id
        JOIN books b   ON b.book_id = r.book_id
        {where}
        ORDER BY FIELD(r.status, 'ready', 'waiting', 'completed', 'cancelled'),
                 b.title, r.reservation_date, r.reservation_id
    """)
    # Only books without a free copy can be reserved
    books = db.query(f"SELECT b.book_id, b.title FROM books b"
                     f" WHERE {FREE_COPIES} <= 0 ORDER BY b.title")
    members = db.query("SELECT member_id, first_name, last_name FROM members"
                       " ORDER BY last_name, first_name")
    return render_template("reservations.html", reservations=reservations, books=books,
                           members=members, show=show)


def reserve(member_id, book_id):
    """Create a reservation. Returns an error message, or None if it worked."""
    member = db.query_one("SELECT member_id FROM members WHERE member_id = %s", (member_id,))
    # FOR UPDATE locks the copies, so they cannot be lent or returned at this moment
    db.query("SELECT copy_id FROM book_copies WHERE book_id = %s FOR UPDATE", (book_id,))
    book = db.query_one(f"SELECT {FREE_COPIES} AS free FROM books b WHERE b.book_id = %s",
                        (book_id,))
    if member is None or book is None:
        return "Please choose a member and a book."
    if book["free"] > 0:
        return "This book is on the shelf. You can lend it on the Loans screen."

    has_book = db.query_one("""
        SELECT l.loan_id FROM loans l
        JOIN book_copies c ON c.copy_id = l.copy_id
        WHERE l.member_id = %s AND c.book_id = %s AND l.return_date IS NULL
        LIMIT 1
    """, (member_id, book_id))
    if has_book:
        return "This member already has this book."

    try:
        # status is 'waiting' by default
        db.execute("INSERT INTO reservations (member_id, book_id) VALUES (%s, %s)",
                   (member_id, book_id))
    except IntegrityError as error:
        # The rule uq_reservations_active in the database
        if error.errno == errorcode.ER_DUP_ENTRY:
            return "This member already has a reservation for this book."
        raise
    return None


@bp.route("/new", methods=["POST"])
def create():
    message = reserve(request.form.get("member_id", type=int),
                      request.form.get("book_id", type=int))
    if message is None:
        db.commit()
        flash("Reservation added to the waiting line.", "success")
    else:
        db.rollback()
        flash(message, "error")
    return redirect(url_for("reservations.index"))


@bp.route("/<int:reservation_id>/cancel", methods=["POST"])
def cancel(reservation_id):
    row = db.query_one("SELECT book_id, status FROM reservations"
                       " WHERE reservation_id = %s FOR UPDATE", (reservation_id,))
    if row is None or row["status"] not in ("waiting", "ready"):
        db.rollback()
        flash("This reservation was not found or is already finished.", "error")
        return redirect(url_for("reservations.index"))

    db.execute("UPDATE reservations SET status = 'cancelled' WHERE reservation_id = %s",
               (reservation_id,))
    message = "Reservation cancelled."
    if row["status"] == "ready":
        # The copy was being kept for this member: give the turn to the next one.
        # The trigger does not run here, because the copy itself did not change.
        free = db.query_one(f"SELECT {FREE_COPIES} AS free FROM books b WHERE b.book_id = %s",
                            (row["book_id"],))["free"]
        if free > 0:
            _, changed = db.execute(
                "UPDATE reservations SET status = 'ready'"
                " WHERE book_id = %s AND status = 'waiting'"
                " ORDER BY reservation_date, reservation_id LIMIT 1", (row["book_id"],))
            if changed:
                message = "Reservation cancelled. The next member in line is ready now."
    db.commit()
    flash(message, "success")
    return redirect(url_for("reservations.index"))
