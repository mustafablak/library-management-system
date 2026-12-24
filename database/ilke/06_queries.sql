-- Ilke's queries: 5 INSERT, 3 UPDATE, 3 DELETE, 8 SELECT,
-- 3 JOIN, 2 aggregate, 2 subquery
-- Run after all tables, sample data, the view and the trigger.
-- The changes are rolled back at the end, so this file can be run again.

USE library_db;
START TRANSACTION;

-- ---------- INSERT ----------
-- I1: Add a new publisher
INSERT INTO publishers (name, city, email)
VALUES ('Deneme Yayınları', 'Bursa', 'info@deneme.example');
SET @new_publisher = LAST_INSERT_ID();

-- I2: Add a new member (supertype row)
INSERT INTO members (first_name, last_name, email, member_type)
VALUES ('Deniz', 'Acar', 'deniz.acar@uni.example', 'student');
SET @new_member = LAST_INSERT_ID();

-- I3: Add the student details of the same member (subtype row)
INSERT INTO student_members (member_id, student_number, department)
VALUES (@new_member, 'S2026099', 'Mathematics');

-- I4: Lend copy 2 to member 2 (due date is 14 days later by default)
INSERT INTO loans (member_id, copy_id) VALUES (2, 2);

-- I5: Add a fine by hand for a returned loan (for example, a damaged book)
INSERT INTO fines (loan_id, amount) VALUES (4, 25.00);

-- ---------- UPDATE ----------
-- U1: Mark a fine as paid
UPDATE fines SET paid_date = CURRENT_DATE WHERE fine_id = 2;

-- U2: Return a late book; the trigger adds the fine
UPDATE loans SET return_date = '2026-12-24' WHERE loan_id = 7;

-- U3: Change the phone number of a member
UPDATE members SET phone = '0500 000 00 04' WHERE member_id = 4;

-- ---------- DELETE ----------
-- D1: Delete a member who has no loans (the subtype row is deleted by CASCADE)
DELETE FROM members
WHERE member_id = @new_member
  AND NOT EXISTS (SELECT 1 FROM loans WHERE loans.member_id = members.member_id);

-- D2: Delete a publisher that has no books
DELETE FROM publishers
WHERE publisher_id = @new_publisher
  AND NOT EXISTS (SELECT 1 FROM books WHERE books.publisher_id = publishers.publisher_id);

-- D3: Delete a fine that was added by mistake
DELETE FROM fines WHERE loan_id = 4;

-- ---------- SELECT ----------
-- S1: All members in alphabetical order
SELECT member_id, first_name, last_name, email, member_type
FROM members ORDER BY last_name, first_name;

-- S2: Loans made between two dates
SELECT * FROM loans
WHERE loan_date BETWEEN '2026-11-01' AND '2026-11-30' ORDER BY loan_date;

-- S3: Books that are out now
SELECT loan_id, member_id, copy_id, due_date
FROM loans WHERE return_date IS NULL ORDER BY due_date;

-- S4: Unpaid fines, highest first
SELECT fine_id, loan_id, amount FROM fines
WHERE paid_date IS NULL ORDER BY amount DESC;

-- S5: Search members by name
SELECT member_id, first_name, last_name FROM members
WHERE CONCAT(first_name, ' ', last_name) LIKE '%ay%';

-- S6: Publishers in a city
SELECT publisher_id, name FROM publishers WHERE city = 'İstanbul';

-- S7: Loans that were returned late, with the number of late days
SELECT loan_id, member_id, DATEDIFF(return_date, due_date) AS days_late
FROM loans WHERE return_date > due_date;

-- S8: Overdue loans (uses the view)
SELECT member_name, title, due_date, days_late, current_fine
FROM overdue_loans ORDER BY days_late DESC;

-- ---------- JOIN ----------
-- J1: Members with the books they borrowed
SELECT m.first_name, m.last_name, b.title, l.loan_date, l.return_date
FROM loans l
JOIN members m     ON m.member_id = l.member_id
JOIN book_copies c ON c.copy_id = l.copy_id
JOIN books b       ON b.book_id = c.book_id
ORDER BY m.last_name, l.loan_date;

-- J2: All members with their student or staff details
SELECT m.member_id, m.first_name, m.last_name, m.member_type,
       s.student_number, s.department, t.staff_number, t.job_title
FROM members m
LEFT JOIN student_members s ON s.member_id = m.member_id
LEFT JOIN staff_members t   ON t.member_id = m.member_id
ORDER BY m.member_id;

-- J3: Fines with the member and the book
SELECT f.fine_id, m.first_name, m.last_name, b.title, f.amount, f.paid_date
FROM fines f
JOIN loans l       ON l.loan_id = f.loan_id
JOIN members m     ON m.member_id = l.member_id
JOIN book_copies c ON c.copy_id = l.copy_id
JOIN books b       ON b.book_id = c.book_id;

-- ---------- AGGREGATE ----------
-- A1: Total and unpaid fines of each member
SELECT m.member_id, m.first_name, m.last_name,
       SUM(f.amount) AS total_fine,
       SUM(CASE WHEN f.paid_date IS NULL THEN f.amount ELSE 0 END) AS unpaid_fine
FROM fines f
JOIN loans l   ON l.loan_id = f.loan_id
JOIN members m ON m.member_id = l.member_id
GROUP BY m.member_id, m.first_name, m.last_name;

-- A2: Number of loans per member type
SELECT m.member_type, COUNT(*) AS loan_count
FROM loans l JOIN members m ON m.member_id = l.member_id
GROUP BY m.member_type;

-- ---------- SUBQUERY ----------
-- Q1: Members who borrowed more books than the average borrower
SELECT m.member_id, m.first_name, m.last_name, COUNT(*) AS loan_count
FROM members m JOIN loans l ON l.member_id = m.member_id
GROUP BY m.member_id, m.first_name, m.last_name
HAVING COUNT(*) > (SELECT AVG(t.cnt)
                   FROM (SELECT COUNT(*) AS cnt FROM loans GROUP BY member_id) AS t);

-- Q2: Members who never borrowed a book
SELECT member_id, first_name, last_name FROM members
WHERE member_id NOT IN (SELECT member_id FROM loans);

ROLLBACK;
