[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('public-smoke', 'employee-readonly', 'customer-readonly')]
    [string]$Profile,

    [string]$BaseUrl = 'http://localhost:8080',

    [ValidateRange(1, 50)]
    [int]$Threads = 1,

    [ValidateRange(1, 100)]
    [int]$Iterations = 1,

    [ValidateRange(1, 600)]
    [int]$DurationSeconds = 30,

    [string]$ConfirmRemoteHost = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Test-LocalHost {
    param([Parameter(Mandatory = $true)][string]$HostName)

    return $HostName -in @('localhost', '127.0.0.1', '::1')
}

function ConvertTo-JavaPropertyValue {
    param([Parameter(Mandatory = $true)][string]$Value)

    return $Value.Replace('\', '\\').Replace("`r", '\r').Replace("`n", '\n').Replace('=', '\=').Replace(':', '\:')
}

function Assert-ReadOnlyPlan {
    param(
        [Parameter(Mandatory = $true)][string]$PlanPath,
        [Parameter(Mandatory = $true)][bool]$AllowLogin
    )

    [xml]$plan = Get-Content -LiteralPath $PlanPath -Raw
    $requests = $plan.SelectNodes('//HTTPSamplerProxy')
    foreach ($request in $requests) {
        $methodNode = $request.SelectSingleNode("stringProp[@name='HTTPSampler.method']")
        $pathNode = $request.SelectSingleNode("stringProp[@name='HTTPSampler.path']")
        $method = if ($null -eq $methodNode) { '' } else { $methodNode.InnerText.ToUpperInvariant() }
        $path = if ($null -eq $pathNode) { '' } else { $pathNode.InnerText }

        if ($method -eq 'GET') {
            continue
        }

        if ($AllowLogin -and $method -eq 'POST' -and $path -eq '/api/v1/auth/login') {
            continue
        }

        throw "El plan '$PlanPath' contiene una solicitud no permitida: $method $path."
    }
}

function Resolve-JMeterCommand {
    if (-not [string]::IsNullOrWhiteSpace($env:JMETER_HOME)) {
        $candidate = Join-Path $env:JMETER_HOME 'bin\jmeter.bat'
        if (Test-Path -LiteralPath $candidate) {
            return $candidate
        }
    }

    $command = Get-Command 'jmeter' -ErrorAction SilentlyContinue
    if ($null -ne $command) {
        return $command.Source
    }

    throw 'No se encontró JMeter. Configurá JMETER_HOME o agregá jmeter al PATH.'
}

$baseUri = $null
if (-not [Uri]::TryCreate($BaseUrl, [UriKind]::Absolute, [ref]$baseUri)) {
    throw 'BaseUrl debe ser una URL absoluta http:// o https://.'
}
if ($baseUri.Scheme -notin @('http', 'https')) {
    throw 'BaseUrl solo admite los esquemas http y https.'
}
if ($baseUri.AbsolutePath -ne '/' -or -not [string]::IsNullOrEmpty($baseUri.Query) -or -not [string]::IsNullOrEmpty($baseUri.Fragment)) {
    throw 'BaseUrl debe apuntar a la raíz, sin ruta, query ni fragmento.'
}

$isLocal = Test-LocalHost -HostName $baseUri.DnsSafeHost
$isAuthenticated = $Profile -in @('employee-readonly', 'customer-readonly')

if ($isAuthenticated -and -not $isLocal) {
    throw 'Los perfiles autenticados solo pueden ejecutarse contra localhost. No se generó tráfico.'
}

if (-not $isLocal) {
    if ($Profile -ne 'public-smoke') {
        throw 'El único perfil remoto permitido es public-smoke.'
    }
    if ($Threads -ne 1 -or $Iterations -ne 1) {
        throw 'El smoke remoto está limitado a 1 hilo y 1 iteración.'
    }
    if ($DurationSeconds -gt 30) {
        throw 'El smoke remoto admite como máximo 30 segundos.'
    }
    if ($ConfirmRemoteHost -cne $baseUri.DnsSafeHost) {
        throw "Para autorizar el smoke remoto, usá -ConfirmRemoteHost '$($baseUri.DnsSafeHost)'."
    }
}

if ($isAuthenticated) {
    if ([string]::IsNullOrWhiteSpace($env:MINERVA_JMETER_USERNAME) -or
        [string]::IsNullOrWhiteSpace($env:MINERVA_JMETER_PASSWORD)) {
        throw 'Definí MINERVA_JMETER_USERNAME y MINERVA_JMETER_PASSWORD para el perfil autenticado.'
    }
}

$repositoryRoot = Split-Path -Parent $PSScriptRoot
$planPath = Join-Path $repositoryRoot "minerva\performance\jmeter\$Profile.jmx"
if (-not (Test-Path -LiteralPath $planPath)) {
    throw "No existe el plan JMeter esperado: $planPath"
}

Assert-ReadOnlyPlan -PlanPath $planPath -AllowLogin:$isAuthenticated
$jmeter = Resolve-JMeterCommand

$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$outputDirectory = Join-Path $repositoryRoot "minerva\tmp\jmeter\$timestamp-$Profile"
$reportDirectory = Join-Path $outputDirectory 'report'
$resultsPath = Join-Path $outputDirectory 'results.jtl'
$logPath = Join-Path $outputDirectory 'jmeter.log'
$propertiesPath = Join-Path $outputDirectory 'runtime.properties'

New-Item -ItemType Directory -Path $outputDirectory -Force | Out-Null

$properties = [System.Collections.Generic.List[string]]::new()
$properties.Add("scheme=$(ConvertTo-JavaPropertyValue $baseUri.Scheme)")
$properties.Add("host=$(ConvertTo-JavaPropertyValue $baseUri.DnsSafeHost)")
$properties.Add("port=$($baseUri.Port)")
$properties.Add("threads=$Threads")
$properties.Add("iterations=$Iterations")
$properties.Add("durationSeconds=$DurationSeconds")

if ($isAuthenticated) {
    $loginBody = @{
        username = $env:MINERVA_JMETER_USERNAME
        password = $env:MINERVA_JMETER_PASSWORD
    } | ConvertTo-Json -Compress
    $properties.Add("loginBody=$(ConvertTo-JavaPropertyValue $loginBody)")
}

try {
    [System.IO.File]::WriteAllLines($propertiesPath, $properties, [System.Text.UTF8Encoding]::new($false))

    Write-Host "Perfil: $Profile"
    Write-Host "Destino: $($baseUri.Scheme)://$($baseUri.Authority)"
    Write-Host "Resultados: $outputDirectory"

    & $jmeter -n -t $planPath -q $propertiesPath -l $resultsPath -j $logPath -e -o $reportDirectory
    if ($LASTEXITCODE -ne 0) {
        throw "JMeter finalizó con código $LASTEXITCODE. Revisá $logPath."
    }
}
finally {
    if (Test-Path -LiteralPath $propertiesPath) {
        Remove-Item -LiteralPath $propertiesPath -Force
    }
}

Write-Host 'Ejecución finalizada.'
Write-Host "JTL: $resultsPath"
Write-Host "Log: $logPath"
Write-Host "Reporte HTML: $reportDirectory"
