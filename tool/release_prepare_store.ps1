[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Tag,
    [Parameter(Mandatory)][string]$CandidateRun,
    [Parameter(Mandatory)][string]$CandidateArtifact,
    [ValidateSet('x64', 'arm64')][string]$Architecture = 'x64',
    [string]$Repository = 'Cedarflake/Cedarflake-Ame'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'release/release_store_artifacts.ps1')
if ($Tag -cnotmatch '^v[0-9]+\.[0-9]+\.[0-9]+(?:-[0-9A-Za-z.-]+)?$') { throw 'Invalid Store release tag' }
$candidate = Receive-AmeStoreArtifact $Repository $CandidateRun $CandidateArtifact Candidate $Tag 'build/store-candidate' -Architecture $Architecture
$manifest = Get-Content -LiteralPath (Join-Path $candidate 'manifest.json') -Raw -Encoding utf8 | ConvertFrom-Json
if ($manifest.sourceCommit -cnotmatch '^[0-9a-f]{40}$') { throw 'Candidate source identity is invalid' }
Assert-AmeStoreReleaseTag $Repository ([pscustomobject]@{ releaseTag = $Tag; sourceCommit = $manifest.sourceCommit })
& git merge-base --is-ancestor $manifest.sourceCommit HEAD
if ($LASTEXITCODE -ne 0) { throw 'Store candidate is not an ancestor of the trusted tooling' }
$metadata = Join-Path $PWD 'build/store-source'
$metadataArchive = Join-Path $PWD 'build/store-source.zip'
$modelMetadataPath = 'rust/src/adapters/classification_runtime'
if ((Test-Path -LiteralPath $metadata) -or (Test-Path -LiteralPath $metadataArchive)) { throw 'Store source metadata output already exists' }
& git archive --format=zip "--output=$metadataArchive" $manifest.sourceCommit -- pubspec.yaml rust/Cargo.toml `
    "$modelMetadataPath/model_distribution.json" "$modelMetadataPath/installation/NOTICE.txt" `
    "$modelMetadataPath/installation/LICENSE-2.0.txt" "$modelMetadataPath/vision/NOTICE.txt" "$modelMetadataPath/vision/people-notice.txt"
if ($LASTEXITCODE -ne 0) { throw 'Tagged application version and model metadata are unavailable' }
Expand-Archive -LiteralPath $metadataArchive -DestinationPath $metadata
& (Join-Path $PSScriptRoot 'release_package_msix_windows.ps1') -Tag $Tag -CandidateRoot $candidate `
    -SourceCommit $manifest.sourceCommit -Architecture $Architecture -PubspecPath (Join-Path $metadata 'pubspec.yaml') `
    -CargoManifestPath (Join-Path $metadata 'rust/Cargo.toml') -ModelMetadataDirectory (Join-Path $metadata $modelMetadataPath) `
    -OutputDirectory (Join-Path $PWD 'build/store-package')
