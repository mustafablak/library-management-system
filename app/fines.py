"""Fines: list and mark as paid. New fines are added by the database trigger."""
from flask import Blueprint, flash, redirect, render_template, request, url_for

from . import db

bp = Blueprint("fines", __name__, url_prefix="/fines")


@bp.route("/")
def index():
    show = "all" if request.args.get("show") == "all" else "unpaid"
    where = "" if show == "all" else "WHERE f.paid_date IS NULL"
    fines = db.query(f"""
        SELECT f.*, m.first_name, m.last_name, b.title,
               DATEDIFF(l.return_date, l.due_date) AS days_late
        FROM fines f
        JOIN loans l       ON l.loan_id = f.loan_id
        JOIN members m     ON m.member_id = l.member_id
        JOIN book_copies c ON c.copy_id = l.copy_id
        JOIN books b       ON b.book_id = c.book_id
        {where}
        ORDER BY f.paid_date IS NOT NULL, f.fine_id DESC
    """)
    total = db.query_one(
        "SELECT COALESCE(SUM(amount), 0) AS total FROM fines WHERE paid_date IS NULL")["total"]
    return render_template("fines.html", fines=fines, total=total, show=show)


@bp.route("/<int:fine_id>/pay", methods=["POST"])
def pay(fine_id):
    _, changed = db.execute(
        "UPDATE fines SET paid_date = CURRENT_DATE"
        " WHERE fine_id = %s AND paid_date IS NULL", (fine_id,))
    db.commit()
    if changed:
        flash("Fine marked as paid.", "success")
    else:
        flash("This fine was not found or is already paid.", "error")
    return redirect(url_for("fines.index"))
