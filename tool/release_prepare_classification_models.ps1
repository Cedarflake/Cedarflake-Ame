[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$OutputDirectory,
    [string]$SourceDirectory,
    [string]$MetadataDirectory
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'release/release_classification_models.ps1')
$manifest = Get-AmeClassificationModelsManifest -MetadataDirectory $MetadataDirectory
foreach ($family in Get-AmeModelPackages $manifest) {
    $output = Join-Path $OutputDirectory $family.package
    $source = if ($SourceDirectory) { Join-Path $SourceDirectory $family.package } else { '' }
    New-AmeClassificationModelsDirectory $output $source $family -MetadataDirectory $MetadataDirectory
    Write-Host "Verified installer model $($family.package)"
}
