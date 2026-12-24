-- Ilke's tables, part 1: publishers, members, student_members, staff_members
-- Run this file FIRST. It replaces database/mustafa/00_setup_temp.sql.
-- WARNING: running this file deletes library_db and creates it again.

DROP DATABASE IF EXISTS library_db;
CREATE DATABASE library_db CHARACTER SET utf8mb4;
USE library_db;

CREATE TABLE publishers (
    publisher_id INT AUTO_INCREMENT PRIMARY KEY,
    name         VARCHAR(150) NOT NULL UNIQUE,
    city         VARCHAR(50),
    email        VARCHAR(100) UNIQUE
);

-- Supertype: attributes shared by all members
CREATE TABLE members (
    member_id         INT AUTO_INCREMENT PRIMARY KEY,
    first_name        VARCHAR(50)  NOT NULL,
    last_name         VARCHAR(50)  NOT NULL,
    email             VARCHAR(100) NOT NULL UNIQUE,
    phone             VARCHAR(20),
    member_type       VARCHAR(10)  NOT NULL,
    registration_date DATE         NOT NULL DEFAULT (CURRENT_DATE),
    CONSTRAINT chk_members_type  CHECK (member_type IN ('student', 'staff')),
    CONSTRAINT chk_members_email CHECK (email LIKE '%_@_%'),
    -- Needed so that the subtypes can reference (member_id, member_type)
    CONSTRAINT uq_members_id_type UNIQUE (member_id, member_type)
);

-- Subtypes: member_id is both PK and FK.
-- member_type is fixed in each subtype and is part of the FK, so a student
-- cannot be added to staff_members (disjoint specialization).
CREATE TABLE student_members (
    member_id      INT          PRIMARY KEY,
    member_type    VARCHAR(10)  NOT NULL DEFAULT 'student',
    student_number VARCHAR(20)  NOT NULL UNIQUE,
    department     VARCHAR(100) NOT NULL,
    CONSTRAINT chk_student_type CHECK (member_type = 'student'),
    CONSTRAINT fk_student_member FOREIGN KEY (member_id, member_type)
        REFERENCES members (member_id, member_type) ON DELETE CASCADE
);

CREATE TABLE staff_members (
    member_id    INT          PRIMARY KEY,
    member_type  VARCHAR(10)  NOT NULL DEFAULT 'staff',
    staff_number VARCHAR(20)  NOT NULL UNIQUE,
    job_title    VARCHAR(100) NOT NULL,
    CONSTRAINT chk_staff_type CHECK (member_type = 'staff'),
    CONSTRAINT fk_staff_member FOREIGN KEY (member_id, member_type)
        REFERENCES members (member_id, member_type) ON DELETE CASCADE
);
