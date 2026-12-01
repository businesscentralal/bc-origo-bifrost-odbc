<#
.SYNOPSIS
    Verifies the help links of the app: the app.json links and the context-sensitive help link of every page.

.DESCRIPTION
    The app.json links follow the documentation rules of bifrost-support (DOCUMENTATION-RULES.md, Addresses and
    Context-sensitive help):

      help, privacyStatement, EULA   must point at the public site, https://docs.bifrost.origo.is/.
      contextSensitiveHelpUrl        the help instance of the app, <site>{0}/help/<app>/, when the app has pages.
                                     An app with no pages of its own has no help instance on the site, but
                                     AppSourceCop (AS0051) still requires the property, so it then points at the
                                     app's own page, <site>{0}/<app>/, and never at a help instance.

    Every page and page extension under app/src must declare ContextSensitiveHelpPage, and the help
    page it names must exist on the documentation site (businesscentralal/bifrost) in both locales:

      en-US  help/<app>/<slug>.md
      is-IS  i18n/is-IS/docusaurus-plugin-content-docs-help-<app>/current/<slug>.md

    Business Central opens <contextSensitiveHelpUrl with the user's locale><slug>, so a missing file
    in either locale is a broken Help link for those users. When the app has no pages there is nothing to
    look up on the site, and DocsPath is not needed.

    Unreleased ODBC help is stored in this app repository (issue #8). When app.json uses the exact
    repository help URL, every page must resolve to app/Help/en-US/<slug>.md and app/Help/is-IS/<slug>.md.
    Public-site mode and its requirements remain unchanged. Repository help never requires publishing
    unreleased pages to the public site.

.PARAMETER DocsPath
    Path to a checkout of businesscentralal/bifrost. Required when the app has pages.

.PARAMETER AppFolder
    The AL app folder (default: ../app next to this script).

.PARAMETER DocsApp
    The documentation app id the pages belong to (default: odbc).

.EXAMPLE
    ./tools/Test-HelpLinks.ps1 -DocsPath D:\Git\Public\bifrost
#>
param(
    [string]$DocsPath = '',
    [string]$AppFolder = (Join-Path $PSScriptRoot '..\app'),
    [string]$DocsApp = 'odbc'
)

$ErrorActionPreference = 'Stop'
$siteRoot = 'https://docs.bifrost.origo.is/'
$repositoryAppRoot = 'https://github.com/businesscentralal/bc-origo-bifrost-odbc/blob/main/app/'
$problems = [System.Collections.Generic.List[string]]::new()

$pages = @(Get-ChildItem -LiteralPath (Join-Path $AppFolder 'src') -Recurse -Filter '*.al' | ForEach-Object {
        $text = Get-Content -LiteralPath $_.FullName -Raw -Encoding UTF8
        $header = [regex]::Match($text, '(?m)^\s*(page|pageextension)\s+(\d+)\s+"([^"]+)"')
        if ($header.Success) { [pscustomobject]@{ Header = $header; Text = $text } }
    })

$appJson = Get-Content -LiteralPath (Join-Path $AppFolder 'app.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$repositoryHelp = ([string]$appJson.help).StartsWith('https://github.com/') -or
    ([string]$appJson.contextSensitiveHelpUrl).StartsWith('https://github.com/')
$publicProperties = @('privacyStatement', 'EULA')
if ($repositoryHelp) {
    $expectedHelp = "${repositoryAppRoot}docs/en-us/setup.md"
    if ([string]$appJson.help -cne $expectedHelp) { $problems.Add("Repository help must point at $expectedHelp") }
    foreach ($locale in 'en-us', 'is-is') {
        if (-not (Test-Path -LiteralPath (Join-Path $AppFolder "docs/$locale/setup.md") -PathType Leaf)) {
            $problems.Add("Missing repository setup guide docs/$locale/setup.md")
        }
    }
} else {
    $publicProperties += 'help'
}
foreach ($property in $publicProperties) {
    $value = [string]$appJson.$property
    if (-not $value.StartsWith($siteRoot)) { $problems.Add("app.json $property is '$value' - it must start with $siteRoot") }
}
$helpUrl = [string]$appJson.contextSensitiveHelpUrl
if ($pages.Count -eq 0) {
    $expected = "$siteRoot{0}/$DocsApp/"
    if ($helpUrl -ne $expected) { $problems.Add("app.json contextSensitiveHelpUrl is '$helpUrl', but the app has no pages and so no help instance - point it at the app's own page, $expected") }
} else {
    if ($repositoryHelp) {
        $expected = "${repositoryAppRoot}Help/{0}/"
        $enDir = Join-Path $AppFolder 'Help/en-US'
        $isDir = Join-Path $AppFolder 'Help/is-IS'
    } else {
        $expected = "$siteRoot{0}/help/$DocsApp/"
        if ($DocsPath -eq '') { throw "The app has $($pages.Count) page(s): pass -DocsPath with a checkout of businesscentralal/bifrost." }
        $enDir = Join-Path $DocsPath "help/$DocsApp"
        $isDir = Join-Path $DocsPath "i18n/is-IS/docusaurus-plugin-content-docs-help-$DocsApp/current"
    }
    if ($helpUrl -cne $expected) { $problems.Add("app.json contextSensitiveHelpUrl is '$helpUrl' - it must be $expected") }
    foreach ($dir in $enDir, $isDir) {
        if (-not (Test-Path -LiteralPath $dir)) { throw "Help folder not found: $dir" }
        if ($repositoryHelp) {
            # GitHub paths are case-sensitive even when validation runs on Windows.
            $folderNames = @(Get-ChildItem -LiteralPath (Split-Path $dir) -Directory | ForEach-Object { $_.Name })
            if ($folderNames -cnotcontains (Split-Path $dir -Leaf)) { throw "Help folder not found with exact BC locale casing: $dir" }
        }
    }
    foreach ($page in $pages) {
        $header = $page.Header
        $name = "$($header.Groups[1].Value) $($header.Groups[2].Value) `"$($header.Groups[3].Value)`""
        $help = [regex]::Match($page.Text, "ContextSensitiveHelpPage\s*=\s*'([^']*)'")
        if (-not $help.Success) {
            # A page extension inherits the help of the page it extends.
            if ($header.Groups[1].Value -eq 'page') { $problems.Add("$name has no ContextSensitiveHelpPage") }
            continue
        }
        $slug = $help.Groups[1].Value
        $pattern = if ($repositoryHelp) { '^[a-z0-9]+(-[a-z0-9]+)*\.md$' } else { '^[a-z0-9]+(-[a-z0-9]+)*$' }
        if ($slug -cnotmatch $pattern) {
            $suffix = if ($repositoryHelp) { ' ending in .md' } else { '' }
            $problems.Add("$name uses '$slug' - use a lower-case kebab-case slug$suffix without '#' or '/'")
            continue
        }
        $fileName = if ($repositoryHelp) { $slug } else { "$slug.md" }
        if (-not (Test-Path -LiteralPath (Join-Path $enDir $fileName) -PathType Leaf)) { $problems.Add("$name -> '$slug': missing en-US help page $fileName") }
        if (-not (Test-Path -LiteralPath (Join-Path $isDir $fileName) -PathType Leaf)) { $problems.Add("$name -> '$slug': missing is-IS help page $fileName") }
    }
}

Write-Host "Checked the app.json links and $($pages.Count) page(s)"
if ($problems.Count -gt 0) {
    $problems | ForEach-Object { Write-Host "::error::$_" }
    throw "$($problems.Count) help link problem(s)."
}
if ($pages.Count -eq 0) {
    Write-Host "The app has no pages and no help instance; help, privacyStatement, EULA and contextSensitiveHelpUrl point at the app's pages on $siteRoot."
} else {
    $location = if ($repositoryHelp) { 'this app repository (unreleased)' } else { 'the public documentation checkout' }
    Write-Host "Every page links to a help page that exists in en-US and is-IS in $location."
}
