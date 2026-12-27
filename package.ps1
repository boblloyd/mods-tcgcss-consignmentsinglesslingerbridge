# Builds Release and packages a Nexus-style zip that extracts into the game folder:
#   BepInEx/plugins/SinglesSlingerConsignmentBridge/SinglesSlingerConsignmentBridge.dll
#   README.md
#   LICENSE
# Usage: powershell -ExecutionPolicy Bypass -File .\package.ps1 [-GamePath "X:\...\TCG Card Shop Simulator"]
param([string]$GamePath)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$name = 'SinglesSlingerConsignmentBridge'

[xml]$proj = Get-Content -LiteralPath "$root\$name.csproj"
$version = ($proj.Project.PropertyGroup | Where-Object { $_.Version } | Select-Object -First 1).Version
if (-not $version) { throw "No <Version> in $name.csproj" }

$buildArgs = @('build', "$root\$name.csproj", '-c', 'Release', '-nologo', '-v', 'minimal')
if ($GamePath) { $buildArgs += "-p:GamePath=$GamePath" }
& dotnet @buildArgs
if ($LASTEXITCODE -ne 0) { throw "Build failed" }

$dll = "$root\bin\Release\$name.dll"
$dist = "$root\dist"
New-Item -ItemType Directory -Force $dist | Out-Null
$zip = "$dist\$name-$version.zip"
if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip }

# Write entries with forward slashes; Compress-Archive on Windows PowerShell 5.1 writes backslashes,
# which some mod managers and extractors mishandle.
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$archive = [System.IO.Compression.ZipFile]::Open($zip, 'Create')
try {
    [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $dll, "BepInEx/plugins/$name/$name.dll")
    [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, "$root\README.md", 'README.md')
    [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, "$root\LICENSE", 'LICENSE')
}
finally { $archive.Dispose() }

Write-Host "Packaged $zip"
