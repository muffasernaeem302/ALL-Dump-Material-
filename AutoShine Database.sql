/* =====================================================================
   AutoShine Detailing & Automotive Services  -  SQL Server database
   COMSATS University Islamabad, Lahore Campus  -  CSC270 Database Systems
   Compact 7-table schema (all fixes applied):
     1. Customer (includes phone & phone_type)
     2. Vehicle
     3. Employee (merged Technician, Receptionist, Manager)
     4. Attendance_Record
     5. Service
     6. Chemical
     7. Appointment (includes optional chemical_id & qty_used)

   HOW TO RUN: open in SSMS, press F5 (Execute). Re-runnable: drops and
   recreates AutoShine_DB each time. Needs SQL Server 2016+ (THROW, filtered index).
   ===================================================================== */

/* ---------------------------------------------------------------------
1. CREATE DATABASE
   --------------------------------------------------------------------- */
USE master;
GO
IF DB_ID('AutoShine_DB') IS NOT NULL
BEGIN
    ALTER DATABASE AutoShine_DB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE AutoShine_DB;
END
GO
CREATE DATABASE AutoShine_DB;
GO
USE AutoShine_DB;
GO
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

/* ---------------------------------------------------------------------
2. TABLES (7 tables in dependency order)
   --------------------------------------------------------------------- */

-- 1. CUSTOMER (merged phone & phone_type)
CREATE TABLE dbo.Customer (
    customer_id  INT IDENTITY(1,1) NOT NULL,
    first_name   VARCHAR(50)  NOT NULL,
    last_name    VARCHAR(50)  NOT NULL,
    email        VARCHAR(100) NULL,
    phone        VARCHAR(15)  NULL,
    phone_type   VARCHAR(10)  NOT NULL CONSTRAINT DF_Customer_PhoneType DEFAULT 'Mobile',
    created_date DATE         NOT NULL CONSTRAINT DF_Customer_Created DEFAULT (CAST(GETDATE() AS DATE)),
    CONSTRAINT PK_Customer PRIMARY KEY (customer_id),
    CONSTRAINT CK_Customer_Email CHECK (email LIKE '%@%.%'),
    CONSTRAINT CK_Customer_Phone CHECK (phone IS NULL OR (phone NOT LIKE '%[^0-9]%' AND LEN(phone) BETWEEN 10 AND 15)),
    CONSTRAINT CK_Customer_PhoneType CHECK (phone_type IN ('Mobile','Home','Work'))
);
GO
CREATE UNIQUE INDEX UX_Customer_Email ON dbo.Customer(email) WHERE email IS NOT NULL;
GO

-- 2. VEHICLE
CREATE TABLE dbo.Vehicle (
    vehicle_id      INT IDENTITY(1,1) NOT NULL,
    registration_no VARCHAR(15) NOT NULL,
    make            VARCHAR(30) NOT NULL,
    model           VARCHAR(30) NOT NULL,
    color           VARCHAR(20) NULL,
    customer_id     INT         NOT NULL,
    CONSTRAINT PK_Vehicle PRIMARY KEY (vehicle_id),
    CONSTRAINT UQ_Vehicle_Reg UNIQUE (registration_no),
    CONSTRAINT FK_Vehicle_Customer FOREIGN KEY (customer_id)
        REFERENCES dbo.Customer(customer_id)
);
GO

