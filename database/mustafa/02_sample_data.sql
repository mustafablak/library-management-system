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
