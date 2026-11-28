[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$required = @(
    'scripts/backup-postgres.ps1',
    'scripts/restore-postgres.ps1',
    '.github/workflows/postgres-backup.yml',
    '.github/workflows/livez-monitor.yml',
    '.github/ISSUE_TEMPLATE/incident.yml'
)

foreach ($relative in $required) {
    $path = Join-Path $root $relative
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Falta $relative" }
}

foreach ($relative in @('scripts/backup-postgres.ps1', 'scripts/restore-postgres.ps1', 'scripts/run-jmeter.ps1')) {
    $tokens = $null
    $errors = $null
    [Management.Automation.Language.Parser]::ParseFile(
        (Join-Path $root $relative), [ref]$tokens, [ref]$errors
    ) | Out-Null
    if ($errors.Count -gt 0) { throw "Error sintáctico en ${relative}: $($errors[0].Message)" }
}

$backup = Get-Content -LiteralPath (Join-Path $root 'scripts/backup-postgres.ps1') -Raw
$restore = Get-Content -LiteralPath (Join-Path $root 'scripts/restore-postgres.ps1') -Raw
$workflow = Get-Content -LiteralPath (Join-Path $root '.github/workflows/postgres-backup.yml') -Raw

foreach ($needle in @('pg_dump', 'Get-FileHash', 'RetentionDays', 'RequireEncryption')) {
    if (-not $backup.Contains($needle)) { throw "El backup no contiene la guarda requerida: $needle" }
}
foreach ($needle in @('pg_restore', 'ConfirmRestore', 'La base de destino no está vacía', 'rechaza destinos')) {
    if (-not $restore.Contains($needle)) { throw "El restore no contiene la guarda requerida: $needle" }
}
foreach ($needle in @('RAILWAY_DATABASE_PUBLIC_URL', 'BACKUP_ENCRYPTION_PASSWORD', 'upload-artifact')) {
    if (-not $workflow.Contains($needle)) { throw "El workflow no contiene: $needle" }
}

Write-Output 'Static operations validation passed. No network or database connection was attempted.'
