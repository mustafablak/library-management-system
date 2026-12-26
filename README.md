# 📚 Library Management System

![MySQL](https://img.shields.io/badge/MySQL-8.0-4479A1?logo=mysql&logoColor=white)
![Python](https://img.shields.io/badge/Python-3-3776AB?logo=python&logoColor=white)
![Flask](https://img.shields.io/badge/Flask-web%20app-000000?logo=flask&logoColor=white)

A library system with a MySQL database and a Flask web application. Librarians manage books, members, loans, reservations and fines. Members follow their own books, reserve new ones and write reviews.

The most important rules run **inside the database**. When a late book comes back, one trigger adds the fine and another calls the next reader in line.

![Librarian home page: every copy in the library on one shelf](docs/screenshots/admin_shelf.png)

*The home page shows every copy as a book on a shelf. A gap is a book that is out, and red means late.*

**Contents:** [Features](#features) · [Screenshots](#screenshots) · [One return, two triggers](#one-return-two-triggers) · [Database](#database) · [Installation](#installation) · [Demo accounts](#demo-accounts) · [Project structure](#project-structure) · [Team](#team)

## Features

| Librarian | Member |
|---|---|
| Add, edit, delete and search books and their copies | Open an account without help |
| Manage students and staff | See books at home and their due dates |
| Lend books and take them back | Renew a loan once, if nobody is waiting |
| Follow the waiting line for each book | Search the catalogue and reserve a book |
| Collect fines | See own fines, including one that is still growing |
| Read usage reports and the history of changes | Rate and review books after returning them |

**Library rules**

- A loan lasts 14 days, and a member can have at most 3 books.
- A late return costs 5 TL per day.
- Only a book with no free copy can be reserved.
- When a copy comes back, it is kept for the first member in line for 3 hours. Then the turn passes to the next member.

## Screenshots

### Login and registration

| Login | Registration |
|:---:|:---:|
| <img src="docs/screenshots/login.png" alt="Login page" width="420"> | <img src="docs/screenshots/register.png" alt="Registration page" width="420"> |

### Librarian pages

| Books | Search by author |
|:---:|:---:|
| <img src="docs/screenshots/admin_books.png" alt="Books page" width="420"> | <img src="docs/screenshots/admin_search_author.png" alt="Searching books by author" width="420"> |
| **Members** | **Loans** |
| <img src="docs/screenshots/admin_members.png" alt="Members page" width="420"> | <img src="docs/screenshots/admin_loans.png" alt="Loans page" width="420"> |
| **Reservations** | **Fines** |
| <img src="docs/screenshots/admin_reservations.png" alt="Reservations page" width="420"> | <img src="docs/screenshots/admin_fines.png" alt="Fines page" width="420"> |
| **Reports** | **History** |
| <img src="docs/screenshots/admin_reports.png" alt="Reports page" width="420"> | <img src="docs/screenshots/admin_history.png" alt="History page" width="420"> |

### Member pages

| My shelf | My fines |
|:---:|:---:|
| <img src="docs/screenshots/member_my_shelf.png" alt="A member's shelf" width="420"> | <img src="docs/screenshots/member_my_fines.png" alt="A member's fines" width="420"> |
| **Catalogue** | **Rules before a reservation** |
| <img src="docs/screenshots/member_catalogue.png" alt="Catalogue page" width="420"> | <img src="docs/screenshots/member_reserve_rules.png" alt="Loan rules shown before a reservation" width="420"> |
| **Books I've read** | **Star rating** |
| <img src="docs/screenshots/member_books_read.png" alt="Review form for a returned book" width="420"> | <img src="docs/screenshots/member_review_stars.png" alt="Choosing the number of stars" width="420"> |

## One return, two triggers

Can returns *1984* nine days late while Ayşe and Mehmet are waiting for it. The librarian only presses **Return**:

1. `trg_loans_late_return` adds a fine of 45 TL (9 days × 5 TL).
2. `trg_copy_available` makes the oldest waiting reservation ready, so the book is kept for Ayşe.
3. The log triggers write each change to the history.

| The fine is added | Ayşe's reservation is ready |
|:---:|:---:|
| <img src="docs/screenshots/return_fine.png" alt="Loans page after a late return" width="420"> | <img src="docs/screenshots/return_ready.png" alt="Reservations page with a ready reservation" width="420"> |

## Database

The database has 15 tables, normalized to third normal form (3NF), with 2 views, 15 triggers, a stored procedure and a scheduled event.

A book and its physical copies are separate tables. **Members borrow a copy, but they reserve a book**, because any returned copy can serve the next reader.

![ER diagram](docs/diagrams/ER_Diagram.png)

<details>
<summary><b>EER diagram: students and staff</b></summary>

![EER diagram](docs/diagrams/EER_Diagram.png)

</details>

<details>
<summary><b>Relational schema: all 15 tables</b></summary>

![Relational schema](docs/diagrams/Relational_Schema.png)

</details>

### Security

- User input is sent to MySQL as parameters, which prevents SQL injection.
- Passwords are stored only as salted hashes.
- The server checks the user's role before every page.
- The database password stays in a local `.env` file, which Git ignores.

## Installation

You need Python 3, MySQL 8.0 and Git.

**1. Get the code**

```bash
git clone https://github.com/mustafablak/library-management-system.git
cd library-management-system
pip install -r requirements.txt
```

**2. Build the database**

Open `database/Database.sql` in MySQL Workbench and run the whole file. It creates the tables, triggers and sample data.

> ⚠️ This file deletes `library_db` and builds it again. Run it any time you want to go back to the sample data.

**3. Add your MySQL password**

```bash
copy .env.example .env
```

On macOS or Linux, use `cp` instead of `copy`. Then open `.env` and write your password after `DB_PASSWORD=`.

**4. Start the application**

```bash
python run.py
```

Open <http://localhost:5000> in your browser.

## Demo accounts

These accounts come with the sample data and are only for local testing.

| Role | User name | Password |
|---|---|---|
| Librarian | `admin` | `library-admin` |
| Member | `ayse`, `burak` or another sample member | `reader-2026` |

Try this: log in as `admin`, return Can's copy of *1984* on the Loans page, then log in as `ayse` and see the book waiting for you.

## Project structure

```text
├── app/                  Flask application
│   ├── templates/        HTML pages
│   ├── static/           Styles and fonts
│   └── *.py              One file for each part (books, loans, fines, ...)
├── database/
│   ├── Database.sql      The complete database in one file
│   ├── merge.py          Builds Database.sql from the files below
│   ├── mustafa/          Books, authors, copies, reservations
│   └── ilke/             Members, loans, fines, accounts, history
├── docs/                 Report, presentation, diagrams and screenshots
├── requirements.txt
└── run.py                Starts the application
```

If you change a SQL file, run `python database/merge.py` to update `Database.sql`.

## Team

| Member | Area |
|---|---|
| **Mustafa Ablak** | Books, authors, categories, search and reservations |
| **İlke Çerçi** | Members, loans, fines, accounts, member pages, reports and history |

This is a course project at Hasan Kalyoncu University, Computer Engineering Department. Book titles and authors are real. ISBNs, publishers and members are invented.
