import os

from dotenv import load_dotenv
from flask import Flask, render_template

from . import db


def create_app():
    load_dotenv()
    app = Flask(__name__)
    app.secret_key = os.getenv("SECRET_KEY", "dev-only-key")
    app.teardown_appcontext(db.close_db)

    # Each screen is a separate blueprint.
    from . import fines, loans, members
    app.register_blueprint(members.bp)
    app.register_blueprint(loans.bp)
    app.register_blueprint(fines.bp)
    # Mustafa: import and register books, search and reservations here,
    # then add their links to the menu in templates/base.html

    @app.route("/")
    def index():
        stats = db.query_one("""
            SELECT (SELECT COUNT(*) FROM members) AS members,
                   (SELECT COUNT(*) FROM loans WHERE return_date IS NULL) AS active_loans,
                   (SELECT COUNT(*) FROM overdue_loans) AS overdue,
                   (SELECT COALESCE(SUM(amount), 0) FROM fines
                     WHERE paid_date IS NULL) AS unpaid
        """)
        overdue = db.query("SELECT * FROM overdue_loans ORDER BY days_late DESC")
        return render_template("index.html", stats=stats, overdue=overdue)

    return app
