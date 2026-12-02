Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Assert-AmeSyntheticArtifactIdentity {
    param([string]$SourceCommit, [string]$ToolingCommit)

    if ($SourceCommit -cnotmatch '^[0-9a-f]{40}$' -or $ToolingCommit -cnotmatch '^[0-9a-f]{40}$') {
        throw 'Synthetic artifact requires immutable source and tooling commits'
    }
}

function Get-AmeSyntheticArtifactPath {
    param([string]$Path, [ValidateSet('File', 'Directory')][string]$Kind)

    $resolved = [IO.Path]::GetFullPath($Path)
    $current = [IO.Path]::GetPathRoot($resolved)
    $parts = @($resolved.Substring($current.Length).Split([char[]]@('\', '/')) | Where-Object { $_ })
    for ($index = 0; $index -le $parts.Count; $index++) {
        $item = Get-Item -LiteralPath $current -Force -ErrorAction Stop
        if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw 'Synthetic artifact paths cannot traverse a reparse point'
        }
        $requiresDirectory = $index -lt $parts.Count -or $Kind -ceq 'Directory'
        if ($item.PSIsContainer -ne $requiresDirectory) {
            throw 'Synthetic artifact path has an unexpected file or directory type'
        }
        if ($index -lt $parts.Count) { $current = Join-Path $current $parts[$index] }
    }
    return $resolved
}

function Get-AmeSyntheticStreamSha256 {
    param([IO.Stream]$Stream)

    $Stream.Position = 0
    $hash = [Security.Cryptography.SHA256]::Create()
    try { return [BitConverter]::ToString($hash.ComputeHash($Stream)).Replace('-', '').ToLowerInvariant() }
    finally { $hash.Dispose() }
}

function Assert-AmeSyntheticArtifactFields {
    param([object]$Value, [string[]]$Fields)

    if ($Value -isnot [pscustomobject]) { throw 'Synthetic artifact manifest requires an object' }
    $actual = @($Value.PSObject.Properties.Name)
    if ($actual.Count -ne $Fields.Count -or @($Fields | Where-Object { $actual -cnotcontains $_ }).Count -ne 0) {
        throw 'Synthetic artifact manifest fields differ from the fixed contract'
    }
}

function New-AmeSyntheticArtifact {
    param(
        [Parameter(Mandatory)][string]$Executable,
        [Parameter(Mandatory)][string]$Directory,
        [Parameter(Mandatory)][string]$SourceCommit,
        [Parameter(Mandatory)][string]$ToolingCommit,
        [Parameter(Mandatory)][ValidateRange(1, 2)][int]$BuildJobs
    )

    Assert-AmeSyntheticArtifactIdentity -SourceCommit $SourceCommit -ToolingCommit $ToolingCommit
    $source = Get-AmeSyntheticArtifactPath -Path $Executable -Kind File
    $name = [IO.Path]::GetFileName($source)
    if ($name -cnotmatch '^rust_lib_cedarflake_ame-[0-9a-f]+\.exe$') {
        throw 'Synthetic artifact requires the Cargo library-test executable name'
    }
    $destination = [IO.Path]::GetFullPath($Directory)
    $null = Get-AmeSyntheticArtifactPath -Path (Split-Path -Parent $destination) -Kind Directory
    if (Test-Path -LiteralPath $destination) { throw 'Synthetic artifact directory must be new' }

    $inputStream = [IO.File]::Open($source, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
    try {
        if ($inputStream.Length -le 0 -or $inputStream.Length -gt 1GB) {
            throw 'Synthetic artifact executable is outside its size bound'
        }
        $sourceHash = Get-AmeSyntheticStreamSha256 $inputStream
        $null = New-Item -ItemType Directory -Path $destination -ErrorAction Stop
        $target = Join-Path $destination $name
        $outputStream = [IO.File]::Open($target, [IO.FileMode]::CreateNew, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
        try {
            $inputStream.Position = 0
            $inputStream.CopyTo($outputStream)
            $outputStream.Flush($true)
            if ($outputStream.Length -ne $inputStream.Length -or
                (Get-AmeSyntheticStreamSha256 $outputStream) -cne $sourceHash) {
                throw 'Synthetic artifact copy differs from the compiled executable'
            }
        } finally { $outputStream.Dispose() }
        $manifest = [ordered]@{
            format = 'ame-synthetic-test-artifact-v1'
            sourceCommit = $SourceCommit
            toolingCommit = $ToolingCommit
            buildJobs = $BuildJobs
            executable = [ordered]@{ name = $name; length = $inputStream.Length; sha256 = $sourceHash }
        }
    } finally { $inputStream.Dispose() }

    $manifestPath = Join-Path $destination 'manifest.json'
    $bytes = [Text.UTF8Encoding]::new($false).GetBytes(($manifest | ConvertTo-Json -Depth 3))
    $manifestStream = [IO.File]::Open($manifestPath, [IO.FileMode]::CreateNew, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
    try {
        $manifestStream.Write($bytes, 0, $bytes.Length)
        $manifestStream.Flush($true)
        $manifestHash = Get-AmeSyntheticStreamSha256 $manifestStream
    } finally { $manifestStream.Dispose() }
    return [pscustomobject]@{ ManifestPath = $manifestPath; ManifestSha256 = $manifestHash }
}

function Read-AmeSyntheticArtifact {
    param(
        [Parameter(Mandatory)][string]$Directory,
        [Parameter(Mandatory)][string]$SourceCommit,
        [Parameter(Mandatory)][string]$ToolingCommit,
        [Parameter(Mandatory)][string]$ManifestSha256
    )

    Assert-AmeSyntheticArtifactIdentity -SourceCommit $SourceCommit -ToolingCommit $ToolingCommit
    if ($ManifestSha256 -cnotmatch '^[0-9a-f]{64}$') { throw 'Synthetic artifact requires a manifest SHA-256' }
    $root = Get-AmeSyntheticArtifactPath -Path $Directory -Kind Directory
    $manifestPath = Get-AmeSyntheticArtifactPath -Path (Join-Path $root 'manifest.json') -Kind File
    $manifestStream = [IO.File]::Open($manifestPath, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
    try {
        if ($manifestStream.Length -le 0 -or $manifestStream.Length -gt 16KB) {
            throw 'Synthetic artifact manifest is outside its size bound'
        }
        if ((Get-AmeSyntheticStreamSha256 $manifestStream) -cne $ManifestSha256) {
            throw 'Synthetic artifact manifest SHA-256 differs from the producing job'
        }
        $manifestStream.Position = 0
        $reader = [IO.StreamReader]::new($manifestStream, [Text.UTF8Encoding]::new($false, $true), $false, 4096, $true)
        try { $manifest = $reader.ReadToEnd() | ConvertFrom-Json -ErrorAction Stop }
        finally { $reader.Dispose() }
    } finally { $manifestStream.Dispose() }

    Assert-AmeSyntheticArtifactFields $manifest @('format', 'sourceCommit', 'toolingCommit', 'buildJobs', 'executable')
    if ($manifest.format -isnot [string] -or $manifest.format -cne 'ame-synthetic-test-artifact-v1' -or
        $manifest.sourceCommit -isnot [string] -or $manifest.sourceCommit -cne $SourceCommit -or
        $manifest.toolingCommit -isnot [string] -or $manifest.toolingCommit -cne $ToolingCommit -or
        ($manifest.buildJobs -isnot [int] -and $manifest.buildJobs -isnot [long]) -or
        $manifest.buildJobs -lt 1 -or $manifest.buildJobs -gt 2) {
        throw 'Synthetic artifact format, source, tooling or build parallelism is invalid'
    }
    $entry = $manifest.executable
    Assert-AmeSyntheticArtifactFields $entry @('name', 'length', 'sha256')
    if ($entry.name -isnot [string] -or $entry.name -cnotmatch '^rust_lib_cedarflake_ame-[0-9a-f]+\.exe$' -or
        ($entry.length -isnot [int] -and $entry.length -isnot [long]) -or
        $entry.length -le 0 -or $entry.length -gt 1GB -or
        $entry.sha256 -isnot [string] -or $entry.sha256 -cnotmatch '^[0-9a-f]{64}$') {
        throw 'Synthetic artifact executable metadata is invalid'
    }
    $items = @(Get-ChildItem -LiteralPath $root -Force | Select-Object -First 3)
    if ($items.Count -ne 2 -or @($items | Where-Object { $_.Name -ceq 'manifest.json' }).Count -ne 1 -or
        @($items | Where-Object { $_.Name -ceq $entry.name }).Count -ne 1) {
        throw 'Synthetic artifact requires exactly its manifest and executable'
    }
    $executable = Get-AmeSyntheticArtifactPath -Path (Join-Path $root $entry.name) -Kind File
    $stream = [IO.File]::Open($executable, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
    try {
        if ($stream.Length -ne $entry.length -or (Get-AmeSyntheticStreamSha256 $stream) -cne $entry.sha256) {
            throw 'Synthetic artifact executable length or SHA-256 differs from its manifest'
        }
    } finally { $stream.Dispose() }
    return [pscustomobject]@{ Executable = $executable; Manifest = $manifest }
}
