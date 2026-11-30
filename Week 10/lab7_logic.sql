-- ============================================================
-- VUA-SEN307 DATABASE SYSTEMS
-- WEEK 9 PRACTICAL - LAB 7
-- Views, Stored Procedures and Triggers
--
-- Student: Paul Kelechi
-- Matric No.: VUG/SEN/24/12934
-- Database: sen307_VUG_SEN_24_12934
-- ============================================================

USE sen307_VUG_SEN_24_12934;


-- ============================================================
-- PART 1: VIEW
-- Create a reusable summary of the number of courses per student
-- ============================================================

CREATE OR REPLACE VIEW student_course_summary AS
SELECT
    s.student_id,
    s.matric_no,
    s.full_name,
    COUNT(e.course_id) AS total_courses
FROM Student s
LEFT JOIN Enrolment e
    ON s.student_id = e.student_id
GROUP BY
    s.student_id,
    s.matric_no,
    s.full_name;

-- Display all students and their course totals.
SELECT *
FROM student_course_summary
ORDER BY total_courses DESC;

-- Your turn: list students registered for three or more courses.
SELECT *
FROM student_course_summary
WHERE total_courses >= 3
ORDER BY total_courses DESC;

-- A view is better than copying the same JOIN into every query because
-- it stores the query definition in one reusable database object.
-- This reduces repeated SQL, improves consistency, and makes queries simpler.


-- ============================================================
-- PART 2: STORED PROCEDURE
-- Enrol a student only if they are not already enrolled in that course
-- ============================================================

DROP PROCEDURE IF EXISTS enroll_student;

DELIMITER //

CREATE PROCEDURE enroll_student(
    IN p_student_id INT,
    IN p_course_id INT
)
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM Enrolment
        WHERE student_id = p_student_id
          AND course_id = p_course_id
    ) THEN
        INSERT INTO Enrolment (student_id, course_id)
        VALUES (p_student_id, p_course_id);

        SELECT 'Enrolment successful' AS message;
    ELSE
        -- The spelling "registerd" is intentionally retained as requested.
        SELECT 'Student is already registerd for this course' AS message;
    END IF;
END //

DELIMITER ;

-- Procedure tests already performed during the practical:
-- First call returned: Enrolment successful
-- Second call returned: Student is already registerd for this course
-- The pair (19, 2) was used for the test and is now already enrolled.
-- Do not rerun these two calls unless you first choose a student/course
-- combination that is not yet present in Enrolment.
--
-- Example test commands used:
-- CALL enroll_student(19, 2);
-- CALL enroll_student(19, 2);


-- ============================================================
-- PART 3: TRIGGER
-- Prevent more than 40 enrolments in a course in one academic session
-- ============================================================

DROP TRIGGER IF EXISTS trg_enrolment_capacity;

DELIMITER //

CREATE TRIGGER trg_enrolment_capacity
BEFORE INSERT ON Enrolment
FOR EACH ROW
BEGIN
    DECLARE current_count INT;

    SELECT COUNT(*) INTO current_count
    FROM Enrolment
    WHERE course_id = NEW.course_id
      AND academic_session = NEW.academic_session;

    IF current_count >= 40 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT =
            'Enrolment rejected: course has reached its maximum capacity of 40 students';
    END IF;
END //

DELIMITER ;


-- ============================================================
-- PART 4: TRIGGER CAPACITY TEST
-- The following test creates temporary CAP students and fills Course 3
-- to 40 enrolments. Execute the test statements in order.
-- ============================================================

-- Create 40 temporary test students.
SET SESSION cte_max_recursion_depth = 1000;

INSERT INTO Student (matric_no, full_name)
WITH RECURSIVE seq(n) AS (
    SELECT 1
    UNION ALL
    SELECT n + 1
    FROM seq
    WHERE n < 40
)
SELECT
    CONCAT('CAP', LPAD(n, 4, '0')),
    CONCAT('Capacity Test ', n)
FROM seq;

-- Fill Course 3 to exactly 40 enrolments.
SET @needed = 40 - (
    SELECT COUNT(*)
    FROM Enrolment
    WHERE course_id = 3
);

PREPARE fill FROM
'INSERT INTO Enrolment (student_id, course_id)
 SELECT student_id, 3
 FROM Student
 WHERE matric_no LIKE ''CAP%''
 ORDER BY student_id
 LIMIT ?';

EXECUTE fill USING @needed;
DEALLOCATE PREPARE fill;

-- Confirm that Course 3 has reached 40 enrolments.
SELECT COUNT(*) AS students_in_course_3
FROM Enrolment
WHERE course_id = 3;

-- Attempt the 41st enrolment. This statement is EXPECTED to return
-- Error Code 1644 with the capacity-rejection message.
-- If running the script statement-by-statement, execute this separately.
SET @cap40_id = (
    SELECT student_id
    FROM Student
    WHERE matric_no = 'CAP0040'
);

-- EXPECTED ERROR: Enrolment rejected: course has reached its maximum capacity of 40 students
-- CALL enroll_student(@cap40_id, 3);


-- ============================================================
-- PART 5: CLEANUP
-- Run these statements after the expected capacity error.
-- They remove only the temporary CAP test students and their enrolments.
-- ============================================================

SET SQL_SAFE_UPDATES = 0;

DELETE FROM Enrolment
WHERE student_id IN (
    SELECT student_id
    FROM Student
    WHERE matric_no LIKE 'CAP%'
);

DELETE FROM Student
WHERE matric_no LIKE 'CAP%';

SET SQL_SAFE_UPDATES = 1;

-- Verify that no temporary CAP students or enrolments remain.
SELECT
    (SELECT COUNT(*)
     FROM Student
     WHERE matric_no LIKE 'CAP%') AS remaining_test_students,
    (SELECT COUNT(*)
     FROM Enrolment e
     JOIN Student s
       ON e.student_id = s.student_id
     WHERE s.matric_no LIKE 'CAP%') AS remaining_test_enrolments;

-- Expected cleanup verification: 0 students and 0 enrolments.
-- ============================================================
-- END OF WEEK 9 PRACTICAL
-- ============================================================
