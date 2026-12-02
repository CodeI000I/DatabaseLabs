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

SET NOCOUNT ON;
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
UPDATE dbo.Role SET ChatPrefix = '[Superuser]' WHERE RoleID = 2 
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

--2

CREATE VIEW dbo.PlayerInfo_Qry AS
SELECT 
    p.Username, p.PlayerUUID, p.LastSeenAt,
    r.RoleName, r.ChatPrefix
FROM dbo.Player p INNER JOIN dbo.Role r
    ON p.RoleID = r.RoleID
GO

CREATE TRIGGER my_view_on_insert ON dbo.PlayerInfo_Qry INSTEAD OF INSERT
AS
BEGIN
    INSERT INTO dbo.Player (PlayerUUID, Username, FirstSeenAt, LastSeenAt, RoleID)
    SELECT i.PlayerUUID, i.Username, i.LastSeenAt, i.LastSeenAt, r.RoleID
    FROM inserted i
    JOIN dbo.Role r ON r.RoleName = i.RoleName;
END;
GO

--test
INSERT INTO dbo.PlayerInfo_Qry (Username, PlayerUUID, LastSeenAt, RoleName, ChatPrefix)
VALUES ('carl', NEWID(), SYSUTCDATETIME(), 'User', '');
SELECT * FROM dbo.PlayerInfo_Qry;
GO



CREATE TRIGGER my_view_on_update ON dbo.PlayerInfo_Qry INSTEAD OF UPDATE
AS
BEGIN
    IF UPDATE(PlayerUUID) OR UPDATE(ChatPrefix)
    BEGIN
        ;THROW 50004, N'PlayerUUID и ChatPrefix нельзя изменять через представление', 1;
    END;


    UPDATE p
    SET p.Username = i.Username,
        p.LastSeenAt = i.LastSeenAt,
        p.RoleID = r.RoleID
    FROM dbo.Player p
    JOIN inserted i ON i.PlayerUUID = p.PlayerUUID
    JOIN dbo.Role r ON r.RoleName = i.RoleName;
END;
GO


-- tets
UPDATE dbo.PlayerInfo_Qry SET ChatPrefix = '[X]' WHERE Username = 'carl_2';
UPDATE dbo.PlayerInfo_Qry SET RoleName = 'Admin' WHERE Username = 'carl';
UPDATE dbo.PlayerInfo_Qry SET Username = 'carl_2' WHERE Username = 'carl';
SELECT Username, RoleName FROM dbo.PlayerInfo_Qry;
GO

CREATE TRIGGER my_view_on_delete ON dbo.PlayerInfo_Qry INSTEAD OF DELETE
AS
BEGIN
    DELETE p
    FROM dbo.Player p
    JOIN deleted d ON d.PlayerUUID = p.PlayerUUID;
END;
GO

--test
DELETE FROM dbo.PlayerInfo_Qry WHERE Username = 'carl_2';
SELECT * FROM dbo.PlayerInfo_Qry;
GO
