CREATE DATABASE Lab7DB
ON PRIMARY (
    NAME = 'Lab7DB_data',
    FILENAME = '/var/opt/mssql/data/Lab7DB.mdf',
    SIZE = 10MB,
    MAXSIZE = UNLIMITED,
    FILEGROWTH = 5MB
)
LOG ON (
    NAME = 'Lab7DB_log',
    FILENAME = '/var/opt/mssql/data/Lab7DB.ldf',
    SIZE = 5MB,
    MAXSIZE = 25MB,
    FILEGROWTH = 5MB
);
GO
USE Lab7DB;
GO


--1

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

INSERT INTO dbo.World (WorldName, Seed, GameMode, BorderSize, Dimension)
VALUES
    ('Home Survival',     8675309123,           0, 59999968, 0),
    ('Creative Sandbox', -4172144997902289642,  1, 10000,    0),
    ('Lost Isles',        1234567890123,        2, 5000,     0),
    ('Spectator Arena',   42,                   3, 2000,     0),
    ('Nether Fortress',  -987654321,            0, 29999984, 1),
    ('Nether Builders',   777777,               1, 1000,     1),
    ('End Parkour',       2024,                 2, 500,      2),
    ('Tiny Border Test', -1,                    0, 1,        0),
    ('Creative Skyblock', 31415926,             1, 15000,    0),
    ('Defaults Only',     100500,      DEFAULT, DEFAULT, DEFAULT);
GO

CREATE VIEW dbo.WorldInfo_Qry AS
SELECT
    w.WorldID,
    w.WorldName,
    w.Seed,
    w.GameMode,
    CASE w.GameMode
        WHEN 0 THEN 'Survival'
        WHEN 1 THEN 'Creative'
        WHEN 2 THEN 'Adventure'
        WHEN 3 THEN 'Spectator'
    END AS GameModeName,
    w.BorderSize,
    w.Dimension,
    CASE w.Dimension
        WHEN 0 THEN 'Overworld'
        WHEN 1 THEN 'Nether'
        WHEN 2 THEN 'End'
    END AS DimensionName
FROM dbo.World w;
GO

SELECT WorldName, DimensionName FROM dbo.WorldInfo_Qry WHERE GameModeName = 'Creative'

--2
CREATE TABLE dbo.Role (
    RoleID TINYINT NOT NULL IDENTITY(1,1)
    CONSTRAINT Role_PK PRIMARY KEY,
    
    RoleName VARCHAR(32) NOT NULL 
    CONSTRAINT Role_RoleName_AK UNIQUE,
    
    RolePriority SMALLINT NOT NULL 
    CONSTRAINT Role_RolePriority_AK UNIQUE 
    CONSTRAINT Role_RolePriority_CK CHECK (RolePriority >= 0),
    
    ChatPrefix NVARCHAR(32) NOT NULL
);
GO

CREATE TABLE dbo.Player (
    PlayerUUID UNIQUEIDENTIFIER NOT NULL 
    CONSTRAINT Player_PK PRIMARY KEY
    CONSTRAINT Player_PlayerUUID_DF DEFAULT (NEWID()),

    Username VARCHAR(16) NOT NULL
    CONSTRAINT Player_Username_CK CHECK (
        LEN(Username) BETWEEN 3 AND 16
        AND (Username COLLATE Latin1_General_100_BIN2) NOT LIKE '%[^A-Za-z0-9_]%'
    ),

    FirstSeenAt DATETIME2(0) NOT NULL
    CONSTRAINT Player_FirstSeenAt_DF DEFAULT (SYSUTCDATETIME()),

    LastSeenAt DATETIME2(0) NOT NULL
    CONSTRAINT Player_LastSeenAt_DF DEFAULT (SYSUTCDATETIME()),

    RoleID TINYINT NOT NULL
    CONSTRAINT Player_RoleID_DF DEFAULT (1)
    CONSTRAINT Player_RoleID_FK FOREIGN KEY (RoleID) REFERENCES dbo.Role(RoleID) ON DELETE NO ACTION ON UPDATE NO ACTION,

    CONSTRAINT Player_LastSeenAt_CK CHECK (LastSeenAt >= FirstSeenAt)
);
GO



INSERT INTO dbo.Role (RoleName, RolePriority, ChatPrefix)
VALUES ('User', 10, '[User]'), ('Admin', 0, '[Admin]'), ('vip', 3, '[VIP]');
GO

INSERT INTO dbo.Player (Username, RoleID)
VALUES ('alice', 1), ('bob', 2), ('alex', 3);
GO

CREATE VIEW dbo.PlayerInfo_Qry AS
SELECT 
    p.Username, p.PlayerUUID, p.LastSeenAt,
    r.RoleName, r.ChatPrefix
FROM dbo.Player p INNER JOIN dbo.Role r
    ON p.RoleID = r.RoleID
WITH CHECK OPTION;
GO

SELECT Username, RoleName, ChatPrefix FROM dbo.PlayerInfo_Qry WHERE Username = 'bob'

-- 3
CREATE NONCLUSTERED INDEX World_Idx
ON dbo.World (Seed)
INCLUDE (WorldName, GameMode, BorderSize);
GO

--4
SET QUOTED_IDENTIFIER ON; -- требуется для индексированного представления на момент создания
GO

ALTER VIEW dbo.PlayerInfo_Qry
WITH SCHEMABINDING -- привязка представления к структуре базовых таблиц, не позволит сделать что-то ломающее представление 
AS
SELECT
    p.Username, p.PlayerUUID, p.LastSeenAt,
    r.RoleName, r.ChatPrefix
FROM dbo.Player AS p
INNER JOIN dbo.Role AS r
    ON p.RoleID = r.RoleID;
GO


CREATE UNIQUE CLUSTERED INDEX PlayerInfo_Qry_Idx
ON dbo.PlayerInfo_Qry (PlayerUUID);
GO
