#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$CatalogPath,
    [switch]$ValidateOnly
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'AppInstaller.psm1') -Force

try {
    if ([string]::IsNullOrWhiteSpace($CatalogPath)) {
        if ($ValidateOnly) { $CatalogPath = Join-Path $PSScriptRoot '..\config\PC-Setup-Applications.catalog.json' }
        else {
            Import-Module (Join-Path $PSScriptRoot 'CatalogManager.psm1')
            $CatalogPath = Select-AppCatalogPath
            if ([string]::IsNullOrWhiteSpace($CatalogPath)) { exit 0 }
        }
    }
    $apps = @(Read-AppCatalog -Path $CatalogPath)
    if ($ValidateOnly) {
        Write-Host ("台帳検証OK / Catalog valid: {0}件 / apps, {1}カテゴリ / categories" -f $apps.Count, @(Get-AppCategories $apps).Count)
        exit 0
    }
    $code = Start-AppSelection -Apps $apps
    exit $code
}
catch {
    Write-Host ("開始・継続できません / Cannot start or continue: {0}" -f $_.Exception.Message) -ForegroundColor Red
    exit 1
}
