# Builds dist\Keystamp-Setup-<version>.exe, the installer, from the files in dist\Keystamp. It needs Inno Setup 6.
#
#   powershell -ExecutionPolicy Bypass -File build-setup.ps1
#
# The other parameters are for tests\setup_test.py, which builds an installer under a test name.
# Not signed: Windows SmartScreen may warn the first time the installer runs.
param(
    [string]$AppName = 'Keystamp',
    [string]$AppGuid = '',
    [string]$BundleDir = '',
    [string]$OutputName = '',
    [string]$TestStartupDir = '',
    [string]$TestDataDir = ''
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$iscc = @("$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe", "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe") |
    Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (-not $iscc) { throw 'Inno Setup 6 not found (winget install JRSoftware.InnoSetup)' }

$first = Get-Content -LiteralPath (Join-Path $root 'Keystamp.ahk') -TotalCount 1 -Encoding UTF8
if ($first -notmatch 'Keystamp (\d+\.\d+\.\d+)') { throw 'The first line of Keystamp.ahk must hold the version' }
$version = $Matches[1]

# build.ps1 checks the AutoHotkey program and writes dist\Keystamp. If dist\Keystamp already holds the current files, it is used as it is.
$built = Join-Path $root 'dist\Keystamp'
$current = Test-Path -LiteralPath (Join-Path $built 'Keystamp.exe')
foreach ($name in 'Keystamp.ahk', 'Keystamp.ico', 'README.md', 'LICENSE', 'THIRD-PARTY-NOTICES.md') {
    $copy = Join-Path $built $name
    if (-not (Test-Path -LiteralPath $copy) -or (Get-FileHash -LiteralPath $copy).Hash -ne (Get-FileHash -LiteralPath (Join-Path $root $name)).Hash) { $current = $false }
}
if (-not $current) { & (Join-Path $root 'build.ps1') | Out-Null }

$defines = @("/DAppVersion=$version", "/DAppName=$AppName")
if ($AppGuid) { $defines += "/DAppGuid=$AppGuid" }
if ($BundleDir) { $defines += "/DBundleDir=$BundleDir" }
if ($OutputName) { $defines += "/DOutputName=$OutputName" } else { $OutputName = "Keystamp-Setup-$version" }
if ($TestStartupDir) { $defines += "/DTestStartupDir=$TestStartupDir" }
if ($TestDataDir) { $defines += "/DTestDataDir=$TestDataDir" }

& $iscc /Q @defines (Join-Path $root 'setup\Keystamp.iss')
if ($LASTEXITCODE -ne 0) { throw 'installer compile failed' }
$setup = Join-Path $root "dist\$OutputName.exe"
Write-Output "Built $setup"
Write-Output ("SHA-256 " + (Get-FileHash -LiteralPath $setup -Algorithm SHA256).Hash)
