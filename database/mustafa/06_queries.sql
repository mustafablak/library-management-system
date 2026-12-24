-- Mustafa's queries: 5 INSERT, 3 UPDATE, 3 DELETE, 8 SELECT,
-- 3 JOIN, 2 aggregate, 2 subquery
-- Run after all tables, sample data, the views and the triggers.
-- The changes are rolled back at the end, so this file can be run again.

USE library_db;
START TRANSACTION;

-- ---------- INSERT ----------
-- I1: Add a new author
INSERT INTO authors (first_name, last_name) VALUES ('Orhan', 'Kemal');
SET @new_author = LAST_INSERT_ID();

-- I2: Add a new book
INSERT INTO books (isbn, title, publication_year, publisher_id, category_id)
VALUES ('9780000000134', 'Bereketli Topraklar Üzerinde', 1953, 2, 1);
SET @new_book = LAST_INSERT_ID();

-- I3: Connect the new book to its author
INSERT INTO book_authors (book_id, author_id) VALUES (@new_book, @new_author);

-- I4: Add a copy of the new book (status is 'available' by default)
INSERT INTO book_copies (book_id, barcode) VALUES (@new_book, 'LIB-0021');

-- I5: Reserve book 9 for member 5 (status is 'waiting' by default)
INSERT INTO reservations (member_id, book_id) VALUES (5, 9);

-- ---------- UPDATE ----------
-- U1: Cancel a reservation
UPDATE reservations SET status = 'cancelled' WHERE reservation_id = 2;

-- U2: Put a repaired copy back on the shelf
UPDATE book_copies SET status = 'available' WHERE copy_id = 4;

-- U3: Correct the publication year of a book
UPDATE books SET publication_year = 1954 WHERE book_id = @new_book;

-- ---------- DELETE ----------
-- D1: Delete a category that has no books
DELETE FROM categories
WHERE category_id = 5
  AND NOT EXISTS (SELECT 1 FROM books WHERE books.category_id = categories.category_id);

-- D2: Delete an old cancelled reservation
DELETE FROM reservations WHERE reservation_id = 6 AND status = 'cancelled';

-- D3: Delete a lost copy that was never borrowed
DELETE FROM book_copies
WHERE copy_id = 13
  AND status = 'lost'
  AND NOT EXISTS (SELECT 1 FROM loans WHERE loans.copy_id = book_copies.copy_id);

-- ---------- SELECT ----------
-- S1: All books in alphabetical order
SELECT book_id, isbn, title, publication_year FROM books ORDER BY title;

-- S2: Books in one category
SELECT book_id, title FROM books WHERE category_id = 1 ORDER BY title;

-- S3: Search books by title
SELECT book_id, title FROM books WHERE title LIKE '%database%';

-- S4: Find a book by ISBN
SELECT book_id, title, publication_year FROM books WHERE isbn = '9780000000066';

-- S5: Books published between two years
SELECT title, publication_year FROM books
WHERE publication_year BETWEEN 1940 AND 1970 ORDER BY publication_year;

-- S6: Waiting reservations, oldest first
SELECT reservation_id, member_id, book_id, reservation_date FROM reservations
WHERE status = 'waiting' ORDER BY reservation_date;

-- S7: Copies that are not on the shelf
SELECT copy_id, barcode, status FROM book_copies
WHERE status <> 'available' ORDER BY status, barcode;

-- S8: Books that can be borrowed now (uses the view)
SELECT title, category, available_copies FROM available_books
ORDER BY available_copies DESC, title;

-- ---------- JOIN ----------
-- J1: Books with their authors
SELECT b.title, a.first_name, a.last_name
FROM books b
JOIN book_authors ba ON ba.book_id = b.book_id
JOIN authors a       ON a.author_id = ba.author_id
ORDER BY b.title, a.last_name;

-- J2: Books with their category and publisher
SELECT b.title, c.name AS category, p.name AS publisher
FROM books b
JOIN categories c ON c.category_id = b.category_id
JOIN publishers p ON p.publisher_id = b.publisher_id
ORDER BY c.name, b.title;

-- J3: Reservations with the member and the book
SELECT m.first_name, m.last_name, b.title, r.reservation_date, r.status
FROM reservations r
JOIN members m ON m.member_id = r.member_id
JOIN books b   ON b.book_id = r.book_id
ORDER BY r.reservation_date;

-- ---------- AGGREGATE ----------
-- A1: Number of books in each category (0 for empty categories)
SELECT c.name AS category, COUNT(b.book_id) AS book_count
FROM categories c
LEFT JOIN books b ON b.category_id = c.category_id
GROUP BY c.category_id, c.name
ORDER BY book_count DESC, c.name;

-- A2: Authors who have more than one book
SELECT a.first_name, a.last_name, COUNT(*) AS book_count
FROM authors a
JOIN book_authors ba ON ba.author_id = a.author_id
GROUP BY a.author_id, a.first_name, a.last_name
HAVING COUNT(*) > 1;

-- ---------- SUBQUERY ----------
-- Q1: Books that were never reserved
SELECT title FROM books
WHERE book_id NOT IN (SELECT book_id FROM reservations)
ORDER BY title;

-- Q2: Books that have more copies than the average book
SELECT b.title, COUNT(*) AS copy_count
FROM books b
JOIN book_copies bc ON bc.book_id = b.book_id
GROUP BY b.book_id, b.title
HAVING COUNT(*) > (SELECT COUNT(*) / COUNT(DISTINCT book_id) FROM book_copies)
ORDER BY b.title;

ROLLBACK;
