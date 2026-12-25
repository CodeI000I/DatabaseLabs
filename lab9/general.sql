CREATE DATABASE Lab9DB
ON PRIMARY (
    NAME = 'Lab9DB_data',
    FILENAME = '/var/opt/mssql/data/Lab9DB.mdf',
    SIZE = 10MB,
    MAXSIZE = UNLIMITED,
    FILEGROWTH = 5MB
)
LOG ON (
    NAME = 'Lab9DB_log',
    FILENAME = '/var/opt/mssql/data/Lab9DB.ldf',
    SIZE = 5MB,
    MAXSIZE = 25MB,
    FILEGROWTH = 5MB
);
GO
USE Lab9DB;
GO
set NOCOUNT ON;
GO

--1 копия из 7 лабы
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
    CONSTRAINT Player_Username_AK UNIQUE
    CONSTRAINT Player_Username_CK CHECK (
        LEN(Username) BETWEEN 3 AND 16
        AND (Username COLLATE Latin1_General_100_BIN2) NOT LIKE '%[^A-Za-z0-9_]%'
    ),

    FirstSeenAt DATETIME2(0) NOT NULL
    CONSTRAINT Player_FirstSeenAt_DF DEFAULT (SYSUTCDATETIME()),

    LastSeenAt DATETIME2(0) NOT NULL
    CONSTRAINT Player_LastSeenAt_DF DEFAULT (SYSUTCDATETIME()),

    RoleID TINYINT NULL
    CONSTRAINT Player_RoleID_DF DEFAULT (1)
    CONSTRAINT Player_RoleID_FK FOREIGN KEY (RoleID) REFERENCES dbo.Role(RoleID) ON DELETE SET NULL,

    CONSTRAINT Player_LastSeenAt_CK CHECK (LastSeenAt >= FirstSeenAt)
);
GO



CREATE TRIGGER my_on_insert ON dbo.Role AFTER INSERT
AS
BEGIN
    PRINT('Inserted value: ');
    SELECT * FROM inserted; 
END;
GO

--test
INSERT INTO dbo.Role (RoleName, RolePriority, ChatPrefix)
VALUES ('User', 10, '[User]'), ('Admin', 0, '[Admin]'), ('vip', 3, '[VIP]');
GO

INSERT INTO dbo.Player (Username, RoleID)
VALUES ('alice', 1), ('bob', 2), ('alex', 3);
GO

CREATE TRIGGER my_on_update ON dbo.Role AFTER UPDATE
AS
BEGIN
    IF EXISTS (SELECT 1 FROM deleted WHERE RoleName = 'Admin')
    BEGIN
        ;THROW 50001, N'Запрещено изменять параметры админа', 1;
    END;

    UPDATE dbo.Player
    SET RoleID = 1
    FROM dbo.Player
    JOIN deleted ON deleted.RoleID = dbo.Player.RoleID
    WHERE dbo.Player.RoleID <> 1; 
END;
GO
--test
SELECT Username, RoleID FROM dbo.Player;
UPDATE dbo.Role SET ChatPrefix = '[Rich]' WHERE RoleID = 3;
SELECT Username, RoleID FROM dbo.Player;
GO

CREATE TRIGGER my_on_delete ON dbo.Role AFTER DELETE
AS
BEGIN
    IF EXISTS (SELECT 1 FROM deleted WHERE RoleName = 'Admin' OR RoleName = 'User')
    BEGIN
        ;THROW 50002, N'Запрещено удалять базовые роли', 1;
    END;

    PRINT 'Deleted value:';
    SELECT * FROM deleted;
END;
GO

--test
DELETE FROM dbo.Role WHERE RoleName = 'Admin';
DELETE FROM dbo.Role WHERE RoleName = 'User';
DELETE FROM dbo.Role WHERE RoleName = 'vip';
GO

