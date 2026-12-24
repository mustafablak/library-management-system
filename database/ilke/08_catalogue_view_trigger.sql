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
