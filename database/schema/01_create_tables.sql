/* ============================================================
   Northstar Property Group (fictional) - HRIS database model
   SQL Server 2019 or later

   WARNING: running this again DROPS and recreates every table.

   REF_ tables      real public reference data   (PUBLIC_REFERENCE)
   All other tables fictional NPG data           (SYNTHETIC_NPG)
   PAYROLL_EMPLOYEE simulates a separate payroll system
   ============================================================ */

IF DB_ID(N'NPG_HRIS') IS NULL
    CREATE DATABASE NPG_HRIS;
GO
USE NPG_HRIS;
GO

/* Drop in reverse order: child tables first, then parents */
DROP VIEW  IF EXISTS dbo.VW_NPG_MANAGER;
DROP VIEW  IF EXISTS dbo.VW_EMPLOYEE_DETAIL;
DROP TABLE IF EXISTS dbo.AUDIT_HISTORY;
DROP TABLE IF EXISTS dbo.INTEGRATION_LOG;
DROP TABLE IF EXISTS dbo.PAYROLL_TRANSACTION;
DROP TABLE IF EXISTS dbo.PAYROLL_EMPLOYEE;
DROP TABLE IF EXISTS dbo.APPROVAL_HISTORY;
DROP TABLE IF EXISTS dbo.EMPLOYEE_TRANSFER_HISTORY;
DROP TABLE IF EXISTS dbo.EMPLOYEE_LIFECYCLE_TRANSACTION;
DROP TABLE IF EXISTS dbo.NPG_TERMINATION;
DROP TABLE IF EXISTS dbo.NPG_ONBOARDING;
DROP TABLE IF EXISTS dbo.NPG_COMPENSATION;
DROP TABLE IF EXISTS dbo.NPG_EMPLOYEE;
DROP TABLE IF EXISTS dbo.NPG_JOB;
DROP TABLE IF EXISTS dbo.NPG_DEPARTMENT;
DROP TABLE IF EXISTS dbo.NPG_PROPERTY;
DROP TABLE IF EXISTS dbo.NPG_REGION;
DROP TABLE IF EXISTS dbo.REF_HUD_PROPERTY;
GO

/* ---------- 1. Public reference data ---------- */

-- Market context only. No link to NPG_PROPERTY, on purpose.
CREATE TABLE dbo.REF_HUD_PROPERTY (
    hud_ref_id          INT           NOT NULL,
    state_code          CHAR(2)       NULL,      -- blank in 23 source rows
    city_name           VARCHAR(100)  NULL,
    total_units         INT           NOT NULL,
    property_category   VARCHAR(100)  NOT NULL,
    data_classification VARCHAR(20)   NOT NULL DEFAULT 'PUBLIC_REFERENCE',
    CONSTRAINT PK_REF_HUD_PROPERTY PRIMARY KEY (hud_ref_id),
    CONSTRAINT CK_HUD_UNITS CHECK (total_units >= 0)
);
GO

/* ---------- 2. Organization ---------- */

CREATE TABLE dbo.NPG_REGION (
    region_id   INT          NOT NULL,
    region_name VARCHAR(50)  NOT NULL,
    CONSTRAINT PK_NPG_REGION PRIMARY KEY (region_id),
    CONSTRAINT UQ_REGION_NAME UNIQUE (region_name)
);

CREATE TABLE dbo.NPG_PROPERTY (
    property_id     CHAR(8)      NOT NULL,       -- NPG-0045
    property_name   VARCHAR(100) NOT NULL,
    city            VARCHAR(100) NOT NULL,
    state_code      CHAR(2)      NOT NULL,
    region_id       INT          NOT NULL,
    property_type   VARCHAR(20)  NOT NULL,
    total_units     INT          NOT NULL,
    property_status VARCHAR(20)  NOT NULL,
    site_role       VARCHAR(20)  NOT NULL,
    CONSTRAINT PK_NPG_PROPERTY PRIMARY KEY (property_id),
    CONSTRAINT FK_PROPERTY_REGION FOREIGN KEY (region_id) REFERENCES dbo.NPG_REGION (region_id),
    CONSTRAINT CK_PROPERTY_UNITS CHECK (total_units > 0),
    CONSTRAINT CK_PROPERTY_TYPE CHECK (property_type IN ('Multifamily', 'Commercial', 'Mixed Use')),
    CONSTRAINT CK_PROPERTY_ROLE CHECK (site_role IN ('Property', 'Regional Office', 'Headquarters'))
);

