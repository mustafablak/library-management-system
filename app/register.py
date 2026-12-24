"""Self registration: a new member opens an account without the librarian."""
import re

from flask import Blueprint, flash, g, redirect, render_template, request, session, url_for
from mysql.connector import Error

from . import db
from .auth import MIN_PASSWORD, hash_password
from .members import add_member, explain, find_error, read_form

bp = Blueprint("register", __name__, url_prefix="/register")


@bp.route("/", methods=["GET", "POST"])
def index():
    if g.user:
        return redirect(url_for("index"))
    form = {"member_type": "student"}
    if request.method == "POST":
        form = read_form()
        form["username"] = request.form.get("username", "").strip()
        password = request.form.get("password", "")
        message = find_error(form)
        if message is None:
            if not re.fullmatch(r"[A-Za-z0-9._-]{3,50}", form["username"]):
                message = "The user name needs 3 to 50 letters or numbers (also . _ -), no spaces."
            elif len(password) < MIN_PASSWORD:
                message = f"The password needs at least {MIN_PASSWORD} characters."
            elif password != request.form.get("again", ""):
                message = "The two passwords are different."
        if message is None:
            try:
                db.set_user(form["username"])
                # The role is always 'member': nobody can register as the admin
                user_id = add_member(form, form["username"], hash_password(password))
                db.commit()
                session.clear()
                session["user_id"] = user_id
                flash("Your library card is ready. Welcome!", "success")
                return redirect(url_for("my.shelf"))
            except Error as error:
                db.rollback()
                message = explain(error)
        flash(message, "error")
    return render_template("register.html", member=form, minimum=MIN_PASSWORD)