-- 3. EMPLOYEE (merged staff table)
CREATE TABLE dbo.Employee (
    employee_id         INT IDENTITY(1,1) NOT NULL,
    cnic                CHAR(13)      NOT NULL,
    first_name          VARCHAR(50)   NOT NULL,
    last_name           VARCHAR(50)   NOT NULL,
    hire_date           DATE          NOT NULL,
    monthly_salary      DECIMAL(10,2) NOT NULL,
    role                VARCHAR(20)   NOT NULL,
    supervisor_id       INT           NULL,
    skill_area          VARCHAR(30)   NULL,
    certification_level VARCHAR(20)   NULL,
    shift               VARCHAR(15)   NULL,
    approval_limit      DECIMAL(10,2) NULL,
    CONSTRAINT PK_Employee PRIMARY KEY (employee_id),
    CONSTRAINT UQ_Employee_Cnic UNIQUE (cnic),
    CONSTRAINT CK_Employee_Cnic CHECK (cnic NOT LIKE '%[^0-9]%'),
    CONSTRAINT CK_Employee_Salary CHECK (monthly_salary >= 15000.00),
    CONSTRAINT CK_Employee_Role CHECK (role IN ('Technician','Receptionist','Manager')),
    CONSTRAINT CK_Employee_ApprovalLimit CHECK (approval_limit IS NULL OR approval_limit >= 0),
    CONSTRAINT CK_Employee_RoleAttributes CHECK (
        (role = 'Technician'   AND skill_area IS NOT NULL AND shift IS NULL AND approval_limit IS NULL)
     OR (role = 'Receptionist' AND shift IS NOT NULL AND skill_area IS NULL AND certification_level IS NULL AND approval_limit IS NULL)
     OR (role = 'Manager'      AND approval_limit IS NOT NULL AND skill_area IS NULL AND certification_level IS NULL AND shift IS NULL)
    ),
    CONSTRAINT FK_Employee_Supervisor FOREIGN KEY (supervisor_id)
        REFERENCES dbo.Employee(employee_id)
);
GO
CREATE INDEX IX_Employee_Role ON dbo.Employee(role);
GO

-- 4. ATTENDANCE_RECORD
CREATE TABLE dbo.Attendance_Record (
    employee_id INT          NOT NULL,
    record_date DATE         NOT NULL,
    status      VARCHAR(10)  NOT NULL,
    notes       VARCHAR(200) NULL,
    CONSTRAINT PK_Attendance PRIMARY KEY (employee_id, record_date),
    CONSTRAINT FK_Attendance_Employee FOREIGN KEY (employee_id)
        REFERENCES dbo.Employee(employee_id) ON DELETE CASCADE,
    CONSTRAINT CK_Attendance_Status CHECK (status IN ('Present','Absent','Leave'))
);
GO

-- 5. SERVICE
CREATE TABLE dbo.Service (
    service_id   INT IDENTITY(1,1) NOT NULL,
    service_name VARCHAR(50)   NOT NULL,
    base_price   DECIMAL(8,2)  NOT NULL,
    duration_hrs DECIMAL(4,1)  NOT NULL,
    CONSTRAINT PK_Service PRIMARY KEY (service_id),
    CONSTRAINT UQ_Service_Name UNIQUE (service_name),
    CONSTRAINT CK_Service_Price CHECK (base_price >= 0),
    CONSTRAINT CK_Service_Duration CHECK (duration_hrs > 0)
);
GO

-- 6. CHEMICAL
CREATE TABLE dbo.Chemical (
    chemical_id       INT IDENTITY(1,1) NOT NULL,
    chemical_name     VARCHAR(60)  NOT NULL,
    unit              VARCHAR(15)  NOT NULL,
    quantity_in_stock DECIMAL(8,2) NOT NULL,
    reorder_level     DECIMAL(8,2) NOT NULL,
    CONSTRAINT PK_Chemical PRIMARY KEY (chemical_id),
    CONSTRAINT UQ_Chemical_Name UNIQUE (chemical_name),
    CONSTRAINT CK_Chemical_Stock CHECK (quantity_in_stock >= 0),
    CONSTRAINT CK_Chemical_Reorder CHECK (reorder_level >= 0),
    CONSTRAINT CK_Chemical_Unit CHECK (unit IN ('bottle','litre','kit'))
);
GO

