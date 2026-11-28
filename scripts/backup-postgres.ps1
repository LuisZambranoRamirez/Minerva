[CmdletBinding()]
param(
    [string]$DatabaseUrl = $env:BACKUP_DATABASE_URL,
    [string]$OutputDirectory = $env:BACKUP_OUTPUT_DIRECTORY,
    [ValidateRange(1, 3650)]
    [int]$RetentionDays = 14,
    [string]$EncryptionPassword = $env:MINERVA_BACKUP_ENCRYPTION_PASSWORD,
    [ValidateSet('prefer', 'require', 'verify-ca', 'verify-full')]
    [string]$SslMode = $env:PGSSLMODE,
    [switch]$RequireEncryption,
    [switch]$ValidateOnly
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Write-OperationLog {
    param([string]$Level, [string]$Event, [hashtable]$Data = @{})
    $entry = [ordered]@{ timestamp = [DateTimeOffset]::UtcNow.ToString('o'); level = $Level; event = $Event }
    foreach ($key in $Data.Keys) { $entry[$key] = $Data[$key] }
    Write-Output ($entry | ConvertTo-Json -Compress)
}

function Resolve-PostgresConnection {
    param([Parameter(Mandatory = $true)][string]$Value)
    $normalized = $Value -replace '^postgres://', 'postgresql://'
    $uri = $null
    if (-not [Uri]::TryCreate($normalized, [UriKind]::Absolute, [ref]$uri) -or $uri.Scheme -ne 'postgresql') {
        throw 'BACKUP_DATABASE_URL debe usar postgresql://user:password@host:port/database.'
    }
    if ([string]::IsNullOrWhiteSpace($uri.UserInfo) -or $uri.AbsolutePath -eq '/') {
        throw 'BACKUP_DATABASE_URL debe incluir usuario, contraseña y base de datos.'
    }
    $credentials = $uri.UserInfo.Split(':', 2)
    if ($credentials.Count -ne 2 -or [string]::IsNullOrWhiteSpace($credentials[1])) {
        throw 'BACKUP_DATABASE_URL debe incluir una contraseña.'
    }
    [pscustomobject]@{
        Host = $uri.DnsSafeHost
        Port = if ($uri.IsDefaultPort) { 5432 } else { $uri.Port }
        Database = [Uri]::UnescapeDataString($uri.AbsolutePath.TrimStart('/'))
        Username = [Uri]::UnescapeDataString($credentials[0])
        Password = [Uri]::UnescapeDataString($credentials[1])
    }
}

function Resolve-CommandPath {
    param([Parameter(Mandatory = $true)][string]$Name)
    $command = Get-Command $Name -ErrorAction SilentlyContinue
    if ($null -eq $command) { throw "No se encontró '$Name' en PATH." }
    $command.Source
}

if ([string]::IsNullOrWhiteSpace($DatabaseUrl)) { throw 'Definí BACKUP_DATABASE_URL.' }
$connection = Resolve-PostgresConnection $DatabaseUrl
$localHosts = @('localhost', '127.0.0.1', '::1')
if ([string]::IsNullOrWhiteSpace($SslMode)) {
    $SslMode = if ($connection.Host -in $localHosts) { 'prefer' } else { 'require' }
}
if ($connection.Host -notin $localHosts -and $SslMode -eq 'prefer') {
    throw 'Los backups remotos requieren PGSSLMODE=require, verify-ca o verify-full.'
}
if ([string]::IsNullOrWhiteSpace($OutputDirectory)) {
    $OutputDirectory = Join-Path (Split-Path -Parent $PSScriptRoot) 'minerva\tmp\backups'
}

if ($RequireEncryption -and [string]::IsNullOrWhiteSpace($EncryptionPassword)) {
    throw 'La ejecución requiere MINERVA_BACKUP_ENCRYPTION_PASSWORD.'
}

if ($ValidateOnly) {
    Write-OperationLog 'INFO' 'backup_validation_succeeded' @{
        database = $connection.Database; host = $connection.Host; encrypted = -not [string]::IsNullOrWhiteSpace($EncryptionPassword)
    }
    exit 0
}

$pgDump = Resolve-CommandPath 'pg_dump'
$openssl = if ([string]::IsNullOrWhiteSpace($EncryptionPassword)) { $null } else { Resolve-CommandPath 'openssl' }
New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
$resolvedOutput = (Resolve-Path -LiteralPath $OutputDirectory).Path
$timestamp = [DateTimeOffset]::UtcNow.ToString('yyyyMMddTHHmmssZ')
$safeDatabase = $connection.Database -replace '[^A-Za-z0-9._-]', '_'
$plainPath = Join-Path $resolvedOutput "minerva-$safeDatabase-$timestamp.dump"
$finalPath = $plainPath
$previousPassword = $env:PGPASSWORD
$previousSslMode = $env:PGSSLMODE
$previousEncryptionPassword = $env:MINERVA_BACKUP_ENCRYPTION_PASSWORD

try {
    $env:PGPASSWORD = $connection.Password
    $env:PGSSLMODE = $SslMode
    Write-OperationLog 'INFO' 'backup_started' @{ database = $connection.Database; encrypted = ($null -ne $openssl) }
    & $pgDump --host $connection.Host --port $connection.Port --username $connection.Username `
        --dbname $connection.Database --format custom --no-owner --no-privileges --file $plainPath
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $plainPath)) {
        throw "pg_dump finalizó con código $LASTEXITCODE."
    }

    if ($null -ne $openssl) {
        $env:MINERVA_BACKUP_ENCRYPTION_PASSWORD = $EncryptionPassword
        $encryptedPath = "$plainPath.enc"
        & $openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -md sha256 -salt -in $plainPath -out $encryptedPath `
            -pass env:MINERVA_BACKUP_ENCRYPTION_PASSWORD
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $encryptedPath)) {
            throw "OpenSSL finalizó con código $LASTEXITCODE."
        }
        Remove-Item -LiteralPath $plainPath -Force
        $finalPath = $encryptedPath
    }

    $hash = (Get-FileHash -LiteralPath $finalPath -Algorithm SHA256).Hash.ToLowerInvariant()
    Set-Content -LiteralPath "$finalPath.sha256" -Value "$hash  $([IO.Path]::GetFileName($finalPath))" -Encoding ascii

    $cutoff = [DateTimeOffset]::UtcNow.AddDays(-$RetentionDays)
    Get-ChildItem -LiteralPath $resolvedOutput -File -Filter 'minerva-*.dump*' |
        Where-Object { $_.LastWriteTimeUtc -lt $cutoff.UtcDateTime } |
        Remove-Item -Force

    Write-OperationLog 'INFO' 'backup_succeeded' @{
        database = $connection.Database; file = [IO.Path]::GetFileName($finalPath);
        bytes = (Get-Item -LiteralPath $finalPath).Length; sha256 = $hash; retentionDays = $RetentionDays
    }
}
catch {
    if (Test-Path -LiteralPath $plainPath) { Remove-Item -LiteralPath $plainPath -Force }
    Write-OperationLog 'ERROR' 'backup_failed' @{ database = $connection.Database; errorType = $_.Exception.GetType().FullName }
    throw
}
finally {
    $env:PGPASSWORD = $previousPassword
    $env:PGSSLMODE = $previousSslMode
    $env:MINERVA_BACKUP_ENCRYPTION_PASSWORD = $previousEncryptionPassword
}
