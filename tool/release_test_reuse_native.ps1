$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'quality_common.ps1')
. (Join-Path $PSScriptRoot 'acceptance_scratch_storage.ps1')
. (Join-Path $PSScriptRoot 'release/release_reuse_native.ps1')

function Assert-NativeReuseRejected {
    param([scriptblock]$Action, [string]$Reason)
    $rejectionObserved = $false
    try { & $Action | Out-Null } catch { $rejectionObserved = $true }
    if (-not $rejectionObserved) { throw "Native reuse admitted $Reason" }
}

Assert-AmeNativeReuseInputs @('tool/acceptance_windows_msix_preview.ps1', 'docs/acceptance/store-msix.md')
Assert-AmeNativeReuseInputs @('tool/release_prepare_update_engine.ps1', '.github/workflows/release_package_windows.yml')
foreach ($changed in @(
    '.github/workflows/release_native_arm64.yml', 'tool/quality_windows_preview.ps1',
    'tool/quality_common.ps1', 'tool/release/release_msvc_runtime.ps1',
    'tool/release_verify_windows_candidate.ps1', 'tool/release/release_installer_source.ps1',
    'rust/src/adapters/classification_runtime/distribution.arm64.json', 'rust/Cargo.lock',
    'windows/CMakeLists.txt', '.gitattributes', 'tool/unknown_dependency.ps1'
)) {
    Assert-NativeReuseRejected { Assert-AmeNativeReuseInputs @($changed) } "changed build input $changed"
}

$nativeFixture = @{
    Run = [pscustomobject]@{
        id = 42; head_sha = 'a' * 40; head_branch = 'codex/native'; event = 'workflow_dispatch'
        path = '.github/workflows/release_candidate_windows.yml'; status = 'completed'; conclusion = 'failure'
        repository = @{ full_name = 'fixture/ame' }; head_repository = @{ full_name = 'fixture/ame' }
    }
    Artifact = [pscustomobject]@{
        id = 101; name = 'Cedarflake-Ame-v0.1.0-beta.1-arm64-unsigned-42-1'; expired = $false
        size_in_bytes = 200; digest = 'sha256:' + ('b' * 64)
        workflow_run = @{ id = 42; head_sha = 'a' * 40 }
    }
    Job = [pscustomobject]@{
        name = 'ARM64 Candidate Gate / Native ARM64 build and runtime'; status = 'completed'
        conclusion = 'success'; head_sha = 'a' * 40; run_id = 42; run_attempt = 1
    }
}
function Read-AmeReleaseApiPages {
    param([string]$Endpoint, [string]$Collection)
    if ($Endpoint -cne 'repos/fixture/ame/actions/runs/42/attempts/1/jobs' -or $Collection -cne 'jobs') {
        throw 'Unexpected native provenance request'
    }
    return @($nativeFixture.Job)
}
$request = @{
    Run = $nativeFixture.Run; Artifacts = @($nativeFixture.Artifact); Repository = 'fixture/ame'
    Branch = 'codex/native'; RunId = '42'; Tag = 'v0.1.0-beta.1'; BuildOnly = $true
}
$nativeFixture.Run.path = '.github/workflows/release_maintenance_windows.yml'
Assert-NativeReuseRejected { Select-AmeNativeReuseCandidate @request } 'an unrelated native job'
$nativeJob = $nativeFixture.Job.name
$nativeFixture.Job.name = "Maintenance / $nativeJob"
if ((Select-AmeNativeReuseCandidate @request).artifactId -ne 101) { throw 'Native maintenance candidate was lost' }
$nativeFixture.Run.path = '.github/workflows/release_candidate_windows.yml'
$nativeFixture.Job.name = $nativeJob
$selected = Select-AmeNativeReuseCandidate @request
if ($selected.artifactId -ne 101 -or $selected.runId -cne '42' -or $selected.attempt -ne 1 -or
    $selected.digest -cne $nativeFixture.Artifact.digest) {
    throw 'A successful native job was lost because later packaging failed'
}
foreach ($case in @(
    @{ Object = $request; Field = 'BuildOnly'; Value = $false; Reason = 'publication authority' },
    @{ Object = $request; Field = 'Branch'; Value = 'main'; Reason = 'another branch' },
    @{ Object = $request; Field = 'Repository'; Value = 'another/ame'; Reason = 'another repository' },
    @{ Object = $request; Field = 'RunId'; Value = '43'; Reason = 'another run' },
    @{ Object = $request; Field = 'Tag'; Value = 'v0.1.0-beta.2'; Reason = 'another tag' },
    @{ Object = $nativeFixture.Run; Field = 'event'; Value = 'pull_request'; Reason = 'a PR producer' },
    @{ Object = $nativeFixture.Run; Field = 'path'; Value = '.github/workflows/quality_ci.yml'; Reason = 'another workflow' },
    @{ Object = $nativeFixture.Run; Field = 'status'; Value = 'in_progress'; Reason = 'an unfinished run' },
    @{ Object = $nativeFixture.Artifact; Field = 'expired'; Value = $true; Reason = 'an expired artifact' },
    @{ Object = $nativeFixture.Artifact; Field = 'digest'; Value = ''; Reason = 'an artifact without a digest' },
    @{ Object = $nativeFixture.Job; Field = 'conclusion'; Value = 'failure'; Reason = 'a failed native job' },
    @{ Object = $nativeFixture.Job; Field = 'name'; Value = 'Windows Candidate Gate / Windows Gate'; Reason = 'an x64 gate' },
    @{ Object = $nativeFixture.Job; Field = 'head_sha'; Value = 'c' * 40; Reason = 'another job commit' },
    @{ Object = $nativeFixture.Job; Field = 'run_attempt'; Value = 2; Reason = 'another job attempt' },
    @{ Object = $nativeFixture.Artifact.workflow_run; Field = 'head_sha'; Value = 'c' * 40; Reason = 'another artifact commit' },
    @{ Object = $nativeFixture.Run.head_repository; Field = 'full_name'; Value = 'fork/ame'; Reason = 'a fork producer' }
)) {
    $prior = $case.Object.($case.Field)
    $case.Object.($case.Field) = $case.Value
    Assert-NativeReuseRejected { Select-AmeNativeReuseCandidate @request } $case.Reason
    $case.Object.($case.Field) = $prior
}
$request.Artifacts = @($nativeFixture.Artifact, $nativeFixture.Artifact)
Assert-NativeReuseRejected { Select-AmeNativeReuseCandidate @request } 'duplicate candidate identities'
$request.Artifacts = @($nativeFixture.Artifact)

