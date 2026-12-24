"""History for the librarian: the audit log that the database triggers write."""
from flask import Blueprint, render_template, request

from . import db

bp = Blueprint("history", __name__, url_prefix="/history")

TABLES = ("loans", "reservations", "fines", "members", "books")


@bp.route("/")
def index():
    table = request.args.get("table")
    if table not in TABLES:
        table = None
    rows = db.query("""
        SELECT * FROM audit_log
        WHERE %s IS NULL OR table_name = %s
        ORDER BY log_id DESC LIMIT 200
    """, (table, table))
    return render_template("history.html", rows=rows, table=table, tables=TABLES)
