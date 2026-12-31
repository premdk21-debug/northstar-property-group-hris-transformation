/* ============================================================
   Northstar Property Group (fictional) - load the CSV files

   1. Run 01_create_tables.sql first.
   2. Check that @root below is the folder holding your "data" folder.
   3. Run this whole file once.

   Files go into staging tables (schema stg) as plain text, then into the
   real tables, where the rules are enforced. If any row breaks a rule,
   nothing is loaded. It refuses to run if employees are already loaded.
   ============================================================ */
USE NPG_HRIS;
GO
IF SCHEMA_ID(N'stg') IS NULL
    EXEC (N'CREATE SCHEMA stg');
GO

/* ---------- 1. Staging tables: same columns and order as the files ---------- */
DROP TABLE IF EXISTS stg.properties, stg.departments, stg.jobs, stg.employees, stg.compensation,
    stg.onboarding, stg.terminations, stg.employment_history, stg.transfers, stg.payroll,
    stg.integration_logs, stg.audit_logs, stg.ref_hud_property;

CREATE TABLE stg.properties (property_id VARCHAR(250), property_name VARCHAR(250), city VARCHAR(250), state VARCHAR(250), region VARCHAR(250), property_type VARCHAR(250), total_units VARCHAR(250), property_status VARCHAR(250), site_role VARCHAR(250));
CREATE TABLE stg.departments (department_id VARCHAR(250), department_name VARCHAR(250));
CREATE TABLE stg.jobs (job_id VARCHAR(250), department_id VARCHAR(250), job_title VARCHAR(250));
CREATE TABLE stg.employees (employee_id VARCHAR(250), first_name VARCHAR(250), last_name VARCHAR(250), work_email VARCHAR(250), department_id VARCHAR(250), job_id VARCHAR(250), job_title VARCHAR(250), manager_id VARCHAR(250), property_id VARCHAR(250), hire_date VARCHAR(250), employment_status VARCHAR(250));
CREATE TABLE stg.compensation (compensation_id VARCHAR(250), employee_id VARCHAR(250), annual_salary VARCHAR(250), pay_frequency VARCHAR(250), currency VARCHAR(250), effective_date VARCHAR(250));
CREATE TABLE stg.onboarding (onboarding_id VARCHAR(250), employee_id VARCHAR(250), start_date VARCHAR(250), onboarding_status VARCHAR(250), documents_verified VARCHAR(250), system_access_status VARCHAR(250));
CREATE TABLE stg.terminations (termination_id VARCHAR(250), employee_id VARCHAR(250), termination_date VARCHAR(250), termination_type VARCHAR(250), rehire_eligible VARCHAR(250), exit_status VARCHAR(250));
CREATE TABLE stg.employment_history (history_id VARCHAR(250), employee_id VARCHAR(250), event_type VARCHAR(250), property_id VARCHAR(250), effective_date VARCHAR(250));
CREATE TABLE stg.transfers (transfer_id VARCHAR(250), employee_id VARCHAR(250), old_property_id VARCHAR(250), new_property_id VARCHAR(250), transfer_date VARCHAR(250), approval_status VARCHAR(250));
CREATE TABLE stg.payroll (payroll_id VARCHAR(250), employee_id VARCHAR(250), pay_period_start VARCHAR(250), pay_period_end VARCHAR(250), gross_pay VARCHAR(250), taxes VARCHAR(250), deductions VARCHAR(250), net_pay VARCHAR(250), payment_status VARCHAR(250));
CREATE TABLE stg.integration_logs (integration_id VARCHAR(250), transaction_id VARCHAR(250), employee_id VARCHAR(250), integration_type VARCHAR(250), integration_status VARCHAR(250), error_code VARCHAR(250), error_message VARCHAR(250), retry_count VARCHAR(250));
CREATE TABLE stg.audit_logs (audit_id VARCHAR(250), employee_id VARCHAR(250), action VARCHAR(250), performed_by VARCHAR(250), action_date VARCHAR(250), source_system VARCHAR(250));
CREATE TABLE stg.ref_hud_property (hud_ref_id VARCHAR(250), state_code VARCHAR(250), city_name VARCHAR(250), total_units VARCHAR(250), property_category VARCHAR(250), data_classification VARCHAR(250));
GO

/* ---------- 2. Read the files, then fill the real tables ---------- */
SET NOCOUNT ON;
SET XACT_ABORT ON;      -- any error cancels the whole load

DECLARE @root NVARCHAR(200) = N'C:\NPG';      -- <<< change this if your folder is different

IF EXISTS (SELECT 1 FROM dbo.NPG_EMPLOYEE)
    THROW 50001, 'Employees are already loaded, so nothing was changed.', 1;

