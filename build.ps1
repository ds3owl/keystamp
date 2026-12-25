# Builds dist\Keystamp-without-installer-<version>.zip: the script, the icon, the documents and the official AutoHotkey v2 program renamed to Keystamp.exe.
# Usage: powershell -ExecutionPolicy Bypass -File build.ps1
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$ahkVersion = '2.0.35'
$ahkZipHash = 'D7F5B40CFADCDAB20CF3F1534D0A27BC7CC1A269731E4C4DAD8525CA018F1E45'
$ahkExeHash = 'E4177FAAF1E41BF75E1BB6AD16AD89707E8C540D980EA5B2E1C4F0121958BC06'
$ahkUrl = "https://github.com/AutoHotkey/AutoHotkey/releases/download/v$ahkVersion/AutoHotkey_$ahkVersion.zip"

# The version is in the first line of the script.
$first = Get-Content -LiteralPath (Join-Path $root 'Keystamp.ahk') -TotalCount 1 -Encoding UTF8
if ($first -notmatch 'Keystamp (\d+\.\d+\.\d+)') { throw 'Version not found in the first line of Keystamp.ahk' }
$version = $Matches[1]

# The official AutoHotkey zip. It is downloaded once and checked every time.
$vendor = Join-Path $root 'vendor\ahk'
$zip = Join-Path $vendor "AutoHotkey_$ahkVersion.zip"
if (-not (Test-Path -LiteralPath $zip)) {
    New-Item -ItemType Directory -Force $vendor | Out-Null
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $ahkUrl -OutFile $zip -UseBasicParsing
}
if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $ahkZipHash) { throw "Unexpected SHA-256 for $zip" }

$out = Join-Path $root 'dist\Keystamp'
if (Test-Path -LiteralPath $out) { Remove-Item -LiteralPath $out -Recurse -Force }
New-Item -ItemType Directory -Force (Join-Path $out 'docs') | Out-Null

Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [IO.Compression.ZipFile]::OpenRead($zip)
try {
    foreach ($pair in @(@('AutoHotkey64.exe', 'Keystamp.exe'), @('license.txt', 'AutoHotkey-license.txt'))) {
        $entry = $archive.GetEntry($pair[0])
        if ($null -eq $entry) { throw "$($pair[0]) not found in $zip" }
        [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $out $pair[1]), $true)
    }
} finally {
    $archive.Dispose()
}
if ((Get-FileHash -LiteralPath (Join-Path $out 'Keystamp.exe') -Algorithm SHA256).Hash -ne $ahkExeHash) { throw 'Unexpected SHA-256 for AutoHotkey64.exe' }

foreach ($name in 'Keystamp.ahk', 'Keystamp.ico', 'README.md', 'LICENSE', 'THIRD-PARTY-NOTICES.md') {
    Copy-Item -LiteralPath (Join-Path $root $name) -Destination $out
}
Copy-Item -Path (Join-Path $root 'docs\*.png') -Destination (Join-Path $out 'docs')

# GitHub lists release files by name. This name comes after Keystamp-Setup-x.y.z.exe, so the installer is listed first.
$target = Join-Path $root "dist\Keystamp-without-installer-$version.zip"
if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Force }
# Entry names are written with "/" here. CreateFromDirectory in Windows PowerShell writes "\", which the zip format does not allow.
$pack = [IO.Compression.ZipFile]::Open($target, [IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($file in Get-ChildItem -LiteralPath $out -Recurse -File | Sort-Object FullName) {
        $entry = 'Keystamp/' + $file.FullName.Substring($out.Length + 1).Replace('\', '/')
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($pack, $file.FullName, $entry, [IO.Compression.CompressionLevel]::Optimal)
    }
} finally { $pack.Dispose() }
"Built $target"
"SHA-256 " + (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash
