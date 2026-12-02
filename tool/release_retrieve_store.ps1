[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidatePattern('^[1-9][0-9]*$')][string]$PackageRun,
    [Parameter(Mandatory)][ValidatePattern('^[1-9][0-9]*$')][string]$PackageArtifact,
    [Parameter(Mandatory)][string]$OutputDirectory,
    [ValidateSet('x64', 'arm64', 'all')][string]$Architecture = 'x64',
    [ValidatePattern('^[1-9][0-9]*$')][string]$CompanionPackageRun,
    [ValidatePattern('^[1-9][0-9]*$')][string]$CompanionPackageArtifact,
    [switch]$Publish
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'release/release_store_retrieval.ps1')
if (-not $IsWindows) { throw 'Store package signature validation requires Windows' }
if (($Architecture -ceq 'all') -ne [bool]$CompanionPackageRun -or
    ($Architecture -ceq 'all') -ne [bool]$CompanionPackageArtifact) {
    throw 'All architectures require both ARM64 companion inputs; single-architecture retrieval cannot supply them'
}
$output = Assert-AmeAcceptanceScratchPath $OutputDirectory
$build = Join-Path (Get-AmeRepositoryRoot) 'build'
if (-not $output.StartsWith($build + '\', [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Store retrieval output must remain beneath build'
}
$temporary = Join-Path $build 'test/derived/temporary'
if ($output.Equals($temporary, [StringComparison]::OrdinalIgnoreCase) -or
    $output.StartsWith($temporary + '\', [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Store retrieval output cannot be inside disposable scratch storage'
}
[void][IO.Directory]::CreateDirectory($output)
$repository = 'Cedarflake/Cedarflake-Ame'
$inputs = @([pscustomobject]@{ Run = $PackageRun; Artifact = $PackageArtifact; Architecture = $Architecture })
if ($Architecture -ceq 'all') {
    $inputs[0].Architecture = 'x64'
    $inputs += [pscustomobject]@{ Run = $CompanionPackageRun; Artifact = $CompanionPackageArtifact; Architecture = 'arm64' }
}

Invoke-AmeAcceptanceScratch -Name 'store-retrieval' -Action {
    param($scratch)
    $receipts = @()
    foreach ($inputPackage in $inputs) {
        $receipt = Read-AmeStoreRetrievalReceipt -Repository $repository -RunId $inputPackage.Run `
            -ArtifactId $inputPackage.Artifact -Architecture $inputPackage.Architecture `
            -CacheDirectory (Join-Path $output 'candidates') -ScratchDirectory $scratch
        if ($receipts.Count -gt 0) {
            foreach ($field in @('releaseTag', 'sourceCommit', 'applicationVersion', 'packageVersion')) {
                if ($receipt.$field -cne $receipts[0].$field) { throw "Store retrieval packages differ: $field" }
            }
        }
        $receipts += $receipt
    }
    for ($index = 0; $index -lt $inputs.Count; $index++) {
        Invoke-AmeStoreRetrieval -Repository $repository -Receipt $receipts[$index] `
            -RunId $inputs[$index].Run -ArtifactId $inputs[$index].Artifact `
            -OutputDirectory $output -ScratchDirectory $scratch -Publish:$Publish
    }
}