CREATE TABLE dbo.NPG_DEPARTMENT (
    department_id   CHAR(8)     NOT NULL,
    department_name VARCHAR(50) NOT NULL,
    CONSTRAINT PK_NPG_DEPARTMENT PRIMARY KEY (department_id),
    CONSTRAINT UQ_DEPARTMENT_NAME UNIQUE (department_name)
);

CREATE TABLE dbo.NPG_JOB (
    job_id        CHAR(7)     NOT NULL,
    department_id CHAR(8)     NOT NULL,
    job_title     VARCHAR(60) NOT NULL,
    CONSTRAINT PK_NPG_JOB PRIMARY KEY (job_id),
    CONSTRAINT FK_JOB_DEPARTMENT FOREIGN KEY (department_id) REFERENCES dbo.NPG_DEPARTMENT (department_id)
);
GO

/* ---------- 3. Employee master (HRIS system of record) ---------- */

-- Department and job title are not stored here. They come from NPG_JOB,
-- so an employee can never have a job and department that disagree.
CREATE TABLE dbo.NPG_EMPLOYEE (
    employee_id         CHAR(6)      NOT NULL,   -- E01024
    first_name          VARCHAR(50)  NOT NULL,
    last_name           VARCHAR(50)  NOT NULL,
    work_email          VARCHAR(100) NOT NULL,
    job_id              CHAR(7)      NOT NULL,
    manager_id          CHAR(6)      NULL,       -- NULL = department head
    property_id         CHAR(8)      NOT NULL,
    hire_date           DATE         NOT NULL,
    employment_status   VARCHAR(12)  NOT NULL,
    data_classification VARCHAR(20)  NOT NULL DEFAULT 'SYNTHETIC_NPG',
    updated_at          DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_NPG_EMPLOYEE PRIMARY KEY (employee_id),
    CONSTRAINT UQ_EMPLOYEE_EMAIL UNIQUE (work_email),
    CONSTRAINT FK_EMPLOYEE_JOB FOREIGN KEY (job_id) REFERENCES dbo.NPG_JOB (job_id),
    CONSTRAINT FK_EMPLOYEE_PROPERTY FOREIGN KEY (property_id) REFERENCES dbo.NPG_PROPERTY (property_id),
    CONSTRAINT FK_EMPLOYEE_MANAGER FOREIGN KEY (manager_id) REFERENCES dbo.NPG_EMPLOYEE (employee_id),
    CONSTRAINT CK_EMPLOYEE_STATUS CHECK (employment_status IN ('Active', 'Leave', 'Terminated')),
    CONSTRAINT CK_EMPLOYEE_NOT_OWN_MANAGER CHECK (manager_id <> employee_id)
);

CREATE TABLE dbo.NPG_COMPENSATION (
    compensation_id VARCHAR(20)   NOT NULL,
    employee_id     CHAR(6)       NOT NULL,
    annual_salary   DECIMAL(12,2) NOT NULL,
    pay_frequency   VARCHAR(20)   NOT NULL,
    currency        CHAR(3)       NOT NULL,
    effective_date  DATE          NOT NULL,
    CONSTRAINT PK_NPG_COMPENSATION PRIMARY KEY (compensation_id),
    CONSTRAINT UQ_COMPENSATION_DATE UNIQUE (employee_id, effective_date),
    CONSTRAINT FK_COMPENSATION_EMPLOYEE FOREIGN KEY (employee_id) REFERENCES dbo.NPG_EMPLOYEE (employee_id),
    CONSTRAINT CK_COMPENSATION_SALARY CHECK (annual_salary > 0)
);

