[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Repository,
    [Parameter(Mandatory)][string]$Branch,
    [Parameter(Mandatory)][ValidatePattern('^[1-9][0-9]*$')][string]$PreviousRun,
    [Parameter(Mandatory)][string]$Tag,
    [Parameter(Mandatory)][string]$SourceCommit,
    [Parameter(Mandatory)][string]$WorkflowCommit,
    [switch]$BuildOnly,
    [string]$Directory = 'build/native-reuse',
    [string]$GitHubOutput
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'quality_common.ps1')
. (Join-Path $PSScriptRoot 'acceptance_scratch_storage.ps1')
. (Join-Path $PSScriptRoot 'release/release_reuse_native.ps1')
if (-not $BuildOnly -or $Repository -cnotmatch '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$' -or
    $Tag -cnotmatch '^v[0-9]+\.[0-9]+\.[0-9]+(?:-[0-9A-Za-z.-]+)?$' -or
    $SourceCommit -cnotmatch '^[0-9a-f]{40}$' -or $WorkflowCommit -cnotmatch '^[0-9a-f]{40}$') {
    throw 'Native candidate reuse is restricted to an immutable build-only request'
}
$head = (& git rev-parse --verify HEAD).Trim()
if ($LASTEXITCODE -ne 0 -or $head -cne $WorkflowCommit) { throw 'Native reuse tooling checkout differs' }
$tagSource = (& git rev-parse --verify "refs/tags/$Tag^{commit}").Trim()
if ($LASTEXITCODE -ne 0 -or $tagSource -cne $SourceCommit) { throw 'Native reuse source differs from the immutable tag' }
& git merge-base --is-ancestor $SourceCommit $WorkflowCommit
if ($LASTEXITCODE -ne 0) { throw 'Native reuse source is not an ancestor of its tooling' }
$run = Read-AmeReleaseApi "repos/$Repository/actions/runs/$PreviousRun"
$artifacts = @(Read-AmeReleaseApiPages "repos/$Repository/actions/runs/$PreviousRun/artifacts" 'artifacts')
$nativeSelection = Select-AmeNativeReuseCandidate -Run $run -Artifacts $artifacts -Repository $Repository `
    -Branch $Branch -RunId $PreviousRun -Tag $Tag -BuildOnly $BuildOnly.IsPresent
$changes = @(Get-AmeReleaseToolChanges -PreviousCommit $nativeSelection.workflowCommit -CurrentCommit $WorkflowCommit)
Assert-AmeNativeReuseInputs $changes
$output = Assert-AmeAcceptanceScratchPath $Directory
$build = Join-Path (Get-AmeRepositoryRoot) 'build'
if (-not $output.StartsWith($build + '\', [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Native reuse artifacts must remain beneath repository build storage'
}
[void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($output))
Expand-AmeReleaseReuseArtifact $Repository $nativeSelection $output
$manifestHash = Get-AmeNativeReuseManifestHash $output $Tag $SourceCommit
$outputs = [ordered]@{
    bundle_run = $nativeSelection.runId; bundle_artifact_id = $nativeSelection.artifactId
    verified_bundle_artifact = $nativeSelection.artifactName; manifest_sha256 = $manifestHash
}
foreach ($entry in $outputs.GetEnumerator()) {
    if ([string]$entry.Value -match '[\r\n]') { throw 'Native reuse output must occupy one line' }
    if ($GitHubOutput) { "$($entry.Key)=$($entry.Value)" | Out-File -LiteralPath $GitHubOutput -Append -Encoding utf8 }
}
Write-Host "Admitted ARM64 candidate $($nativeSelection.artifactId) from successful native attempt $($nativeSelection.attempt); packaging will reverify its payload"
