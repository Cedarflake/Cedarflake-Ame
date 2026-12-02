[CmdletBinding(DefaultParameterSetName = "Local")]
param(
    [ValidateSet("all", "jpeg", "scan", "usn", "media", "publication")] [string]$Case = "all",
    [Parameter(Mandatory = $true, ParameterSetName = "Artifact")] [string]$SourceRoot,
    [Parameter(Mandatory = $true, ParameterSetName = "Artifact")] [ValidatePattern('^[0-9a-f]{40}$')] [string]$SourceCommit,
    [Parameter(Mandatory = $true, ParameterSetName = "Artifact")] [ValidatePattern('^[0-9a-f]{40}$')] [string]$ToolingCommit,
    [Parameter(Mandatory = $true, ParameterSetName = "Artifact")] [string]$ArtifactDirectory,
    [Parameter(Mandatory = $true, ParameterSetName = "Artifact")] [ValidatePattern('^[0-9a-fA-F]{64}$')] [string]$ManifestSha256
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "performance/performance_synthetic_build.ps1")
. (Join-Path $PSScriptRoot "performance/performance_synthetic_artifact.ps1")
if (-not (Test-AmeSyntheticPlatform -Platform ([Environment]::OSVersion.Platform) `
    -Architecture ([Runtime.InteropServices.RuntimeInformation]::OSArchitecture) -Is64BitProcess ([Environment]::Is64BitProcess))) {
    throw "Synthetic performance execution requires Windows x64; it does not replace Windows 11 client acceptance"
}
$repository = Get-AmeRepositoryRoot
if ($PSCmdlet.ParameterSetName -eq "Artifact") {
    $repository = [IO.Path]::GetFullPath($SourceRoot)
    Assert-AmeSyntheticSource -SourceRoot $repository -ToolingRoot (Get-AmeRepositoryRoot) `
        -SourceCommit $SourceCommit -ToolingCommit $ToolingCommit
}
$lock = Enter-AmeRepositoryToolLock
$directory = $null
$runFailure = $null
$summary = [ordered]@{ format = "ame-synthetic-performance-v1"; status = "running"; cases = @(); failure = $null }
try {
    $directory = New-AmeSyntheticEvidenceDirectory -RepositoryRoot (Get-AmeRepositoryRoot)
    Write-Host "Synthetic performance evidence: $directory"
    if ($PSCmdlet.ParameterSetName -eq "Artifact") {
        $artifact = Read-AmeSyntheticArtifact -Directory $ArtifactDirectory -SourceCommit $SourceCommit `
            -ToolingCommit $ToolingCommit -ManifestSha256 $ManifestSha256
        $executable = $artifact.Executable
        $summary.artifact = $artifact.Manifest
        $summary.manifestSha256 = $ManifestSha256
    } else {
        $build = Invoke-AmeSyntheticBuild -RepositoryRoot $repository -Directory $directory
        $summary.build = $build.Evidence
        $summary.buildMemoryScope = "cargo-primary-only-not-compiler-tree"
        $executable = $build.Executable
    }
    $summary.executableSha256 = (Get-FileHash -LiteralPath $executable -Algorithm SHA256).Hash
    $selected = @(Get-AmeSyntheticCases | Where-Object { $Case -eq "all" -or $_.Name -eq $Case })
    foreach ($workload in $selected) {
        $list = Invoke-AmeSyntheticOwnedProcess -Executable $executable -Arguments @(
            "--exact", $workload.Test, "--ignored", "--list"
        ) -RepositoryRoot $repository -Directory $directory -Name ($workload.Name + "-list") -Seconds 30 -MaximumBytes $workload.Bytes
        Assert-AmeSyntheticList -Output $list.StandardOutput -TestName $workload.Test
        $run = Invoke-AmeSyntheticOwnedProcess -Executable $executable -Arguments @(
            "--exact", $workload.Test, "--ignored", "--nocapture", "--test-threads=1"
        ) -RepositoryRoot $repository -Directory $directory -Name $workload.Name -Seconds $workload.Seconds -MaximumBytes $workload.Bytes
        Assert-AmeSyntheticResult -Output $run.Output -TestName $workload.Test
        $summary.cases += [ordered]@{ name = $workload.Name; test = $workload.Test; passed = 1; ignored = 0; resource = $run.Evidence }
        Write-Host $run.Output.TrimEnd()
    }
    if ($summary.cases.Count -ne $selected.Count) { throw "Synthetic workload coverage is incomplete" }
    $summary.status = "complete"
} catch {
    $runFailure = $_
    $summary.status = "failed"
    $summary.failure = $_.Exception.Message
    throw
} finally {
    try {
        if ($null -ne $directory -and (Test-Path -LiteralPath $directory -PathType Container)) {
            [IO.File]::WriteAllText((Join-Path $directory "summary.json"), ($summary | ConvertTo-Json -Depth 8), [Text.UTF8Encoding]::new($false))
        }
    } catch {
        if ($null -eq $runFailure) { throw }
        Write-Warning -Message ("Synthetic summary persistence failed after the workload failure: " + $_.Exception.Message) -WarningAction Continue
    } finally { Exit-AmeRepositoryToolLock -Mutex $lock }
}