-- 7. APPOINTMENT (IDs start at 101; optional chemical_id & qty_used for primary chemical)
CREATE TABLE dbo.Appointment (
    appointment_id INT IDENTITY(101,1) NOT NULL,
    appt_datetime  DATETIME     NOT NULL,
    status         VARCHAR(15)  NOT NULL CONSTRAINT DF_Appt_Status DEFAULT 'Scheduled',
    final_price    DECIMAL(8,2) NOT NULL,
    customer_id    INT          NOT NULL,
    vehicle_id     INT          NOT NULL,
    technician_id  INT          NOT NULL,
    service_id     INT          NOT NULL,
    chemical_id    INT          NULL,
    qty_used       DECIMAL(8,2) NULL,
    CONSTRAINT PK_Appointment PRIMARY KEY (appointment_id),
    CONSTRAINT CK_Appt_Status CHECK (status IN ('Scheduled','In Progress','Completed','Cancelled')),
    CONSTRAINT CK_Appt_Price CHECK (final_price >= 0),
    CONSTRAINT CK_Appt_ChemicalUsage CHECK (
        (chemical_id IS NULL AND qty_used IS NULL)
     OR (chemical_id IS NOT NULL AND qty_used IS NOT NULL AND qty_used > 0)
    ),
    CONSTRAINT FK_Appt_Customer   FOREIGN KEY (customer_id)   REFERENCES dbo.Customer(customer_id),
    CONSTRAINT FK_Appt_Vehicle    FOREIGN KEY (vehicle_id)    REFERENCES dbo.Vehicle(vehicle_id),
    CONSTRAINT FK_Appt_Technician FOREIGN KEY (technician_id) REFERENCES dbo.Employee(employee_id),
    CONSTRAINT FK_Appt_Service    FOREIGN KEY (service_id)    REFERENCES dbo.Service(service_id),
    CONSTRAINT FK_Appt_Chemical   FOREIGN KEY (chemical_id)   REFERENCES dbo.Chemical(chemical_id)
);
GO
CREATE INDEX IX_Appt_Customer       ON dbo.Appointment(customer_id);
CREATE INDEX IX_Appt_Vehicle        ON dbo.Appointment(vehicle_id);
CREATE INDEX IX_Appt_Technician     ON dbo.Appointment(technician_id);
CREATE INDEX IX_Appt_Service        ON dbo.Appointment(service_id);
CREATE INDEX IX_Appt_StatusDatetime ON dbo.Appointment(status, appt_datetime);
GO

/* ---------------------------------------------------------------------
3. TRIGGERS (created before appointment sample rows, except past-schedule rule)
   --------------------------------------------------------------------- */

-- BR7: Completed appointment must have final_price > 0
CREATE TRIGGER dbo.trg_Appointment_CompletedPrice
ON dbo.Appointment AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted WHERE status = 'Completed' AND final_price <= 0)
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50001, 'BR7 violated: a Completed appointment must have final_price > 0.', 1;
    END
END;
GO

-- BR6: at most 2 Absent records per employee per calendar month
CREATE TRIGGER dbo.trg_Attendance_MaxAbsences
ON dbo.Attendance_Record AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1
        FROM dbo.Attendance_Record a
        JOIN (SELECT DISTINCT employee_id, YEAR(record_date) AS y, MONTH(record_date) AS m
              FROM inserted WHERE status = 'Absent') i
          ON a.employee_id = i.employee_id
         AND YEAR(a.record_date) = i.y AND MONTH(a.record_date) = i.m
        WHERE a.status = 'Absent'
        GROUP BY a.employee_id, i.y, i.m
        HAVING COUNT(*) > 2)
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50002, 'BR6 violated: an employee may have at most 2 Absent records in a calendar month.', 1;
    END
END;
GO

