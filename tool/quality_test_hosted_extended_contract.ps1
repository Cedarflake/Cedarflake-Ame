$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "quality_common.ps1")

function Get-AmeHostedJobSource {
    param([string]$Source, [string]$Job)

    $matches = [regex]::Matches(
        $Source, '(?ms)^  ' + [regex]::Escape($Job) + ':\r?\n.*?(?=^  [a-z_]+:|\z)'
    )
    if ($matches.Count -ne 1) {
        throw "Hosted job must occur exactly once: $Job"
    }
    return $matches[0].Value
}

function Assert-AmeHostedExtendedContract {
    param([string]$Gate, [string]$Synthetic)

    foreach ($entry in @(
        @{ Job = "quality_synthetic_windows"; Workflow = "quality_gate_synthetic_windows.yml"; Condition = "inputs.gate_mode == 'daily' && inputs.extended" },
        @{ Job = "quality_unsigned_windows"; Workflow = "quality_gate_unsigned_windows.yml"; Condition = "inputs.gate_mode == 'daily'" }
    )) {
        $source = Get-AmeHostedJobSource $Gate $entry.Job
        foreach ($required in @(
            "    if: $($entry.Condition)",
            "    uses: ./.github/workflows/$($entry.Workflow)",
            '      checkout_ref: ${{ inputs.checkout_ref || github.sha }}'
        )) {
            if (-not $source.Contains($required)) {
                throw "Required hosted wiring is missing from $($entry.Job)"
            }
        }
    }
    $releaseDaily = Get-AmeHostedJobSource $Gate "release_daily_components"
    foreach ($required in @(
        "    needs: release_unsigned_windows",
        "    if: inputs.gate_mode == 'release'",
        "    uses: ./.github/workflows/quality_gate_daily_windows.yml",
        '      checkout_ref: ${{ needs.release_unsigned_windows.outputs.source_commit }}'
    )) {
        if (-not $releaseDaily.Contains($required)) {
            throw "Release Daily must cover the candidate's immutable source through existing components"
        }
    }
    $releaseSynthetic = Get-AmeHostedJobSource $Gate "release_synthetic_windows"
    if (-not $releaseSynthetic.Contains('checkout_ref: ${{ needs.release_unsigned_windows.outputs.source_commit }}') -or
        -not $releaseSynthetic.Contains('tooling_ref: ${{ inputs.trusted_workflow_commit }}') -or
        -not $releaseSynthetic.Contains('uses: ./.github/workflows/quality_gate_synthetic_windows.yml')) {
        throw "Release workloads must cover the candidate's immutable source"
    }
    foreach ($job in @("release_verify_windows", "release_verify_unsigned_windows")) {
        $verifier = Get-AmeHostedJobSource $Gate $job
        if (-not $verifier.Contains("./tool/release_verify_windows.ps1") -or
            $verifier -match 'quality_verify_daily\.ps1|release_verify_candidate\.ps1|performance_run_synthetic\.ps1') {
            throw "Candidate verification must retain runtime checks without duplicate regression or benchmarks"
        }
    }
    $aggregate = Get-AmeHostedJobSource $Gate "quality_windows"
    foreach ($job in @(
        "documentation", "daily_components", "quality_synthetic_windows", "quality_unsigned_windows",
        "release_daily_components", "release_synthetic_windows", "release_verify_windows", "release_verify_unsigned_windows"
    )) {
        if ($aggregate -notmatch ('(?m)^      - ' + $job + '\r?$')) {
            throw "The aggregate gate does not depend on $job"
        }
        if (-not $aggregate.Contains(('${{ needs.' + $job + '.result }}'))) {
            throw "The aggregate gate does not consume $job"
        }
    }
    if (-not $aggregate.Contains("    if: always()")) {
        throw "The aggregate gate must run after an unsuccessful dependency"
    }
    $unsignedVerifier = Get-AmeHostedJobSource $Gate "release_verify_unsigned_windows"
    foreach ($output in @(
        '      unsigned_bundle_artifact: ${{ steps.verified_artifact.outputs.name }}',
        '      source_commit: ${{ steps.verified_artifact.outputs.source_commit }}'
    )) {
        if (-not $unsignedVerifier.Contains($output)) {
            throw "Unsigned verification must expose evaluated artifact and source outputs"
        }
    }
    $cases = @([regex]::Matches($Synthetic, '(?m)^          - case: ([a-z]+)\r?$') |
        ForEach-Object { $_.Groups[1].Value } | Sort-Object)
    if (($cases -join ",") -cne "jpeg,media,publication,scan,usn") {
        throw "Hosted synthetic coverage must contain exactly jpeg, media, publication, scan, and usn"
    }
    $build = Get-AmeHostedJobSource $Synthetic "build"
    foreach ($required in @(
        "    timeout-minutes: 45", "./tool/performance_build_synthetic.ps1", "-BuildJobs 2",
        'ref: ${{ inputs.tooling_ref || github.sha }}',
        'ref: ${{ inputs.checkout_ref || github.sha }}',
        'manifest_sha256: ${{ steps.build.outputs.manifest_sha256 }}'
    )) {
        if (-not $build.Contains($required)) { throw "Synthetic compilation admission is incomplete" }
    }
    $workload = Get-AmeHostedJobSource $Synthetic "synthetic"
    foreach ($required in @(
        "    needs: build", "    timeout-minutes: 20",
        'name: ${{ needs.build.outputs.artifact_name }}',
        'ref: ${{ needs.build.outputs.source_commit }}',
        'ref: ${{ needs.build.outputs.tooling_commit }}',
        'AME_MANIFEST_SHA256: ${{ needs.build.outputs.manifest_sha256 }}',
        '-ManifestSha256 $env:AME_MANIFEST_SHA256', '-ArtifactDirectory'
    )) {
        if (-not $workload.Contains($required)) { throw "Synthetic workloads must consume the bound build artifact" }
    }
    if ($workload.Contains("performance_build_synthetic.ps1")) {
        throw "Synthetic workload workers cannot compile the shared executable again"
    }
    foreach ($required in @(
        "      fail-fast: false", "  contents: read",
        './tool/performance_run_synthetic.ps1 -Case $env:AME_SYNTHETIC_CASE',
        "        if: always()", "          if-no-files-found: error"
    )) {
        if (-not $Synthetic.Contains($required)) {
            throw "Synthetic workload admission or evidence contract is missing: $required"
        }
    }
    if ($Synthetic -match 'continue-on-error:|secrets:|pull_request_target:|contents: write') {
        throw "Synthetic verification cannot ignore failures or obtain privileged authority"
    }
    return $aggregate
}

