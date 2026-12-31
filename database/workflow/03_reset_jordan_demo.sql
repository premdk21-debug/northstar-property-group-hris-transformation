/* DEMO ONLY: puts Jordan Lee back in San Diego so you can practise again.
   A real HRIS would never delete approvals, history or audit rows. */
USE NPG_HRIS;
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRANSACTION;
DELETE FROM dbo.INTEGRATION_LOG WHERE employee_id = 'E01024' AND integration_id > 'INT-001200';
DELETE FROM dbo.APPROVAL_HISTORY WHERE transfer_id IN (SELECT transfer_id FROM dbo.EMPLOYEE_TRANSFER_HISTORY WHERE employee_id = 'E01024');
DELETE FROM dbo.EMPLOYEE_TRANSFER_HISTORY WHERE employee_id = 'E01024';
DELETE FROM dbo.EMPLOYEE_LIFECYCLE_TRANSACTION WHERE employee_id = 'E01024' AND history_id > 'HIST-018700';
DELETE FROM dbo.NPG_COMPENSATION WHERE employee_id = 'E01024' AND compensation_id <> 'COMP-E01024';
DELETE FROM dbo.AUDIT_HISTORY WHERE employee_id = 'E01024' AND audit_id > 'AUD-006251';
UPDATE dbo.NPG_EMPLOYEE SET property_id = 'NPG-0045', job_id = 'JOB-032', manager_id = 'E10301' WHERE employee_id = 'E01024';
UPDATE dbo.PAYROLL_EMPLOYEE SET property_id = 'NPG-0045', job_id = 'JOB-032', work_state = 'CA', annual_salary = 48000 WHERE employee_id = 'E01024';
COMMIT TRANSACTION;
SELECT employee_id, job_title, property_id, city, state_code FROM dbo.VW_EMPLOYEE_DETAIL WHERE employee_id = 'E01024';
