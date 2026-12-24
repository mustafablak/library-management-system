-- Sample data: publishers and members
-- Run before database/mustafa/02_sample_data.sql (it uses these ids).
-- All personal data is made up for testing.

USE library_db;

INSERT INTO publishers (publisher_id, name, city, email) VALUES
    (1, 'Mavi Kalem Yayınları', 'İstanbul', 'info@mavikalem.example'),
    (2, 'Çınar Kitap',          'Ankara',   'info@cinarkitap.example'),
    (3, 'Kuzey Yayınevi',       'İzmir',    'info@kuzey.example'),
    (4, 'Academic Tech Press',  'London',   'info@academictech.example');

INSERT INTO members (member_id, first_name, last_name, email, phone, member_type, registration_date) VALUES
    (1, 'Ayşe',   'Demir',  'ayse.demir@uni.example',   '0500 000 00 01', 'student', '2026-09-15'),
    (2, 'Mehmet', 'Kaya',   'mehmet.kaya@uni.example',  '0500 000 00 02', 'student', '2026-09-16'),
    (3, 'Zeynep', 'Şahin',  'zeynep.sahin@uni.example', '0500 000 00 03', 'student', '2026-09-20'),
    (4, 'Can',    'Yıldız', 'can.yildiz@uni.example',   NULL,             'student', '2026-10-01'),
    (5, 'Elif',   'Aydın',  'elif.aydin@uni.example',   '0500 000 00 05', 'staff',   '2026-09-01'),
    (6, 'Burak',  'Çelik',  'burak.celik@uni.example',  '0500 000 00 06', 'staff',   '2026-09-01'),
    (7, 'Selin',  'Arslan', 'selin.arslan@uni.example', NULL,             'student', '2026-10-05'),
    (8, 'Emre',   'Koç',    'emre.koc@uni.example',     '0500 000 00 08', 'staff',   '2026-10-10');

INSERT INTO student_members (member_id, student_number, department) VALUES
    (1, 'S2026001', 'Computer Engineering'),
    (2, 'S2026002', 'Computer Engineering'),
    (3, 'S2026003', 'Architecture'),
    (4, 'S2026004', 'Psychology'),
    (7, 'S2026005', 'Law');

INSERT INTO staff_members (member_id, staff_number, job_title) VALUES
    (5, 'P1001', 'Lecturer'),
    (6, 'P1002', 'Research Assistant'),
    (8, 'P1003', 'Laboratory Technician');