-- BR4: supervisor must be a Manager and nobody supervises themselves;
--      demoting a Manager who still supervises staff is blocked.
CREATE TRIGGER dbo.trg_Employee_Rules
ON dbo.Employee AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1 FROM inserted i
        WHERE i.supervisor_id IS NOT NULL
          AND (i.supervisor_id = i.employee_id
               OR NOT EXISTS (SELECT 1 FROM dbo.Employee m
                              WHERE m.employee_id = i.supervisor_id AND m.role = 'Manager')))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50003, 'BR4 violated: supervisor_id must refer to a different employee whose role is Manager.', 1;
    END

    IF UPDATE(role)
    BEGIN
        IF EXISTS (
            SELECT 1 FROM inserted i
            WHERE i.role <> 'Manager'
              AND EXISTS (SELECT 1 FROM dbo.Employee s WHERE s.supervisor_id = i.employee_id)
        )
        BEGIN
            ROLLBACK TRANSACTION;
            THROW 50004, 'Role change rejected: employee still supervises other staff.', 1;
        END
    END
END;
GO

-- Ensure technician_id references an Employee with role = 'Technician'
CREATE TRIGGER dbo.trg_Appointment_TechnicianRole
ON dbo.Appointment AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.Employee e ON e.employee_id = i.technician_id
        WHERE e.role <> 'Technician'
    )
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50005, 'Rule violated: technician_id must reference an Employee with role = Technician.', 1;
    END
END;
GO

-- BR5 / BR8: deduct chemical stock when an appointment transitions to Completed;
--            reject if stock would go negative.
CREATE TRIGGER dbo.trg_Appointment_Completed_Stock
ON dbo.Appointment AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(status) RETURN;

    DECLARE @usage TABLE (chemical_id INT PRIMARY KEY, total_used DECIMAL(10,2) NOT NULL);

    INSERT INTO @usage (chemical_id, total_used)
    SELECT i.chemical_id, SUM(i.qty_used)
    FROM inserted i
    JOIN deleted d ON d.appointment_id = i.appointment_id
    WHERE i.status = 'Completed'
      AND d.status <> 'Completed'
      AND i.chemical_id IS NOT NULL
      AND i.qty_used IS NOT NULL
    GROUP BY i.chemical_id;

    IF NOT EXISTS (SELECT 1 FROM @usage) RETURN;

    IF EXISTS (SELECT 1 FROM @usage u JOIN dbo.Chemical c ON c.chemical_id = u.chemical_id
               WHERE c.quantity_in_stock < u.total_used)
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50008, 'BR8 violated: not enough chemical stock to complete this appointment (stock cannot go negative).', 1;
    END

    UPDATE c
       SET c.quantity_in_stock = c.quantity_in_stock - u.total_used
    FROM dbo.Chemical c
    JOIN @usage u ON u.chemical_id = c.chemical_id;
END;
GO

/* ---------------------------------------------------------------------
4. VIEWS
   --------------------------------------------------------------------- */

CREATE VIEW dbo.vw_Customer_Visits AS
SELECT c.customer_id,
       c.first_name + ' ' + c.last_name AS customer_name,
       COUNT(CASE WHEN a.status = 'Completed' THEN a.appointment_id END) AS total_visits
FROM dbo.Customer c
LEFT JOIN dbo.Appointment a ON a.customer_id = c.customer_id
GROUP BY c.customer_id, c.first_name, c.last_name;
GO

CREATE VIEW dbo.vw_Employee_Service_Years AS
SELECT employee_id,
       first_name + ' ' + last_name AS employee_name,
       role,
       hire_date,
       CAST(DATEDIFF(DAY, hire_date, GETDATE()) / 365.25 AS DECIMAL(5,1)) AS years_of_service
FROM dbo.Employee;
GO

CREATE VIEW dbo.vw_Income_Summary AS
SELECT YEAR(a.appt_datetime)  AS income_year,
       MONTH(a.appt_datetime) AS income_month,
       s.service_name,
       COUNT(*)               AS completed_jobs,
       SUM(a.final_price)     AS total_income
FROM dbo.Appointment a
JOIN dbo.Service s ON s.service_id = a.service_id
WHERE a.status = 'Completed'
GROUP BY YEAR(a.appt_datetime), MONTH(a.appt_datetime), s.service_name;
GO

