-- Test: copy 9 of the book "1984" is returned.
-- ROLLBACK at the end restores the data, so this file can be run many times.

USE library_db;

START TRANSACTION;

-- Before: reservations 1 and 2 are both waiting
SELECT reservation_id, member_id, reservation_date, status
FROM reservations
WHERE book_id = 6
ORDER BY reservation_date;

UPDATE book_copies
SET status = 'available'
WHERE copy_id = 9;

-- After: reservation 1 (the oldest) is ready, reservation 2 is still waiting
SELECT reservation_id, member_id, reservation_date, status
FROM reservations
WHERE book_id = 6
ORDER BY reservation_date;

ROLLBACK;
