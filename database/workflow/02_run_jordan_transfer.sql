/* ============================================================
   Jordan Lee (E01024): San Diego, CA to Tampa, FL
   Run 01_transfer_procedures.sql first. Run this whole file once.
   To practise again, run 03_reset_jordan_demo.sql and repeat.
   ============================================================ */
USE NPG_HRIS;
SET NOCOUNT ON;

-- RESULT 1: before
SELECT 'BEFORE' AS stage, employee_id, first_name, last_name, job_title, property_id, city, state_code, region_name, manager_id
FROM dbo.VW_EMPLOYEE_DETAIL WHERE employee_id = 'E01024';

-- 1. Avery Jackson (E10301), Jordan's manager, submits the request
DECLARE @id VARCHAR(12), @today DATE = CAST(SYSDATETIME() AS DATE), @blocked VARCHAR(250) = 'NOT BLOCKED';
EXEC dbo.usp_SubmitTransfer
     @employee_id = 'E01024', @new_property_id = 'NPG-0872', @new_job_id = 'JOB-012',
     @effective_date = @today, @requested_by = 'E10301', @transfer_id = @id OUTPUT;

-- 2. Control test: Avery tries to approve the request too. This must be blocked.
BEGIN TRY
    EXEC dbo.usp_DecideTransfer @transfer_id = @id, @approver_id = 'E10301', @decision = 'Approved', @processed_by = 'E14453';
END TRY
BEGIN CATCH
    SET @blocked = ERROR_MESSAGE();
END CATCH;

-- 3. Parker Anderson (E00183), Regional Property Manager for the Tampa site, approves.
--    Chris Smith (E14453), HRIS Analyst, processes the change.
EXEC dbo.usp_DecideTransfer
     @transfer_id = @id, @approver_id = 'E00183', @decision = 'Approved', @processed_by = 'E14453',
     @new_salary = 58000, @comments = 'Transfer with promotion to Assistant Property Manager';

-- RESULT 2: after
SELECT 'AFTER' AS stage, employee_id, first_name, last_name, job_title, property_id, city, state_code, region_name, manager_id
FROM dbo.VW_EMPLOYEE_DETAIL WHERE employee_id = 'E01024';

-- RESULT 3: checks
SELECT check_name, result FROM (
    SELECT 1 AS n, 'Requester cannot approve own request' AS check_name,
           CASE WHEN @blocked LIKE 'Only the Regional%' THEN 'PASS' ELSE 'FAIL' END AS result
    UNION ALL SELECT 2, 'Transfer is approved',
           CASE WHEN EXISTS (SELECT 1 FROM dbo.EMPLOYEE_TRANSFER_HISTORY WHERE transfer_id = @id AND approval_status = 'Approved') THEN 'PASS' ELSE 'FAIL' END
    UNION ALL SELECT 3, 'Approval is recorded with the approver',
           CASE WHEN EXISTS (SELECT 1 FROM dbo.APPROVAL_HISTORY WHERE transfer_id = @id AND approver_id = 'E00183') THEN 'PASS' ELSE 'FAIL' END
    UNION ALL SELECT 4, 'Employee has the new property, job and manager',
           CASE WHEN EXISTS (SELECT 1 FROM dbo.NPG_EMPLOYEE WHERE employee_id = 'E01024' AND property_id = 'NPG-0872' AND job_id = 'JOB-012' AND manager_id = 'E11070') THEN 'PASS' ELSE 'FAIL' END
    UNION ALL SELECT 5, 'History keeps the hire and adds transfer and promotion',
           CASE WHEN (SELECT COUNT(*) FROM dbo.EMPLOYEE_LIFECYCLE_TRANSACTION WHERE employee_id = 'E01024') = 3 THEN 'PASS' ELSE 'FAIL' END
    UNION ALL SELECT 6, 'Old and new salary are both kept',
           CASE WHEN (SELECT COUNT(*) FROM dbo.NPG_COMPENSATION WHERE employee_id = 'E01024') = 2 THEN 'PASS' ELSE 'FAIL' END
    UNION ALL SELECT 7, 'Payroll still shows the old property (fixed on Day 3)',
           CASE WHEN EXISTS (SELECT 1 FROM dbo.PAYROLL_EMPLOYEE WHERE employee_id = 'E01024' AND property_id = 'NPG-0045') THEN 'AS EXPECTED' ELSE 'CHECK' END
) AS c ORDER BY n;

-- RESULT 4: audit trail
SELECT a.audit_id, a.action, a.old_value, a.new_value, p.first_name + ' ' + p.last_name AS performed_by, a.action_date
FROM dbo.AUDIT_HISTORY AS a
JOIN dbo.NPG_EMPLOYEE AS p ON p.employee_id = a.performed_by
WHERE a.employee_id = 'E01024' AND a.audit_id > 'AUD-006251'
ORDER BY a.audit_id;
