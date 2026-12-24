"""Reports for the librarian: grouped data from the whole library."""
from flask import Blueprint, render_template

from . import db

bp = Blueprint("reports", __name__, url_prefix="/reports")


@bp.route("/")
def index():
    # RANK gives the same place to books with the same number of loans
    books = db.query("""
        SELECT RANK() OVER (ORDER BY COUNT(*) DESC) AS place, b.title, COUNT(*) AS loans
        FROM loans l
        JOIN book_copies c ON c.copy_id = l.copy_id
        JOIN books b       ON b.book_id = c.book_id
        GROUP BY b.book_id, b.title
        ORDER BY loans DESC, b.title LIMIT 8
    """)
    # LEFT JOIN keeps the categories that nobody has borrowed from
    categories = db.query("""
        SELECT k.name, COUNT(l.loan_id) AS loans
        FROM categories k
        LEFT JOIN books b       ON b.category_id = k.category_id
        LEFT JOIN book_copies c ON c.book_id = b.book_id
        LEFT JOIN loans l       ON l.copy_id = c.copy_id
        GROUP BY k.category_id, k.name
        ORDER BY loans DESC, k.name
    """)
    readers = db.query("""
        SELECT m.first_name, m.last_name, COUNT(*) AS loans,
               SUM(COALESCE(l.return_date, CURRENT_DATE) > l.due_date) AS late
        FROM loans l JOIN members m ON m.member_id = l.member_id
        GROUP BY m.member_id, m.first_name, m.last_name
        ORDER BY loans DESC, m.last_name LIMIT 8
    """)
    rated = db.query("""
        SELECT b.title, ROUND(AVG(r.rating), 1) AS stars, COUNT(*) AS review_count
        FROM reviews r JOIN books b ON b.book_id = r.book_id
        GROUP BY b.book_id, b.title
        ORDER BY stars DESC, review_count DESC, b.title LIMIT 8
    """)
    return render_template("reports.html", books=books, categories=categories,
                           readers=readers, rated=rated)
