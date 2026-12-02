$ErrorActionPreference = 'Stop'

$repositoryRoot = Split-Path -Parent $PSScriptRoot
Set-Location $repositoryRoot

$forbiddenNames = @(
    'key.properties',
    'google-services.json',
    'GoogleService-Info.plist',
    'firebase_service_account.json',
    'admob_secrets.json',
    'supabase_secrets.json'
)

$tracked = @(git ls-files)
$badNames = @($tracked | Where-Object {
    $leaf = Split-Path $_ -Leaf
    $forbiddenNames -contains $leaf -or $_ -match '\.(jks|keystore|p12|pfx|pem|key)$'
})
if ($badNames.Count -gt 0) {
    throw "Sensitive file names are tracked by Git: $($badNames -join ', ')"
}

$secretPatterns = @(
    'storePassword=',
    'keyPassword=',
    'sb_secret_',
    'service_role eyJ'
)
foreach ($pattern in $secretPatterns) {
    git grep -l -I -F -- $pattern -- ':!scripts/security_audit.ps1' | Out-Null
    if ($LASTEXITCODE -eq 0) {
        throw "A tracked file contains a forbidden secret marker: $pattern"
    }
    if ($LASTEXITCODE -gt 1) {
        throw "Git secret scan failed while checking: $pattern"
    }
}

Write-Host 'Security audit passed: no forbidden private files or secret markers are tracked.'
