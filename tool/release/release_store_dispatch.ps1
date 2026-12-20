$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'release_store_artifacts.ps1')

function Select-AmeStoreArtifact {
    param([object]$Run, [object[]]$Artifacts, [string]$Repository,
        [ValidateSet('Candidate', 'Msix')][string]$Kind,
        [ValidateSet('x64', 'arm64')][string]$Architecture,
        [switch]$Automatic)

    $suffix = "-$($Run.id)-$($Run.run_attempt)"
    $selected = @(foreach ($artifact in $Artifacts) {
        if (-not $artifact.name.EndsWith($suffix, [StringComparison]::Ordinal)) { continue }
        $base = $artifact.name.Substring(0, $artifact.name.Length - $suffix.Length)
        $tag = ''
        if ($Kind -ceq 'Candidate') {
            $arm = $base.EndsWith('-arm64-unsigned', [StringComparison]::Ordinal)
            if ($arm -ne ($Architecture -ceq 'arm64')) { continue }
            $ending = if ($arm) { '-arm64-unsigned' } else { '-unsigned' }
            if ($base -cnotmatch "^Cedarflake-Ame-(v[0-9]+\.[0-9]+\.[0-9]+(?:-[0-9A-Za-z.-]+)?)$ending$") { continue }
            $tag = $Matches[1]
        } else {
            $name = if ($Architecture -ceq 'arm64') { 'store-msix-arm64' } else { 'store-msix' }
            if ($base -cne "$name-submit" -and ($Automatic -or $base -cne $name)) { continue }
        }
        Assert-AmeStoreArtifactProducer $Run $artifact $Repository $Kind $tag -Architecture $Architecture
        [pscustomobject]@{ RunId = [string]$Run.id; ArtifactId = [string]$artifact.id; Tag = $tag; Architecture = $Architecture }
    })
    if ($selected.Count -ne 1) {
        throw "Expected one $Architecture $Kind from run $($Run.id), attempt $($Run.run_attempt)"
    }
    return $selected[0]
}

function Resolve-AmeStoreInputs {
    param([string]$Repository, [string]$Operation, [string]$PackageRun, [string]$SubmissionId,
        [switch]$Automatic, [string]$TriggerCommit, [string]$TriggerAttempt)

    if ($Repository -cne 'Cedarflake/Cedarflake-Ame' -or
        $PackageRun -cnotmatch '\A[1-9][0-9]*(?:, *[1-9][0-9]*)?\z' -or
        $Operation -cnotmatch '\A(prepare|submit|status)(?:-(x64|arm64))?\z') {
        throw 'Expected a Store operation and a package run ID'
    }
    $action = $Matches[1]
    $architecture = if ($Matches.ContainsKey(2)) { $Matches[2] } else { 'all' }
    $runs = $PackageRun -split ', *'
    $kind = if ($action -ceq 'prepare') { 'Candidate' } else { 'Msix' }
    if (($architecture -cne 'all' -and $runs.Count -ne 1) -or
        ($action -ceq 'prepare' -and ($architecture -ceq 'all' -or $SubmissionId)) -or
        ($action -ceq 'status' -and -not $SubmissionId) -or
        ($SubmissionId -and $SubmissionId -cnotmatch '\A[1-9][0-9]*\z')) {
        throw 'Prepare one architecture at a time and provide a numeric submission ID only for status or resume'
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
                $run.display_title -cnotin @('Windows / github-and-store', 'Windows / store') -or
                $run.head_sha -cne $TriggerCommit -or [string]$run.run_attempt -cne $TriggerAttempt)) {
                throw 'Windows release does not match the requested Store submission'
            }
            $artifacts = @(Read-AmeReleaseApiPages "$endpoint/$id/artifacts" 'artifacts')
        }
        $packages[$arch] = Select-AmeStoreArtifact -Run $run -Artifacts $artifacts -Repository $Repository `
            -Kind $kind -Architecture $arch -Automatic:$Automatic
    }
    return [pscustomobject]@{ Action = $action; Architecture = $architecture; Packages = $packages }
}
