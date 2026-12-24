"""Catalogue: search all books. Members can also reserve a book."""
from flask import Blueprint, flash, g, redirect, render_template, request, url_for
from mysql.connector import IntegrityError

from . import db
from .reservations import FREE_COPIES

# Shown before a reservation. The database uses the same numbers: due_date in
# 02_loan_tables.sql, the fine trigger in 05 and the 3 hours in 08.
RULES = {"loan_days": 14, "daily_fine": 5, "hold_hours": 3}

bp = Blueprint("catalogue", __name__, url_prefix="/catalogue")


@bp.route("/")
def index():
    search = request.args.get("q", "").strip()
    category = request.args.get("category", type=int)
    like = f"%{search}%"
    me = g.user["member_id"]
    books = db.query("""
        SELECT b.book_id, b.isbn, b.title, b.publication_year, k.name AS category,
               w.authors,
               -- A copy that is kept for a 'ready' reservation is not free
               COALESCE(v.available_copies, 0) - (SELECT COUNT(*) FROM reservations y
                    WHERE y.book_id = b.book_id AND y.status = 'ready') AS free_copies,
               r.stars, r.review_count,
               EXISTS (SELECT 1 FROM reservations x WHERE x.book_id = b.book_id
                        AND x.member_id = %s AND x.is_active = 1) AS reserved,
               EXISTS (SELECT 1 FROM loans l JOIN book_copies c ON c.copy_id = l.copy_id
                        WHERE c.book_id = b.book_id AND l.member_id = %s
                          AND l.return_date IS NULL) AS borrowed
        FROM books b
        JOIN categories k ON k.category_id = b.category_id
        LEFT JOIN (SELECT ba.book_id,
                          GROUP_CONCAT(CONCAT(a.first_name, ' ', a.last_name)
                                       SEPARATOR ', ') AS authors
                   FROM book_authors ba JOIN authors a ON a.author_id = ba.author_id
                   GROUP BY ba.book_id) AS w ON w.book_id = b.book_id
        LEFT JOIN available_books v ON v.book_id = b.book_id
        LEFT JOIN (SELECT book_id, ROUND(AVG(rating), 1) AS stars, COUNT(*) AS review_count
                   FROM reviews GROUP BY book_id) AS r ON r.book_id = b.book_id
        WHERE (b.title LIKE %s OR w.authors LIKE %s OR b.isbn LIKE %s)
          AND (%s IS NULL OR b.category_id = %s)
        ORDER BY b.title
    """, (me, me, like, like, like, category, category))
    categories = db.query("SELECT category_id, name FROM categories ORDER BY name")
    return render_template("catalogue.html", books=books, categories=categories,
                           search=search, category=category, rules=RULES)


@bp.route("/<int:book_id>/reserve", methods=["POST"])
def reserve(book_id):
    me = g.user["member_id"]
    if me is None:
        flash("Only members can reserve a book.", "error")
        return redirect(url_for("catalogue.index"))
    if request.form.get("agreed") != "1":
        flash("Please read and accept the loan rules first.", "error")
        return redirect(url_for("catalogue.index"))
    # Lock the book, so its state cannot change while we check it
    book = db.query_one("SELECT title FROM books WHERE book_id = %s FOR UPDATE", (book_id,))
    message = None
    if book is None:
        message = "This book was not found."
    elif db.query_one(f"SELECT {FREE_COPIES} AS free FROM books b WHERE b.book_id = %s",
                      (book_id,))["free"] > 0:
        message = "This book is on the shelf now. You can borrow it at the desk."
    elif db.query_one("""
            SELECT 1 AS x FROM loans l JOIN book_copies c ON c.copy_id = l.copy_id
            WHERE c.book_id = %s AND l.member_id = %s AND l.return_date IS NULL
            """, (book_id, me)):
        message = "You already have this book at home."
    if message is None:
        try:
            db.execute("INSERT INTO reservations (member_id, book_id) VALUES (%s, %s)",
                       (me, book_id))
            db.commit()
            flash(f"Reserved: {book['title']}. You can see your place in the queue here.",
                  "success")
            return redirect(url_for("my.shelf"))
        except IntegrityError:
            # uq_reservations_active: one active reservation per member and book
            message = "You have already reserved this book."
    db.rollback()
    flash(message, "error")
    return redirect(url_for("catalogue.index"))
