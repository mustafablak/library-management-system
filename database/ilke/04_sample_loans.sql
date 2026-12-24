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
