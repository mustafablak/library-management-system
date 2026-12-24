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
