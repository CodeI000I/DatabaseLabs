CREATE DATABASE Lab8DB
ON PRIMARY (
    NAME = 'Lab8DB_data',
    FILENAME = '/var/opt/mssql/data/Lab8DB.mdf',
    SIZE = 10MB,
    MAXSIZE = UNLIMITED,
    FILEGROWTH = 5MB
)
LOG ON (
    NAME = 'Lab8DB_log',
    FILENAME = '/var/opt/mssql/data/Lab8DB.ldf',
    SIZE = 5MB,
    MAXSIZE = 25MB,
    FILEGROWTH = 5MB
);
GO
USE Lab8DB;
SET NOCOUNT ON;
GO

-- 1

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

CREATE PROCEDURE dbo.GetAllWorlds
    @WorldCursor CURSOR VARYING OUTPUT
AS
BEGIN
    SET @WorldCursor = CURSOR 
    FORWARD_ONLY STATIC FOR
    SELECT WorldID, WorldName, Seed 
    FROM dbo.World;

    OPEN @WorldCursor;  
END;
GO

DECLARE @MyWorldCursor CURSOR;
DECLARE @id SMALLINT, @name VARCHAR(64), @seed BIGINT;
PRINT('-----');
EXEC dbo.GetAllWorlds @WorldCursor = @MyWorldCursor OUTPUT;

FETCH NEXT FROM @MyWorldCursor INTO @id, @name, @seed;
WHILE(@@FETCH_STATUS = 0)
BEGIN
    PRINT CONCAT(@id,' ', @name,' ', @seed);
    FETCH NEXT FROM @MyWorldCursor INTO @id, @name, @seed;
END;

CLOSE @MyWorldCursor;
DEALLOCATE @MyWorldCursor;
GO

-- 2
CREATE FUNCTION dbo.GetHex (@Seed BIGINT)
RETURNS VARCHAR(20)
AS
BEGIN
    RETURN '0x' + CONVERT(VARCHAR(16), CAST(@Seed AS VARBINARY(8)), 2);
END;
GO

ALTER PROCEDURE dbo.GetAllWorlds
    @WorldCursor CURSOR VARYING OUTPUT
AS
BEGIN
    SET @WorldCursor = CURSOR 
    FORWARD_ONLY STATIC FOR
    SELECT WorldID, WorldName, Seed, dbo.GetHex(Seed)
    FROM dbo.World;

    OPEN @WorldCursor;  
END;
GO

DECLARE @MyWorldCursor CURSOR;
DECLARE @id SMALLINT, @name VARCHAR(64), @seed BIGINT, @hex VARCHAR(20);
PRINT('-----');
EXEC dbo.GetAllWorlds @WorldCursor = @MyWorldCursor OUTPUT;


FETCH NEXT FROM @MyWorldCursor INTO @id, @name, @seed, @hex;
WHILE(@@FETCH_STATUS = 0)
BEGIN
    PRINT CONCAT(@id,' ', @name,' ', @seed, ' ', @hex);
    FETCH NEXT FROM @MyWorldCursor INTO @id, @name, @seed, @hex;
END;

CLOSE @MyWorldCursor;
DEALLOCATE @MyWorldCursor;
GO

--3
CREATE FUNCTION dbo.IsSpecialWorld (@Seed BIGINT)
RETURNS BIT
AS
BEGIN
    IF @Seed < 0
        RETURN 1;
    RETURN 0;
END;
GO

CREATE PROCEDURE dbo.ScrollAndCheck AS
BEGIN
    DECLARE @InnerWorldCursor CURSOR;
    DECLARE @id SMALLINT, @name VARCHAR(64), @seed BIGINT, @hex VARCHAR(20);

    EXEC dbo.GetAllWorlds @WorldCursor = @InnerWorldCursor OUTPUT;

    FETCH NEXT FROM @InnerWorldCursor INTO @id, @name, @seed, @hex;
    WHILE(@@FETCH_STATUS = 0)
    BEGIN
        IF dbo.IsSpecialWorld(@seed) = 1
            PRINT CONCAT(@id,' ', @name,' ', @seed, ' ', @hex);
        FETCH NEXT FROM @InnerWorldCursor INTO @id, @name, @seed, @hex;
    END;

    CLOSE @InnerWorldCursor;
    DEALLOCATE @InnerWorldCursor;
END;
GO

PRINT('-----');
EXEC dbo.ScrollAndCheck;
GO
--4

CREATE FUNCTION dbo.GetWorldsWithHex ()
RETURNS TABLE
AS
RETURN
(
    SELECT WorldID,
           WorldName,
           Seed,
           '0x' + CONVERT(VARCHAR(16), CAST(Seed AS VARBINARY(8)), 2) AS HexSeed
    FROM dbo.World
);
GO

CREATE FUNCTION dbo.GetWorldsWithHex_v2()
RETURNS @Result TABLE
(
    WorldID SMALLINT,
    WorldName VARCHAR(64),
    Seed BIGINT,
    HexSeed VARCHAR(20)
)
AS
BEGIN
    INSERT INTO @Result (WorldID, WorldName, Seed, HexSeed)
    SELECT WorldID,
           WorldName,
           Seed,
           '0x' + CONVERT(VARCHAR(16), CAST(Seed AS VARBINARY(8)), 2)
    FROM dbo.World;

    RETURN;
END;
GO

ALTER PROCEDURE dbo.GetAllWorlds
    @WorldCursor CURSOR VARYING OUTPUT
AS
BEGIN
    SET @WorldCursor = CURSOR
    FORWARD_ONLY STATIC FOR
    SELECT WorldID, WorldName, Seed, HexSeed
    FROM dbo.GetWorldsWithHex_v2();

    OPEN @WorldCursor;
END;
GO

DECLARE @MyWorldCursor CURSOR;
DECLARE @id SMALLINT, @name VARCHAR(64), @seed BIGINT, @hex VARCHAR(20);

PRINT('-----');
EXEC dbo.GetAllWorlds @WorldCursor = @MyWorldCursor OUTPUT;

FETCH NEXT FROM @MyWorldCursor INTO @id, @name, @seed, @hex;
WHILE @@FETCH_STATUS = 0
BEGIN
    PRINT CONCAT(@id, ' ', @name, ' ', @seed, ' ', @hex);
    FETCH NEXT FROM @MyWorldCursor INTO @id, @name, @seed, @hex;
END;

CLOSE @MyWorldCursor;
DEALLOCATE @MyWorldCursor;
GO