CREATE VIEW dbo.vw_Low_Stock AS
SELECT chemical_id, chemical_name, unit, quantity_in_stock, reorder_level,
       reorder_level - quantity_in_stock AS shortfall
FROM dbo.Chemical
WHERE quantity_in_stock <= reorder_level;
GO

CREATE VIEW dbo.vw_Monthly_Absences AS
SELECT e.employee_id,
       e.first_name + ' ' + e.last_name AS employee_name,
       YEAR(a.record_date)  AS absence_year,
       MONTH(a.record_date) AS absence_month,
       COUNT(*)             AS absent_count,
       CASE WHEN COUNT(*) > 2 THEN COUNT(*) - 2 ELSE 0 END AS extra_absences,
       CAST(CASE WHEN COUNT(*) > 2 THEN (COUNT(*) - 2) * e.monthly_salary / 30.0 ELSE 0 END AS DECIMAL(10,2)) AS estimated_deduction
FROM dbo.Attendance_Record a
JOIN dbo.Employee e ON e.employee_id = a.employee_id
WHERE a.status = 'Absent'
GROUP BY e.employee_id, e.first_name, e.last_name, e.monthly_salary, YEAR(a.record_date), MONTH(a.record_date);
GO

CREATE VIEW dbo.vw_Appointment_Details AS
SELECT a.appointment_id,
       a.appt_datetime,
       a.status,
       a.final_price,
       c.first_name + ' ' + c.last_name AS customer_name,
       v.registration_no,
       v.make + ' ' + v.model           AS vehicle,
       s.service_name,
       e.first_name + ' ' + e.last_name AS technician_name,
       ch.chemical_name,
       a.qty_used
FROM dbo.Appointment a
JOIN dbo.Customer c   ON c.customer_id = a.customer_id
JOIN dbo.Vehicle  v   ON v.vehicle_id  = a.vehicle_id
JOIN dbo.Service  s   ON s.service_id  = a.service_id
JOIN dbo.Employee e   ON e.employee_id = a.technician_id
LEFT JOIN dbo.Chemical ch ON ch.chemical_id = a.chemical_id;
GO

/* ---------------------------------------------------------------------
5. STORED PROCEDURES
   --------------------------------------------------------------------- */

CREATE PROCEDURE dbo.usp_Book_Appointment
    @appt_datetime DATETIME,
    @customer_id   INT,
    @vehicle_id    INT,
    @technician_id INT,
    @service_id    INT,
    @chemical_id   INT          = NULL,
    @qty_used      DECIMAL(8,2) = NULL,
    @final_price   DECIMAL(8,2) = NULL,
    @new_appt_id   INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @appt_datetime < GETDATE()
        THROW 50011, 'Cannot schedule a new appointment in the past.', 1;

    IF NOT EXISTS (SELECT 1 FROM dbo.Vehicle WHERE vehicle_id = @vehicle_id AND customer_id = @customer_id)
        THROW 50012, 'Vehicle does not belong to the specified customer.', 1;

    DECLARE @price DECIMAL(8,2) = ISNULL(@final_price, (SELECT base_price FROM dbo.Service WHERE service_id = @service_id));
    IF @price IS NULL
        THROW 50013, 'Invalid service_id.', 1;

    INSERT INTO dbo.Appointment (appt_datetime, status, final_price, customer_id, vehicle_id, technician_id, service_id, chemical_id, qty_used)
    VALUES (@appt_datetime, 'Scheduled', @price, @customer_id, @vehicle_id, @technician_id, @service_id, @chemical_id, @qty_used);

    SET @new_appt_id = SCOPE_IDENTITY();
END;
GO

CREATE PROCEDURE dbo.usp_Restock_Chemical
    @chemical_id INT,
    @added_qty   DECIMAL(8,2)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @added_qty <= 0
        THROW 50014, 'Restock quantity must be greater than zero.', 1;

    UPDATE dbo.Chemical
       SET quantity_in_stock = quantity_in_stock + @added_qty
     WHERE chemical_id = @chemical_id;

    IF @@ROWCOUNT = 0
        THROW 50015, 'Chemical not found.', 1;
