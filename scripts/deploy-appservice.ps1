#!/usr/bin/env pwsh
# Package the repository for Azure App Service (Linux, Oryx build) and deploy.
#
# Usage:
#   pwsh scripts/deploy-appservice.ps1
#   pwsh scripts/deploy-appservice.ps1 -ResourceGroup parsswim-prod -AppName parsswim-web
#   pwsh scripts/deploy-appservice.ps1 -NoDeploy     # only build the zip
#
# Requires: az CLI authenticated, .NET ZipArchive (built into PowerShell).
# The archive never contains node_modules, .next, backups, or .env files.

param(
  [string]$ResourceGroup = "parsswim-prod",
  [string]$AppName = "parsswim-web",
  [switch]$NoDeploy
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$zip = Join-Path $env:TEMP "parsswim-deploy.zip"
if (Test-Path $zip) { Remove-Item $zip -Force }

$include = @(
  "app", "public", "backend", "jsconfig.json", "next.config.mjs",
  "postcss.config.mjs", "tailwind.config.js", "package.json",
  "package-lock.json", "ecosystem.config.js"
)
$excludeDirs = @("node_modules", ".next", ".git", "backups", "parsswim-backend")

$fs = [System.IO.File]::Open($zip, [System.IO.FileMode]::Create)
$arch = New-Object System.IO.Compression.ZipArchive($fs, [System.IO.Compression.ZipArchiveMode]::Create)
$count = 0
try {
  foreach ($item in $include) {
    $p = Join-Path $root $item
    if (!(Test-Path $p)) { continue }
    if (Test-Path $p -PathType Leaf) {
      [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
        $arch, $p, $item.Replace("\", "/"), [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
      $count++
    } else {
      Get-ChildItem -Path $p -Recurse -File -Force | ForEach-Object {
        $rel = $_.FullName.Substring($root.Length + 1)
        $parts = $rel -split "\\"
        if ($parts | Where-Object { $excludeDirs -contains $_ }) { return }
        if ($_.Name -match "^\.env") { return }
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
          $arch, $_.FullName, $rel.Replace("\", "/"), [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
        $script:count++
      }
    }
  }
} finally {
  $arch.Dispose()
  $fs.Dispose()
}

$sizeMB = [Math]::Round((Get-Item $zip).Length / 1MB, 2)
Write-Host "Packaged $count entries ($sizeMB MB) -> $zip"

if ($NoDeploy) { return }

az webapp deploy -g $ResourceGroup -n $AppName --src-path $zip --type zip
