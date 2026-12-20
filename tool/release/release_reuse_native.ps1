$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'release_reuse_policy.ps1')
. (Join-Path $PSScriptRoot 'release_reuse_github.ps1')

function Assert-AmeNativeReuseInputs {
    param([string[]]$ChangedPaths)

    # Application sources and all native build/verification dependencies stay unchanged.
    $packagingOnly = @(
        '.github/workflows/release_candidate_windows.yml',
        '.github/workflows/release_maintenance_windows.yml',
        '.github/workflows/release_package_windows.yml',
        'tool/release_package_portable_windows.ps1',
        'tool/release_package_installer_windows.ps1',
        'tool/release_package_msix_windows.ps1',
        'tool/release_prepare_update_engine.ps1',
        'tool/acceptance_windows_msix_preview.ps1',
        'tool/release/release_reuse_policy.ps1',
        'tool/release/release_reuse_native.ps1',
        'tool/release_reuse_native_prepare.ps1',
        'tool/release_test_reuse.ps1',
        'tool/release_test_reuse_native.ps1'
    )
    foreach ($path in $ChangedPaths) {
        if ($path -cmatch '^(docs/.*\.md|[^/]+\.md)$' -or $path -cin $packagingOnly) { continue }
        throw "ARM64 candidate reuse requires unchanged native inputs: $path"
    }
}

function Select-AmeNativeReuseCandidate {
    param([object]$Run, [object[]]$Artifacts, [string]$Repository, [string]$Branch,
        [string]$RunId, [string]$Tag, [bool]$BuildOnly)

    if (-not $BuildOnly -or [string]::IsNullOrWhiteSpace($Branch) -or
        $RunId -cnotmatch '^[1-9][0-9]*$' -or [string]$Run.id -cne $RunId -or
        $Run.repository.full_name -cne $Repository -or $Run.head_repository.full_name -cne $Repository -or
        $Run.head_branch -cne $Branch -or $Run.event -cne 'workflow_dispatch' -or
        $Run.path -cnotin @('.github/workflows/release_candidate_windows.yml', '.github/workflows/release_maintenance_windows.yml') -or
        $Run.status -cne 'completed' -or $Run.conclusion -cnotin @('success', 'failure') -or
        $Run.head_sha -cnotmatch '^[0-9a-f]{40}$') {
        throw 'ARM64 build-only reuse requires a completed same-repository, same-branch native source'
    }
    $candidates = @()
    $pattern = '^Cedarflake-Ame-' + [regex]::Escape($Tag) + '-arm64-unsigned-' + $RunId + '-([1-9][0-9]*)$'
    foreach ($artifact in $Artifacts) {
        if ($artifact.expired -or $artifact.name -cnotmatch $pattern) { continue }
        $attempt = [int]$Matches[1]
        Assert-AmeReleaseArtifact $artifact $Run
        $candidates += [pscustomobject]@{
            runId = $RunId; artifactId = $artifact.id; artifactName = $artifact.name
            digest = $artifact.digest; attempt = $attempt; workflowCommit = $Run.head_sha
        }
    }
    foreach ($candidate in ($candidates | Sort-Object attempt -Descending)) {
        if (@($candidates | Where-Object attempt -EQ $candidate.attempt).Count -ne 1) {
            throw 'ARM64 candidate artifact identity is ambiguous'
        }
        $jobs = @(Read-AmeReleaseApiPages "repos/$Repository/actions/runs/$RunId/attempts/$($candidate.attempt)/jobs" 'jobs')
        $jobName = 'ARM64 Candidate Gate / Native ARM64 build and runtime'
        if ($Run.path -ceq '.github/workflows/release_maintenance_windows.yml') { $jobName = "Maintenance / $jobName" }
        $native = @($jobs | Where-Object name -CEQ $jobName)
        if ($native.Count -eq 1 -and $native[0].status -ceq 'completed' -and
            $native[0].conclusion -ceq 'success' -and $native[0].head_sha -ceq $Run.head_sha -and
            [string]$native[0].run_id -ceq $RunId -and $native[0].run_attempt -eq $candidate.attempt) {
            return $candidate
        }
    }
    throw 'Requested run has no immutable ARM64 candidate from a successful native job'
}

function Get-AmeNativeReuseManifestHash {
    param([string]$Directory, [string]$Tag, [string]$SourceCommit)

    $path = Join-Path $Directory 'manifest.json'
    if ((Get-Item -LiteralPath $path).Length -gt 4MB) { throw 'Native candidate manifest exceeds its bound' }
    $manifest = Get-Content -LiteralPath $path -Raw -Encoding utf8 | ConvertFrom-Json
    if ($SourceCommit -cnotmatch '^[0-9a-f]{40}$' -or
        $manifest.format -cne 'cedarflake-ame-unsigned-v1' -or $manifest.tag -cne $Tag -or
        $manifest.sourceCommit -cne $SourceCommit) { throw 'Reused ARM64 candidate tag or source differs' }
    return (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
}
