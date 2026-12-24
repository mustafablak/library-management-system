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