CREATE TABLE dbo.NPG_ONBOARDING (
    onboarding_id        VARCHAR(12) NOT NULL,
    employee_id          CHAR(6)     NOT NULL,
    start_date           DATE        NOT NULL,
    onboarding_status    VARCHAR(12) NOT NULL,
    documents_verified   VARCHAR(3)  NOT NULL,
    system_access_status VARCHAR(10) NOT NULL,
    CONSTRAINT PK_NPG_ONBOARDING PRIMARY KEY (onboarding_id),
    CONSTRAINT FK_ONBOARDING_EMPLOYEE FOREIGN KEY (employee_id) REFERENCES dbo.NPG_EMPLOYEE (employee_id),
    CONSTRAINT CK_ONBOARDING_STATUS CHECK (onboarding_status IN ('Pending', 'In Progress', 'Completed')),
    -- Completed is only allowed when every step is done
    CONSTRAINT CK_ONBOARDING_COMPLETE CHECK (onboarding_status <> 'Completed'
        OR (documents_verified = 'Yes' AND system_access_status = 'Granted'))
);

CREATE TABLE dbo.NPG_TERMINATION (
    termination_id   VARCHAR(12) NOT NULL,
    employee_id      CHAR(6)     NOT NULL,
    termination_date DATE        NOT NULL,
    termination_type VARCHAR(12) NOT NULL,
    rehire_eligible  VARCHAR(3)  NOT NULL,
    exit_status      VARCHAR(12) NOT NULL,
    CONSTRAINT PK_NPG_TERMINATION PRIMARY KEY (termination_id),
    CONSTRAINT FK_TERMINATION_EMPLOYEE FOREIGN KEY (employee_id) REFERENCES dbo.NPG_EMPLOYEE (employee_id),
    CONSTRAINT CK_TERMINATION_TYPE CHECK (termination_type IN ('Voluntary', 'Involuntary', 'Retirement'))
);
GO

/* ---------- 4. Employee movement ---------- */

-- One row per event. Rows are added, never overwritten, to keep history.
CREATE TABLE dbo.EMPLOYEE_LIFECYCLE_TRANSACTION (
    history_id     VARCHAR(12) NOT NULL,
    employee_id    CHAR(6)     NOT NULL,
    event_type     VARCHAR(20) NOT NULL,
    property_id    CHAR(8)     NOT NULL,
    job_id         CHAR(7)     NULL,             -- not in the source files; filled for new events
    effective_date DATE        NOT NULL,
    CONSTRAINT PK_LIFECYCLE PRIMARY KEY (history_id),
    CONSTRAINT FK_LIFECYCLE_EMPLOYEE FOREIGN KEY (employee_id) REFERENCES dbo.NPG_EMPLOYEE (employee_id),
    CONSTRAINT FK_LIFECYCLE_PROPERTY FOREIGN KEY (property_id) REFERENCES dbo.NPG_PROPERTY (property_id),
    CONSTRAINT FK_LIFECYCLE_JOB FOREIGN KEY (job_id) REFERENCES dbo.NPG_JOB (job_id),
    CONSTRAINT CK_LIFECYCLE_EVENT CHECK (event_type IN ('Initial Hire', 'Approved Transfer', 'Promotion', 'Termination'))
);

CREATE TABLE dbo.EMPLOYEE_TRANSFER_HISTORY (
    transfer_id     VARCHAR(12) NOT NULL,
    employee_id     CHAR(6)     NOT NULL,
    old_property_id CHAR(8)     NOT NULL,
    new_property_id CHAR(8)     NOT NULL,
    old_job_id      CHAR(7)     NULL,            -- filled when a transfer includes a promotion
    new_job_id      CHAR(7)     NULL,
    transfer_date   DATE        NOT NULL,
    approval_status VARCHAR(10) NOT NULL,
    CONSTRAINT PK_TRANSFER PRIMARY KEY (transfer_id),
    CONSTRAINT FK_TRANSFER_EMPLOYEE FOREIGN KEY (employee_id) REFERENCES dbo.NPG_EMPLOYEE (employee_id),
    CONSTRAINT FK_TRANSFER_OLD_PROPERTY FOREIGN KEY (old_property_id) REFERENCES dbo.NPG_PROPERTY (property_id),
    CONSTRAINT FK_TRANSFER_NEW_PROPERTY FOREIGN KEY (new_property_id) REFERENCES dbo.NPG_PROPERTY (property_id),
    CONSTRAINT FK_TRANSFER_OLD_JOB FOREIGN KEY (old_job_id) REFERENCES dbo.NPG_JOB (job_id),
    CONSTRAINT FK_TRANSFER_NEW_JOB FOREIGN KEY (new_job_id) REFERENCES dbo.NPG_JOB (job_id),
    CONSTRAINT CK_TRANSFER_STATUS CHECK (approval_status IN ('Pending', 'Approved', 'Rejected')),
    CONSTRAINT CK_TRANSFER_MOVES CHECK (old_property_id <> new_property_id)
);

