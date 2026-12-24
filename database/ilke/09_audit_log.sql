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
