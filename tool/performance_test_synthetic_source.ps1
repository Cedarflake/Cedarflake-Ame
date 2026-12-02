$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'acceptance_scratch_storage.ps1')
. (Join-Path $PSScriptRoot 'performance/performance_synthetic_build.ps1')

$script:syntheticSourceRejections = 0
function Assert-SyntheticSourceRejected {
    param([scriptblock]$Action, [string]$Reason)

    try { & $Action }
    catch {
        if ($_.Exception.Message -notmatch $Reason) { throw }
        $script:syntheticSourceRejections++
        return
    }
    throw "Synthetic source admitted an invalid checkout: $Reason"
}

Invoke-AmeAcceptanceScratch -Name 'synthetic-source-contract' -Action {
    param($scratch)

    $emptyTemplate = Join-Path $scratch 'empty-template'
    $sourceRoot = Join-Path $scratch 'source'
    $toolingRoot = Join-Path $scratch 'tooling'
    $null = New-Item -ItemType Directory -Path $emptyTemplate
    $null = New-Item -ItemType Directory -Path $sourceRoot
    function Invoke-SourceFixtureGit {
        param([string]$Root, [string[]]$Arguments)

        $output = @(& git -c "core.hooksPath=$emptyTemplate" -c core.fsmonitor=false `
            -c core.autocrlf=false -c commit.gpgsign=false -c user.name='Synthetic fixture' `
            -c user.email='synthetic@example.invalid' -C $Root @Arguments)
        if ($LASTEXITCODE -ne 0) { throw "Synthetic Git fixture failed: $($Arguments -join ' ')" }
        return $output
    }

    $null = Invoke-SourceFixtureGit $sourceRoot @('init', '--quiet', '--initial-branch=main', "--template=$emptyTemplate")
    $sourceFile = Join-Path $sourceRoot 'source.txt'
    $sourceText = "immutable application source`n"
    [IO.File]::WriteAllText($sourceFile, $sourceText, [Text.UTF8Encoding]::new($false))
    $null = Invoke-SourceFixtureGit $sourceRoot @('add', '--', 'source.txt')
    $null = Invoke-SourceFixtureGit $sourceRoot @('commit', '--quiet', '-m', 'Initial fixture source')
    $sourceCommit = Invoke-SourceFixtureGit $sourceRoot @('rev-parse', '--verify', 'HEAD')
    Assert-AmeSyntheticSource -SourceRoot $sourceRoot -ToolingRoot $sourceRoot `
        -SourceCommit $sourceCommit -ToolingCommit $sourceCommit

    $null = Invoke-SourceFixtureGit $scratch @(
        'clone', '--quiet', '--no-hardlinks', "--template=$emptyTemplate", $sourceRoot, $toolingRoot
    )
    Assert-AmeSyntheticSource -SourceRoot $sourceRoot -ToolingRoot $toolingRoot `
        -SourceCommit $sourceCommit -ToolingCommit $sourceCommit
    $toolingFile = Join-Path $toolingRoot 'tooling.txt'
    $toolingText = "updated execution tooling`n"
    [IO.File]::WriteAllText($toolingFile, $toolingText, [Text.UTF8Encoding]::new($false))
    $null = Invoke-SourceFixtureGit $toolingRoot @('add', '--', 'tooling.txt')
    $null = Invoke-SourceFixtureGit $toolingRoot @('commit', '--quiet', '-m', 'Update fixture tooling')
    $toolingCommit = Invoke-SourceFixtureGit $toolingRoot @('rev-parse', '--verify', 'HEAD')
    $admission = @{
        SourceRoot = $sourceRoot; ToolingRoot = $toolingRoot
        SourceCommit = $sourceCommit; ToolingCommit = $toolingCommit
    }
    Assert-AmeSyntheticSource @admission

    Assert-SyntheticSourceRejected {
        Assert-AmeSyntheticSource -SourceRoot $sourceRoot -ToolingRoot $toolingRoot `
            -SourceCommit $toolingCommit -ToolingCommit $toolingCommit
    } 'does not match its immutable commit'
    Assert-SyntheticSourceRejected {
        Assert-AmeSyntheticSource -SourceRoot $sourceRoot -ToolingRoot $toolingRoot `
            -SourceCommit $sourceCommit -ToolingCommit $sourceCommit
    } 'does not match its immutable commit'
    foreach ($rootKind in @('SourceRoot', 'ToolingRoot')) {
        $nested = Join-Path $admission[$rootKind] 'nested'
        $null = New-Item -ItemType Directory -Path $nested
        $wrongRoot = $admission.Clone()
        $wrongRoot[$rootKind] = $nested
        Assert-SyntheticSourceRejected { Assert-AmeSyntheticSource @wrongRoot } 'must be repository roots'
    }

    [IO.File]::WriteAllText($sourceFile, "uncommitted application change`n", [Text.UTF8Encoding]::new($false))
    Assert-SyntheticSourceRejected { Assert-AmeSyntheticSource @admission } 'has tracked changes'
    $null = Invoke-SourceFixtureGit $sourceRoot @('add', '--', 'source.txt')
    Assert-SyntheticSourceRejected { Assert-AmeSyntheticSource @admission } 'has tracked changes'
    [IO.File]::WriteAllText($sourceFile, $sourceText, [Text.UTF8Encoding]::new($false))
    $null = Invoke-SourceFixtureGit $sourceRoot @('add', '--', 'source.txt')
    [IO.File]::WriteAllText($toolingFile, "uncommitted tooling change`n", [Text.UTF8Encoding]::new($false))
    Assert-SyntheticSourceRejected { Assert-AmeSyntheticSource @admission } 'has tracked changes'
    [IO.File]::WriteAllText($toolingFile, $toolingText, [Text.UTF8Encoding]::new($false))

    $null = Invoke-SourceFixtureGit $sourceRoot @('checkout', '--quiet', '-b', 'source-only')
    [IO.File]::WriteAllText($sourceFile, "divergent application source`n", [Text.UTF8Encoding]::new($false))
    $null = Invoke-SourceFixtureGit $sourceRoot @('add', '--', 'source.txt')
    $null = Invoke-SourceFixtureGit $sourceRoot @('commit', '--quiet', '-m', 'Diverge fixture source')
    $divergentCommit = Invoke-SourceFixtureGit $sourceRoot @('rev-parse', '--verify', 'HEAD')
    $null = Invoke-SourceFixtureGit $toolingRoot @(
        'fetch', '--quiet', $sourceRoot, 'HEAD:refs/heads/source-fixture'
    )
    Assert-SyntheticSourceRejected {
        Assert-AmeSyntheticSource -SourceRoot $sourceRoot -ToolingRoot $toolingRoot `
            -SourceCommit $divergentCommit -ToolingCommit $toolingCommit
    } 'must be an ancestor'
    if ((Invoke-SourceFixtureGit $sourceRoot @('rev-parse', '--verify', 'HEAD')) -cne $divergentCommit -or
        (Invoke-SourceFixtureGit $toolingRoot @('rev-parse', '--verify', 'HEAD')) -cne $toolingCommit -or
        @(Invoke-SourceFixtureGit $sourceRoot @('status', '--porcelain', '--untracked-files=no')).Count -ne 0 -or
        @(Invoke-SourceFixtureGit $toolingRoot @('status', '--porcelain', '--untracked-files=no')).Count -ne 0) {
        throw 'Source admission modified a checkout or left fixture changes unresolved'
    }
}
Write-Host "AME_SYNTHETIC_SOURCE accepted=3 rejected=$script:syntheticSourceRejections checkouts_unchanged=passed"
