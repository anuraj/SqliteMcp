---
name: sqlite-to-sqlserver
description: Migrate SQLite databases (.db, .sqlite, .sqlite3) to Microsoft SQL Server or Azure SQL using a PowerShell bulk-copy script. Use when asked to convert, import, or migrate SQLite schemas and data into SQL Server.
compatibility: Requires PowerShell (pwsh or Windows PowerShell 5.1), .NET SDK (for initial assembly resolution), and network/local access to the target SQL Server instance.
metadata:
  author: custom
  version: "1.1"
---

# SQLite to SQL Server Migration

Use this skill to migrate tables and rows from a local SQLite file to a SQL Server database without adding C# files to the target project.

## Prerequisites Check
1. Verify PowerShell (`pwsh` or `powershell`) and the `.NET SDK` (`dotnet --version`) are available.
2. Confirm you have:
   - The path to the source SQLite database file.
   - A valid target SQL Server connection string (read from environment variables or ask the user; never hardcode credentials).

## Migration Workflow
1. **Inspect Source First:** Check the SQLite schema for foreign keys, triggers, or custom views that `PRAGMA table_info` does not cover.
2. **Execute Bulk Migration:** Run the bundled PowerShell script:
   ```powershell
   pwsh scripts/migrate.ps1 -SqlitePath "<PATH_TO_SQLITE_DB>" -SqlServerConnectionString "<SQL_SERVER_CONNECTION_STRING>"
   ```
   *(Use `powershell -ExecutionPolicy Bypass -File scripts/migrate.ps1 ...` on Windows if `pwsh` is not installed.)*
3. **Post-Migration Verification:**
   - Compare row counts between SQLite (`SELECT COUNT(*)`) and SQL Server for every migrated table.
   - Check `NVARCHAR(MAX)` columns on high-traffic tables and recommend tightening them to `NVARCHAR(255)` or `NVARCHAR(4000)` if indexing is required.
   - Recreate foreign key constraints and secondary indexes in SQL Server after the bulk load completes.

## Guardrails
- **Never** run against a production SQL Server database without explicit user confirmation.
- **Never** drop existing SQL Server tables automatically; `scripts/migrate.ps1` only creates tables if they do not already exist.
- If a table has composite primary keys where one column is an `INTEGER`, verify whether `IDENTITY(1,1)` should be omitted before running.
