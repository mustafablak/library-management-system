# Library Management Database

A database course project for managing books, authors, publishers, categories,
members, loans, reservations and fines in a library.

**Technologies:** MySQL, Python, Flask

**Status:** Week 1 - design

## Team

| Member | Responsibilities |
|---|---|
| Mustafa | Books, authors, categories, reservations, search system, ER diagram |
| İlke | Members, publishers, loans, fines, borrow/return system, EER diagram, relational schema |

## Folder structure

| Folder | Content |
|---|---|
| `docs/diagrams` | ER diagram, EER diagram, relational schema |
| `docs/report` | Technical report |
| `docs/presentation` | Presentation |
| `docs/screenshots` | Application and test screenshots |
| `database/mustafa` | SQL files written by Mustafa |
| `database/ilke` | SQL files written by İlke |
| `app` | Flask application |
| `tests` | Test cases and results |

The final SQL script will be merged into `database/Database.sql`.

## Working rules

1. Run `git pull` before starting work.
2. Work on your own branch, then open a pull request to `main`.
3. Do not change the agreed schema without telling the other member.
4. Never commit the `.env` file.

## How to run

1. Run `database/Database.sql` in MySQL Workbench. It deletes `library_db` and builds it again.
2. Copy `.env.example` as `.env` and write your MySQL password in it.
3. Run `pip install -r requirements.txt` and then `python run.py`.
4. Open `http://localhost:5000`. New members can register themselves. The demo accounts are written in `database/ilke/07_portal.sql`.
