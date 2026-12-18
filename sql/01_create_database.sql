/* ============================================================
   Esat Supermarket Database - Script 1: Create the database
   DBMS : Microsoft SQL Server (T-SQL)
   ============================================================ */

-- If an old copy of the database exists, remove it so the script can be re-run.
USE master;
GO

IF DB_ID(N'EsatMarketDB') IS NOT NULL
BEGIN
    -- Kick out any open connections, otherwise DROP DATABASE fails.
    ALTER DATABASE EsatMarketDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE EsatMarketDB;
END
GO

-- Turkish_CI_AS = Turkish alphabet rules, case-insensitive, accent-sensitive.
-- This makes sorting names such as "Çay" or "Şeker" correct.
CREATE DATABASE EsatMarketDB
COLLATE Turkish_CI_AS;
GO

PRINT 'Database EsatMarketDB created.';
GO
