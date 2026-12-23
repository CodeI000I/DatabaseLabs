CREATE DATABASE Lab10DB
ON PRIMARY (
    NAME = 'Lab10DB_data',
    FILENAME = '/var/opt/mssql/data/Lab10DB.mdf',
    SIZE = 10MB,
    MAXSIZE = UNLIMITED,
    FILEGROWTH = 5MB
)
LOG ON (
    NAME = 'Lab10DB_log',
    FILENAME = '/var/opt/mssql/data/Lab10DB.ldf',
    SIZE = 5MB,
    MAXSIZE = 25MB,
    FILEGROWTH = 5MB
);
GO
USE Lab10DB;
SET NOCOUNT ON;
GO

ALTER DATABASE Lab10DB SET ALLOW_SNAPSHOT_ISOLATION ON;
GO

CREATE TABLE dbo.World (
    WorldID SMALLINT NOT NULL IDENTITY(1,1)
    CONSTRAINT World_PK PRIMARY KEY,

    WorldName VARCHAR(64) NOT NULL
    CONSTRAINT World_WorldName_AK UNIQUE,

    Seed BIGINT NOT NULL,

    GameMode TINYINT NOT NULL
    CONSTRAINT World_GameMode_DF DEFAULT(0)
    CONSTRAINT World_GameMode_CK CHECK(GameMode BETWEEN 0 AND 3),

    BorderSize INT NOT NULL
    CONSTRAINT World_BorderSize_DF DEFAULT(59999968)
    CONSTRAINT World_BorderSize_CK CHECK(BorderSize BETWEEN 1 AND 59999968),

    Dimension TINYINT NOT NULL
    CONSTRAINT World_Dimension_DF DEFAULT(0)
    CONSTRAINT World_Dimension_CK CHECK(Dimension BETWEEN 0 AND 2)
);
GO

INSERT INTO dbo.World (WorldName, Seed) VALUES ('world', -4172144997902289642);
INSERT INTO dbo.World (WorldName, Seed) VALUES ('world_nether', -4172144997902289642);
INSERT INTO dbo.World (WorldName, Seed) VALUES ('world_the_end', -4172144997902289642), ('creative', 1234567890);
GO

CREATE VIEW dbo.Locks_Qry AS
SELECT
    request_session_id, resource_type, request_mode, request_status
FROM sys.dm_tran_locks
WHERE resource_database_id = DB_ID()
AND resource_type <> 'DATABASE';
GO

CREATE PROCEDURE dbo.ResetData AS
BEGIN
    DELETE FROM dbo.World
    WHERE WorldName NOT IN ('world', 'world_nether', 'world_the_end', 'creative');

    UPDATE dbo.World SET BorderSize = 59999968;
END;
GO

-- s (shared) блокирует другим запись
-- x (exclusive) другим чтение и запись 
-- u (update) предотвращает дедлок при взаимном s, когда один хочет писать   
--t2
USE Lab10DB;

--read uncomitted - ничего не ставит
-- T1
BEGIN TRANSACTION;
UPDATE dbo.World SET BorderSize = 1 WHERE WorldID = 1;
GO

--T2
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
SELECT WorldID, BorderSize FROM dbo.World WHERE WorldID = 1;
GO

--T1
ROLLBACK TRANSACTION;
GO
-- T2
SELECT WojujrldID, BorderSize FROM dbo.World WHERE WorldID = 1;
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
GO


--read commited - ставит x на данныеб, s ждет пока снимется x
-- T1
BEGIN TRANSACTION;
UPDATE dbo.World SET BorderSize = 1 WHERE WorldID = 1;
GO

--T2
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
SELECT WorldID, BorderSize FROM dbo.World WHERE WorldID = 1;
GO

--T1, T2 зависла
SELECT * FROM dbo.Locks_Qry ORDER BY SessionID;
GO

--T1
ROLLBACK TRANSACTION;
GO

--2.2 невоспроизводимое чтение, сняли s после чтения до конца транзакции
--T1
EXEC dbo.ResetData;
GO

SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
BEGIN TRANSACTION;
SELECT BorderSize FROM dbo.World WHERE WorldID = 1;       
GO

