"""Database connection: one connection for each web request."""
import os

import mysql.connector
from flask import g


def get_db():
    if "db" not in g:
        g.db = mysql.connector.connect(
            host=os.getenv("DB_HOST", "localhost"),
            port=int(os.getenv("DB_PORT", "3306")),
            user=os.getenv("DB_USER", "root"),
            password=os.getenv("DB_PASSWORD", ""),
            database=os.getenv("DB_NAME", "library_db"),
        )
    return g.db


def close_db(error=None):
    # Changes that were not committed are rolled back when it closes.
    connection = g.pop("db", None)
    if connection is not None:
        connection.close()


def query(sql, params=()):
    """Run a SELECT and return all rows as dictionaries."""
    cursor = get_db().cursor(dictionary=True)
    cursor.execute(sql, params)
    rows = cursor.fetchall()
    cursor.close()
    return rows


def query_one(sql, params=()):
    rows = query(sql, params)
    return rows[0] if rows else None


def execute(sql, params=()):
    """Run INSERT, UPDATE or DELETE. The caller must call commit()."""
    cursor = get_db().cursor()
    cursor.execute(sql, params)
    result = (cursor.lastrowid, cursor.rowcount)
    cursor.close()
    return result


def set_user(username):
    """Tell the database who is working, so the triggers can write it to the log."""
    execute("SET @app_user = %s", (username,))


def commit():
    get_db().commit()


def rollback():
    get_db().rollback()
