-- ===== ilke/01_base_tables.sql =====

-- Ilke's tables, part 1: publishers, members, student_members, staff_members
-- Run this file FIRST. It replaces database/mustafa/00_setup_temp.sql.
-- WARNING: running this file deletes library_db and creates it again.

DROP DATABASE IF EXISTS library_db;
CREATE DATABASE library_db CHARACTER SET utf8mb4;
USE library_db;

CREATE TABLE publishers (
    publisher_id INT AUTO_INCREMENT PRIMARY KEY,
    name         VARCHAR(150) NOT NULL UNIQUE,
    city         VARCHAR(50),
    email        VARCHAR(100) UNIQUE
);

-- Supertype: attributes shared by all members
CREATE TABLE members (
    member_id         INT AUTO_INCREMENT PRIMARY KEY,
    first_name        VARCHAR(50)  NOT NULL,
    last_name         VARCHAR(50)  NOT NULL,
    email             VARCHAR(100) NOT NULL UNIQUE,
    phone             VARCHAR(20),
    member_type       VARCHAR(10)  NOT NULL,
    registration_date DATE         NOT NULL DEFAULT (CURRENT_DATE),
    CONSTRAINT chk_members_type  CHECK (member_type IN ('student', 'staff')),
    CONSTRAINT chk_members_email CHECK (email LIKE '%_@_%'),
    -- Needed so that the subtypes can reference (member_id, member_type)
    CONSTRAINT uq_members_id_type UNIQUE (member_id, member_type)
);

-- Subtypes: member_id is both PK and FK.
-- member_type is fixed in each subtype and is part of the FK, so a student
-- cannot be added to staff_members (disjoint specialization).
CREATE TABLE student_members (
    member_id      INT          PRIMARY KEY,
    member_type    VARCHAR(10)  NOT NULL DEFAULT 'student',
    student_number VARCHAR(20)  NOT NULL UNIQUE,
    department     VARCHAR(100) NOT NULL,
    CONSTRAINT chk_student_type CHECK (member_type = 'student'),
    CONSTRAINT fk_student_member FOREIGN KEY (member_id, member_type)
        REFERENCES members (member_id, member_type) ON DELETE CASCADE
);

CREATE TABLE staff_members (
    member_id    INT          PRIMARY KEY,
    member_type  VARCHAR(10)  NOT NULL DEFAULT 'staff',
    staff_number VARCHAR(20)  NOT NULL UNIQUE,
    job_title    VARCHAR(100) NOT NULL,
    CONSTRAINT chk_staff_type CHECK (member_type = 'staff'),
    CONSTRAINT fk_staff_member FOREIGN KEY (member_id, member_type)
        REFERENCES members (member_id, member_type) ON DELETE CASCADE
);

-- ===== mustafa/01_tables.sql =====

-- Mustafa's tables: categories, authors, books, book_authors, book_copies, reservations
-- Requires: publishers and members (Ilke)

USE library_db;

