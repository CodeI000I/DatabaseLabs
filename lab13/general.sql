CREATE DATABASE Lab13DB1
ON PRIMARY (
    NAME = 'Lab13DB1_data',
    FILENAME = '/var/opt/mssql/data/Lab13DB1.mdf',
    SIZE = 10MB,
    MAXSIZE = UNLIMITED,
    FILEGROWTH = 5MB
)
LOG ON (
    NAME = 'Lab13DB1_log',
    FILENAME = '/var/opt/mssql/data/Lab13DB1.ldf',
    SIZE = 5MB,
    MAXSIZE = 25MB,
    FILEGROWTH = 5MB
);
GO

CREATE DATABASE Lab13DB2
ON PRIMARY (
    NAME = 'Lab13DB2_data',
    FILENAME = '/var/opt/mssql/data/Lab13DB2.mdf',
    SIZE = 10MB,
    MAXSIZE = UNLIMITED,
    FILEGROWTH = 5MB
)
LOG ON (
    NAME = 'Lab13DB2_log',
    FILENAME = '/var/opt/mssql/data/Lab13DB2.ldf',
    SIZE = 5MB,
    MAXSIZE = 25MB,
    FILEGROWTH = 5MB
);
GO

USE Lab13DB1;
SET NOCOUNT ON;
GO

--2
--горизонтально фрагментированные таблицы имеют одинаковые столбцы
-- ключ секционирования WorldID
CREATE TABLE dbo.World_1 (
    WorldID SMALLINT NOT NULL
    CONSTRAINT World_PK PRIMARY KEY
    CONSTRAINT World_WorldID_CK CHECK(WorldID BETWEEN 1 AND 1000),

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

USE Lab13DB2;
GO

CREATE TABLE dbo.World_2 (
    WorldID SMALLINT NOT NULL
    CONSTRAINT World_PK PRIMARY KEY
    CONSTRAINT World_WorldID_CK CHECK(WorldID BETWEEN 1001 AND 32767),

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

USE Lab13DB1;
GO

--3
--делаем дважды для одинакового дсотупа
-- представление не хранит значение default
-- нельзя использовать триггеры и каскады, потому что это доп изменения, выходящие за пределы
-- исходной операции, sql server ограничивает изменение секционированных представлений 
-- при налиции таких подобных действий

--ключ  секционирования должен входить в первичный ключ, чтобы одинаковые первичные
--ключи относились к одной таблицы и их уникальность проверялась локально

--наверное столбец секционирования не может иметь default и identity
--потому что по нему сначала надо понять к какой физической таблице мы относимся
-- чтобы использовать корректнвый default и identity (они могут разливаться в разных бд)
-- замкнутый круг: узнать значение столбца секционирования -> обратиться к таблцие -> чтобы узнать значение столбца секционирования

CREATE VIEW dbo.World_Qry AS
    SELECT * FROM Lab13DB1.dbo.World_1
    UNION ALL
    SELECT * FROM Lab13DB2.dbo.World_2;
GO

USE Lab13DB2;
GO

CREATE VIEW dbo.World_Qry AS
    SELECT * FROM Lab13DB1.dbo.World_1
    UNION ALL
    SELECT * FROM Lab13DB2.dbo.World_2;
GO

USE Lab13DB1;
GO

-- test
INSERT INTO dbo.World_Qry (WorldID, WorldName, Seed, GameMode, BorderSize, Dimension)
VALUES (1000, 'creative', 1234567890, 1, 1000, 0),
       (1001, 'adventure', -4172144997902289642, 2, 59999968, 0);
SELECT * FROM Lab13DB1.dbo.World_1;
SELECT * FROM Lab13DB2.dbo.World_2;
GO

UPDATE dbo.World_Qry SET BorderSize = 500 WHERE WorldID = 1000;
SELECT * FROM Lab13DB2.dbo.World_Qry;
GO

DELETE FROM Lab13DB2.dbo.World_Qry WHERE WorldID = 1001;
SELECT * FROM dbo.World_Qry;
GO
