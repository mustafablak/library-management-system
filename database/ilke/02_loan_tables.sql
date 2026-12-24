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
