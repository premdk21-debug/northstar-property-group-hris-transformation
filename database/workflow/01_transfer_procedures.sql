/* ============================================================
   Northstar Property Group (fictional) - employee transfer workflow

   Creates three stored procedures. It does not change any employee.
     usp_AddAudit        writes one audit row
     usp_SubmitTransfer  a manager requests a transfer (status Pending)
     usp_DecideTransfer  the approver decides; if approved, HRIS is updated
   ============================================================ */
USE NPG_HRIS;
GO

CREATE OR ALTER PROCEDURE dbo.usp_AddAudit
    @employee_id   CHAR(6),
    @action        VARCHAR(50),
    @performed_by  CHAR(6),
    @source_system VARCHAR(20),
    @old_value     VARCHAR(250),
    @new_value     VARCHAR(250)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @next INT;
    SELECT @next = ISNULL(MAX(CAST(RIGHT(audit_id, 6) AS INT)), 0) + 1
    FROM dbo.AUDIT_HISTORY WITH (UPDLOCK, HOLDLOCK);

    INSERT INTO dbo.AUDIT_HISTORY (audit_id, employee_id, action, performed_by, action_date, source_system, old_value, new_value)
    VALUES ('AUD-' + RIGHT('000000' + CAST(@next AS VARCHAR(10)), 6), @employee_id, @action, @performed_by,
            CAST(SYSDATETIME() AS DATE), @source_system, @old_value, @new_value);
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_SubmitTransfer
    @employee_id     CHAR(6),
    @new_property_id CHAR(8),
    @new_job_id      CHAR(7),          -- NULL = same job
    @effective_date  DATE,
    @requested_by    CHAR(6),
    @transfer_id     VARCHAR(12) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;                 -- any error cancels everything
    DECLARE @old_property CHAR(8), @old_job CHAR(7), @manager CHAR(6),
            @status VARCHAR(12), @hired DATE, @next INT;

    SELECT @old_property = property_id, @old_job = job_id, @manager = manager_id,
           @status = employment_status, @hired = hire_date
    FROM dbo.NPG_EMPLOYEE WHERE employee_id = @employee_id;

    -- Business rules: stop before anything is written
    IF @status IS NULL
        THROW 50010, 'Employee not found.', 1;
    IF @status <> 'Active'
        THROW 50011, 'Only active employees can be transferred.', 1;
    IF @manager IS NULL OR @requested_by <> @manager
        THROW 50012, 'Only the employee''s current manager can request a transfer.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.NPG_PROPERTY WHERE property_id = @new_property_id)
        THROW 50013, 'The new property does not exist.', 1;
    IF @new_property_id = @old_property
        THROW 50014, 'The employee already works at that property.', 1;
    IF @effective_date <= @hired OR @effective_date > CAST(SYSDATETIME() AS DATE)
        THROW 50015, 'Effective date must be after the hire date and not in the future.', 1;
    IF EXISTS (SELECT 1 FROM dbo.EMPLOYEE_TRANSFER_HISTORY
               WHERE employee_id = @employee_id AND approval_status = 'Pending')
        THROW 50016, 'This employee already has a pending transfer.', 1;

    BEGIN TRANSACTION;
        SELECT @next = ISNULL(MAX(CAST(RIGHT(transfer_id, 5) AS INT)), 0) + 1
        FROM dbo.EMPLOYEE_TRANSFER_HISTORY WITH (UPDLOCK, HOLDLOCK);
        SET @transfer_id = 'TRF-' + RIGHT('00000' + CAST(@next AS VARCHAR(10)), 5);

        INSERT INTO dbo.EMPLOYEE_TRANSFER_HISTORY
            (transfer_id, employee_id, old_property_id, new_property_id, old_job_id, new_job_id, transfer_date, approval_status)
        VALUES (@transfer_id, @employee_id, @old_property, @new_property_id, @old_job,
                COALESCE(@new_job_id, @old_job), @effective_date, 'Pending');

        EXEC dbo.usp_AddAudit @employee_id, 'Transfer Requested', @requested_by, 'HRIS', NULL, @transfer_id;
    COMMIT TRANSACTION;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_DecideTransfer
    @transfer_id  VARCHAR(12),
    @approver_id  CHAR(6),
    @decision     VARCHAR(10),         -- Approved or Rejected
    @processed_by CHAR(6),             -- HRIS analyst who applies the change
    @new_salary   DECIMAL(12,2) = NULL,-- NULL = no pay change
    @comments     VARCHAR(250) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @emp CHAR(6), @status VARCHAR(10), @effective DATE,
            @old_property CHAR(8), @new_property CHAR(8), @old_job CHAR(7), @new_job CHAR(7),
            @old_manager CHAR(6), @new_manager CHAR(6), @regional CHAR(6),
            @old_salary DECIMAL(12,2), @next INT, @old_text VARCHAR(250), @new_text VARCHAR(250);

    SELECT @emp = employee_id, @status = approval_status, @effective = transfer_date,
           @old_property = old_property_id, @new_property = new_property_id,
           @old_job = old_job_id, @new_job = new_job_id
    FROM dbo.EMPLOYEE_TRANSFER_HISTORY WHERE transfer_id = @transfer_id;

    -- The new manager is the Property Manager at the new site.
    -- The approver is that person's own manager.
    SELECT TOP (1) @new_manager = employee_id, @regional = manager_id
    FROM dbo.NPG_EMPLOYEE
    WHERE property_id = @new_property AND job_id = 'JOB-013' AND employment_status <> 'Terminated'
    ORDER BY employee_id;

    IF @status IS NULL
        THROW 50020, 'Transfer not found.', 1;
    IF @status <> 'Pending'
        THROW 50021, 'This transfer has already been decided.', 1;
    IF @decision NOT IN ('Approved', 'Rejected')
        THROW 50022, 'Decision must be Approved or Rejected.', 1;
    IF @regional IS NULL OR @approver_id <> @regional
        THROW 50023, 'Only the Regional Property Manager for the new property can decide this transfer.', 1;

    BEGIN TRANSACTION;
        INSERT INTO dbo.APPROVAL_HISTORY (transfer_id, approver_id, decision, comments)
        VALUES (@transfer_id, @approver_id, @decision, @comments);

        UPDATE dbo.EMPLOYEE_TRANSFER_HISTORY
        SET approval_status = @decision WHERE transfer_id = @transfer_id;

        IF @decision = 'Rejected'
            EXEC dbo.usp_AddAudit @emp, 'Transfer Rejected', @approver_id, 'HRIS', 'Pending', 'Rejected';
        ELSE
        BEGIN
            EXEC dbo.usp_AddAudit @emp, 'Transfer Approved', @approver_id, 'HRIS', 'Pending', 'Approved';

            -- 1. Employee record
            SELECT @old_manager = manager_id FROM dbo.NPG_EMPLOYEE WHERE employee_id = @emp;
            UPDATE dbo.NPG_EMPLOYEE
            SET property_id = @new_property, job_id = @new_job, manager_id = @new_manager, updated_at = SYSDATETIME()
            WHERE employee_id = @emp;
            EXEC dbo.usp_AddAudit @emp, 'Property Assignment Changed', @processed_by, 'HRIS', @old_property, @new_property;
            EXEC dbo.usp_AddAudit @emp, 'Manager Updated', @processed_by, 'HRIS', @old_manager, @new_manager;

            -- 2. Employment history: add rows, never overwrite
            SELECT @next = MAX(CAST(RIGHT(history_id, 6) AS INT)) + 1
            FROM dbo.EMPLOYEE_LIFECYCLE_TRANSACTION WITH (UPDLOCK, HOLDLOCK);
            INSERT INTO dbo.EMPLOYEE_LIFECYCLE_TRANSACTION (history_id, employee_id, event_type, property_id, job_id, effective_date)
            VALUES ('HIST-' + RIGHT('000000' + CAST(@next AS VARCHAR(10)), 6), @emp, 'Approved Transfer', @new_property, @new_job, @effective);

            IF @new_job <> @old_job
            BEGIN
                INSERT INTO dbo.EMPLOYEE_LIFECYCLE_TRANSACTION (history_id, employee_id, event_type, property_id, job_id, effective_date)
                VALUES ('HIST-' + RIGHT('000000' + CAST(@next + 1 AS VARCHAR(10)), 6), @emp, 'Promotion', @new_property, @new_job, @effective);
                EXEC dbo.usp_AddAudit @emp, 'Job Changed', @processed_by, 'HRIS', @old_job, @new_job;
            END;

            -- 3. Pay: a new row, so the old salary is kept
            IF @new_salary IS NOT NULL
            BEGIN
                SELECT TOP (1) @old_salary = annual_salary
                FROM dbo.NPG_COMPENSATION WHERE employee_id = @emp ORDER BY effective_date DESC;
                INSERT INTO dbo.NPG_COMPENSATION (compensation_id, employee_id, annual_salary, pay_frequency, currency, effective_date)
                VALUES ('COMP-' + @transfer_id, @emp, @new_salary, 'Semi-Monthly', 'USD', @effective);
                SET @old_text = CAST(@old_salary AS VARCHAR(20));
                SET @new_text = CAST(@new_salary AS VARCHAR(20));
                EXEC dbo.usp_AddAudit @emp, 'Compensation Updated', @processed_by, 'HRIS', @old_text, @new_text;
            END;
        END;
    COMMIT TRANSACTION;
END;
GO

SELECT name AS procedures_created FROM sys.procedures ORDER BY name;   -- expect 3
GO
