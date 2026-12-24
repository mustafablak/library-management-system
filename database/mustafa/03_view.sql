-- View: books that have at least one copy on the shelf

USE library_db;

CREATE OR REPLACE VIEW available_books AS
SELECT b.book_id,
       b.isbn,
       b.title,
       c.name            AS category,
       COUNT(bc.copy_id) AS available_copies
FROM books b
JOIN categories c   ON c.category_id = b.category_id
JOIN book_copies bc ON bc.book_id = b.book_id
WHERE bc.status = 'available'
GROUP BY b.book_id, b.isbn, b.title, c.name;
