param(
    [Parameter(Mandatory = $true)] [string]$SourceRoot,
    [Parameter(Mandatory = $true)] [ValidatePattern('^[0-9a-f]{40}$')] [string]$SourceCommit,
    [Parameter(Mandatory = $true)] [ValidatePattern('^[0-9a-f]{40}$')] [string]$ToolingCommit,
    [Parameter(Mandatory = $true)] [string]$ArtifactDirectory,
    [ValidateRange(1, 2)] [int]$BuildJobs = 1
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "performance/performance_synthetic_build.ps1")
. (Join-Path $PSScriptRoot "performance/performance_synthetic_artifact.ps1")
if (-not (Test-AmeSyntheticPlatform -Platform ([Environment]::OSVersion.Platform) `
    -Architecture ([Runtime.InteropServices.RuntimeInformation]::OSArchitecture) -Is64BitProcess ([Environment]::Is64BitProcess))) {
    throw "Synthetic compilation requires Windows x64"
}
$repository = [IO.Path]::GetFullPath($SourceRoot)
Assert-AmeSyntheticSource -SourceRoot $repository -ToolingRoot (Get-AmeRepositoryRoot) `
    -SourceCommit $SourceCommit -ToolingCommit $ToolingCommit
$lock = Enter-AmeRepositoryToolLock
$directory = $null
$runFailure = $null
$summary = [ordered]@{
    format = "ame-synthetic-build-v1"; status = "running"
    sourceCommit = $SourceCommit; toolingCommit = $ToolingCommit; buildJobs = $BuildJobs
    buildMemoryScope = "cargo-primary-only-not-compiler-tree"; failure = $null
}
try {
    $directory = New-AmeSyntheticEvidenceDirectory -RepositoryRoot (Get-AmeRepositoryRoot)
    $build = Invoke-AmeSyntheticBuild -RepositoryRoot $repository -Directory $directory -Jobs $BuildJobs
    $summary.build = $build.Evidence
    $artifact = New-AmeSyntheticArtifact -Executable $build.Executable -Directory $ArtifactDirectory `
        -SourceCommit $SourceCommit -ToolingCommit $ToolingCommit -BuildJobs $BuildJobs
    $summary.manifestSha256 = $artifact.ManifestSha256
    $summary.status = "complete"
    if ($env:GITHUB_OUTPUT) {
        "manifest_sha256=$($artifact.ManifestSha256)" >> $env:GITHUB_OUTPUT
        "source_commit=$SourceCommit" >> $env:GITHUB_OUTPUT
        "tooling_commit=$ToolingCommit" >> $env:GITHUB_OUTPUT
    }
} catch {
    $runFailure = $_
    $summary.status = "failed"
    $summary.failure = $_.Exception.Message
    throw
} finally {
    try {
        if ($null -ne $directory) {
            [IO.File]::WriteAllText((Join-Path $directory "summary.json"), ($summary | ConvertTo-Json -Depth 8), [Text.UTF8Encoding]::new($false))
        }
    } catch {
        if ($null -eq $runFailure) { throw }
        Write-Warning -Message ("Synthetic build summary persistence failed after compilation failure: " + $_.Exception.Message) -WarningAction Continue
    } finally { Exit-AmeRepositoryToolLock -Mutex $lock }
}