-- Starts empty. Jordan Lee's approval will be the first row.
CREATE TABLE dbo.APPROVAL_HISTORY (
    approval_id   INT IDENTITY(1,1) NOT NULL,
    transfer_id   VARCHAR(12)  NOT NULL,
    approver_id   CHAR(6)      NOT NULL,
    decision      VARCHAR(10)  NOT NULL,
    decision_date DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    comments      VARCHAR(250) NULL,
    CONSTRAINT PK_APPROVAL PRIMARY KEY (approval_id),
    CONSTRAINT FK_APPROVAL_TRANSFER FOREIGN KEY (transfer_id) REFERENCES dbo.EMPLOYEE_TRANSFER_HISTORY (transfer_id),
    CONSTRAINT FK_APPROVAL_APPROVER FOREIGN KEY (approver_id) REFERENCES dbo.NPG_EMPLOYEE (employee_id),
    CONSTRAINT CK_APPROVAL_DECISION CHECK (decision IN ('Approved', 'Rejected'))
);
GO

/* ---------- 5. Payroll and integration (simulated) ---------- */

-- The payroll system's own copy of each employee. It has NO foreign keys:
-- a separate system can hold wrong values, and reconciliation must find them.
CREATE TABLE dbo.PAYROLL_EMPLOYEE (
    employee_id    CHAR(6)       NOT NULL,
    property_id    VARCHAR(20)   NULL,
    job_id         VARCHAR(20)   NULL,
    work_state     CHAR(2)       NULL,
    annual_salary  DECIMAL(12,2) NULL,
    last_synced_at DATETIME2(0)  NULL,
    CONSTRAINT PK_PAYROLL_EMPLOYEE PRIMARY KEY (employee_id)
);

CREATE TABLE dbo.PAYROLL_TRANSACTION (
    payroll_id       VARCHAR(12)   NOT NULL,
    employee_id      CHAR(6)       NOT NULL,
    pay_period_start DATE          NOT NULL,
    pay_period_end   DATE          NOT NULL,
    gross_pay        DECIMAL(12,2) NOT NULL,
    taxes            DECIMAL(12,2) NOT NULL,
    deductions       DECIMAL(12,2) NOT NULL,
    net_pay          DECIMAL(12,2) NOT NULL,
    payment_status   VARCHAR(12)   NOT NULL,
    CONSTRAINT PK_PAYROLL_TRANSACTION PRIMARY KEY (payroll_id),
    CONSTRAINT UQ_PAYROLL_PERIOD UNIQUE (employee_id, pay_period_start),
    CONSTRAINT FK_PAYROLL_EMPLOYEE FOREIGN KEY (employee_id) REFERENCES dbo.NPG_EMPLOYEE (employee_id),
    CONSTRAINT CK_PAYROLL_PERIOD CHECK (pay_period_end >= pay_period_start),
    CONSTRAINT CK_PAYROLL_NET CHECK (net_pay = gross_pay - taxes - deductions)
);

CREATE TABLE dbo.INTEGRATION_LOG (
    integration_id     VARCHAR(12)   NOT NULL,
    transaction_id     VARCHAR(12)   NOT NULL,   -- transfer (TRF-) or employee sync (SYNC-)
    employee_id        CHAR(6)       NOT NULL,
    integration_type   VARCHAR(50)   NOT NULL,
    integration_status VARCHAR(10)   NOT NULL,
    error_code         VARCHAR(50)   NULL,
    error_message      VARCHAR(250)  NULL,
    retry_count        INT           NOT NULL DEFAULT 0,
    request_json       NVARCHAR(MAX) NULL,       -- used on Day 3
    response_json      NVARCHAR(MAX) NULL,
    CONSTRAINT PK_INTEGRATION_LOG PRIMARY KEY (integration_id),
    CONSTRAINT FK_INTEGRATION_EMPLOYEE FOREIGN KEY (employee_id) REFERENCES dbo.NPG_EMPLOYEE (employee_id),
    CONSTRAINT CK_INTEGRATION_STATUS CHECK (integration_status IN ('Success', 'Failed')),
    -- A failure must always say why
    CONSTRAINT CK_INTEGRATION_ERROR CHECK (integration_status <> 'Failed' OR error_code IS NOT NULL)
);
GO

