IF DB_ID('Lab13DB1') IS NULL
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
IF DB_ID('Lab13DB2') IS NULL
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

USE Lab13DB2;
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

    RoleID TINYINT NOT NULL
    CONSTRAINT Player_RoleID_DF DEFAULT (1),

    CONSTRAINT Player_LastSeenAt_CK CHECK (LastSeenAt >= FirstSeenAt)
);
GO

--2 между базами проверяем RoleID триггером вместо FOREIGN KEY
CREATE TRIGGER dbo.my_on_insert_update ON dbo.Player AFTER INSERT, UPDATE
AS
BEGIN
    IF EXISTS (
        SELECT 1 FROM inserted i
        WHERE NOT EXISTS (
            SELECT 1 FROM Lab13DB1.dbo.Role r
            WHERE r.RoleID = i.RoleID
        )
    )
        THROW 50001, N'Такой роли нет.', 1;
END;
GO

USE Lab13DB1;
GO

-- set default
CREATE TRIGGER dbo.my_on_delete ON dbo.Role AFTER DELETE
AS
BEGIN
    IF EXISTS (SELECT 1 FROM deleted WHERE RoleID = 1)
        THROW 50002, N'Нельзя удалить роль по умолчанию.', 1;

    UPDATE p
    SET RoleID = DEFAULT
    FROM Lab13DB2.dbo.Player p
    JOIN deleted d ON d.RoleID = p.RoleID;
END;
GO

CREATE VIEW dbo.Role_Qry AS
    SELECT RoleID, RoleName, RolePriority, ChatPrefix
    FROM dbo.Role;
GO

CREATE VIEW dbo.PlayerRole_Qry AS
    SELECT p.PlayerUUID, p.Username, p.RoleID, r.RoleName, r.ChatPrefix
    FROM Lab13DB2.dbo.Player p
    INNER JOIN dbo.Role r ON r.RoleID = p.RoleID;
GO

CREATE TRIGGER dbo.my_view_on_delete ON dbo.PlayerRole_Qry INSTEAD OF DELETE
AS
BEGIN
    DELETE p
    FROM Lab13DB2.dbo.Player p
    JOIN deleted d ON d.PlayerUUID = p.PlayerUUID;
END;
GO

--test
INSERT INTO dbo.Role_Qry (RoleName, RolePriority, ChatPrefix)
VALUES ('User', 10, '[User]'), ('Admin', 0, '[Admin]'), ('vip', 3, '[VIP]');
SELECT * FROM dbo.Role_Qry;
GO

UPDATE dbo.Role_Qry SET RolePriority = 5, ChatPrefix = '[Rich]' WHERE RoleName = 'vip';
SELECT * FROM dbo.Role_Qry WHERE RoleName = 'vip';
GO

INSERT INTO dbo.PlayerRole_Qry (Username) VALUES ('alice'); -- User по умолчанию
INSERT INTO dbo.PlayerRole_Qry (Username, RoleID)
VALUES ('bob', 2), ('alex', 3);
SELECT * FROM dbo.PlayerRole_Qry;
GO

UPDATE dbo.PlayerRole_Qry SET RoleID = 3 WHERE Username = 'alice';
SELECT * FROM dbo.PlayerRole_Qry;
GO

DELETE FROM dbo.Role_Qry WHERE RoleName = 'vip'; -- alice и alex получили юзер
SELECT * FROM dbo.Role_Qry;
SELECT * FROM dbo.PlayerRole_Qry;
GO

DELETE FROM dbo.PlayerRole_Qry WHERE Username = 'alex';
SELECT * FROM dbo.PlayerRole_Qry;
GO
