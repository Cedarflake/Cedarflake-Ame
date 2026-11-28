Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot "performance_synthetic_common.ps1")

function Assert-AmeSyntheticSource {
    param(
        [Parameter(Mandatory = $true)] [string]$SourceRoot,
        [Parameter(Mandatory = $true)] [string]$ToolingRoot,
        [Parameter(Mandatory = $true)] [ValidatePattern('^[0-9a-f]{40}$')] [string]$SourceCommit,
        [Parameter(Mandatory = $true)] [ValidatePattern('^[0-9a-f]{40}$')] [string]$ToolingCommit
    )

    foreach ($checkout in @(
        @{ Root = $SourceRoot; Commit = $SourceCommit },
        @{ Root = $ToolingRoot; Commit = $ToolingCommit }
    )) {
        $root = [IO.Path]::GetFullPath($checkout.Root).TrimEnd('\', '/')
        $top = git -C $root rev-parse --show-toplevel
        if ($LASTEXITCODE -ne 0 -or [IO.Path]::GetFullPath($top).TrimEnd('\', '/') -ine $root) {
            throw "Synthetic source and tooling must be repository roots"
        }
        $head = git -C $root rev-parse --verify HEAD
        if ($LASTEXITCODE -ne 0 -or $head -cne $checkout.Commit) {
            throw "Synthetic checkout does not match its immutable commit"
        }
        $changes = @(git -C $root status --porcelain --untracked-files=no)
        if ($LASTEXITCODE -ne 0 -or $changes.Count -ne 0) {
            throw "Synthetic checkout has tracked changes"
        }
    }
    git -C $ToolingRoot merge-base --is-ancestor $SourceCommit $ToolingCommit
    if ($LASTEXITCODE -ne 0) {
        throw "Synthetic source must be an ancestor of its trusted tooling commit"
    }
}

function Invoke-AmeSyntheticBuild {
    param(
        [Parameter(Mandatory = $true)] [string]$RepositoryRoot,
        [Parameter(Mandatory = $true)] [string]$Directory,
        [ValidateRange(1, 2)] [int]$Jobs = 1
    )

    $cargo = Resolve-AmeExecutable -Name "cargo" -FallbackPath (Join-Path $env:USERPROFILE ".cargo\bin\cargo.exe")
    $build = Invoke-AmeSyntheticOwnedProcess -Executable $cargo `
        -Arguments (Get-AmeSyntheticBuildArguments -Jobs $Jobs) `
        -RepositoryRoot $RepositoryRoot -Directory $Directory -Name "build" `
        -Seconds 1800 -MaximumBytes 8589934592
    return [pscustomobject]@{
        Executable = Get-AmeSyntheticTestExecutable -Output $build.StandardOutput -RepositoryRoot $RepositoryRoot
        Evidence = $build.Evidence
    }
}