END;
GO

/* ---------------------------------------------------------------------
6. SAMPLE DATA & POST-SEED APPOINTMENT RULES TRIGGER
   --------------------------------------------------------------------- */

INSERT INTO dbo.Customer (first_name, last_name, email, phone, phone_type, created_date) VALUES
('Ahmed',  'Raza',   'ahmed@gmail.com',           '03001234567', 'Mobile', '2025-01-10'),
('Sara',   'Khan',   'sara@outlook.com',          '03211234568', 'Mobile', '2025-03-22'),
('Bilal',  'Tariq',  'bilal@yahoo.com',           '03451234569', 'Mobile', '2025-06-05'),
('Hina',   'Malik',  NULL,                        '03331234570', 'Mobile', '2025-08-14'),
('Usman',  'Ali',    'usman.ali@gmail.com',       '03121234571', 'Mobile', '2025-09-02'),
('Kamran', 'Sheikh', 'kamran.sheikh@hotmail.com', '03001234572', 'Mobile', '2025-10-11');
GO

INSERT INTO dbo.Vehicle (registration_no, make, model, color, customer_id) VALUES
('LEB-1234', 'Toyota', 'Corolla',  'White',  1),
('LEC-5678', 'Honda',  'Civic',    'Black',  2),
('LED-9012', 'Suzuki', 'Cultus',   'Silver', 3),
('LEA-2468', 'Kia',    'Sportage', 'Grey',   4),
('LEE-1357', 'Honda',  'City',     'Blue',   6);
GO

INSERT INTO dbo.Service (service_name, base_price, duration_hrs) VALUES
('Car Detailing',    4500.00,  4.0),
('PPF Installation', 45000.00, 12.0),
('Ceramic Coating',  12500.00,  8.0),
('Vinyl Wrap',       60000.00, 20.0),
('UV Window Tint',   8000.00,  3.0);
GO

INSERT INTO dbo.Chemical (chemical_name, unit, quantity_in_stock, reorder_level) VALUES
('Ceramic Coating Liquid',    'litre',  12.00,  3.00),
('Surface Prep Solution',     'litre',  20.00,  5.00),
('Car Shampoo Concentrate',   'litre',  40.00, 10.00),
('Polish Compound',           'bottle', 15.00,  4.00),
('PPF Slip Solution',         'litre',  18.00,  5.00),
('Wrap Cleaner and Primer',   'bottle',  9.00, 10.00),
('Tint Application Solution', 'litre',   7.00,  2.00),
('Degreaser Kit',             'kit',     4.00,  2.00);
GO

SET IDENTITY_INSERT dbo.Employee ON;
INSERT INTO dbo.Employee (
    employee_id, cnic, first_name, last_name, hire_date, monthly_salary,
    role, supervisor_id, skill_area, certification_level, shift, approval_limit
) VALUES
(20, '3520112345671', 'Imran',  'Qureshi',  '2022-03-01', 90000.00, 'Manager',      NULL, NULL,               NULL,           NULL,      50000.00),
(10, '3520123456782', 'Ali',    'Hassan',   '2023-02-15', 45000.00, 'Technician',   20,   'Ceramic Coating', 'Senior',       NULL,      NULL),
(11, '3520134567893', 'Farhan', 'Ahmed',    '2023-06-10', 42000.00, 'Technician',   20,   'Car Detailing',   'Intermediate', NULL,      NULL),
(12, '3520145678904', 'Adnan',  'Siddiqui', '2024-01-20', 40000.00, 'Technician',   20,   'PPF',             'Senior',       NULL,      NULL),
(13, '3520156789015', 'Waqas',  'Butt',     '2024-07-01', 38000.00, 'Technician',   20,   'Vinyl Wrap',      'Junior',       NULL,      NULL),
(14, '3520167890126', 'Ayesha', 'Noor',     '2023-09-05', 30000.00, 'Receptionist', 20,   NULL,              NULL,           'Morning', NULL),
(15, '3520178901237', 'Shahid', 'Mehmood',  '2025-02-01', 35000.00, 'Technician',   20,   'UV Window Tint',  'Intermediate', NULL,      NULL);
SET IDENTITY_INSERT dbo.Employee OFF;
GO