SELECT * FROM dbo.Locks_Qry WHERE SessionID = @@SPID;
GO

--T2
UPDATE dbo.World SET BorderSize = 1000 WHERE WorldID = 1;
GO

--T1
SELECT BorderSize FROM dbo.World WHERE WorldID = 1;
COMMIT TRANSACTION;
GO


--repeatable read не снимаем s до конца транзакции, t2 ждет до конца транзкции
--T1
EXEC dbo.ResetData;
GO
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
BEGIN TRANSACTION;
SELECT BorderSize FROM dbo.World WHERE WorldID = 1;
GO

SELECT * FROM dbo.Locks_Qry WHERE SessionID = @@SPID;
GO

--T2
UPDATE dbo.World SET BorderSize = 1000 WHERE WorldID = 1;
GO

--T1
SELECT BorderSize FROM dbo.World WHERE WorldID = 1;
SELECT * FROM dbo.Locks_Qry ORDER BY SessionID;
GO

-- T1
COMMIT TRANSACTION;
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
GO

--phantom не накладывается блокировка на диапазон ключей
--t1
EXEC dbo.ResetData;
GO
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
BEGIN TRANSACTION;
SELECT COUNT(*) FROM dbo.World WHERE WorldID BETWEEN 1 AND 100;   -- 4
GO

--t2
INSERT INTO dbo.World (WorldName, Seed) VALUES ('phantom_world', 42);
GO

--t1
SELECT COUNT(*) FROM dbo.World WHERE WorldID BETWEEN 1 AND 100;
GO
COMMIT TRANSACTION;
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
GO


--serialize накладывается ranges-s блокировка на диапазон ключей
--t1
EXEC dbo.ResetData;
GO
SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
BEGIN TRANSACTION;
SELECT COUNT(*) AS Cnt FROM dbo.World WHERE WorldID BETWEEN 1 AND 100;   -- 4
GO
SELECT * FROM dbo.Locks_Qry WHERE SessionID = @@SPID;
GO

--t2
INSERT INTO dbo.World (WorldName, Seed) VALUES ('phantom_world', 42);
GO

--t1
SELECT COUNT(*) AS Cnt FROM dbo.World WHERE WorldID BETWEEN 1 AND 100;
SELECT * FROM dbo.Locks_Qry ORDER BY SessionID;
GO

COMMIT TRANSACTION;
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
GO


--snapshot x блокировка на обновляемые данные все таки ставится
--t1
EXEC dbo.ResetData;
GO
SET TRANSACTION ISOLATION LEVEL SNAPSHOT;
BEGIN TRANSACTION;
SELECT BorderSize FROM dbo.World WHERE WorldID = 1;
GO
SELECT * FROM dbo.Locks_Qry WHERE SessionID = @@SPID;
GO

--t2
UPDATE dbo.World SET BorderSize = 1000 WHERE WorldID = 1;
GO

--t1
SELECT BorderSize FROM dbo.World WHERE WorldID = 1;
GO
UPDATE dbo.World SET BorderSize = 999 WHERE WorldID = 1; --уже обновили в t2
GO --ошибка и автооткат

SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
GO

--snapshot write skew - хотя бы у одного из двух миров размер границы должен оставаться больше 1000
--t1
EXEC dbo.ResetData;
SET TRANSACTION ISOLATION LEVEL SNAPSHOT;
BEGIN TRANSACTION;
IF EXISTS (SELECT 1 FROM dbo.World WHERE WorldID = 2 AND BorderSize >= 1000)
    UPDATE dbo.World SET BorderSize = 1 WHERE WorldID = 1;
GO

-- t2
SET TRANSACTION ISOLATION LEVEL SNAPSHOT;
BEGIN TRANSACTION;
IF EXISTS (SELECT 1 FROM dbo.World WHERE WorldID = 1 AND BorderSize >= 1000)
    UPDATE dbo.World SET BorderSize = 1 WHERE WorldID = 2;
COMMIT TRANSACTION;
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
GO

--t1
COMMIT TRANSACTION;
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
SELECT WorldID, BorderSize FROM dbo.World
GO