Invoke-AmeAcceptanceScratch -Name 'native-reuse-transport' -Action {
    param($scratch)
    $nativeFixture.Archive = Join-Path $scratch 'candidate.zip'
    $nativeManifest = [ordered]@{
        format = 'cedarflake-ame-unsigned-v1'; tag = 'v0.1.0-beta.1'; sourceCommit = 'd' * 40
    }
    $archive = [IO.Compression.ZipFile]::Open($nativeFixture.Archive, [IO.Compression.ZipArchiveMode]::Create)
    try {
        $writer = [IO.StreamWriter]::new($archive.CreateEntry('manifest.json').Open())
        try { $writer.Write(($nativeManifest | ConvertTo-Json)) } finally { $writer.Dispose() }
    } finally { $archive.Dispose() }
    function Invoke-WebRequest {
        param($Uri, $Headers, $OutFile, $TimeoutSec)
        if ($Uri -cne 'https://api.github.com/repos/fixture/ame/actions/artifacts/101/zip') { throw 'Unexpected native artifact transport' }
        Copy-Item -LiteralPath $nativeFixture.Archive -Destination $OutFile
    }
    $selected.digest = 'sha256:' + (Get-FileHash -LiteralPath $nativeFixture.Archive -Algorithm SHA256).Hash.ToLowerInvariant()
    $destination = Join-Path $scratch 'valid'
    Expand-AmeReleaseReuseArtifact 'fixture/ame' $selected $destination
    $hash = Get-AmeNativeReuseManifestHash $destination 'v0.1.0-beta.1' ('d' * 40)
    if ($hash -cne (Get-FileHash -LiteralPath (Join-Path $destination 'manifest.json') -Algorithm SHA256).Hash.ToLowerInvariant()) {
        throw 'The packaging manifest was not bound to the admitted bytes'
    }
    Assert-NativeReuseRejected { Get-AmeNativeReuseManifestHash $destination 'v0.1.0-beta.2' ('d' * 40) } 'another manifest tag'
    Assert-NativeReuseRejected { Get-AmeNativeReuseManifestHash $destination 'v0.1.0-beta.1' ('e' * 40) } 'another manifest source'
    $nativeManifest.format = 'cedarflake-ame-signed-v1'
    $nativeManifest | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $destination 'manifest.json') -Encoding utf8
    Assert-NativeReuseRejected { Get-AmeNativeReuseManifestHash $destination 'v0.1.0-beta.1' ('d' * 40) } 'a different candidate channel'
    $selected.digest = 'sha256:' + ('0' * 64)
    $rejected = Join-Path $scratch 'changed'
    Assert-NativeReuseRejected { Expand-AmeReleaseReuseArtifact 'fixture/ame' $selected $rejected } 'changed artifact bytes'
    if (Test-Path -LiteralPath $rejected) { throw 'A digest mismatch extracted untrusted candidate bytes' }
}
Write-Host 'Native build-only reuse provenance, unchanged-input and artifact-boundary fixtures passed'
