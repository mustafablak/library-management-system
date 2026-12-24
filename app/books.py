"""Book management and search: list, search, add, edit, delete, copies."""
from flask import Blueprint, abort, flash, redirect, render_template, request, url_for
from mysql.connector import Error, IntegrityError, errorcode

from . import db

bp = Blueprint("books", __name__, url_prefix="/books")

# One condition for each search choice. The text comes from this fixed list;
# the user's words are sent separately with %s, so SQL injection is not possible.
AUTHOR_MATCH = """EXISTS (SELECT 1 FROM book_authors ba
                          JOIN authors a ON a.author_id = ba.author_id
                          WHERE ba.book_id = b.book_id
                            AND CONCAT(a.first_name, ' ', a.last_name) LIKE %s)"""
SEARCHES = {
    "all": f"(b.title LIKE %s OR {AUTHOR_MATCH} OR c.name LIKE %s OR b.isbn LIKE %s)",
    "title": "b.title LIKE %s",
    "author": AUTHOR_MATCH,
    "category": "c.name LIKE %s",
    "isbn": "b.isbn LIKE %s",
}

COPY_STATUSES = ("available", "maintenance", "lost")


@bp.route("/")
def index():
    search = request.args.get("q", "").strip()
    field = request.args.get("field", "all")
    if field not in SEARCHES:
        field = "all"
    condition = SEARCHES[field]
    # ISBNs are stored without dashes
    text = search.replace("-", "") if field == "isbn" else search
    params = (f"%{text}%",) * condition.count("%s")
    books = db.query(f"""
        SELECT b.book_id, b.isbn, b.title, b.publication_year,
               c.name AS category, p.name AS publisher,
               (SELECT GROUP_CONCAT(TRIM(CONCAT(a.first_name, ' ', a.last_name))
                                    ORDER BY a.author_id SEPARATOR ', ')
                  FROM book_authors ba JOIN authors a ON a.author_id = ba.author_id
                 WHERE ba.book_id = b.book_id) AS authors,
               (SELECT COUNT(*) FROM book_copies bc WHERE bc.book_id = b.book_id) AS copies,
               COALESCE(v.available_copies, 0) AS available
        FROM books b
        JOIN categories c ON c.category_id = b.category_id
        JOIN publishers p ON p.publisher_id = b.publisher_id
        LEFT JOIN available_books v ON v.book_id = b.book_id
        WHERE {condition}
        ORDER BY b.title
    """, params)
    return render_template("books.html", books=books, search=search, field=field)


def read_form():
    fields = ("title", "isbn", "publication_year", "authors", "publisher_id", "category_id",
              "copies")
    form = {name: request.form.get(name, "").strip() for name in fields}
    form["isbn"] = form["isbn"].replace("-", "").replace(" ", "")
    return form


def find_error(form, is_new):
    for name in ("title", "isbn", "authors", "publisher_id", "category_id"):
        if not form[name]:
            return "Please fill in all required fields."
    if not author_names(form["authors"]):
        return "Please write at least one author."
    if not (form["isbn"].isascii() and form["isbn"].isdigit() and len(form["isbn"]) == 13):
        return "ISBN must have 13 digits."
    year = form["publication_year"]
    if year and not (year.isascii() and year.isdigit() and 1000 <= int(year) <= 2100):
        return "Please enter a valid publication year."
    if is_new and form["copies"] not in [str(n) for n in range(1, 21)]:
        return "Number of copies must be between 1 and 20."
    return None


def explain(error):
    if error.errno == errorcode.ER_DUP_ENTRY:
        return "Another book already has this ISBN."
    if error.errno == errorcode.ER_NO_REFERENCED_ROW_2:
        return "Please choose a publisher and a category from the list."
    if error.errno == errorcode.ER_DATA_TOO_LONG:
        return "One of the values is too long."
    raise error


def author_names(text):
    """'Ramez Elmasri, Shamkant Navathe' -> [('Ramez', 'Elmasri'), ('Shamkant', 'Navathe')]"""
    names = []
    for name in text.split(","):
        first, _, last = " ".join(name.split()).rpartition(" ")
        if last:
            names.append((first, last))
    return names


def save_authors(book_id, text):
    """Connect the book to its authors. New authors are added to the authors table."""
    db.execute("DELETE FROM book_authors WHERE book_id = %s", (book_id,))
    for first, last in author_names(text):
        author = db.query_one(
            "SELECT author_id FROM authors WHERE first_name = %s AND last_name = %s",
            (first, last))
        if author:
            author_id = author["author_id"]
        else:
            author_id, _ = db.execute(
                "INSERT INTO authors (first_name, last_name) VALUES (%s, %s)", (first, last))
        # IGNORE: the same author may be written twice in the form
        db.execute("INSERT IGNORE INTO book_authors (book_id, author_id) VALUES (%s, %s)",
                   (book_id, author_id))


