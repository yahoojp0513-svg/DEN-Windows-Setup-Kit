#requires -Version 5.1
[CmdletBinding()]
param([string]$CatalogPath)
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'CatalogManager.psm1') -Force
try {
    while ($true) {
        $path = $CatalogPath
        if ([string]::IsNullOrWhiteSpace($path)) { $path = Select-AppCatalogPath }
        if ([string]::IsNullOrWhiteSpace($path)) { exit 0 }
        Start-CatalogEditor -Path $path
        if (-not [string]::IsNullOrWhiteSpace($CatalogPath)) { exit 0 }
    }
}
catch {
    Write-Host ("台帳を開けません / Cannot open catalog: {0}" -f $_.Exception.Message) -ForegroundColor Red
    exit 1
}
