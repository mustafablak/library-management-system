"""Member management: list, search, add, edit, delete, reset password."""
import secrets

from flask import Blueprint, abort, flash, redirect, render_template, request, url_for
from mysql.connector import Error, IntegrityError, errorcode

from . import db
from .auth import hash_password

bp = Blueprint("members", __name__, url_prefix="/members")

# Details of a member come from the supertype and one of the two subtypes.
MEMBER_SQL = """
    SELECT m.*,
           COALESCE(s.student_number, t.staff_number) AS number,
           COALESCE(s.department, t.job_title)        AS detail
    FROM members m
    LEFT JOIN student_members s ON s.member_id = m.member_id
    LEFT JOIN staff_members t   ON t.member_id = m.member_id
"""


def read_form():
    fields = ("first_name", "last_name", "email", "phone", "member_type", "number", "detail")
    return {name: request.form.get(name, "").strip() for name in fields}


def find_error(form):
    for name in ("first_name", "last_name", "email", "number", "detail"):
        if not form[name]:
            return "Please fill in all required fields."
    if form["member_type"] not in ("student", "staff"):
        return "Please choose a member type."
    return None


def add_member(form, username, password_hash):
    """Add the member, the student or staff row and the login. Returns the user id.

    Three inserts that belong together: the caller must commit or roll back.
    """
    member_id, _ = db.execute(
        "INSERT INTO members (first_name, last_name, email, phone, member_type)"
        " VALUES (%s, %s, %s, %s, %s)",
        (form["first_name"], form["last_name"], form["email"],
         form["phone"] or None, form["member_type"]))
    if form["member_type"] == "student":
        sql = ("INSERT INTO student_members (member_id, student_number, department)"
               " VALUES (%s, %s, %s)")
    else:
        sql = ("INSERT INTO staff_members (member_id, staff_number, job_title)"
               " VALUES (%s, %s, %s)")
    db.execute(sql, (member_id, form["number"], form["detail"]))
    user_id, _ = db.execute(
        "INSERT INTO users (username, password_hash, role, member_id)"
        " VALUES (%s, %s, 'member', %s)", (username, password_hash, member_id))
    return user_id


def explain(error):
    if error.errno == errorcode.ER_DUP_ENTRY:
        if "users.username" in error.msg:
            return "This user name is already taken."
        return "This email or student/staff number is already in use."
    if error.errno == errorcode.ER_CHECK_CONSTRAINT_VIOLATED:
        return "Please enter a valid email address."
    if error.errno == errorcode.ER_DATA_TOO_LONG:
        return "One of the values is too long."
    raise error


@bp.route("/")
def index():
    search = request.args.get("q", "").strip()
    like = f"%{search}%"
    rows = db.query(MEMBER_SQL + """
        WHERE CONCAT(m.first_name, ' ', m.last_name) LIKE %s OR m.email LIKE %s
           OR s.student_number LIKE %s OR t.staff_number LIKE %s
        ORDER BY m.last_name, m.first_name
    """, (like, like, like, like))
    return render_template("members.html", members=rows, search=search)


@bp.route("/new", methods=["GET", "POST"])
def create():
    form = {"member_type": "student"}
    if request.method == "POST":
        form = read_form()
        message = find_error(form)
        if message is None:
            try:
                # The card number is the user name of the new member
                password = secrets.token_urlsafe(8)
                add_member(form, form["number"], hash_password(password))
                db.commit()
                flash(f"Member added. User name: {form['number']}, "
                      f"first password: {password} (shown only once)", "success")
                return redirect(url_for("members.index"))
            except Error as error:
                db.rollback()
                message = explain(error)
        flash(message, "error")
    return render_template("member_form.html", member=form, is_new=True)


@bp.route("/<int:member_id>/edit", methods=["GET", "POST"])
def edit(member_id):
    member = db.query_one(MEMBER_SQL + " WHERE m.member_id = %s", (member_id,))
    if member is None:
        abort(404)
    if request.method == "POST":
        form = read_form()
        form["member_type"] = member["member_type"]  # the type cannot be changed
        message = find_error(form)
        if message is None:
            try:
                db.execute(
                    "UPDATE members SET first_name = %s, last_name = %s, email = %s, phone = %s"
                    " WHERE member_id = %s",
                    (form["first_name"], form["last_name"], form["email"],
                     form["phone"] or None, member_id))
                if member["member_type"] == "student":
                    sql = ("UPDATE student_members SET student_number = %s, department = %s"
                           " WHERE member_id = %s")
                else:
                    sql = ("UPDATE staff_members SET staff_number = %s, job_title = %s"
                           " WHERE member_id = %s")
                db.execute(sql, (form["number"], form["detail"], member_id))
                db.commit()
                flash("Member updated.", "success")
                return redirect(url_for("members.index"))
            except Error as error:
                db.rollback()
                message = explain(error)
        flash(message, "error")
        member = form
    return render_template("member_form.html", member=member, is_new=False)


@bp.route("/<int:member_id>/reset", methods=["POST"])
def reset_password(member_id):
    user = db.query_one("SELECT user_id, username FROM users WHERE member_id = %s", (member_id,))
    if user is None:
        abort(404)
    password = secrets.token_urlsafe(8)
    db.execute("UPDATE users SET password_hash = %s WHERE user_id = %s",
               (hash_password(password), user["user_id"]))
    db.commit()
    flash(f"New password for {user['username']}: {password} (shown only once)", "success")
    return redirect(url_for("members.edit", member_id=member_id))


@bp.route("/<int:member_id>/delete", methods=["POST"])
def delete(member_id):
    try:
        # The subtype row, login and reviews are deleted by ON DELETE CASCADE
        db.execute("DELETE FROM members WHERE member_id = %s", (member_id,))
        db.commit()
        flash("Member deleted.", "success")
    except IntegrityError:
        # Foreign keys protect the loan and reservation history
        db.rollback()
        flash("This member has loans or reservations and cannot be deleted.", "error")
    return redirect(url_for("members.index"))