$repositoryRoot = Get-AmeRepositoryRoot
$gate = Get-Content -LiteralPath (Join-Path $repositoryRoot `
    ".github/workflows/quality_gate_windows.yml") -Raw -Encoding UTF8
$synthetic = Get-Content -LiteralPath (Join-Path $repositoryRoot `
    ".github/workflows/quality_gate_synthetic_windows.yml") -Raw -Encoding UTF8
$aggregate = Assert-AmeHostedExtendedContract $gate $synthetic
foreach ($mutation in @(
    @{ Gate = $gate.Replace("      - quality_synthetic_windows", ""); Synthetic = $synthetic },
    @{ Gate = $gate.Replace("      - quality_unsigned_windows", ""); Synthetic = $synthetic },
    @{ Gate = $gate.Replace("      - release_verify_unsigned_windows", ""); Synthetic = $synthetic },
    @{ Gate = $gate.Replace("      - release_daily_components", ""); Synthetic = $synthetic },
    @{
        Gate = $gate.Replace(
            'checkout_ref: ${{ needs.release_unsigned_windows.outputs.source_commit }}',
            'checkout_ref: ${{ github.sha }}'
        )
        Synthetic = $synthetic
    },
    @{
        Gate = $gate.Replace(
            'unsigned_bundle_artifact: ${{ steps.verified_artifact.outputs.name }}',
            'unsigned_bundle_artifact: __DOLLAR__{{ steps.verified_artifact.outputs.name }}'
        )
        Synthetic = $synthetic
    },
    @{
        Gate = $gate.Replace(
            'source_commit: ${{ steps.verified_artifact.outputs.source_commit }}',
            'source_commit: __DOLLAR__{{ steps.verified_artifact.outputs.source_commit }}'
        )
        Synthetic = $synthetic
    },
    @{ Gate = $gate; Synthetic = $synthetic.Replace("          - case: usn", "          - case: skipped") },
    @{ Gate = $gate; Synthetic = $synthetic.Replace("          - case: media", "          - case: skipped") },
    @{ Gate = $gate; Synthetic = $synthetic.Replace("          - case: media", "          - case: jpeg") },
    @{ Gate = $gate; Synthetic = $synthetic.Replace("          - case: publication", "          - case: skipped") },
    @{ Gate = $gate; Synthetic = $synthetic.Replace("          - case: publication", "          - case: jpeg") },
    @{ Gate = $gate; Synthetic = $synthetic.Replace("      fail-fast: false", "      fail-fast: true") },
    @{ Gate = $gate; Synthetic = $synthetic.Replace("    needs: build", "") },
    @{ Gate = $gate; Synthetic = $synthetic.Replace('-ManifestSha256 $env:AME_MANIFEST_SHA256', '') },
    @{ Gate = $gate; Synthetic = $synthetic.Replace('ref: ${{ needs.build.outputs.source_commit }}', 'ref: main') },
    @{ Gate = $gate; Synthetic = $synthetic.Replace('name: ${{ needs.build.outputs.artifact_name }}', 'name: unrelated') },
    @{ Gate = $gate.Replace('tooling_ref: ${{ inputs.trusted_workflow_commit }}', 'tooling_ref: main'); Synthetic = $synthetic },
    @{ Gate = $gate; Synthetic = $synthetic + "`ncontinue-on-error: true`n" }
)) {
    $rejected = $false
    try { Assert-AmeHostedExtendedContract $mutation.Gate $mutation.Synthetic | Out-Null }
    catch { $rejected = $true }
    if (-not $rejected) { throw "Hosted coverage guard accepted a representative violation" }
}