CREATE TABLE categories (
    category_id INT AUTO_INCREMENT PRIMARY KEY,
    name        VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE authors (
    author_id  INT AUTO_INCREMENT PRIMARY KEY,
    first_name VARCHAR(50) NOT NULL,
    last_name  VARCHAR(50) NOT NULL
);

CREATE TABLE books (
    book_id          INT AUTO_INCREMENT PRIMARY KEY,
    isbn             CHAR(13)     NOT NULL UNIQUE,
    title            VARCHAR(255) NOT NULL,
    publication_year SMALLINT,
    publisher_id     INT NOT NULL,
    category_id      INT NOT NULL,
    CONSTRAINT chk_books_isbn CHECK (isbn REGEXP '^[0-9]{13}$'),
    CONSTRAINT chk_books_year CHECK (publication_year BETWEEN 1000 AND 2100),
    CONSTRAINT fk_books_publisher FOREIGN KEY (publisher_id)
        REFERENCES publishers (publisher_id),
    CONSTRAINT fk_books_category FOREIGN KEY (category_id)
        REFERENCES categories (category_id)
);

-- Many-to-many relationship between books and authors
CREATE TABLE book_authors (
    book_id   INT NOT NULL,
    author_id INT NOT NULL,
    PRIMARY KEY (book_id, author_id),
    CONSTRAINT fk_book_authors_book FOREIGN KEY (book_id)
        REFERENCES books (book_id) ON DELETE CASCADE,
    CONSTRAINT fk_book_authors_author FOREIGN KEY (author_id)
        REFERENCES authors (author_id)
);

-- Each row is one physical copy on the shelf
CREATE TABLE book_copies (
    copy_id INT AUTO_INCREMENT PRIMARY KEY,
    book_id INT         NOT NULL,
    barcode VARCHAR(20) NOT NULL UNIQUE,
    status  VARCHAR(20) NOT NULL DEFAULT 'available',
    CONSTRAINT chk_copies_status
        CHECK (status IN ('available', 'on_loan', 'maintenance', 'lost')),
    CONSTRAINT fk_copies_book FOREIGN KEY (book_id)
        REFERENCES books (book_id)
);

CREATE TABLE reservations (
    reservation_id   INT AUTO_INCREMENT PRIMARY KEY,
    member_id        INT         NOT NULL,
    book_id          INT         NOT NULL,
    reservation_date DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    status           VARCHAR(20) NOT NULL DEFAULT 'waiting',
    -- 1 for active reservations, NULL for finished ones.
    -- UNIQUE ignores NULLs, so only active reservations are limited.
    is_active TINYINT GENERATED ALWAYS AS
        (CASE WHEN status IN ('waiting', 'ready') THEN 1 ELSE NULL END) STORED,
    CONSTRAINT chk_reservations_status
        CHECK (status IN ('waiting', 'ready', 'completed', 'cancelled')),
    CONSTRAINT uq_reservations_active UNIQUE (member_id, book_id, is_active),
    CONSTRAINT fk_reservations_member FOREIGN KEY (member_id)
        REFERENCES members (member_id),
    CONSTRAINT fk_reservations_book FOREIGN KEY (book_id)
        REFERENCES books (book_id)
);

-- ===== ilke/02_loan_tables.sql =====

-- Ilke's tables, part 2: loans, fines
-- Requires: members (Ilke) and book_copies (Mustafa, 01_tables.sql)

USE library_db;

CREATE TABLE loans (
    loan_id     INT AUTO_INCREMENT PRIMARY KEY,
    member_id   INT  NOT NULL,
    copy_id     INT  NOT NULL,
    loan_date   DATE NOT NULL DEFAULT (CURRENT_DATE),
    due_date    DATE NOT NULL DEFAULT (CURRENT_DATE + INTERVAL 14 DAY),
    return_date DATE,
    -- 1 while the copy is out, NULL after return.
    -- UNIQUE ignores NULLs, so a copy can have only one active loan.
    is_active TINYINT GENERATED ALWAYS AS
        (CASE WHEN return_date IS NULL THEN 1 ELSE NULL END) STORED,
    CONSTRAINT chk_loans_due    CHECK (due_date >= loan_date),
    CONSTRAINT chk_loans_return CHECK (return_date >= loan_date),
    CONSTRAINT uq_loans_active  UNIQUE (copy_id, is_active),
    CONSTRAINT fk_loans_member FOREIGN KEY (member_id)
        REFERENCES members (member_id),
    CONSTRAINT fk_loans_copy FOREIGN KEY (copy_id)
        REFERENCES book_copies (copy_id)
);

-- One late loan has at most one fine. paid_date is NULL while it is unpaid.
-- The number of late days is not stored: it comes from the loans table (3NF).
CREATE TABLE fines (
    fine_id   INT AUTO_INCREMENT PRIMARY KEY,
    loan_id   INT          NOT NULL UNIQUE,
    amount    DECIMAL(8,2) NOT NULL,
    paid_date DATE,
    CONSTRAINT chk_fines_amount CHECK (amount > 0),
    CONSTRAINT fk_fines_loan FOREIGN KEY (loan_id)
        REFERENCES loans (loan_id)
);

-- ===== ilke/03_sample_members.sql =====

-- Sample data: publishers and members
-- Run before database/mustafa/02_sample_data.sql (it uses these ids).
-- All personal data is made up for testing.

USE library_db;

INSERT INTO publishers (publisher_id, name, city, email) VALUES
    (1, 'Mavi Kalem Yayınları', 'İstanbul', 'info@mavikalem.example'),
    (2, 'Çınar Kitap',          'Ankara',   'info@cinarkitap.example'),
    (3, 'Kuzey Yayınevi',       'İzmir',    'info@kuzey.example'),
    (4, 'Academic Tech Press',  'London',   'info@academictech.example');

INSERT INTO members (member_id, first_name, last_name, email, phone, member_type, registration_date) VALUES
    (1, 'Ayşe',   'Demir',  'ayse.demir@uni.example',   '0500 000 00 01', 'student', '2026-09-15'),
    (2, 'Mehmet', 'Kaya',   'mehmet.kaya@uni.example',  '0500 000 00 02', 'student', '2026-09-16'),
    (3, 'Zeynep', 'Şahin',  'zeynep.sahin@uni.example', '0500 000 00 03', 'student', '2026-09-20'),
    (4, 'Can',    'Yıldız', 'can.yildiz@uni.example',   NULL,             'student', '2026-10-01'),
    (5, 'Elif',   'Aydın',  'elif.aydin@uni.example',   '0500 000 00 05', 'staff',   '2026-09-01'),
    (6, 'Burak',  'Çelik',  'burak.celik@uni.example',  '0500 000 00 06', 'staff',   '2026-09-01'),
    (7, 'Selin',  'Arslan', 'selin.arslan@uni.example', NULL,             'student', '2026-10-05'),
    (8, 'Emre',   'Koç',    'emre.koc@uni.example',     '0500 000 00 08', 'staff',   '2026-10-10');

INSERT INTO student_members (member_id, student_number, department) VALUES
    (1, 'S2026001', 'Computer Engineering'),
    (2, 'S2026002', 'Computer Engineering'),
    (3, 'S2026003', 'Architecture'),
    (4, 'S2026004', 'Psychology'),
    (7, 'S2026005', 'Law');

INSERT INTO staff_members (member_id, staff_number, job_title) VALUES
    (5, 'P1001', 'Lecturer'),
    (6, 'P1002', 'Research Assistant'),
    (8, 'P1003', 'Laboratory Technician');

-- ===== mustafa/02_sample_data.sql =====

-- Sample data for Mustafa's tables
-- Run after 01_tables.sql and ilke/03_sample_members.sql
-- ISBN numbers and publisher matches are made up for testing.

USE library_db;

INSERT INTO categories (category_id, name) VALUES
    (1, 'Turkish Literature'),
    (2, 'World Literature'),
    (3, 'Computer Science'),
    (4, 'Science'),
    (5, 'History'),
    (6, 'Philosophy');

INSERT INTO authors (author_id, first_name, last_name) VALUES
    (1, 'Sabahattin', 'Ali'),
    (2, 'Yaşar', 'Kemal'),
    (3, 'Oğuz', 'Atay'),
    (4, 'Ahmet Hamdi', 'Tanpınar'),
    (5, 'Fyodor', 'Dostoyevski'),
    (6, 'George', 'Orwell'),
    (7, 'Ramez', 'Elmasri'),
    (8, 'Shamkant', 'Navathe'),
    (9, 'Thomas', 'Cormen'),
    (10, 'Charles', 'Leiserson'),
    (11, 'Ronald', 'Rivest'),
    (12, 'Clifford', 'Stein'),
    (13, 'Robert', 'Martin'),
    (14, 'Stephen', 'Hawking');

INSERT INTO books (book_id, isbn, title, publication_year, publisher_id, category_id) VALUES
    (1,  '9780000000011', 'Kürk Mantolu Madonna', 1943, 1, 1),
    (2,  '9780000000028', 'İnce Memed', 1955, 1, 1),
    (3,  '9780000000035', 'Tutunamayanlar', 1972, 2, 1),
    (4,  '9780000000042', 'Saatleri Ayarlama Enstitüsü', 1961, 2, 1),
    (5,  '9780000000059', 'Suç ve Ceza', 1866, 3, 2),
    (6,  '9780000000066', '1984', 1949, 3, 2),
    (7,  '9780000000073', 'Hayvan Çiftliği', 1945, 3, 2),
    (8,  '9780000000080', 'Kuyucaklı Yusuf', 1937, 1, 1),
    (9,  '9780000000097', 'Fundamentals of Database Systems', 2015, 4, 3),
    (10, '9780000000103', 'Introduction to Algorithms', 2009, 4, 3),
    (11, '9780000000110', 'Clean Code', 2008, 4, 3),
    (12, '9780000000127', 'A Brief History of Time', 1988, 4, 4);

INSERT INTO book_authors (book_id, author_id) VALUES
    (1, 1), (2, 2), (3, 3), (4, 4), (5, 5), (6, 6), (7, 6), (8, 1),
    (9, 7), (9, 8),
    (10, 9), (10, 10), (10, 11), (10, 12),
    (11, 13), (12, 14);

-- Copies 9, 10, 14 and 17 are on loan: Ilke's loans table needs
-- one active loan for each of them.
INSERT INTO book_copies (copy_id, book_id, barcode, status) VALUES
    (1,  1,  'LIB-0001', 'available'),
    (2,  1,  'LIB-0002', 'available'),
    (3,  2,  'LIB-0003', 'available'),
    (4,  2,  'LIB-0004', 'maintenance'),
    (5,  3,  'LIB-0005', 'available'),
    (6,  4,  'LIB-0006', 'available'),
    (7,  5,  'LIB-0007', 'available'),
    (8,  5,  'LIB-0008', 'available'),
    (9,  6,  'LIB-0009', 'on_loan'),
    (10, 6,  'LIB-0010', 'on_loan'),
    (11, 7,  'LIB-0011', 'available'),
    (12, 8,  'LIB-0012', 'available'),
    (13, 8,  'LIB-0013', 'lost'),
    (14, 9,  'LIB-0014', 'on_loan'),
    (15, 10, 'LIB-0015', 'available'),
    (16, 10, 'LIB-0016', 'available'),
    (17, 11, 'LIB-0017', 'on_loan'),
    (18, 11, 'LIB-0018', 'available'),
    (19, 12, 'LIB-0019', 'available'),
    (20, 12, 'LIB-0020', 'available');

-- Every copy of books 6 and 9 is on loan, so members wait for them.
INSERT INTO reservations (reservation_id, member_id, book_id, reservation_date, status) VALUES
    (1, 1, 6, '2026-12-14 10:15:00', 'waiting'),
    (2, 2, 6, '2026-12-16 14:30:00', 'waiting'),
    (3, 3, 9, '2026-12-17 09:00:00', 'waiting'),
    (4, 4, 2, '2026-12-18 11:45:00', 'ready'),
    (5, 5, 5, '2026-12-01 13:20:00', 'completed'),
    (6, 6, 7, '2026-12-05 16:10:00', 'cancelled');

-- ===== ilke/04_sample_loans.sql =====

-- Sample data: loans and fines
-- Requires: 02_loan_tables.sql, 03_sample_members.sql and
-- database/mustafa/02_sample_data.sql

USE library_db;

-- Loans 7-10 are active: copies 9, 10, 14 and 17 are 'on_loan' in book_copies.
INSERT INTO loans (loan_id, member_id, copy_id, loan_date, due_date, return_date) VALUES
    (1,  1, 1,  '2026-10-05', '2026-10-19', '2026-10-15'),
    (2,  2, 3,  '2026-10-12', '2026-10-26', '2026-10-30'),
    (3,  3, 11, '2026-11-02', '2026-11-16', '2026-11-26'),
    (4,  1, 15, '2026-11-10', '2026-11-24', '2026-11-24'),
    (5,  6, 19, '2026-11-12', '2026-11-26', '2026-11-28'),
    (6,  5, 7,  '2026-12-01', '2026-12-15', '2026-12-10'),
    (7,  4, 9,  '2026-12-01', '2026-12-15', NULL),
    (8,  6, 10, '2026-12-04', '2026-12-18', NULL),
    (9,  1, 14, '2026-12-14', '2026-12-28', NULL),
    (10, 5, 17, '2026-12-20', '2027-01-03', NULL);

-- Late returns: loan 2 (4 days), loan 3 (10 days), loan 5 (2 days) x 5 TL
INSERT INTO fines (fine_id, loan_id, amount, paid_date) VALUES
    (1, 2, 20.00, '2026-10-30'),
    (2, 3, 50.00, NULL),
    (3, 5, 10.00, NULL);

-- ===== ilke/05_view_trigger.sql =====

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

-- ===== mustafa/03_view.sql =====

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

-- ===== mustafa/04_trigger.sql =====

-- Trigger: when a copy becomes available, the oldest waiting
-- reservation for that book becomes ready.

USE library_db;

DROP TRIGGER IF EXISTS trg_copy_available;

DELIMITER $$

CREATE TRIGGER trg_copy_available
AFTER UPDATE ON book_copies
FOR EACH ROW
BEGIN
    IF NEW.status = 'available' AND OLD.status <> 'available' THEN
        UPDATE reservations
        SET status = 'ready'
        WHERE book_id = NEW.book_id
          AND status = 'waiting'
        ORDER BY reservation_date, reservation_id
        LIMIT 1;
    END IF;
END$$

DELIMITER ;

-- ===== ilke/07_portal.sql =====

-- Tables for the login system and book reviews
-- Requires: all other tables and sample data

USE library_db;

-- One login account. The admin has no member row; every member account has one.
-- Passwords are never stored, only their hash.
CREATE TABLE users (
    user_id       INT AUTO_INCREMENT PRIMARY KEY,
    username      VARCHAR(50)  NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    role          VARCHAR(10)  NOT NULL,
    member_id     INT UNIQUE,
    CONSTRAINT chk_users_role CHECK (
        (role = 'admin'  AND member_id IS NULL) OR
        (role = 'member' AND member_id IS NOT NULL)),
    CONSTRAINT fk_users_member FOREIGN KEY (member_id)
        REFERENCES members (member_id) ON DELETE CASCADE
);

-- Many-to-many between members and books: one review per member and book
CREATE TABLE reviews (
    member_id INT     NOT NULL,
    book_id   INT     NOT NULL,
    rating    TINYINT NOT NULL,
    comment   VARCHAR(300),
    PRIMARY KEY (member_id, book_id),
    CONSTRAINT chk_reviews_rating CHECK (rating BETWEEN 1 AND 5),
    CONSTRAINT fk_reviews_member FOREIGN KEY (member_id)
        REFERENCES members (member_id) ON DELETE CASCADE,
    CONSTRAINT fk_reviews_book FOREIGN KEY (book_id)
        REFERENCES books (book_id) ON DELETE CASCADE
);

-- DEMO ACCOUNTS, for local testing only:
--   admin                                      password: library-admin
--   ayse, mehmet, zeynep, can,
--   elif, burak, selin, emre                   password: reader-2026
INSERT INTO users (username, password_hash, role, member_id) VALUES
    ('admin', 'pbkdf2:sha256:1000000$BnxK7ICClJ8ePaXE$cc5d31c5bb21c488028c2f04183d79e9e6c6a6f446c78f18a6a39aefd353f18e', 'admin', NULL),
    ('ayse', 'pbkdf2:sha256:1000000$9hDKRONY2EEvJyuR$573577736ecaa255b62dda7add273f05a2a8e9c42b245426b5c9ac6a32bfc38e', 'member', 1),
    ('mehmet', 'pbkdf2:sha256:1000000$bI7P6smQ4cqqmdKH$d0cad24c0f7e73fdf28b35147ef41c7ac30bdf01efa08729ce0404be91c1db94', 'member', 2),
    ('zeynep', 'pbkdf2:sha256:1000000$3j1ZDbg2ocsAhmHX$a19d82e9f5baaaaa823a5fb51c6a998e064f5b216c21d53e0faac7059733f1b8', 'member', 3),
    ('can', 'pbkdf2:sha256:1000000$C9yIlm57Wr6HqHbS$f09ae9ac6fd014003178789a92447fd1227c3cd6de8bc6177d24c852754cdeaa', 'member', 4),
    ('elif', 'pbkdf2:sha256:1000000$ykol3ibc9jfqcwzm$ac2acb8bb48d4e87a502b7805aa0ea6abad7a0d6271a494890ca52229a91ec3e', 'member', 5),
    ('burak', 'pbkdf2:sha256:1000000$qAeFcm0dUOKVJsgw$0709637c22e3bb1b189b289d7fc46538beb478908497e3d8d25755f7b52fd4e4', 'member', 6),
    ('selin', 'pbkdf2:sha256:1000000$AMSRN7dWEXqSBTUp$bd9ce1601aae588ec6aa6fcee8234045ec53651da4c7a8b968a29c64e7566be4', 'member', 7),
    ('emre', 'pbkdf2:sha256:1000000$nbPz31KtSq0ikvW8$c9ade152f856ef6c01dd7550ca423508f3164bd90c1b495296d9c5bc3f81b673', 'member', 8);

INSERT INTO reviews (member_id, book_id, rating, comment) VALUES
    (1, 1,  5, 'I finished it in two days.'),
    (2, 2,  4, NULL),
    (3, 7,  5, 'Short, but you think about it for a long time.'),
    (5, 5,  4, 'Slow start, great ending.');

-- ===== ilke/08_catalogue_view_trigger.sql =====

-- A ready book is kept for 3 hours: trigger, procedure and event
-- Requires: all tables, sample data and mustafa/04_trigger.sql

USE library_db;

ALTER TABLE reservations ADD COLUMN ready_until DATETIME NULL;

-- Whenever a reservation becomes 'ready', the 3 hours start.
-- This is the only place where the 3 hours are written.
DROP TRIGGER IF EXISTS trg_reservations_hold;

DELIMITER //
CREATE TRIGGER trg_reservations_hold
BEFORE UPDATE ON reservations
FOR EACH ROW
BEGIN
    IF OLD.status <> 'ready' AND NEW.status = 'ready' THEN
        SET NEW.ready_until = NOW() + INTERVAL 3 HOUR;
    END IF;
END//

-- Cancels the reservations whose time is over and calls the next member
DROP PROCEDURE IF EXISTS expire_reservations//
CREATE PROCEDURE expire_reservations()
BEGIN
    DECLARE v_reservation INT;
    DECLARE v_book INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
    expired: LOOP
        SET v_reservation = NULL;
        SELECT reservation_id, book_id INTO v_reservation, v_book
        FROM reservations
        WHERE status = 'ready' AND ready_until <= NOW()
        ORDER BY ready_until, reservation_id
        LIMIT 1
        FOR UPDATE;

        IF v_reservation IS NULL THEN
            LEAVE expired;
        END IF;

        UPDATE reservations SET status = 'cancelled'
        WHERE reservation_id = v_reservation;

        UPDATE reservations SET status = 'ready'
        WHERE book_id = v_book AND status = 'waiting'
        ORDER BY reservation_date, reservation_id
        LIMIT 1;
    END LOOP;
    COMMIT;
END//
DELIMITER ;

-- MySQL runs the procedure every minute by itself
DROP EVENT IF EXISTS evt_expire_reservations;
CREATE EVENT evt_expire_reservations
ON SCHEDULE EVERY 1 MINUTE
DO CALL expire_reservations();

-- The sample reservation that is already 'ready' gets its 3 hours now
UPDATE reservations SET ready_until = NOW() + INTERVAL 3 HOUR WHERE reservation_id = 4;

-- ===== ilke/09_audit_log.sql =====

-- Audit log: who changed what, and when. Only triggers write to it.
-- Requires: all tables. Run it after the sample data, so the log starts empty.

USE library_db;

-- There is no foreign key on purpose: the history must stay
-- even after the member or the book is deleted.
CREATE TABLE audit_log (
    log_id      INT AUTO_INCREMENT PRIMARY KEY,
    happened_at DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    username    VARCHAR(50)  NOT NULL,
    action      VARCHAR(20)  NOT NULL,
    table_name  VARCHAR(30)  NOT NULL,
    row_id      INT          NOT NULL,
    details     VARCHAR(400) NOT NULL
);

DELIMITER //

-- The application writes the user name into @app_user for each request.
-- Without it, the change came from MySQL itself (an event or Workbench).
CREATE PROCEDURE write_log(p_action VARCHAR(20), p_table VARCHAR(30),
                           p_row INT, p_details VARCHAR(400))
BEGIN
    INSERT INTO audit_log (username, action, table_name, row_id, details)
    VALUES (COALESCE(@app_user, 'database'), p_action, p_table, p_row, p_details);
END//

CREATE TRIGGER trg_log_loan_insert AFTER INSERT ON loans FOR EACH ROW
CALL write_log('lend', 'loans', NEW.loan_id,
    CONCAT((SELECT CONCAT(b.title, ' (', c.barcode, ')') FROM book_copies c
            JOIN books b ON b.book_id = c.book_id WHERE c.copy_id = NEW.copy_id),
           ' to ', (SELECT CONCAT(first_name, ' ', last_name) FROM members
                    WHERE member_id = NEW.member_id)))//

CREATE TRIGGER trg_log_loan_update AFTER UPDATE ON loans FOR EACH ROW
BEGIN
    DECLARE v_book VARCHAR(300);
    SELECT CONCAT(b.title, ' (', c.barcode, ')') INTO v_book FROM book_copies c
    JOIN books b ON b.book_id = c.book_id WHERE c.copy_id = NEW.copy_id;
    IF OLD.return_date IS NULL AND NEW.return_date IS NOT NULL THEN
        CALL write_log('return', 'loans', NEW.loan_id, v_book);
    ELSEIF OLD.due_date <> NEW.due_date THEN
        CALL write_log('renew', 'loans', NEW.loan_id,
                       CONCAT(v_book, ', due ', OLD.due_date, ' -> ', NEW.due_date));
    END IF;
END//

CREATE TRIGGER trg_log_fine_insert AFTER INSERT ON fines FOR EACH ROW
CALL write_log('fine', 'fines', NEW.fine_id, CONCAT(NEW.amount, ' TL for loan ', NEW.loan_id))//

CREATE TRIGGER trg_log_fine_update AFTER UPDATE ON fines FOR EACH ROW
BEGIN
    IF OLD.paid_date IS NULL AND NEW.paid_date IS NOT NULL THEN
        CALL write_log('pay', 'fines', NEW.fine_id, CONCAT(NEW.amount, ' TL'));
    END IF;
END//

CREATE TRIGGER trg_log_reservation_insert AFTER INSERT ON reservations FOR EACH ROW
CALL write_log('reserve', 'reservations', NEW.reservation_id,
    CONCAT((SELECT title FROM books WHERE book_id = NEW.book_id), ' for ',
           (SELECT CONCAT(first_name, ' ', last_name) FROM members
            WHERE member_id = NEW.member_id)))//

CREATE TRIGGER trg_log_reservation_update AFTER UPDATE ON reservations FOR EACH ROW
BEGIN
    IF OLD.status <> NEW.status THEN
        CALL write_log(NEW.status, 'reservations', NEW.reservation_id,
            CONCAT((SELECT title FROM books WHERE book_id = NEW.book_id), ' for ',
                   (SELECT CONCAT(first_name, ' ', last_name) FROM members
                    WHERE member_id = NEW.member_id), ', ', OLD.status, ' -> ', NEW.status));
    END IF;
END//

CREATE TRIGGER trg_log_member_insert AFTER INSERT ON members FOR EACH ROW
CALL write_log('add', 'members', NEW.member_id, CONCAT(NEW.first_name, ' ', NEW.last_name))//

CREATE TRIGGER trg_log_member_delete AFTER DELETE ON members FOR EACH ROW
CALL write_log('delete', 'members', OLD.member_id, CONCAT(OLD.first_name, ' ', OLD.last_name))//

CREATE TRIGGER trg_log_book_insert AFTER INSERT ON books FOR EACH ROW
CALL write_log('add', 'books', NEW.book_id, NEW.title)//

CREATE TRIGGER trg_log_book_delete AFTER DELETE ON books FOR EACH ROW
CALL write_log('delete', 'books', OLD.book_id, OLD.title)//

-- Nobody can change the history
CREATE TRIGGER trg_log_no_update BEFORE UPDATE ON audit_log FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'The audit log cannot be changed'//

CREATE TRIGGER trg_log_no_delete BEFORE DELETE ON audit_log FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'The audit log cannot be deleted'//

DELIMITER ;

-- ===== mustafa/06_queries.sql =====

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

-- ===== ilke/06_queries.sql =====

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