INSERT INTO dbo.Appointment (appt_datetime, status, final_price, customer_id, vehicle_id, technician_id, service_id, chemical_id, qty_used) VALUES
('2025-07-15 10:00', 'Completed',   12500.00, 1, 1, 10, 3, 1, 1.50),
('2025-07-18 11:30', 'Completed',    4500.00, 2, 2, 11, 1, 3, 0.50),
('2025-08-01 09:00', 'Scheduled',    8000.00, 3, 3, 10, 5, 7, 0.60),
('2025-09-10 10:00', 'Completed',   45000.00, 4, 4, 12, 2, 5, 1.10),
('2025-10-20 09:30', 'Completed',   60000.00, 6, 5, 13, 4, 6, 1.00),
('2025-10-05 14:00', 'Cancelled',    4500.00, 2, 2, 11, 1, NULL, NULL),
(DATEADD(HOUR, 10, CAST(CAST(DATEADD(DAY, 3, GETDATE()) AS DATE) AS DATETIME)), 'Scheduled', 4500.00, 1, 1, 10, 1, 3, 0.50),
(DATEADD(HOUR, 14, CAST(CAST(DATEADD(DAY, 5, GETDATE()) AS DATE) AS DATETIME)), 'Scheduled', 8000.00, 3, 3, 15, 5, 7, 0.60),
('2026-12-08 09:00', 'In Progress', 45000.00, 4, 4, 12, 2, 5, 1.10);
GO

-- Created after sample data so historical sample row 103 remains intact;
-- enforces vehicle-customer ownership and blocks past datetimes on Scheduled appointments.
CREATE TRIGGER dbo.trg_Appointment_Rules
ON dbo.Appointment AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.Vehicle v ON v.vehicle_id = i.vehicle_id
        WHERE v.customer_id <> i.customer_id
    )
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50010, 'Rule violated: vehicle_id does not belong to the specified customer_id.', 1;
    END;

    IF EXISTS (
        SELECT 1
        FROM inserted i
        LEFT JOIN deleted d ON d.appointment_id = i.appointment_id
        WHERE i.status = 'Scheduled'
          AND i.appt_datetime < GETDATE()
          AND (d.appointment_id IS NULL OR i.appt_datetime <> d.appt_datetime OR d.status <> 'Scheduled')
    )
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50009, 'Rule violated: a Scheduled appointment cannot be dated in the past.', 1;
    END;
END;
GO

INSERT INTO dbo.Attendance_Record (employee_id, record_date, status, notes)
SELECT e.employee_id, d.dt,
       CASE WHEN e.employee_id = 11 AND d.dt = '2025-07-14' THEN 'Absent'
            WHEN e.employee_id = 12 AND d.dt IN ('2025-07-09', '2025-07-16') THEN 'Absent'
            WHEN e.employee_id = 13 AND d.dt = '2025-07-10' THEN 'Leave'
            ELSE 'Present' END,
       CASE WHEN e.employee_id = 11 AND d.dt = '2025-07-14' THEN 'Personal leave'
            WHEN e.employee_id = 12 AND d.dt = '2025-07-09' THEN 'Sick, no medical note'
            WHEN e.employee_id = 12 AND d.dt = '2025-07-16' THEN 'Family emergency'
            WHEN e.employee_id = 13 AND d.dt = '2025-07-10' THEN 'Approved annual leave'
            ELSE NULL END
