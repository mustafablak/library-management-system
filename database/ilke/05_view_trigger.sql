-- Ilke's view and trigger
-- Requires: 02_loan_tables.sql

USE library_db;

-- Books that are past their due date and not returned yet
CREATE OR REPLACE VIEW overdue_loans AS
SELECT l.loan_id,
       l.member_id,
       CONCAT(m.first_name, ' ', m.last_name) AS member_name,
       m.email,
       b.title,
       c.barcode,
       l.due_date,
       DATEDIFF(CURRENT_DATE, l.due_date)     AS days_late,
       DATEDIFF(CURRENT_DATE, l.due_date) * 5 AS current_fine
FROM loans l
JOIN members m     ON m.member_id = l.member_id
JOIN book_copies c ON c.copy_id = l.copy_id
JOIN books b       ON b.book_id = c.book_id
WHERE l.return_date IS NULL
  AND l.due_date < CURRENT_DATE;

-- When a book is returned late, add a fine of 5 TL per day
DROP TRIGGER IF EXISTS trg_loans_late_return;

DELIMITER //
CREATE TRIGGER trg_loans_late_return
AFTER UPDATE ON loans
FOR EACH ROW
BEGIN
    IF OLD.return_date IS NULL AND NEW.return_date > NEW.due_date THEN
        INSERT INTO fines (loan_id, amount)
        VALUES (NEW.loan_id, DATEDIFF(NEW.return_date, NEW.due_date) * 5);
    END IF;
END//
DELIMITER ;
