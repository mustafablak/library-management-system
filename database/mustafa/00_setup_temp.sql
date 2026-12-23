-- TEMPORARY FILE: lets Mustafa's tables run before Ilke's tables are ready.
-- It will be deleted when Ilke's publishers and members tables are finished.
-- WARNING: running this file deletes library_db and creates it again.

DROP DATABASE IF EXISTS library_db;
CREATE DATABASE library_db CHARACTER SET utf8mb4;
USE library_db;

CREATE TABLE publishers (
    publisher_id INT AUTO_INCREMENT PRIMARY KEY,
    name         VARCHAR(150) NOT NULL
);

CREATE TABLE members (
    member_id  INT AUTO_INCREMENT PRIMARY KEY,
    first_name VARCHAR(50) NOT NULL,
    last_name  VARCHAR(50) NOT NULL
);

INSERT INTO publishers (publisher_id, name) VALUES
    (1, 'Mavi Kalem Yayınları'),
    (2, 'Çınar Kitap'),
    (3, 'Kuzey Yayınevi'),
    (4, 'Academic Tech Press');

INSERT INTO members (member_id, first_name, last_name) VALUES
    (1, 'Ayşe', 'Demir'),
    (2, 'Mehmet', 'Kaya'),
    (3, 'Zeynep', 'Şahin'),
    (4, 'Can', 'Yıldız'),
    (5, 'Elif', 'Aydın'),
    (6, 'Burak', 'Çelik');
