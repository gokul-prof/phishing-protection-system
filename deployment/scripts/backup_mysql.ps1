param(
    [string]$ContainerName = "phishing_mysql",
    [string]$Database = "phishing_protection",
    [string]$DbUser = "phishing_app",
    [string]$BackupDir = ".\backups"
)

if (-not $env:MYSQL_PASSWORD) {
    Write-Error "Set `$env:MYSQL_PASSWORD before running backup."
    exit 1
}

New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null
$Timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$OutFile = Join-Path $BackupDir "${Database}_${Timestamp}.sql"

docker exec -e "MYSQL_PWD=$env:MYSQL_PASSWORD" $ContainerName mysqldump -u $DbUser --single-transaction --routines --triggers $Database | Out-File -Encoding utf8 $OutFile
if ($LASTEXITCODE -ne 0) {
    Write-Error "MySQL backup failed."
    exit $LASTEXITCODE
}

Write-Host "Backup saved to $OutFile"
