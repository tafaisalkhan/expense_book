param(
    [Parameter(Mandatory = $true)]
    [string]$DefineFile,
    [string]$SymbolsDirectory = 'private_build_symbols'
)

$ErrorActionPreference = 'Stop'
$repositoryRoot = Split-Path -Parent $PSScriptRoot
Set-Location $repositoryRoot

if (-not (Test-Path -LiteralPath $DefineFile -PathType Leaf)) {
    throw "Private dart-define file not found: $DefineFile"
}
if (-not (Test-Path -LiteralPath 'android/key.properties' -PathType Leaf)) {
    throw 'android/key.properties is required for an authorized release build.'
}

& powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\security_audit.ps1"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$requiredKeys = @(
    'DEPLOYMENT_PROFILE',
    'SUPABASE_URL',
    'SUPABASE_ANON_KEY',
    'PLAY_CLOUD_PROJECT_NUMBER'
)
$config = Get-Content -LiteralPath $DefineFile -Raw | ConvertFrom-Json
foreach ($key in $requiredKeys) {
    $property = $config.PSObject.Properties[$key]
    if ($null -eq $property -or [string]::IsNullOrWhiteSpace([string]$property.Value)) {
        throw "Private dart-define file is missing $key."
    }
}

New-Item -ItemType Directory -Path $SymbolsDirectory -Force | Out-Null
& C:\flutter_sdk\bin\flutter.bat build appbundle --release --obfuscate `
    "--split-debug-info=$SymbolsDirectory" `
    "--dart-define-from-file=$DefineFile"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "Secure release built. Keep $SymbolsDirectory outside Git."
