/* ============================================================
   Northstar Property Group (fictional) - views for Power BI

   Star schema: two activity tables in the middle, three lookup tables around them.
     rpt.Property, rpt.Job, rpt.Calendar   lookups (how you slice)
     rpt.Employee    one row per employee, as they are today
     rpt.Movement    one row per hire, transfer, promotion or termination

   Names, emails and salaries are left out on purpose: a leadership
   dashboard does not need them. Safe to run again; it changes no data.
   ============================================================ */
USE NPG_HRIS;
GO
IF SCHEMA_ID(N'rpt') IS NULL
    EXEC (N'CREATE SCHEMA rpt');
GO

CREATE OR ALTER VIEW rpt.Property AS
SELECT  p.property_id   AS [Property ID],
        p.property_name AS [Property],
        p.city          AS [City],
        p.state_code    AS [State],
        r.region_name   AS [Region],
        p.property_type AS [Property Type],
        p.site_role     AS [Site Role],
        p.total_units   AS [Units]
FROM dbo.NPG_PROPERTY AS p
JOIN dbo.NPG_REGION   AS r ON r.region_id = p.region_id;
GO

CREATE OR ALTER VIEW rpt.Job AS
SELECT  j.job_id          AS [Job ID],
        j.job_title       AS [Job Title],
        d.department_name AS [Department]
FROM dbo.NPG_JOB        AS j
JOIN dbo.NPG_DEPARTMENT AS d ON d.department_id = j.department_id;
GO

CREATE OR ALTER VIEW rpt.Calendar AS
WITH numbers AS (
    SELECT TOP (3287) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS n
    FROM sys.all_objects AS a CROSS JOIN sys.all_objects AS b
), days AS (
    SELECT CAST(DATEADD(DAY, CAST(n AS INT), '20180101') AS DATE) AS d FROM numbers   -- 2018 to 2026
)
SELECT  d                                          AS [Date],
        YEAR(d)                                    AS [Year],
        'Q' + CAST(DATEPART(QUARTER, d) AS CHAR(1)) AS [Quarter],
        MONTH(d)                                   AS [Month Number],
        LEFT(DATENAME(MONTH, d), 3)                AS [Month],
        DATEFROMPARTS(YEAR(d), MONTH(d), 1)        AS [Month Start]
FROM days;
GO

CREATE OR ALTER VIEW rpt.Employee AS
SELECT  e.employee_id       AS [Employee ID],
        e.property_id       AS [Property ID],
        e.job_id            AS [Job ID],
        e.employment_status AS [Status],
        e.hire_date         AS [Hire Date],
        t.termination_date  AS [Termination Date],
        CASE WHEN x.years < 1 THEN '1. Under 1 year'
             WHEN x.years < 3 THEN '2. 1 to 3 years'
             WHEN x.years < 5 THEN '3. 3 to 5 years'
             ELSE '4. 5 years or more' END AS [Tenure Band]
FROM dbo.NPG_EMPLOYEE AS e
LEFT JOIN dbo.NPG_TERMINATION AS t ON t.employee_id = e.employee_id
CROSS APPLY (SELECT DATEDIFF(DAY, e.hire_date, COALESCE(t.termination_date, CAST(SYSDATETIME() AS DATE))) / 365.25 AS years) AS x;
GO

CREATE OR ALTER VIEW rpt.Movement AS
SELECT  l.history_id                 AS [Movement ID],
        l.employee_id                AS [Employee ID],
        l.property_id                AS [Property ID],
        COALESCE(l.job_id, j.old_job_id, e.job_id) AS [Job ID],   -- the job held at the time
        l.effective_date             AS [Date],
        l.event_type                 AS [Movement],
        t.termination_type           AS [Leaving Reason]
FROM dbo.EMPLOYEE_LIFECYCLE_TRANSACTION AS l
JOIN dbo.NPG_EMPLOYEE AS e ON e.employee_id = l.employee_id
LEFT JOIN dbo.NPG_TERMINATION AS t ON t.employee_id = l.employee_id AND l.event_type = 'Termination'
OUTER APPLY (SELECT TOP (1) h.old_job_id                       -- an earlier event keeps the earlier job
             FROM dbo.EMPLOYEE_TRANSFER_HISTORY AS h
             WHERE h.employee_id = l.employee_id AND h.approval_status = 'Approved'
               AND h.old_job_id IS NOT NULL AND h.transfer_date >= l.effective_date
             ORDER BY h.transfer_date) AS j;
GO

/* Check: every row should say OK. Movement is 18,702 once Jordan's transfer has run. */
SELECT item, expected, found, CASE WHEN expected = found THEN 'OK' ELSE 'CHECK' END AS result
FROM (
    SELECT 1 AS n, 'Properties' AS item, 1200 AS expected, (SELECT COUNT(*) FROM rpt.Property) AS found
    UNION ALL SELECT 2, 'Jobs', 60, (SELECT COUNT(*) FROM rpt.Job)
    UNION ALL SELECT 3, 'Calendar days', 3287, (SELECT COUNT(DISTINCT [Date]) FROM rpt.Calendar)
    UNION ALL SELECT 4, 'Employees', 18000, (SELECT COUNT(*) FROM rpt.Employee)
    UNION ALL SELECT 5, 'Movements', 18702, (SELECT COUNT(*) FROM rpt.Movement)
    UNION ALL SELECT 6, 'Current headcount', 17700, (SELECT COUNT(*) FROM rpt.Employee WHERE [Status] <> 'Terminated')
) AS checks
ORDER BY n;
GO
