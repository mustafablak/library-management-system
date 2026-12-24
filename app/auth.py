"""Login, logout and access control.

There are two roles: 'admin' (the librarian) and 'member'.
Every page is closed by default. Members can open only MEMBER_PAGES.
"""
from flask import Blueprint, flash, g, redirect, render_template, request, session, url_for
from werkzeug.security import check_password_hash, generate_password_hash

from . import db

bp = Blueprint("auth", __name__)

PUBLIC_PAGES = {"auth.login", "register.index", "static"}
MEMBER_PAGES = {"auth", "my", "catalogue"}
MIN_PASSWORD = 8

# Checked when the user name does not exist, so both cases take the same time
DUMMY_HASH = generate_password_hash("no such user", method="pbkdf2:sha256")


def hash_password(password):
    return generate_password_hash(password, method="pbkdf2:sha256")


@bp.before_app_request
def check_access():
    """Runs before every page."""
    g.user = None
    if request.endpoint == "static":
        return None
    if "user_id" in session:
        g.user = db.query_one("""
            SELECT u.user_id, u.username, u.role, u.member_id, m.first_name, m.last_name
            FROM users u LEFT JOIN members m ON m.member_id = u.member_id
            WHERE u.user_id = %s
        """, (session["user_id"],))
        if g.user and request.method == "POST":
            db.set_user(g.user["username"])
    if request.endpoint in PUBLIC_PAGES:
        return None
    if g.user is None:
        session.clear()
        return redirect(url_for("auth.login"))
    if g.user["role"] == "member" and request.blueprint not in MEMBER_PAGES:
        if request.endpoint != "index":
            flash("Only the librarian can open that page.", "error")
        return redirect(url_for("my.shelf"))
    if g.user["role"] == "admin" and request.blueprint == "my":
        return redirect(url_for("index"))
    return None


@bp.route("/login", methods=["GET", "POST"])
def login():
    if g.user:
        return redirect(url_for("index"))
    username = ""
    if request.method == "POST":
        username = request.form.get("username", "").strip()
        user = db.query_one(
            "SELECT user_id, password_hash FROM users WHERE username = %s", (username,))
        stored = user["password_hash"] if user else DUMMY_HASH
        correct = check_password_hash(stored, request.form.get("password", ""))
        if user and correct:
            session.clear()
            session["user_id"] = user["user_id"]
            return redirect(url_for("index"))
        flash("Wrong user name or password.", "error")
    books = db.query("SELECT book_id, title FROM books ORDER BY title LIMIT 10")
    return render_template("login.html", username=username, books=books)


@bp.route("/logout", methods=["POST"])
def logout():
    session.clear()
    return redirect(url_for("auth.login"))


@bp.route("/password", methods=["GET", "POST"])
def password():
    if request.method == "POST":
        user = db.query_one(
            "SELECT password_hash FROM users WHERE user_id = %s", (g.user["user_id"],))
        new = request.form.get("new", "")
        if not check_password_hash(user["password_hash"], request.form.get("current", "")):
            flash("The current password is wrong.", "error")
        elif len(new) < MIN_PASSWORD:
            flash(f"The new password needs at least {MIN_PASSWORD} characters.", "error")
        elif new != request.form.get("again", ""):
            flash("The two new passwords are different.", "error")
        else:
            db.execute("UPDATE users SET password_hash = %s WHERE user_id = %s",
                       (hash_password(new), g.user["user_id"]))
            db.commit()
            flash("Password changed.", "success")
            return redirect(url_for("index"))
    return render_template("password.html", minimum=MIN_PASSWORD)
