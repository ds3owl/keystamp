# Builds the Microsoft Store package: dist\Keystamp-<version>.msix (unsigned; the Store signs it on upload).
#
#   powershell -ExecutionPolicy Bypass -File build-msix.ps1 -IdentityName <Name> -Publisher "CN=XXXXXXXX-..." -PublisherDisplayName <name>
#       The three values are in Partner Center, on the Product identity page of the app.
#   powershell -ExecutionPolicy Bypass -File build-msix.ps1 -LayoutOnly
#       Only writes the package folder dist\msix (test identity, start at sign-in off). With Developer Mode on,
#       "Add-AppxPackage -Register dist\msix\AppxManifest.xml" installs it for a test; tests\store_test.py does this.
param(
    [string]$IdentityName = 'ds3owl.Keystamp.Test',
    [string]$Publisher = 'CN=Keystamp Test',
    [string]$PublisherDisplayName = 'ds3owl',
    [switch]$LayoutOnly
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path

# The same files as the installer: build.ps1 checks the AutoHotkey program and writes dist\Keystamp.
# If dist\Keystamp already holds the current files, it is used as it is (the same check as build-setup.ps1).
$built = Join-Path $root 'dist\Keystamp'
$current = Test-Path -LiteralPath (Join-Path $built 'Keystamp.exe')
foreach ($name in 'Keystamp.ahk', 'Keystamp.ico', 'README.md', 'LICENSE', 'THIRD-PARTY-NOTICES.md') {
    $copy = Join-Path $built $name
    if (-not (Test-Path -LiteralPath $copy) -or (Get-FileHash -LiteralPath $copy).Hash -ne (Get-FileHash -LiteralPath (Join-Path $root $name)).Hash) { $current = $false }
}
if (-not $current) { & (Join-Path $root 'build.ps1') | Out-Null }
$first = Get-Content -LiteralPath (Join-Path $root 'Keystamp.ahk') -TotalCount 1 -Encoding UTF8
if ($first -notmatch 'Keystamp (\d+)\.(\d+)\.(\d+)') { throw 'Version not found in the first line of Keystamp.ahk' }
$version = "$($Matches[1]).$($Matches[2]).$($Matches[3])"

$layout = Join-Path $root 'dist\msix'
if (Test-Path -LiteralPath $layout) { Remove-Item -LiteralPath $layout -Recurse -Force }
New-Item -ItemType Directory -Force (Join-Path $layout 'Assets') | Out-Null
$from = Join-Path $root 'dist\Keystamp'
foreach ($name in 'Keystamp.exe', 'Keystamp.ahk', 'Keystamp.ico', 'AutoHotkey-license.txt', 'THIRD-PARTY-NOTICES.md') {
    Copy-Item -LiteralPath (Join-Path $from $name) -Destination $layout
}
Copy-Item -LiteralPath (Join-Path $from 'LICENSE') -Destination (Join-Path $layout 'LICENSE.txt')
Copy-Item -Path (Join-Path $root 'msix\Assets\*.png') -Destination (Join-Path $layout 'Assets') -Exclude 'StoreLogo-300.png'

$test = $LayoutOnly -or $IdentityName -like '*.Test'
$manifest = (Get-Content -LiteralPath (Join-Path $root 'msix\AppxManifest.template.xml') -Raw -Encoding UTF8).
    Replace('{{IdentityName}}', $IdentityName).Replace('{{Publisher}}', $Publisher).
    Replace('{{PublisherDisplayName}}', $PublisherDisplayName).Replace('{{Version}}', "$version.0").
    Replace('{{DisplayName}}', $(if ($test) { 'Keystamp (test)' } else { 'Keystamp' })).
    Replace('{{StartupEnabled}}', $(if ($test) { 'false' } else { 'true' }))
# The shipped manifest carries no comments.
$manifest = [regex]::Replace($manifest, '[ \t]*<!--.*?-->[ \t]*\r?\n?', '', 'Singleline')
if ($manifest -match '\{\{') { throw 'A {{value}} is left in the manifest' }
[IO.File]::WriteAllText((Join-Path $layout 'AppxManifest.xml'), $manifest, (New-Object Text.UTF8Encoding($false)))
if ($LayoutOnly) { Write-Output $layout; return }

$kit = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin\*\x64\makeappx.exe" | Sort-Object FullName -Descending | Select-Object -First 1
if (-not $kit) { throw 'makeappx.exe not found. Install the Windows SDK.' }
$out = Join-Path $root "dist\Keystamp-$version$(if ($test) { '-test' }).msix"
& $kit.FullName pack /d $layout /p $out /o | Select-Object -Last 2
if ($LASTEXITCODE -ne 0) { throw 'makeappx failed' }
Get-Item -LiteralPath $out | Select-Object Name, Length