$inline = [regex]::Match($aggregate, '(?ms)^        run: \|\r?\n(?<script>.*)\z')
if (-not $inline.Success -or $inline.Groups["script"].Value -match '\bexit\b') {
    throw "The aggregate must expose one returning inline result check"
}
$verify = [scriptblock]::Create(
    [regex]::Replace($inline.Groups["script"].Value, '(?m)^          ', '')
)
$resultNames = @("AME_DAILY_RESULT", "AME_SYNTHETIC_RESULT", "AME_UNSIGNED_RESULT")
$environmentNames = $resultNames + @(
    "AME_GATE_MODE", "AME_RELEASE_RESULT", "AME_RELEASE_UNSIGNED_RESULT", "AME_RELEASE_SIGNING_MODE",
    "AME_RELEASE_DAILY_RESULT", "AME_RELEASE_SYNTHETIC_RESULT", "AME_EXTENDED", "AME_DOCUMENTATION_RESULT"
)
$saved = @{}
foreach ($name in $environmentNames) { $saved[$name] = [Environment]::GetEnvironmentVariable($name) }
try {
    $env:AME_GATE_MODE = "documentation"
    $env:AME_DOCUMENTATION_RESULT = "success"
    & $verify
    foreach ($failure in @("failure", "cancelled", "skipped", "")) {
        $env:AME_DOCUMENTATION_RESULT = $failure
        $rejected = $false
        try { & $verify } catch { $rejected = $true }
        if (-not $rejected) { throw "Documentation checks accepted $failure" }
    }
    foreach ($name in $resultNames) { [Environment]::SetEnvironmentVariable($name, "success") }
    $env:AME_GATE_MODE = "daily"
    $env:AME_EXTENDED = "true"
    $env:AME_RELEASE_RESULT = "skipped"
    $env:AME_RELEASE_DAILY_RESULT = "skipped"
    & $verify
    foreach ($name in $resultNames) {
        foreach ($failure in @("failure", "cancelled", "skipped", "")) {
            [Environment]::SetEnvironmentVariable($name, $failure)
            $rejected = $false
            try { & $verify } catch { $rejected = $true }
            if (-not $rejected) { throw "Aggregate accepted $name=$failure" }
        }
        [Environment]::SetEnvironmentVariable($name, "success")
    }
    $env:AME_EXTENDED = "false"
    $env:AME_SYNTHETIC_RESULT = "skipped"
    & $verify
    $env:AME_GATE_MODE = "quick"
    $env:AME_UNSIGNED_RESULT = "skipped"
    & $verify
    foreach ($failure in @("failure", "cancelled", "skipped", "")) {
        $env:AME_DAILY_RESULT = $failure
        $rejected = $false
        try { & $verify } catch { $rejected = $true }
        if (-not $rejected) { throw "Quick checks accepted $failure" }
    }
    $env:AME_GATE_MODE = "release"
    foreach ($name in $resultNames) { [Environment]::SetEnvironmentVariable($name, "skipped") }
    foreach ($mode in @("signed", "unsigned")) {
        $env:AME_RELEASE_SIGNING_MODE = $mode
        $resultName = if ($mode -eq "signed") { "AME_RELEASE_RESULT" } else { "AME_RELEASE_UNSIGNED_RESULT" }
        $env:AME_RELEASE_RESULT = "skipped"
        $env:AME_RELEASE_UNSIGNED_RESULT = "skipped"
        $env:AME_RELEASE_DAILY_RESULT = "success"
        $env:AME_RELEASE_SYNTHETIC_RESULT = "success"
        [Environment]::SetEnvironmentVariable($resultName, "success")
        & $verify
        foreach ($requiredResult in @($resultName, "AME_RELEASE_DAILY_RESULT", "AME_RELEASE_SYNTHETIC_RESULT")) {
            foreach ($failure in @("failure", "cancelled", "skipped", "")) {
                [Environment]::SetEnvironmentVariable($requiredResult, $failure)
                $rejected = $false
                try { & $verify } catch { $rejected = $true }
                if (-not $rejected) { throw "Aggregate accepted $mode $requiredResult=$failure" }
            }
            [Environment]::SetEnvironmentVariable($requiredResult, "success")
        }
    }
    $env:AME_RELEASE_SIGNING_MODE = "invalid"
    $env:AME_RELEASE_UNSIGNED_RESULT = "success"
    $rejected = $false
    try { & $verify } catch { $rejected = $true }
    if (-not $rejected) { throw "Aggregate accepted an unsupported release channel" }
    $env:AME_GATE_MODE = "unsupported"
    $rejected = $false
    try { & $verify } catch { $rejected = $true }
    if (-not $rejected) { throw "Aggregate accepted an unknown mode" }
} finally {
    foreach ($name in $environmentNames) {
        if ($null -eq $saved[$name]) {
            [Environment]::SetEnvironmentVariable($name, [NullString]::Value)
        } else {
            [Environment]::SetEnvironmentVariable($name, [string]$saved[$name])
        }
    }
}
Write-Output "Hosted extended coverage and failure propagation verified"
