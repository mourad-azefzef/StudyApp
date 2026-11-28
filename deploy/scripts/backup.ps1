# Sauvegarde sous Windows. Planificateur de taches : powershell -File backup.ps1
$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")
$dest = if ($env:BACKUP_DIR) { $env:BACKUP_DIR } else { ".\backups" }
New-Item -ItemType Directory -Force $dest | Out-Null
$file = Join-Path $dest ("study_{0}.sql" -f (Get-Date -Format "yyyyMMdd_HHmmss"))
docker compose exec -T db pg_dump -U study -d study | Out-File -Encoding utf8 $file
if ($env:NAS_DIR) { Copy-Item $file $env:NAS_DIR }
Get-ChildItem $dest -Filter "study_*.sql" | Where-Object LastWriteTime -lt (Get-Date).AddDays(-14) | Remove-Item
Write-Host "Sauvegarde OK : $file"