-- 2. карточка игрока .
CREATE TABLE dbo.PlayerCard (
    PlayerUUID UNIQUEIDENTIFIER NOT NULL
        CONSTRAINT PlayerCard_PK PRIMARY KEY
        CONSTRAINT PlayerCard_Player_FK REFERENCES dbo.Player(PlayerUUID),
    DisplayName NVARCHAR(32) NOT NULL,
    Bio NVARCHAR(256) NULL
);
GO

INSERT INTO dbo.PlayerCard (PlayerUUID, DisplayName)
SELECT PlayerUUID, Username FROM dbo.Player;
GO

CREATE VIEW dbo.PlayerInfo_Qry
AS
    SELECT p.PlayerUUID, p.Username, p.LastSeenAt, c.DisplayName, c.Bio
    FROM dbo.Player p
    INNER JOIN dbo.PlayerCard c ON c.PlayerUUID = p.PlayerUUID;
GO

-- игрока и карточку создаем через представление.
CREATE TRIGGER dbo.my_view_on_insert ON dbo.PlayerInfo_Qry INSTEAD OF INSERT
AS
BEGIN
    IF EXISTS (SELECT 1 FROM inserted WHERE NULLIF(TRIM(Username), '') IS NULL)
        THROW 50004, N'Укажите Username.', 1;

    INSERT INTO dbo.Player (Username)
    SELECT Username -- UUID и время по умолчанию
    FROM inserted;

    INSERT INTO dbo.PlayerCard (PlayerUUID, DisplayName, Bio)
    SELECT p.PlayerUUID, ISNULL(i.DisplayName, i.Username), ISNULL(i.Bio, N'About')
    FROM inserted i
    JOIN dbo.Player p ON p.Username = i.Username;
END;
GO

INSERT INTO dbo.PlayerInfo_Qry (PlayerUUID, Username) VALUES (NEWID(), 'guest'); -- ты не пройдешь
GO
INSERT INTO dbo.PlayerInfo_Qry (Username, DisplayName, Bio)
VALUES ('carl', NULL, NULL), ('steve', N'Стив', N'Строитель');
SELECT * FROM dbo.PlayerInfo_Qry WHERE Username IN ('carl', 'steve');
GO

CREATE TRIGGER dbo.my_view_on_update ON dbo.PlayerInfo_Qry INSTEAD OF UPDATE
AS
BEGIN
    IF UPDATE(PlayerUUID) OR UPDATE(LastSeenAt)
        THROW 50006, N'Нельзя менять PlayerUUID и LastSeenAt.', 1;

    IF UPDATE(Username)
    BEGIN
        UPDATE p
        SET Username = i.Username
        FROM dbo.Player p
        JOIN inserted i ON i.PlayerUUID = p.PlayerUUID;
    END;

    IF UPDATE(DisplayName) OR UPDATE(Bio)
    BEGIN
        UPDATE c
        SET DisplayName = i.DisplayName, Bio = i.Bio
        FROM dbo.PlayerCard c
        JOIN inserted i ON i.PlayerUUID = c.PlayerUUID;
    END;
END;
GO

UPDATE dbo.PlayerInfo_Qry SET Username = 'alice' WHERE Username = 'carl'; -- ты не пройдешь
GO
UPDATE dbo.PlayerInfo_Qry SET Username = 'carl_2', DisplayName = N'Карл II', Bio = N'Архитектор' WHERE Username = 'carl'; -- ты пройдешь
SELECT * FROM dbo.PlayerInfo_Qry WHERE Username = 'carl_2';
GO

CREATE TRIGGER dbo.my_view_on_delete ON dbo.PlayerInfo_Qry INSTEAD OF DELETE
AS
BEGIN
    DELETE c
    FROM dbo.PlayerCard AS c
    JOIN deleted AS d ON d.PlayerUUID = c.PlayerUUID;

    DELETE p
    FROM dbo.Player AS p
    JOIN deleted AS d ON d.PlayerUUID = p.PlayerUUID;
END;
GO

DELETE FROM dbo.PlayerInfo_Qry WHERE Username = 'carl'; -- таких нет
GO