/* ---------- 6. Audit ---------- */

CREATE TABLE dbo.AUDIT_HISTORY (
    audit_id      VARCHAR(12)  NOT NULL,
    employee_id   CHAR(6)      NOT NULL,
    action        VARCHAR(50)  NOT NULL,
    performed_by  CHAR(6)      NOT NULL,
    action_date   DATE         NOT NULL,
    source_system VARCHAR(20)  NOT NULL,
    old_value     VARCHAR(250) NULL,             -- not in the source files; filled for new events
    new_value     VARCHAR(250) NULL,
    CONSTRAINT PK_AUDIT_HISTORY PRIMARY KEY (audit_id),
    CONSTRAINT FK_AUDIT_EMPLOYEE FOREIGN KEY (employee_id) REFERENCES dbo.NPG_EMPLOYEE (employee_id),
    CONSTRAINT FK_AUDIT_PERFORMED_BY FOREIGN KEY (performed_by) REFERENCES dbo.NPG_EMPLOYEE (employee_id)
);
GO

/* ---------- 7. Indexes for the lookups we will run most ---------- */

CREATE INDEX IX_EMPLOYEE_PROPERTY ON dbo.NPG_EMPLOYEE (property_id);
CREATE INDEX IX_EMPLOYEE_MANAGER ON dbo.NPG_EMPLOYEE (manager_id);
CREATE INDEX IX_EMPLOYEE_JOB ON dbo.NPG_EMPLOYEE (job_id);
CREATE INDEX IX_LIFECYCLE_EMPLOYEE ON dbo.EMPLOYEE_LIFECYCLE_TRANSACTION (employee_id, effective_date);
CREATE INDEX IX_TRANSFER_EMPLOYEE ON dbo.EMPLOYEE_TRANSFER_HISTORY (employee_id);
CREATE INDEX IX_INTEGRATION_STATUS ON dbo.INTEGRATION_LOG (integration_status);
CREATE INDEX IX_AUDIT_EMPLOYEE ON dbo.AUDIT_HISTORY (employee_id, action_date);
GO

/* ---------- 8. Views ---------- */

-- Joins the tables back together for reporting.
CREATE VIEW dbo.VW_EMPLOYEE_DETAIL AS
SELECT  e.employee_id, e.first_name, e.last_name, e.employment_status, e.hire_date,
        j.job_id, j.job_title, d.department_name,
        p.property_id, p.city, p.state_code, r.region_name, e.manager_id
FROM dbo.NPG_EMPLOYEE   e
JOIN dbo.NPG_JOB        j ON j.job_id = e.job_id
JOIN dbo.NPG_DEPARTMENT d ON d.department_id = j.department_id
JOIN dbo.NPG_PROPERTY   p ON p.property_id = e.property_id
JOIN dbo.NPG_REGION     r ON r.region_id = p.region_id;
GO

-- A manager is an employee with direct reports, so this is a view, not a table.
CREATE VIEW dbo.VW_NPG_MANAGER AS
SELECT manager_id, COUNT(*) AS direct_reports
FROM dbo.NPG_EMPLOYEE
WHERE manager_id IS NOT NULL AND employment_status <> 'Terminated'
GROUP BY manager_id;
GO

/* ---------- 9. Check: expect 16 tables, 22 foreign keys, 2 views ---------- */
SELECT (SELECT COUNT(*) FROM sys.tables)       AS tables_created,
       (SELECT COUNT(*) FROM sys.foreign_keys) AS foreign_keys_created,
       (SELECT COUNT(*) FROM sys.views)        AS views_created;
GO
