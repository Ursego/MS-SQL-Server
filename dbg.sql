IF OBJECT_ID('dbo.dbg', 'P') IS NOT NULL
    DROP PROCEDURE dbo.dbg;
GO

IF OBJECT_ID('dbo.dbg_log', 'U') IS NULL
    CREATE TABLE dbo.dbg_log (
        id        INT           IDENTITY(1,1) PRIMARY KEY
       ,msg       NVARCHAR(MAX) NOT NULL
       ,proc_name NVARCHAR(128)     NULL
       ,developer NVARCHAR(100) NOT NULL
       ,wen       DATETIME      NOT NULL DEFAULT GETDATE()
    );
GO

CREATE PROCEDURE dbo.dbg (
    @i_msg                NVARCHAR(MAX)
   ,@i_developer          NVARCHAR(100) -- Your personal marker, like 'mjones' for Mary Jones. Must be unique in the team. Grab it from your work email.
                                        -- The purpose: separate debug logs of different developers, so each one sees only their records.
   ,@i_delete_old_records BIT = 1 -- 1 = Delete dbg_log records older than 30 seconds; 0 = keep them.
                                  -- The purpose: clean up after the previous debug session to eliminate a buildup of old log records.
                                  -- You always see only the results of your last debug session.
                                  -- Pass 0 if the proc execution time is 30 sec or more, to avoid deleting records of the current session.
   ,@i_proc_name          NVARCHAR(128) = 'N/A' -- Pass the name of the calling proc if you call dbg from several procs in a same call chain.
) AS

/***************************************************************************************************************************************************
The dbg proc captures run-time info and logs it in a table.
***************************************************************************************************************************************************
EXAMPLES OF USE:
Save the following examples in a file and change "mjones" to your personal marker.
Each time you need to debug, copy-paste the needed line and customize:

EXEC dbg 'CALLED', 'mjones'; -- add at the beginning of the proc to check if it was called
EXEC dbg 'FINISH', 'mjones'; -- add at the end of the proc to check if the whole code was executed (if you suspect a crash in the middle)
EXEC dbg '<<1>>', 'mjones'; -- add to a code block (like IF...) to check if the program flow entered it ('<<1>>', '<<2>>' etc. for different blocks)

***************************************************************************************************************************************************
Capture vars values:

1. Create the var:
DECLARE @dbg_msg NVARCHAR(MAX)

2. Populate it with the debug info.
Copy and customize one of the next lines, depending on the number of vars you need to debug (CONCAT will convert numeric vars to strings):
SET @dbg_msg = CONCAT('@v1=', @v1)
SET @dbg_msg = CONCAT('@v1=', @v1, ', @v2=', @v2)
SET @dbg_msg = CONCAT('@v1=', @v1, ', @v2=', @v2, ', @v3=', @v3)
SET @dbg_msg = CONCAT('@v1=', @v1, ', @v2=', @v2, ', @v3=', @v3, ', @v4=', @v4)
SET @dbg_msg = CONCAT('@v1=', @v1, ', @v2=', @v2, ', @v3=', @v3, ', @v4=', @v4, ', @v5=', @v5)

3. Call:
EXEC dbg @dbg_msg, 'mjones';

***************************************************************************************************************************************************
Some procs are running for longer than 30 seconds (especially batch jobs). Debug them this way:

1. Add at the beginning (since @i_delete_old_records is not passed, this call will clean up after your previous session):
EXEC dbg 'CALLED', 'mjones';

2. In ALL (!!!) subsequent calls, pass @i_delete_old_records = 0:
EXEC dbg '<MSG>', 'mjones', 0;

3. If you want to make sure that the script has been executed in whole, add at the end:
EXEC dbg 'FINISH', 'mjones', 0;
***************************************************************************************************************************************************
Read the created log:
SELECT proc_name, msg, wen FROM dbg_log WHERE developer = Lower('mjones') ORDER BY id;
***************************************************************************************************************************************************
Developer: Michael Zuskin
***************************************************************************************************************************************************/

BEGIN
    SET NOCOUNT ON;
    
    DECLARE @c_developer NVARCHAR(100) = LOWER(@i_developer);

    IF @i_delete_old_records = 1 BEGIN
        DELETE dbo.dbg_log WHERE developer = LOWER(@c_developer) AND wen < DATEADD(SECOND, -30, GETDATE());
    END

    INSERT dbo.dbg_log (proc_name, msg, developer)
    VALUES (@i_proc_name, @i_msg, @c_developer);
END;
GO

/***************************************************************************************************************************************************
MEASURE A PROC EXECUTION TIME:

1.
Declare vars in the beginning of the proc:
    DECLARE @proc_exec_start_time DATETIME2 = SYSDATETIME();
    DECLARE @dbg_msg VARCHAR(MAX);

2.
Add to the end of the proc:
SET @dbg_msg = CAST(DATEDIFF(MILLISECOND, @proc_exec_start_time, SYSDATETIME()) / 1000.0 AS DECIMAL(10,3));
EXEC dbg @dbg_msg, 'mjones';

This method calculates the pure execution time.
It doesn't take into account any time spent on traffic - 2 trips between the client (incl. MS SQL Management Studio) and the DB.

If you don't want to touch the code of the stored proc, you don't need dbg - just run the next fragment in MS SQL Management Studio
(but the fluctuating traffic time will be included, making the measurement results unreliable):

DECLARE @start_time DATETIME2 = SYSDATETIME();
EXEC dbo.sp_your_proc 'Your Arg';
SELECT CAST(DATEDIFF(MILLISECOND, @start_time, SYSDATETIME()) / 1000.0 AS DECIMAL(10,3)) AS exec_time;
***************************************************************************************************************************************************/