def add_copies(book_id, count):
    """Add copies with the next free barcodes, for example LIB-0021."""
    last = int(db.query_one("""
        SELECT COALESCE(MAX(CAST(SUBSTRING(barcode, 5) AS UNSIGNED)), 0) AS n
        FROM book_copies WHERE barcode LIKE 'LIB-%'
    """)["n"])
    for number in range(last + 1, last + count + 1):
        # The trigger trg_copy_available works on UPDATE. The copy is therefore added
        # as 'maintenance' first, so that a waiting reservation can become ready.
        copy_id, _ = db.execute(
            "INSERT INTO book_copies (book_id, barcode, status) VALUES (%s, %s, 'maintenance')",
            (book_id, f"LIB-{number:04d}"))
        db.execute("UPDATE book_copies SET status = 'available' WHERE copy_id = %s", (copy_id,))


def show_form(book, is_new, copies=()):
    return render_template(
        "book_form.html", book=book, is_new=is_new, copies=copies, statuses=COPY_STATUSES,
        publishers=db.query("SELECT publisher_id, name FROM publishers ORDER BY name"),
        categories=db.query("SELECT category_id, name FROM categories ORDER BY name"))


@bp.route("/new", methods=["GET", "POST"])
def create():
    form = {"copies": "1"}
    if request.method == "POST":
        form = read_form()
        message = find_error(form, is_new=True)
        if message is None:
            try:
                # Book, authors and copies are saved in one transaction
                book_id, _ = db.execute(
                    "INSERT INTO books (isbn, title, publication_year, publisher_id, category_id)"
                    " VALUES (%s, %s, %s, %s, %s)",
                    (form["isbn"], form["title"], form["publication_year"] or None,
                     form["publisher_id"], form["category_id"]))
                save_authors(book_id, form["authors"])
                add_copies(book_id, int(form["copies"]))
                db.commit()
                flash("Book added.", "success")
                return redirect(url_for("books.index"))
            except Error as error:
                db.rollback()
                message = explain(error)
        flash(message, "error")
    return show_form(form, is_new=True)


@bp.route("/<int:book_id>/edit", methods=["GET", "POST"])
def edit(book_id):
    book = db.query_one("""
        SELECT b.*, (SELECT GROUP_CONCAT(TRIM(CONCAT(a.first_name, ' ', a.last_name))
                                         ORDER BY a.author_id SEPARATOR ', ')
                       FROM book_authors ba JOIN authors a ON a.author_id = ba.author_id
                      WHERE ba.book_id = b.book_id) AS authors
        FROM books b WHERE b.book_id = %s
    """, (book_id,))
    if book is None:
        abort(404)
    if request.method == "POST":
        form = read_form()
        message = find_error(form, is_new=False)
        if message is None:
            try:
                db.execute(
                    "UPDATE books SET isbn = %s, title = %s, publication_year = %s,"
                    " publisher_id = %s, category_id = %s WHERE book_id = %s",
                    (form["isbn"], form["title"], form["publication_year"] or None,
                     form["publisher_id"], form["category_id"], book_id))
                save_authors(book_id, form["authors"])
                db.commit()
                flash("Book updated.", "success")
                return redirect(url_for("books.index"))
            except Error as error:
                db.rollback()
                message = explain(error)
        flash(message, "error")
        book = {**form, "book_id": book_id}
    copies = db.query("SELECT copy_id, barcode, status FROM book_copies"
                      " WHERE book_id = %s ORDER BY barcode", (book_id,))
    return show_form(book, is_new=False, copies=copies)


@bp.route("/<int:book_id>/delete", methods=["POST"])
def delete(book_id):
    try:
        # The rows in book_authors are deleted by ON DELETE CASCADE
        db.execute("DELETE FROM book_copies WHERE book_id = %s", (book_id,))
        db.execute("DELETE FROM books WHERE book_id = %s", (book_id,))
        db.commit()
        flash("Book deleted.", "success")
    except IntegrityError:
        # Foreign keys protect the loan and reservation history
        db.rollback()
        flash("This book has loans or reservations and cannot be deleted.", "error")
    return redirect(url_for("books.index"))


@bp.route("/<int:book_id>/copies", methods=["POST"])
def add_copy(book_id):
    if db.query_one("SELECT book_id FROM books WHERE book_id = %s", (book_id,)) is None:
        abort(404)
    add_copies(book_id, 1)
    db.commit()
    flash("Copy added.", "success")
    return redirect(url_for("books.edit", book_id=book_id))


@bp.route("/<int:book_id>/copies/<int:copy_id>", methods=["POST"])
def change_copy(book_id, copy_id):
    status = request.form.get("status")
    if status not in COPY_STATUSES:
        abort(400)
    # A borrowed copy can only change on the Loans screen
    _, changed = db.execute(
        "UPDATE book_copies SET status = %s"
        " WHERE copy_id = %s AND book_id = %s AND status <> 'on_loan'",
        (status, copy_id, book_id))
    db.commit()
    if changed:
        flash("Copy updated.", "success")
    else:
        flash("This copy was not changed. It may be on loan.", "error")
    return redirect(url_for("books.edit", book_id=book_id))
