[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$BackupPath,
    [string]$DatabaseUrl = $env:RESTORE_DATABASE_URL,
    [Parameter(Mandatory = $true)][string]$ConfirmRestore,
    [ValidateSet('local', 'test', 'staging')][string]$EnvironmentName = 'local',
    [string]$EncryptionPassword = $env:MINERVA_BACKUP_ENCRYPTION_PASSWORD,
    [ValidateSet('prefer', 'require', 'verify-ca', 'verify-full')]
    [string]$SslMode = $env:PGSSLMODE,
    [switch]$AllowRemote,
    [switch]$ValidateOnly
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Resolve-PostgresConnection {
    param([Parameter(Mandatory = $true)][string]$Value)
    $normalized = $Value -replace '^postgres://', 'postgresql://'
    $uri = $null
    if (-not [Uri]::TryCreate($normalized, [UriKind]::Absolute, [ref]$uri) -or $uri.Scheme -ne 'postgresql') {
        throw 'RESTORE_DATABASE_URL debe usar postgresql://user:password@host:port/database.'
    }
    $credentials = $uri.UserInfo.Split(':', 2)
    if ($credentials.Count -ne 2 -or $uri.AbsolutePath -eq '/') { throw 'RESTORE_DATABASE_URL está incompleta.' }
    [pscustomobject]@{
        Host = $uri.DnsSafeHost; Port = if ($uri.IsDefaultPort) { 5432 } else { $uri.Port };
        Database = [Uri]::UnescapeDataString($uri.AbsolutePath.TrimStart('/'));
        Username = [Uri]::UnescapeDataString($credentials[0]); Password = [Uri]::UnescapeDataString($credentials[1])
    }
}

function Resolve-CommandPath([string]$Name) {
    $command = Get-Command $Name -ErrorAction SilentlyContinue
    if ($null -eq $command) { throw "No se encontró '$Name' en PATH." }
    $command.Source
}

if ([string]::IsNullOrWhiteSpace($DatabaseUrl)) { throw 'Definí RESTORE_DATABASE_URL.' }
$connection = Resolve-PostgresConnection $DatabaseUrl
$expectedConfirmation = "RESTORE $($connection.Database)@$($connection.Host)"
if ($ConfirmRestore -cne $expectedConfirmation) { throw "Confirmación inválida. Usá exactamente: $expectedConfirmation" }
$localHosts = @('localhost', '127.0.0.1', '::1')
if ([string]::IsNullOrWhiteSpace($SslMode)) {
    $SslMode = if ($connection.Host -in $localHosts) { 'prefer' } else { 'require' }
}
if ($connection.Host -notin $localHosts -and $SslMode -eq 'prefer') {
    throw 'Las restauraciones remotas requieren TLS.'
}
if ($connection.Host -notin $localHosts -and -not $AllowRemote) {
    throw 'La restauración remota está bloqueada. Usá una base aislada local o agregá -AllowRemote de forma explícita.'
}
if ($connection.Host -notin $localHosts -and $EnvironmentName -eq 'local') {
    throw 'Un destino remoto debe declararse explícitamente como test o staging.'
}
if ($connection.Host -match '(?i)railway|production|prod') {
    throw 'Este script rechaza destinos que parecen productivos. Restaurá primero en una base aislada.'
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Leaf)) { throw 'No existe el archivo de backup.' }

$hashPath = "$BackupPath.sha256"
if (-not (Test-Path -LiteralPath $hashPath -PathType Leaf)) { throw 'Falta el archivo SHA-256 asociado.' }
$expectedHash = ((Get-Content -LiteralPath $hashPath -Raw).Trim() -split '\s+')[0].ToLowerInvariant()
$actualHash = (Get-FileHash -LiteralPath $BackupPath -Algorithm SHA256).Hash.ToLowerInvariant()
if ($expectedHash -cne $actualHash) { throw 'El hash SHA-256 del backup no coincide.' }

if ($ValidateOnly) {
    Write-Output '{"level":"INFO","event":"restore_validation_succeeded"}'
    exit 0
}

$pgRestore = Resolve-CommandPath 'pg_restore'
$psql = Resolve-CommandPath 'psql'
$workingBackup = (Resolve-Path -LiteralPath $BackupPath).Path
$temporaryBackup = $null
$previousPassword = $env:PGPASSWORD
$previousSslMode = $env:PGSSLMODE
$previousEncryptionPassword = $env:MINERVA_BACKUP_ENCRYPTION_PASSWORD

try {
    if ($BackupPath.EndsWith('.enc', [StringComparison]::OrdinalIgnoreCase)) {
        if ([string]::IsNullOrWhiteSpace($EncryptionPassword)) { throw 'Definí MINERVA_BACKUP_ENCRYPTION_PASSWORD.' }
        $openssl = Resolve-CommandPath 'openssl'
        $temporaryBackup = Join-Path ([IO.Path]::GetTempPath()) "minerva-restore-$([Guid]::NewGuid()).dump"
        $env:MINERVA_BACKUP_ENCRYPTION_PASSWORD = $EncryptionPassword
        & $openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -md sha256 -in $workingBackup -out $temporaryBackup `
            -pass env:MINERVA_BACKUP_ENCRYPTION_PASSWORD
        if ($LASTEXITCODE -ne 0) { throw 'No se pudo descifrar el backup.' }
        $workingBackup = $temporaryBackup
    }

    $env:PGPASSWORD = $connection.Password
    $env:PGSSLMODE = $SslMode
    $tableCount = & $psql --host $connection.Host --port $connection.Port --username $connection.Username `
        --dbname $connection.Database --tuples-only --no-align `
        --command "SELECT count(*) FROM information_schema.tables WHERE table_schema='public';"
    if ($LASTEXITCODE -ne 0) { throw 'No se pudo verificar la base de destino.' }
    if ([int]($tableCount.Trim()) -ne 0) { throw 'La base de destino no está vacía. La restauración fue cancelada.' }

    & $pgRestore --host $connection.Host --port $connection.Port --username $connection.Username `
        --dbname $connection.Database --exit-on-error --no-owner --no-privileges $workingBackup
    if ($LASTEXITCODE -ne 0) { throw "pg_restore finalizó con código $LASTEXITCODE." }
    Write-Output '{"level":"INFO","event":"restore_succeeded"}'
}
finally {
    if ($null -ne $temporaryBackup -and (Test-Path -LiteralPath $temporaryBackup)) {
        Remove-Item -LiteralPath $temporaryBackup -Force
    }
    $env:PGPASSWORD = $previousPassword
    $env:PGSSLMODE = $previousSslMode
    $env:MINERVA_BACKUP_ENCRYPTION_PASSWORD = $previousEncryptionPassword
}
