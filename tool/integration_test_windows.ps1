[CmdletBinding()]
param(
    [ValidateRange(60, 1800)]
    [int]$BuildTimeoutSeconds = 900,
    [ValidateRange(60, 1800)]
    [int]$TimeoutSeconds = 900,
    [string]$StorageParent = $env:AME_WINDOWS_SCAN_STORAGE_PARENT
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "quality_common.ps1")
. (Join-Path $PSScriptRoot "integration/integration_windows_scan_run.ps1")

$toolchain = Get-AmeToolchain
$outcome = Invoke-AmeWindowsScanRun `
    -RepositoryRoot (Get-AmeRepositoryRoot) `
    -FlutterPath $toolchain.Flutter `
    -StorageParent $StorageParent `
    -BuildTimeoutSeconds $BuildTimeoutSeconds `
    -TimeoutSeconds $TimeoutSeconds
Complete-AmeWindowsScanRun -Outcome $outcome
