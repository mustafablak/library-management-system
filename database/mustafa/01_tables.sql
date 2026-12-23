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
