IF OBJECT_ID('dbo.dbg', 'P') IS NOT NULL
    DROP PROCEDURE dbo.dbg;
GO

IF OBJECT_ID('dbo.dbg_log', 'U') IS NULL
    CREATE TABLE dbo.dbg_log (
        id            INT            IDENTITY(1,1) PRIMARY KEY
       ,msg           NVARCHAR(4000) NOT NULL
       ,proc_name     NVARCHAR(128)      NULL
       ,developer     NVARCHAR(100)  NOT NULL
       ,wen           DATETIME       NOT NULL DEFAULT GETDATE()
    );
GO

CREATE PROCEDURE dbo.dbg (
    @i_msg                NVARCHAR(MAX)
   ,@i_developer          NVARCHAR(100) -- Your personal marker, like 'mjones' for Mary Jones. Must be unique in the team. Grab it from your work email.
                                        -- The purpose: separate debug log records of different developers, so each one sees only their info.
   ,@i_delete_old_records BIT = 1 -- 1 = Delete dbg_log records older than 30 seconds; 0 = keep them.
                                  -- The purpose: clean up after the previous debug session to eliminate a buildup of old log records.
                                  -- You always see only the results of the last debug session.
                                  -- Pass 0 if the proc execution time is 30 sec or more, to avoid deleting records of the current session.
   ,@i_proc_name          NVARCHAR(128) = 'N/A' -- Pass the name of the calling proc if you call dbg() from several procs in a same calls chain.
) AS

/***************************************************************************************************************************************************
The dbg() proc captures run-time info and logs it in a table. Comes in handy when debugging in the normal way is hard or impossible.
For example, if the proc gets non-obvious parameters, it's easier and more reliable to perform the user scenario, and then read the captured info.
***************************************************************************************************************************************************
EXAMPLES OF USE:
Save the following examples in a file and change "mjones" to your personal marker.
Each time you need to debug, copy-paste the needed line and customize:

dbg('CALLED', 'mjones'); -- add at the beginning of the proc to check if it was called
dbg('FINISH', 'mjones'); -- add at the end of the proc to check if the whole code was executed (if you suspect a crash in the middle)
dbg('<<1>>', 'mjones'); -- add to a code block (like IF...) to check if the program flow entered it ('<<1>>', '<<2>>' etc. for different blocks)

* Capture vars values:
dbg('@v1=' || @v1, 'mjones');
dbg('@v1=' || @v1 || ', @v2=' || @v2, 'mjones');
dbg('@v1=' || @v1 || ', @v2=' || @v2 || ', @v3=' || @v3, 'mjones');
dbg('@v1=' || @v1 || ', @v2=' || @v2 || ', @v3=' || @v3 || ', @v4=' || @v4, 'mjones');
dbg('@v1=' || @v1 || ', @v2=' || @v2 || ', @v3=' || @v3 || ', @v4=' || @v4 || ', @v5=' || @v5, 'mjones');
dbg('@v1=' || @v1 || ', @v2=' || @v2 || ', @v3=' || @v3 || ', @v4=' || @v4 || ', @v5=' || @v5 || ', @v6=' || @v6, 'mjones');
dbg('@v1=' || @v1 || ', @v2=' || @v2 || ', @v3=' || @v3 || ', @v4=' || @v4 || ', @v5=' || @v5 || ', @v6=' || @v6 || ', @v7=' || @v7, 'mjones');

* Read the created log:
SELECT msg, wen FROM dbg_log WHERE developer = Lower('mjones') ORDER BY id;
***************************************************************************************************************************************************
MEASURE A PROC EXECUTION TIME:
1.
Declare vars in the beginning of the proc:
    DECLARE @proc_exec_start_time DATETIME2 = SYSDATETIME();
    DECLARE @dbg_msg VARCHAR(300);
2.
Add to the end of the proc:
SET @dbg_msg = CAST(DATEDIFF(MILLISECOND, @proc_exec_start_time, SYSDATETIME()) / 1000.0 AS DECIMAL(10,3));
EXEC dbg @dbg_msg, 'mjones';

This method is good if the proc is called from the client.
But if you can call the proc manually in MS SQL Management Studio, you don't need dbg() - just run the next fragment:

DECLARE @start_time DATETIME2 = SYSDATETIME();
EXEC dbo.sp_service_ticket_main_console 'TS'; -- <<<< EXEC YOUR PROC HERE
SELECT CAST(DATEDIFF(MILLISECOND, @start_time, SYSDATETIME()) / 1000.0 AS DECIMAL(10,3)) AS exec_time;
***************************************************************************************************************************************************
Developer: https://www.linkedin.com/in/zuskin/
***************************************************************************************************************************************************/

BEGIN
    SET NOCOUNT ON;
    
    DECLARE
        @c_msg       NVARCHAR(4000) = LEFT(@i_msg, 4000)
       ,@c_developer NVARCHAR(100)  = LOWER(@i_developer);

    IF @i_delete_old_records = 1 BEGIN
        DELETE dbo.dbg_log WHERE developer = @c_developer AND wen < DATEADD(SECOND, -30, GETDATE());
    END

    INSERT dbo.dbg_log (proc_name, msg, developer)
    VALUES (@i_proc_name, @c_msg, @c_developer);
END;
GO