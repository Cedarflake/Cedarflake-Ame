$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'acceptance_scratch_storage.ps1')
. (Join-Path $PSScriptRoot 'performance/performance_synthetic_artifact.ps1')

$script:syntheticArtifactRejections = 0
function Assert-SyntheticArtifactRejected {
    param([scriptblock]$Action, [string]$Reason)

    try { $null = & $Action }
    catch {
        if ($_.Exception.Message -notmatch $Reason) { throw }
        $script:syntheticArtifactRejections++
        return
    }
    throw "Synthetic artifact admitted an invalid fixture: $Reason"
}

Invoke-AmeAcceptanceScratch -Name 'synthetic-artifact-contract' -Action {
    param($scratch)

    $name = 'rust_lib_cedarflake_ame-0123456789abcdef.exe'
    $inputDirectory = Join-Path $scratch 'compiled'
    $null = New-Item -ItemType Directory -Path $inputDirectory
    $inputPath = Join-Path $inputDirectory $name
    $originalBytes = [Text.Encoding]::UTF8.GetBytes('synthetic library fixture; never executed')
    [IO.File]::WriteAllBytes($inputPath, $originalBytes)
    $sourceHash = (Get-FileHash -LiteralPath $inputPath -Algorithm SHA256).Hash.ToLowerInvariant()
    $identity = @{ SourceCommit = 'a' * 40; ToolingCommit = 'b' * 40 }

    foreach ($jobs in @(1, 2)) {
        $directory = Join-Path $scratch "valid-$jobs"
        $created = New-AmeSyntheticArtifact -Executable $inputPath -Directory $directory @identity -BuildJobs $jobs
        $read = Read-AmeSyntheticArtifact -Directory $directory @identity -ManifestSha256 $created.ManifestSha256
        if ($read.Executable -cne (Join-Path $directory $name) -or $read.Manifest.buildJobs -ne $jobs -or
            $read.Manifest.sourceCommit -cne $identity.SourceCommit -or
            $read.Manifest.toolingCommit -cne $identity.ToolingCommit -or
            $read.Manifest.executable.length -ne $originalBytes.Length -or
            $read.Manifest.executable.sha256 -cne $sourceHash -or
            (Get-FileHash -LiteralPath $read.Executable -Algorithm SHA256).Hash.ToLowerInvariant() -cne $sourceHash -or
            (Get-FileHash -LiteralPath $created.ManifestPath -Algorithm SHA256).Hash.ToLowerInvariant() -cne $created.ManifestSha256) {
            throw 'Synthetic artifact round trip lost its exact bytes or producing identities'
        }
    }
    $validDirectory = Join-Path $scratch 'valid-2'
    $validManifestPath = Join-Path $validDirectory 'manifest.json'
    $validManifestText = [IO.File]::ReadAllText($validManifestPath)
    $validManifestHash = (Get-FileHash -LiteralPath $validManifestPath -Algorithm SHA256).Hash.ToLowerInvariant()
    $readArguments = @{ Directory = $validDirectory; ManifestSha256 = $validManifestHash }
    Assert-SyntheticArtifactRejected {
        New-AmeSyntheticArtifact -Executable $inputPath -Directory $validDirectory @identity -BuildJobs 2
    } 'directory must be new'
    if ([IO.File]::ReadAllText($validManifestPath) -cne $validManifestText) {
        throw 'Repeated artifact publication replaced the admitted manifest'
    }
    foreach ($jobs in @(0, 3)) {
        Assert-SyntheticArtifactRejected {
            New-AmeSyntheticArtifact -Executable $inputPath -Directory (Join-Path $scratch "jobs-$jobs") @identity -BuildJobs $jobs
        } 'BuildJobs|range'
    }
    Assert-SyntheticArtifactRejected {
        Read-AmeSyntheticArtifact @readArguments -SourceCommit ('c' * 40) -ToolingCommit $identity.ToolingCommit
    } 'source, tooling'
    Assert-SyntheticArtifactRejected {
        Read-AmeSyntheticArtifact @readArguments -SourceCommit $identity.SourceCommit -ToolingCommit ('c' * 40)
    } 'source, tooling'
    Assert-SyntheticArtifactRejected {
        Read-AmeSyntheticArtifact @readArguments -SourceCommit 'main' -ToolingCommit $identity.ToolingCommit
    } 'immutable source and tooling'
    Assert-SyntheticArtifactRejected {
        Read-AmeSyntheticArtifact -Directory $validDirectory @identity -ManifestSha256 'not-a-sha'
    } 'requires a manifest SHA-256'

    [IO.File]::WriteAllText($validManifestPath, '{invalid-json', [Text.UTF8Encoding]::new($false))
    Assert-SyntheticArtifactRejected {
        Read-AmeSyntheticArtifact @readArguments @identity
    } 'manifest SHA-256 differs'
    [IO.File]::WriteAllText($validManifestPath, ('x' * (16KB + 1)), [Text.UTF8Encoding]::new($false))
    Assert-SyntheticArtifactRejected {
        Read-AmeSyntheticArtifact @readArguments @identity
    } 'manifest is outside its size bound'
    [IO.File]::WriteAllText($validManifestPath, $validManifestText, [Text.UTF8Encoding]::new($false))

    $invalidManifests = @(
        @{ Change = { param($m) $m.format = 'ame-synthetic-test-artifact-v2' }; Reason = 'format, source' },
        @{ Change = { param($m) $m.sourceCommit = @('a' * 40) }; Reason = 'format, source' },
        @{ Change = { param($m) $m.buildJobs = 3 }; Reason = 'build parallelism' },
        @{ Change = { param($m) $m.buildJobs = '2' }; Reason = 'build parallelism' },
        @{ Change = { param($m) $m.buildJobs = 1.5 }; Reason = 'build parallelism' },
        @{ Change = { param($m) $m.executable.name = '../outside.exe' }; Reason = 'executable metadata' },
        @{ Change = { param($m) $m.executable.name += ':stream' }; Reason = 'executable metadata' },
        @{ Change = { param($m) $m.executable.name = 'other.exe' }; Reason = 'executable metadata' },
        @{ Change = { param($m) $m.executable.length = 0 }; Reason = 'executable metadata' },
        @{ Change = { param($m) $m.executable.length = '40' }; Reason = 'executable metadata' },
        @{ Change = { param($m) $m.executable.length++ }; Reason = 'length or SHA-256 differs' },
        @{ Change = { param($m) $m.executable.sha256 = 'c' * 64 }; Reason = 'length or SHA-256 differs' },
        @{ Change = { param($m) $m | Add-Member -NotePropertyName other -NotePropertyValue 1 }; Reason = 'manifest fields' },
        @{ Change = { param($m) $m.PSObject.Properties.Remove('toolingCommit') }; Reason = 'manifest fields' }
    )
    foreach ($case in $invalidManifests) {
        $manifest = $validManifestText | ConvertFrom-Json
        & $case.Change $manifest
        [IO.File]::WriteAllText($validManifestPath, ($manifest | ConvertTo-Json -Depth 3), [Text.UTF8Encoding]::new($false))
        $mutatedHash = (Get-FileHash -LiteralPath $validManifestPath -Algorithm SHA256).Hash.ToLowerInvariant()
        Assert-SyntheticArtifactRejected {
            Read-AmeSyntheticArtifact -Directory $validDirectory @identity -ManifestSha256 $mutatedHash
        } $case.Reason
    }
    [IO.File]::WriteAllText($validManifestPath, $validManifestText, [Text.UTF8Encoding]::new($false))
    $validExecutable = Join-Path $validDirectory $name
    $changedBytes = [byte[]]$originalBytes.Clone()
    $changedBytes[0] = $changedBytes[0] -bxor 1
    [IO.File]::WriteAllBytes($validExecutable, $changedBytes)
    Assert-SyntheticArtifactRejected { Read-AmeSyntheticArtifact @readArguments @identity } 'length or SHA-256 differs'
    [IO.File]::WriteAllBytes($validExecutable, $originalBytes)
    $extra = Join-Path $validDirectory 'unexpected.dll'
    [IO.File]::WriteAllBytes($extra, [byte[]]@(1))
    Assert-SyntheticArtifactRejected { Read-AmeSyntheticArtifact @readArguments @identity } 'exactly its manifest and executable'
    [IO.File]::Delete($extra)
    $null = New-Item -ItemType Directory -Path $extra
    Assert-SyntheticArtifactRejected { Read-AmeSyntheticArtifact @readArguments @identity } 'exactly its manifest and executable'
    [IO.Directory]::Delete($extra)
    [IO.File]::Delete($validExecutable)
    Assert-SyntheticArtifactRejected { Read-AmeSyntheticArtifact @readArguments @identity } 'exactly its manifest and executable'
    [IO.File]::WriteAllBytes($validExecutable, $originalBytes)

    $junction = Join-Path $scratch 'redirected'
    $null = New-Item -ItemType Junction -Path $junction -Target $validDirectory
    try {
        Assert-SyntheticArtifactRejected {
            Read-AmeSyntheticArtifact -Directory $junction @identity -ManifestSha256 $validManifestHash
        } 'reparse point'
        Assert-SyntheticArtifactRejected {
            New-AmeSyntheticArtifact -Executable (Join-Path $junction $name) `
                -Directory (Join-Path $scratch 'redirected-source') @identity -BuildJobs 2
        } 'reparse point'
        Assert-SyntheticArtifactRejected {
            New-AmeSyntheticArtifact -Executable $inputPath -Directory (Join-Path $junction 'new') @identity -BuildJobs 2
        } 'reparse point'
        if (Test-Path -LiteralPath (Join-Path $validDirectory 'new')) { throw 'Artifact publication followed its redirected parent' }
    } finally { Remove-Item -LiteralPath $junction -Force }
    foreach ($leaf in @($validExecutable, $validManifestPath)) {
        $saved = [IO.File]::ReadAllBytes($leaf)
        [IO.File]::Delete($leaf)
        $null = New-Item -ItemType Junction -Path $leaf -Target $inputDirectory
        try {
            Assert-SyntheticArtifactRejected { Read-AmeSyntheticArtifact @readArguments @identity } 'reparse point'
        } finally {
            Remove-Item -LiteralPath $leaf -Force
            [IO.File]::WriteAllBytes($leaf, $saved)
        }
    }
    if ((Get-FileHash -LiteralPath $inputPath -Algorithm SHA256).Hash.ToLowerInvariant() -cne $sourceHash) {
        throw 'Artifact operations changed the original compiled fixture'
    }
}
Write-Host "AME_SYNTHETIC_ARTIFACT round_trips=2 rejected=$script:syntheticArtifactRejections source_unchanged=passed"
