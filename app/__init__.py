import os
import secrets

from dotenv import load_dotenv
from flask import Flask, render_template

from . import db


def create_app():
    load_dotenv()
    app = Flask(__name__)
    # The key signs the login cookie. Without SECRET_KEY in .env a new one is
    # made at every start, so users have to log in again after a restart.
    app.secret_key = os.getenv("SECRET_KEY") or secrets.token_hex(32)
    app.config["SESSION_COOKIE_SAMESITE"] = "Lax"
    app.teardown_appcontext(db.close_db)

    @app.template_filter("day")
    def day(value):
        """2026-12-28 -> 28 Dec 2026"""
        return f"{value.day} {value:%b %Y}"

    @app.template_filter("days")
    def days(count):
        """1 -> 1 day, 5 -> 5 days"""
        return f"{count} day" if count == 1 else f"{count} days"

    @app.template_filter("hour")
    def hour(value):
        """2026-12-24 16:40 -> 16:40 on 24 Dec"""
        return f"{value:%H:%M} on {value.day} {value:%b}"

    # Each screen is a separate blueprint.
    # New pages are open only to the admin (see auth.py).
    from . import (auth, books, catalogue, fines, history, loans, members, my,
                   register, reports, reservations)
    for screen in (auth, books, catalogue, fines, history, loans, members, my,
                   register, reports, reservations):
        app.register_blueprint(screen.bp)

    @app.route("/")
    def index():
        stats = db.query_one("""
            SELECT (SELECT COUNT(*) FROM members) AS members,
                   (SELECT COUNT(*) FROM loans WHERE return_date IS NULL) AS active_loans,
                   (SELECT COUNT(*) FROM overdue_loans) AS overdue,
                   (SELECT COALESCE(SUM(amount), 0) FROM fines
                     WHERE paid_date IS NULL) AS unpaid
        """)
        # Every copy with its active loan, if there is one
        shelf = db.query("""
            SELECT c.copy_id, c.book_id, c.barcode, c.status, b.title,
                   m.first_name, m.last_name, l.due_date,
                   DATEDIFF(CURRENT_DATE, l.due_date) AS days_late
            FROM book_copies c
            JOIN books b        ON b.book_id = c.book_id
            LEFT JOIN loans l   ON l.copy_id = c.copy_id AND l.return_date IS NULL
            LEFT JOIN members m ON m.member_id = l.member_id
            ORDER BY b.title, c.barcode
            LIMIT 60
        """)
        overdue = db.query("SELECT * FROM overdue_loans ORDER BY days_late DESC")
        return render_template("index.html", stats=stats, shelf=shelf, overdue=overdue)

    return app
