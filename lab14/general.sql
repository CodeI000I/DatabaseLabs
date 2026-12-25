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

--1
CREATE TABLE dbo.World_1 (
    WorldID SMALLINT NOT NULL IDENTITY(1,1)
    CONSTRAINT World_PK PRIMARY KEY,

    WorldName VARCHAR(64) NOT NULL
    CONSTRAINT World_WorldName_AK UNIQUE,

    Seed BIGINT NOT NULL
);
GO

USE Lab13DB2;
GO

CREATE TABLE dbo.World_2 (
    WorldID SMALLINT NOT NULL
    CONSTRAINT World_PK PRIMARY KEY,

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

--2
CREATE VIEW dbo.World_Qry AS
    SELECT w.WorldID, w.WorldName, w.Seed, s.GameMode, s.BorderSize, s.Dimension
    FROM dbo.World_1 w
    INNER JOIN Lab13DB2.dbo.World_2 s ON s.WorldID = w.WorldID;
GO

USE Lab13DB2;
GO
CREATE VIEW dbo.World_Qry AS
    SELECT * FROM Lab13DB1.dbo.World_Qry;
GO

USE Lab13DB1;
GO
CREATE TRIGGER dbo.my_view_on_insert ON dbo.World_Qry INSTEAD OF INSERT
AS
BEGIN
    IF EXISTS (SELECT 1 FROM inserted WHERE WorldID IS NOT NULL)
        THROW 50002, N'Не передаем WorldID.', 1;

    INSERT INTO dbo.World_1 (WorldName, Seed)
    SELECT WorldName, Seed FROM inserted;

    INSERT INTO Lab13DB2.dbo.World_2 (WorldID, GameMode, BorderSize, Dimension)
    SELECT w.WorldID, ISNULL(i.GameMode, 0), ISNULL(i.BorderSize, 59999968), ISNULL(i.Dimension, 0)
    FROM inserted i
    JOIN dbo.World_1 w ON w.WorldName = i.WorldName;
END;
GO

--test
INSERT INTO dbo.World_Qry (WorldName, Seed)
VALUES ('world', -4172144997902289642), ('adventure', 1234567890);
SELECT * FROM dbo.World_Qry;
GO

CREATE TRIGGER dbo.my_view_on_update ON dbo.World_Qry INSTEAD OF UPDATE
AS
BEGIN
    IF UPDATE(WorldID)
        THROW 50001, N'Нельзя менять WorldID.', 1;

    IF UPDATE(WorldName) OR UPDATE(Seed)
        UPDATE w
        SET WorldName = i.WorldName, Seed = i.Seed
        FROM dbo.World_1 w
        JOIN inserted i ON i.WorldID = w.WorldID;

    IF UPDATE(GameMode) OR UPDATE(BorderSize) OR UPDATE(Dimension)
        UPDATE s
        SET GameMode = i.GameMode, BorderSize = i.BorderSize, Dimension = i.Dimension
        FROM Lab13DB2.dbo.World_2 s
        JOIN inserted i ON i.WorldID = s.WorldID;
END;
GO

--test
UPDATE dbo.World_Qry SET Seed = 42, BorderSize = 500 WHERE WorldName IN ('world', 'adventure');
SELECT * FROM dbo.World_1;
SELECT * FROM Lab13DB2.dbo.World_2;
GO

CREATE TRIGGER dbo.my_view_on_delete ON dbo.World_Qry INSTEAD OF DELETE
AS
BEGIN
    DELETE s FROM Lab13DB2.dbo.World_2 s
    JOIN deleted d ON d.WorldID = s.WorldID;

    DELETE w FROM dbo.World_1 w
    JOIN deleted d ON d.WorldID = w.WorldID;
END;
GO

--test
DELETE FROM dbo.World_Qry WHERE WorldName IN ('world', 'adventure');
SELECT * FROM dbo.World_1;
SELECT * FROM Lab13DB2.dbo.World_2;
GO
