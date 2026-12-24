"""Joins the SQL files in the correct order into database/Database.sql.

Usage: python database/merge.py
When a new SQL file is added, write it in ORDER and run this again.
"""
from pathlib import Path

HERE = Path(__file__).parent
ORDER = [
    "ilke/01_base_tables.sql",
    "mustafa/01_tables.sql",
    "ilke/02_loan_tables.sql",
    "ilke/03_sample_members.sql",
    "mustafa/02_sample_data.sql",
    "ilke/04_sample_loans.sql",
    "ilke/05_view_trigger.sql",
    "mustafa/03_view.sql",
    "mustafa/04_trigger.sql",
    "ilke/07_portal.sql",
    "ilke/08_catalogue_view_trigger.sql",
    "ilke/09_audit_log.sql",
    "mustafa/06_queries.sql",
    "ilke/06_queries.sql",
]

parts = []
for name in ORDER:
    text = (HERE / name).read_text(encoding="utf-8").strip()
    parts.append(f"-- ===== {name} =====\n\n{text}\n")

(HERE / "Database.sql").write_text("\n".join(parts), encoding="utf-8")
print(f"Database.sql created from {len(ORDER)} files")