DECLARE @sql NVARCHAR(MAX) = N'';
SELECT @sql = @sql + N'BULK INSERT stg.' + f.table_name + N' FROM ''' + @root + f.file_path
    + N''' WITH (FORMAT = ''CSV'', FIRSTROW = 2, ROWTERMINATOR = ''0x0a'', CODEPAGE = ''65001'');' + NCHAR(10)
FROM (VALUES
    (N'properties',         N'\data\processed\npg\properties.csv'),
    (N'departments',        N'\data\processed\npg\departments.csv'),
    (N'jobs',               N'\data\processed\npg\jobs.csv'),
    (N'employees',          N'\data\processed\npg\employees.csv'),
    (N'compensation',       N'\data\processed\npg\compensation.csv'),
    (N'onboarding',         N'\data\processed\npg\onboarding.csv'),
    (N'terminations',       N'\data\processed\npg\terminations.csv'),
    (N'employment_history', N'\data\processed\npg\employment_history.csv'),
    (N'transfers',          N'\data\processed\npg\transfers.csv'),
    (N'payroll',            N'\data\processed\npg\payroll.csv'),
    (N'integration_logs',   N'\data\processed\npg\integration_logs.csv'),
    (N'audit_logs',         N'\data\processed\npg\audit_logs.csv'),
    (N'ref_hud_property',   N'\data\reference\ref_hud_property.csv')
) AS f (table_name, file_path);

BEGIN TRANSACTION;
EXEC sys.sp_executesql @sql;

-- Parents first, children after: a row can only point to something that exists.
INSERT INTO dbo.REF_HUD_PROPERTY (hud_ref_id, state_code, city_name, total_units, property_category, data_classification)
SELECT CAST(hud_ref_id AS INT), NULLIF(state_code, ''), NULLIF(city_name, ''), CAST(total_units AS INT), property_category, data_classification
FROM stg.ref_hud_property;

INSERT INTO dbo.NPG_REGION (region_id, region_name)
SELECT ROW_NUMBER() OVER (ORDER BY region), region
FROM (SELECT DISTINCT region FROM stg.properties) AS r;

INSERT INTO dbo.NPG_PROPERTY (property_id, property_name, city, state_code, region_id, property_type, total_units, property_status, site_role)
SELECT p.property_id, p.property_name, p.city, p.state, r.region_id, p.property_type, CAST(p.total_units AS INT), p.property_status, p.site_role
FROM stg.properties AS p
JOIN dbo.NPG_REGION AS r ON r.region_name = p.region;

INSERT INTO dbo.NPG_DEPARTMENT (department_id, department_name)
SELECT department_id, department_name FROM stg.departments;

INSERT INTO dbo.NPG_JOB (job_id, department_id, job_title)
SELECT job_id, department_id, job_title FROM stg.jobs;

INSERT INTO dbo.NPG_EMPLOYEE (employee_id, first_name, last_name, work_email, job_id, manager_id, property_id, hire_date, employment_status)
SELECT employee_id, first_name, last_name, work_email, job_id, NULLIF(manager_id, ''), property_id, CAST(hire_date AS DATE), employment_status
FROM stg.employees;

INSERT INTO dbo.NPG_COMPENSATION (compensation_id, employee_id, annual_salary, pay_frequency, currency, effective_date)
SELECT compensation_id, employee_id, CAST(annual_salary AS DECIMAL(12,2)), pay_frequency, currency, CAST(effective_date AS DATE)
FROM stg.compensation;

INSERT INTO dbo.NPG_ONBOARDING (onboarding_id, employee_id, start_date, onboarding_status, documents_verified, system_access_status)
SELECT onboarding_id, employee_id, CAST(start_date AS DATE), onboarding_status, documents_verified, system_access_status
FROM stg.onboarding;

INSERT INTO dbo.NPG_TERMINATION (termination_id, employee_id, termination_date, termination_type, rehire_eligible, exit_status)
SELECT termination_id, employee_id, CAST(termination_date AS DATE), termination_type, rehire_eligible, exit_status
FROM stg.terminations;

INSERT INTO dbo.EMPLOYEE_LIFECYCLE_TRANSACTION (history_id, employee_id, event_type, property_id, effective_date)
SELECT history_id, employee_id, event_type, property_id, CAST(effective_date AS DATE)
FROM stg.employment_history;

INSERT INTO dbo.EMPLOYEE_TRANSFER_HISTORY (transfer_id, employee_id, old_property_id, new_property_id, transfer_date, approval_status)
SELECT transfer_id, employee_id, old_property_id, new_property_id, CAST(transfer_date AS DATE), approval_status
FROM stg.transfers;

INSERT INTO dbo.PAYROLL_TRANSACTION (payroll_id, employee_id, pay_period_start, pay_period_end, gross_pay, taxes, deductions, net_pay, payment_status)
SELECT payroll_id, employee_id, CAST(pay_period_start AS DATE), CAST(pay_period_end AS DATE), CAST(gross_pay AS DECIMAL(12,2)),
       CAST(taxes AS DECIMAL(12,2)), CAST(deductions AS DECIMAL(12,2)), CAST(net_pay AS DECIMAL(12,2)), payment_status
FROM stg.payroll;

INSERT INTO dbo.INTEGRATION_LOG (integration_id, transaction_id, employee_id, integration_type, integration_status, error_code, error_message, retry_count)
SELECT integration_id, transaction_id, employee_id, integration_type, integration_status, NULLIF(error_code, ''), NULLIF(error_message, ''), CAST(retry_count AS INT)
FROM stg.integration_logs;

INSERT INTO dbo.AUDIT_HISTORY (audit_id, employee_id, action, performed_by, action_date, source_system)
SELECT audit_id, employee_id, action, performed_by, CAST(action_date AS DATE), source_system
FROM stg.audit_logs;

-- The simulated payroll system's copy. It matches HRIS except where a sync failed:
--   failed transfer      -> payroll still has the old property
--   failed employee sync -> payroll has no job
INSERT INTO dbo.PAYROLL_EMPLOYEE (employee_id, property_id, job_id, work_state, annual_salary)
SELECT e.employee_id, p.property_id,
       CASE WHEN EXISTS (SELECT 1 FROM dbo.INTEGRATION_LOG AS s
                         WHERE s.employee_id = e.employee_id AND s.integration_status = 'Failed'
                           AND s.error_code = 'MISSING_JOB_MAPPING') THEN NULL ELSE e.job_id END,
       p.state_code, c.annual_salary
FROM dbo.NPG_EMPLOYEE AS e
JOIN dbo.NPG_COMPENSATION AS c ON c.employee_id = e.employee_id
LEFT JOIN (SELECT t.employee_id, t.old_property_id
           FROM dbo.EMPLOYEE_TRANSFER_HISTORY AS t
           JOIN dbo.INTEGRATION_LOG AS i ON i.transaction_id = t.transfer_id
           WHERE i.integration_status = 'Failed') AS f ON f.employee_id = e.employee_id
JOIN dbo.NPG_PROPERTY AS p ON p.property_id = COALESCE(f.old_property_id, e.property_id);

COMMIT TRANSACTION;
GO

/* ---------- 3. Check: every row should say OK ---------- */
SELECT table_name, expected_rows, loaded_rows,
       CASE WHEN expected_rows = loaded_rows THEN 'OK' ELSE 'CHECK' END AS result
FROM (
    SELECT 'NPG_REGION' AS table_name, 10 AS expected_rows, (SELECT COUNT(*) FROM dbo.NPG_REGION) AS loaded_rows
    UNION ALL SELECT 'NPG_PROPERTY', 1200, (SELECT COUNT(*) FROM dbo.NPG_PROPERTY)
    UNION ALL SELECT 'NPG_DEPARTMENT', 12, (SELECT COUNT(*) FROM dbo.NPG_DEPARTMENT)
    UNION ALL SELECT 'NPG_JOB', 60, (SELECT COUNT(*) FROM dbo.NPG_JOB)
    UNION ALL SELECT 'NPG_EMPLOYEE', 18000, (SELECT COUNT(*) FROM dbo.NPG_EMPLOYEE)
    UNION ALL SELECT 'NPG_COMPENSATION', 18000, (SELECT COUNT(*) FROM dbo.NPG_COMPENSATION)
    UNION ALL SELECT 'NPG_ONBOARDING', 600, (SELECT COUNT(*) FROM dbo.NPG_ONBOARDING)
    UNION ALL SELECT 'NPG_TERMINATION', 300, (SELECT COUNT(*) FROM dbo.NPG_TERMINATION)
    UNION ALL SELECT 'EMPLOYEE_LIFECYCLE_TRANSACTION', 18700, (SELECT COUNT(*) FROM dbo.EMPLOYEE_LIFECYCLE_TRANSACTION)
    UNION ALL SELECT 'EMPLOYEE_TRANSFER_HISTORY', 500, (SELECT COUNT(*) FROM dbo.EMPLOYEE_TRANSFER_HISTORY)
    UNION ALL SELECT 'PAYROLL_EMPLOYEE', 18000, (SELECT COUNT(*) FROM dbo.PAYROLL_EMPLOYEE)
    UNION ALL SELECT 'PAYROLL_TRANSACTION', 18000, (SELECT COUNT(*) FROM dbo.PAYROLL_TRANSACTION)
    UNION ALL SELECT 'INTEGRATION_LOG', 1200, (SELECT COUNT(*) FROM dbo.INTEGRATION_LOG)
    UNION ALL SELECT 'AUDIT_HISTORY', 6251, (SELECT COUNT(*) FROM dbo.AUDIT_HISTORY)
    UNION ALL SELECT 'REF_HUD_PROPERTY', 23621, (SELECT COUNT(*) FROM dbo.REF_HUD_PROPERTY)
) AS counts;
GO
