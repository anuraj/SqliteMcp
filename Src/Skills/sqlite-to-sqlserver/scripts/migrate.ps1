param(
    [Parameter(Mandatory = $true)]
    [string]$SqlitePath,

    [Parameter(Mandatory = $true)]
    [string]$SqlServerConnectionString
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path -Path $SqlitePath -PathType Leaf)) {
    throw "SQLite file not found: $SqlitePath"
}

$SqlitePath = (Resolve-Path $SqlitePath).Path

# 1. Bootstrap required .NET NuGet assemblies into a temp directory if not already present
$libDir = Join-Path ([System.IO.Path]::GetTempPath()) "SqliteToSqlServerLibs"
if (-not (Test-Path $libDir)) {
    Write-Host "Downloading required .NET data providers (one-time setup)..." -ForegroundColor Cyan
    $tempProj = Join-Path $libDir "temp_loader"
    New-Item -ItemType Directory -Path $tempProj -Force | Out-Null
    
    dotnet new classlib -o $tempProj --force | Out-Null
    dotnet add $tempProj package Microsoft.Data.Sqlite --version 9.0.0 | Out-Null
    dotnet add $tempProj package Microsoft.Data.SqlClient --version 6.0.1 | Out-Null
    dotnet publish $tempProj -o $libDir -c Release | Out-Null
    Remove-Item -Path $tempProj -Recurse -Force
}

# Load assemblies into the PowerShell session
Add-Type -Path (Join-Path $libDir "Microsoft.Data.Sqlite.dll")
Add-Type -Path (Join-Path $libDir "Microsoft.Data.SqlClient.dll")

function Convert-SqliteTypeToSqlServer {
    param([string]$SqliteType, [bool]$IsPk)
    $t = $SqliteType.ToUpperInvariant()

    if ($t -match "INT") { return "BIGINT" }
    if ($t -match "BOOL") { return "BIT" }
    if ($t -match "REAL|FLOA|DOUB") { return "FLOAT" }
    if ($t -match "DEC|NUM") { return "DECIMAL(18, 4)" }
    if ($t -match "BLOB") { return "VARBINARY(MAX)" }
    if ($t -match "DATETIME|TIMESTAMP") { return "DATETIME2" }
    if ($t -match "DATE") { return "DATE" }
    
    if ($IsPk) { return "NVARCHAR(450)" }
    return "NVARCHAR(MAX)"
}

$sqliteConn = [Microsoft.Data.Sqlite.SqliteConnection]::new("Data Source=$SqlitePath;Mode=ReadOnly")
$sqlConn = [Microsoft.Data.SqlClient.SqlConnection]::new($SqlServerConnectionString)

try {
    $sqliteConn.Open()
    $sqlConn.Open()

    # 2. Discover user tables
    $tables = [System.Collections.Generic.List[string]]::new()
    $tableCmd = $sqliteConn.CreateCommand()
    $tableCmd.CommandText = "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%';"
    $reader = $tableCmd.ExecuteReader()
    while ($reader.Read()) {
        $tables.Add($reader.GetString(0))
    }
    $reader.Close()

    foreach ($table in $tables) {
        Write-Host "Migrating table: [$table]..." -ForegroundColor Yellow
        $columns = [System.Collections.Generic.List[hashtable]]::new()

        # 3. Inspect SQLite column definitions
        $pragmaCmd = $sqliteConn.CreateCommand()
        $pragmaCmd.CommandText = "PRAGMA table_info([$table]);"
        $pReader = $pragmaCmd.ExecuteReader()
        while ($pReader.Read()) {
            $colName = $pReader.GetString(1)
            $rawType = if ($pReader.IsDBNull(2)) { "" } else { $pReader.GetString(2) }
            $notNull = ($pReader.GetInt32(3) -eq 1)
            $isPk = ($pReader.GetInt32(5) -gt 0)

            $mappedType = Convert-SqliteTypeToSqlServer -SqliteType $rawType -IsPk $isPk
            $columns.Add(@{
                Name    = $colName
                SqlType = $mappedType
                IsPk    = $isPk
                NotNull = ($notNull -or $isPk)
            })
        }
        $pReader.Close()

        # 4. Create target table in SQL Server if it does not exist
        $colDefs = foreach ($c in $columns) {
            $identity = if ($c.IsPk -and $c.SqlType -eq "BIGINT") { " IDENTITY(1,1)" } else { "" }
            $nullability = if ($c.NotNull) { " NOT NULL" } else { " NULL" }
            "[$($c.Name)] $($c.SqlType)$identity$nullability"
        }

        $pkCols = ($columns | Where-Object { $_.IsPk } | ForEach-Object { "[$($_.Name)]" })
        if ($pkCols.Count -gt 0) {
            $colDefs += "CONSTRAINT [PK_$table] PRIMARY KEY ($($pkCols -join ', '))"
        }

        $createSql = @"
IF OBJECT_ID(N'dbo.[$table]', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.[$table] (
        $($colDefs -join ",`n        ")
    );
END
"@
        $createCmd = [Microsoft.Data.SqlClient.SqlCommand]::new($createSql, $sqlConn)
        [void]$createCmd.ExecuteNonQuery()

        # 5. Stream data using SqlBulkCopy
        $selectCmd = $sqliteConn.CreateCommand()
        $selectCmd.CommandText = "SELECT * FROM [$table];"
        $dataReader = $selectCmd.ExecuteReader()

        $bulkOptions = [Microsoft.Data.SqlClient.SqlBulkCopyOptions]::KeepIdentity -bor [Microsoft.Data.SqlClient.SqlBulkCopyOptions]::TableLock
        $bulkCopy = [Microsoft.Data.SqlClient.SqlBulkCopy]::new($sqlConn, $bulkOptions, $null)
        $bulkCopy.DestinationTableName = "dbo.[$table]"
        $bulkCopy.BatchSize = 5000
        $bulkCopy.BulkCopyTimeout = 300

        foreach ($col in $columns) {
            [void]$bulkCopy.ColumnMappings.Add($col.Name, $col.Name)
        }

        $bulkCopy.WriteToServer($dataReader)
        $rowsCopied = $bulkCopy.RowsCopied
        $dataReader.Close()
        $bulkCopy.Close()

        Write-Host "  -> Completed [$table] ($rowsCopied rows)." -ForegroundColor Green
    }

    Write-Host "Migration finished successfully." -ForegroundColor Cyan
}
finally {
    if ($sqliteConn.State -eq 'Open') { $sqliteConn.Close() }
    if ($sqlConn.State -eq 'Open') { $sqlConn.Close() }
}
