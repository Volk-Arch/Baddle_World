<#
.SYNOPSIS
    Downloads the official portable Godot 4.5.1-stable binary into .engine\ for Baddle_World.
.EXAMPLE
    .\setup.ps1
    .\setup.ps1 -Force
#>
param(
    [switch]$Force
)

$ErrorActionPreference = 'Stop'

$Version = '4.5.1-stable'
$Archive = "Godot_v${Version}_win64.exe.zip"
$ExeName = "Godot_v${Version}_win64.exe"
$Url = "https://github.com/godotengine/godot-builds/releases/download/${Version}/${Archive}"

$EngineDir = Join-Path $PSScriptRoot '.engine'
$ExePath = Join-Path $EngineDir $ExeName
$ZipPath = Join-Path $EngineDir $Archive

if ((Test-Path -LiteralPath $ExePath) -and -not $Force) {
    Write-Host "Godot is already installed: $ExePath"
    & $ExePath --version
    exit 0
}

New-Item -ItemType Directory -Path $EngineDir -Force | Out-Null

Write-Host "Downloading Godot ${Version} (~77 MB)..."
Write-Host "  $Url"
Invoke-WebRequest -Uri $Url -OutFile $ZipPath -UseBasicParsing

Write-Host "Extracting to $EngineDir..."
Expand-Archive -LiteralPath $ZipPath -DestinationPath $EngineDir -Force
Remove-Item -LiteralPath $ZipPath -Force -ErrorAction SilentlyContinue

if (-not (Test-Path -LiteralPath $ExePath)) {
    throw "Expected binary not found after extraction: $ExePath"
}

Write-Host "Done: $ExePath"
& $ExePath --version