FROM dbo.Employee e
CROSS JOIN (VALUES
    (CAST('2025-07-07' AS DATE)), (CAST('2025-07-08' AS DATE)), (CAST('2025-07-09' AS DATE)),
    (CAST('2025-07-10' AS DATE)), (CAST('2025-07-11' AS DATE)), (CAST('2025-07-14' AS DATE)),
    (CAST('2025-07-15' AS DATE)), (CAST('2025-07-16' AS DATE)), (CAST('2025-07-17' AS DATE)),
    (CAST('2025-07-18' AS DATE))) AS d(dt);
GO

/* ---------------------------------------------------------------------
7. TEST QUERIES & SCENARIOS
   --------------------------------------------------------------------- */
SELECT * FROM dbo.Customer;
SELECT * FROM dbo.Vehicle;
SELECT * FROM dbo.Employee;
SELECT * FROM dbo.Attendance_Record ORDER BY employee_id, record_date;
SELECT * FROM dbo.Service;
SELECT * FROM dbo.Chemical;
SELECT * FROM dbo.Appointment;
GO

SELECT * FROM dbo.vw_Customer_Visits;
SELECT * FROM dbo.vw_Employee_Service_Years;
SELECT * FROM dbo.vw_Income_Summary ORDER BY income_year, income_month;
SELECT * FROM dbo.vw_Low_Stock;
SELECT * FROM dbo.vw_Monthly_Absences;
SELECT * FROM dbo.vw_Appointment_Details;
GO

PRINT '--- VALID 1: Book via stored procedure and complete job with stock deduction ---';
BEGIN TRAN;
    DECLARE @appt_id INT;
    EXEC dbo.usp_Book_Appointment
        @appt_datetime = '2027-01-10 10:00',
        @customer_id   = 1,
        @vehicle_id    = 1,
        @technician_id = 10,
        @service_id    = 3,
        @chemical_id   = 1,
        @qty_used      = 1.50,
        @final_price   = 12500.00,
        @new_appt_id   = @appt_id OUTPUT;

    UPDATE dbo.Appointment SET status = 'Completed' WHERE appointment_id = @appt_id;
    SELECT chemical_id, chemical_name, quantity_in_stock FROM dbo.Chemical WHERE chemical_id = 1;
ROLLBACK;
GO

PRINT '--- VALID 2: Restock chemical 6 ---';
BEGIN TRAN;
    EXEC dbo.usp_Restock_Chemical @chemical_id = 6, @added_qty = 5.00;
    SELECT chemical_id, chemical_name, quantity_in_stock, reorder_level FROM dbo.Chemical WHERE chemical_id = 6;
ROLLBACK;
GO

PRINT '--- INVALID 1: 3rd Absent record in one month ---';
BEGIN TRY
    INSERT INTO dbo.Attendance_Record VALUES (12, '2025-07-19', 'Absent', 'Test');
END TRY
BEGIN CATCH
    PRINT 'REJECTED OK: ' + ERROR_MESSAGE();
END CATCH
GO

PRINT '--- INVALID 2: Receptionist assigned as technician ---';
BEGIN TRY
    INSERT INTO dbo.Appointment (appt_datetime, status, final_price, customer_id, vehicle_id, technician_id, service_id)
    VALUES ('2027-01-15 10:00', 'Scheduled', 4500.00, 1, 1, 14, 1);
END TRY
BEGIN CATCH
    PRINT 'REJECTED OK: ' + ERROR_MESSAGE();
END CATCH
GO

PRINT '--- INVALID 3: Vehicle does not belong to customer ---';
BEGIN TRY
    INSERT INTO dbo.Appointment (appt_datetime, status, final_price, customer_id, vehicle_id, technician_id, service_id)
    VALUES ('2027-01-15 10:00', 'Scheduled', 4500.00, 1, 2, 10, 1);
END TRY
BEGIN CATCH
    PRINT 'REJECTED OK: ' + ERROR_MESSAGE();
END CATCH
GO

PRINT '=== AutoShine_DB (7-table schema) created and verified successfully. ===';
GO