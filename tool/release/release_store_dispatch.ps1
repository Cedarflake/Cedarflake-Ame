$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'release_store_artifacts.ps1')

function Select-AmeStoreArtifact {
    param([object]$Run, [object[]]$Artifacts, [string]$Repository,
        [ValidateSet('x64', 'arm64')][string]$Architecture,
        [switch]$Automatic)

    $name = if ($Architecture -ceq 'arm64') { 'store-msix-arm64' } else { 'store-msix' }
    $suffix = "-$($Run.id)-$($Run.run_attempt)"
    $selected = @($Artifacts | Where-Object {
        $_.name -ceq "$name-submit$suffix" -or (-not $Automatic -and $_.name -ceq "$name$suffix")
    })
    if ($selected.Count -ne 1) {
        throw "Expected one $Architecture MSIX from run $($Run.id), attempt $($Run.run_attempt)"
    }
    Assert-AmeStoreArtifactProducer $Run $selected[0] $Repository -Architecture $Architecture
    return [pscustomobject]@{ RunId = [string]$Run.id; ArtifactId = [string]$selected[0].id; Architecture = $Architecture }
}

function Resolve-AmeStoreInputs {
    param([string]$Repository, [string]$Operation, [string]$PackageRun, [string]$SubmissionId,
        [switch]$Automatic, [string]$TriggerCommit, [string]$TriggerAttempt)

    if ($Repository -cne 'Cedarflake/Cedarflake-Ame' -or
        $PackageRun -cnotmatch '\A[1-9][0-9]*(?:, *[1-9][0-9]*)?\z' -or
        $Operation -cnotmatch '\A(submit|status)(?:-(x64|arm64))?\z') {
        throw 'Expected a Store operation and a package run ID'
    }
    $action = $Matches[1]
    $architecture = if ($Matches.ContainsKey(2)) { $Matches[2] } else { 'all' }
    $runs = $PackageRun -split ', *'
    if (($architecture -cne 'all' -and $runs.Count -ne 1) -or
        ($action -ceq 'status' -and -not $SubmissionId) -or
        ($SubmissionId -and $SubmissionId -cnotmatch '\A[1-9][0-9]*\z')) {
        throw 'Check the package run IDs and provide a numeric submission ID for status or resume'
    }
    if ($Automatic -and ($Operation -cne 'submit' -or $SubmissionId -or $runs.Count -ne 1 -or
        $TriggerCommit -cnotmatch '\A[0-9a-f]{40}\z' -or $TriggerAttempt -cnotmatch '\A[1-9][0-9]*\z')) {
        throw 'Automatic submission requires the exact dual-architecture Windows run'
    }

    $endpoint = "repos/$Repository/actions/runs"
    $architectures = if ($architecture -ceq 'all') { 'x64', 'arm64' } else { $architecture }
    $packages = [ordered]@{}
    $run = $null
    foreach ($arch in $architectures) {
        $id = if ($arch -ceq 'arm64') { $runs[-1] } else { $runs[0] }
        if ($null -eq $run -or [string]$run.id -cne $id) {
            $run = Read-AmeReleaseApi "$endpoint/$id"
            if ([string]$run.id -cne $id -or [string]$run.run_attempt -cnotmatch '^[1-9][0-9]*$') {
                throw 'Invalid Store producer run or attempt'
            }
            if ($Automatic -and ($run.path -cne '.github/workflows/release_candidate_windows.yml' -or
                $run.display_title -cne 'Windows / github-and-store' -or
                $run.head_sha -cne $TriggerCommit -or [string]$run.run_attempt -cne $TriggerAttempt)) {
                throw 'Windows release does not match the requested Store submission'
            }
            $artifacts = @(Read-AmeReleaseApiPages "$endpoint/$id/artifacts" 'artifacts')
        }
        $packages[$arch] = Select-AmeStoreArtifact -Run $run -Artifacts $artifacts -Repository $Repository `
            -Architecture $arch -Automatic:$Automatic
    }
    return [pscustomobject]@{ Action = $action; Architecture = $architecture; Packages = $packages }
}
