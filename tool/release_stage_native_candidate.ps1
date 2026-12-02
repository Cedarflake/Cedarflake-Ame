[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$BundlePath,
    [Parameter(Mandatory)][string]$EvidencePath,
    [Parameter(Mandatory)][string]$CandidateRoot,
    [Parameter(Mandatory)][string]$Tag,
    [Parameter(Mandatory)][string]$SourceCommit,
    [Parameter(Mandatory)][ValidateSet('x64', 'arm64')][string]$Architecture
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'release/release_installer_source.ps1')
$source = Get-AmeInstallerSource -BundlePath $BundlePath -UnsignedEvidencePath $EvidencePath -Architecture $Architecture
if ($source.SourceCommit -cne $SourceCommit -or $source.DirtyWorktree -ne $false) {
    throw 'Native candidate must come from the clean, verified release source'
}
$root = [IO.Path]::GetFullPath($CandidateRoot)
$build = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../build')) + [IO.Path]::DirectorySeparatorChar
if (-not $root.StartsWith($build, [StringComparison]::OrdinalIgnoreCase) -or (Test-Path -LiteralPath $root)) {
    throw 'Native candidate requires fresh repository build storage'
}
Assert-AmeUnsignedBuildPath $root
$payload = Join-Path $root 'payload'
[void][IO.Directory]::CreateDirectory($payload)
$seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
$total = 0L
foreach ($file in $source.Files) {
    $name = [string]$file.relativePath
    if ($name -match '(^/|\\|:|(^|/)\.\.?(/|$)|//)' -or [string]::IsNullOrWhiteSpace($name) -or
        -not $seen.Add($name) -or $seen.Count -gt 4096) { throw 'Native candidate has an unsafe file list' }
    $original = Join-Path $source.Root $name
    Assert-AmeUnsignedBuildPath $original
    $item = Get-Item -LiteralPath $original
    $total += $item.Length
    if ($item.PSIsContainer -or $total -gt 2GB -or $item.Length -ne $file.length -or
        (Get-FileHash -LiteralPath $original -Algorithm SHA256).Hash -ine $file.sha256) {
        throw 'Native candidate differs from its verified payload'
    }
    $target = Join-Path $payload $name
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
    Copy-Item -LiteralPath $original -Destination $target
}
$manifest = [ordered]@{
    format = 'cedarflake-ame-unsigned-v1'; tag = $Tag; sourceCommit = $SourceCommit
    signTargets = @('cedarflake_ame.exe', 'cedarflake_ame_journal_broker.exe')
    files = @($source.Files)
}
$manifest | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $root 'manifest.json') -Encoding utf8NoBOM
& (Join-Path $PSScriptRoot 'release_verify_windows_candidate.ps1') -CandidateRoot $root `
    -Tag $Tag -SourceCommit $SourceCommit -Architecture $Architecture
