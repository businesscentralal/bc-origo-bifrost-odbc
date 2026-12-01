<#
.SYNOPSIS
    Regression cases for repository-hosted help and the unchanged public-site mode.
#>
$ErrorActionPreference = 'Stop'
$guard = Join-Path $PSScriptRoot 'Test-HelpLinks.ps1'
$root = Join-Path ([IO.Path]::GetTempPath()) ('odbc-help-' + [guid]::NewGuid().ToString('N'))
$passed = 0
function New-Fixture([bool]$Public = $false) {
    if (Test-Path $root) { Remove-Item $root -Recurse -Force }
    foreach ($dir in 'app/src', 'app/Help/en-US', 'app/Help/is-IS', 'app/docs/en-us', 'app/docs/is-is',
        'site/help/odbc', 'site/i18n/is-IS/docusaurus-plugin-content-docs-help-odbc/current') {
        New-Item -ItemType Directory -Path (Join-Path $root $dir) -Force | Out-Null
    }
    $repository = 'https://github.com/businesscentralal/bc-origo-bifrost-odbc/blob/main/app/'
    $manifest = @{
        help = if ($Public) { 'https://docs.bifrost.origo.is/en-us/odbc/' } else { "${repository}docs/en-us/setup.md" }
        contextSensitiveHelpUrl = if ($Public) { 'https://docs.bifrost.origo.is/{0}/help/odbc/' } else { "${repository}Help/{0}/" }
        privacyStatement = 'https://docs.bifrost.origo.is/en-us/licensing/privacy/'
        EULA = 'https://docs.bifrost.origo.is/en-us/licensing/eula/'
    }
    $manifest | ConvertTo-Json | Set-Content (Join-Path $root 'app/app.json')
    $slug = if ($Public) { 'source' } else { 'source.md' }
    "page 50100 `"Help Fixture`" { ContextSensitiveHelpPage = '$slug'; }" | Set-Content (Join-Path $root 'app/src/Fixture.al')
    foreach ($file in 'app/Help/en-US/source.md', 'app/Help/is-IS/source.md', 'app/docs/en-us/setup.md',
        'app/docs/is-is/setup.md', 'site/help/odbc/source.md', 'site/i18n/is-IS/docusaurus-plugin-content-docs-help-odbc/current/source.md') {
        '# Fixture' | Set-Content (Join-Path $root $file)
    }
}
function Assert-Guard([string]$Name, [bool]$ShouldPass, [string]$ExpectedError = '') {
    $failure = $null
    $messages = @()
    try { & $guard -AppFolder (Join-Path $root 'app') -DocsPath (Join-Path $root 'site') 6>&1 | ForEach-Object { $messages += $_ } }
    catch { $failure = $_.Exception.Message }
    if (($null -eq $failure) -ne $ShouldPass) { throw "$Name returned an unexpected result: $failure" }
    if (-not $ShouldPass -and $ExpectedError -and (($messages -join "`n") + $failure) -notmatch $ExpectedError) {
        throw "$Name failed for the wrong reason: $failure"
    }
    $script:passed++
    Write-Host "PASS: $Name"
}
try {
    New-Fixture
    Assert-Guard 'Bilingual repository links' $true
    Remove-Item (Join-Path $root 'app/Help/is-IS/source.md')
    Assert-Guard 'Missing Icelandic page' $false 'missing is-IS'
    New-Fixture
    Rename-Item (Join-Path $root 'app/Help/en-US') 'en-us'
    Assert-Guard 'BC culture folder casing' $false 'Help folder not found'
    New-Fixture
    Remove-Item (Join-Path $root 'app/docs/is-is/setup.md')
    Assert-Guard 'Missing Icelandic setup guide' $false 'Missing repository setup guide'
    New-Fixture
    "page 50100 `"Help Fixture`" { ContextSensitiveHelpPage = '../source.md'; }" | Set-Content (Join-Path $root 'app/src/Fixture.al')
    Assert-Guard 'Traversal slug' $false 'lower-case kebab-case'
    New-Fixture
    "page 50100 `"Help Fixture`" { ContextSensitiveHelpPage = 'Source.md'; }" | Set-Content (Join-Path $root 'app/src/Fixture.al')
    Assert-Guard 'Case-sensitive GitHub filename' $false 'lower-case kebab-case'
    New-Fixture
    "page 50100 `"Help Fixture`" { }" | Set-Content (Join-Path $root 'app/src/Fixture.al')
    Assert-Guard 'Missing page property' $false 'has no ContextSensitiveHelpPage'
    New-Fixture
    $path = Join-Path $root 'app/app.json'
    (Get-Content $path -Raw).Replace('blob/main/app/Help/', 'blob/other/app/Help/') | Set-Content $path
    Assert-Guard 'Wrong repository route' $false 'it must be'
    New-Fixture
    (Get-Content $path -Raw).Replace('/app/docs/en-us/setup.md', '/app/docs/en-us/missing.md') | Set-Content $path
    Assert-Guard 'Wrong general help target' $false 'Repository help must point'
    New-Fixture $true
    Assert-Guard 'Bilingual public-site links' $true
    Remove-Item (Join-Path $root 'site/i18n/is-IS/docusaurus-plugin-content-docs-help-odbc/current/source.md')
    Assert-Guard 'Missing public Icelandic page' $false 'missing is-IS'
    New-Fixture $true
    (Get-Content $path -Raw).Replace('/{0}/help/odbc/', '/{0}/odbc/') | Set-Content $path
    Assert-Guard 'Wrong public help route' $false 'it must be'
    Write-Host "Help-link regressions: $passed passed, 0 failed, 0 skipped."
} finally {
    if (Test-Path $root) { Remove-Item $root -Recurse -Force }
}
