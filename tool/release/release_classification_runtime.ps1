$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

function Get-AmeClassificationRuntimeManifest {
    param([switch]$Accelerator, [ValidateSet('x64', 'arm64')][string]$Architecture = 'x64')
    $name = if ($Accelerator) { 'accelerator_distribution' } else { 'distribution' }
    if ($Architecture -eq 'arm64') { $name += '.arm64' }
    $path = Join-Path ([IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))) "rust/src/adapters/classification_runtime/$name.json"
    $manifest = [IO.File]::ReadAllText($path, [Text.Encoding]::UTF8) | ConvertFrom-Json
    if ($manifest.platform -ne "windows-$Architecture") { throw "Unexpected runtime platform in $name.json" }
    return $manifest
}

function Get-AmeClassificationRuntimePayloadNames {
    param([ValidateSet('x64', 'arm64')][string]$Architecture = 'x64')
    foreach ($accelerator in @($false, $true)) {
        $manifest = Get-AmeClassificationRuntimeManifest -Accelerator:$accelerator -Architecture $Architecture
        foreach ($file in $manifest.files) {
            "$($manifest.bundleDirectory)/$($file.name)"
        }
    }
}

function Assert-AmeClassificationRuntimeLocalPath {
    param([Parameter(Mandatory = $true)][string]$Path)

    $current = [IO.Path]::GetFullPath($Path)
    while ($current) {
        if (Test-Path -LiteralPath $current) {
            $attributes = [IO.File]::GetAttributes($current)
            $unavailable = [IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::Offline -bor 0x40000 -bor 0x400000
            if (([long]$attributes -band [long]$unavailable) -ne 0) {
                throw "Classification runtime paths cannot traverse reparse points or cloud placeholders"
            }
        }
        $current = [IO.Path]::GetDirectoryName($current)
    }
}

function Assert-AmeClassificationRuntimeArtifact {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][object]$Expected
    )

    Assert-AmeClassificationRuntimeLocalPath $Path
    $file = Get-Item -LiteralPath $Path -Force
    if ($file.PSIsContainer -or $file.Length -ne $Expected.length -or
        (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -ine $Expected.sha256) {
        throw "Classification runtime artifact differs from its pinned length or digest: $($file.Name)"
    }
}

function Assert-AmeClassificationRuntimeDirectory {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][object]$Manifest,
        [object[]]$CompanionFiles = @()
    )

    Assert-AmeClassificationRuntimeLocalPath $Path
    $entries = @(Get-ChildItem -LiteralPath $Path -Force)
    $files = @($Manifest.files) + $CompanionFiles
    if ($entries.Count -ne $files.Count) {
        throw "Classification runtime directory must contain exactly the admitted payload"
    }
    foreach ($file in $files) {
        Assert-AmeClassificationRuntimeArtifact (Join-Path $Path $file.name) $file
    }
}

function Write-AmeRuntimeProvenance {
    param($Entry, $File, [string]$Path)

    if ($Entry.Length -le 0 -or $Entry.Length -gt 16KB) { throw 'Unexpected NuGet package metadata size' }
    $stream = $Entry.Open()
    try {
        $reader = [Xml.XmlReader]::Create($stream)
        try {
            $document = [Xml.XmlDocument]::new()
            $document.Load($reader)
        } finally { $reader.Dispose() }
    } finally { $stream.Dispose() }
    # Retain the exact x64 provenance files shipped by the original upstream ZIP.
    $metadata = $document.package.metadata
    $value = switch -CaseSensitive ($File.nuspecField) {
        'version' { "$($metadata.version)`r`n" }
        'repositoryCommit' { "$($metadata.repository.commit) `r`n" }
        default { throw 'Unknown runtime provenance field' }
    }
    [IO.File]::WriteAllText($Path, $value, [Text.UTF8Encoding]::new($false))
    Assert-AmeClassificationRuntimeArtifact $Path $File
}

function Expand-AmeClassificationRuntimeArchive {
    param(
        [Parameter(Mandatory = $true)][string]$ArchivePath,
        [Parameter(Mandatory = $true)][string]$Destination,
        [Parameter(Mandatory = $true)][object]$Manifest
    )

    Assert-AmeClassificationRuntimeArtifact $ArchivePath $Manifest.archive
    Assert-AmeClassificationRuntimeLocalPath $Destination
    if (Test-Path -LiteralPath $Destination) {
        throw "Runtime extraction requires a new directory"
    }
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive = [IO.Compression.ZipFile]::OpenRead($ArchivePath)
    try {
        [void][IO.Directory]::CreateDirectory($Destination)
        foreach ($file in $Manifest.files) {
            $entryName = $Manifest.archive.prefix + $file.entry
            $entries = @($archive.Entries | Where-Object { $_.FullName -ceq $entryName })
            $provenance = $null -ne $file.PSObject.Properties['nuspecField']
            if ($entries.Count -ne 1 -or (-not $provenance -and $entries[0].Length -ne $file.length)) {
                throw "Runtime archive has a missing, duplicate or wrong-sized entry: $entryName"
            }
            $path = Join-Path $Destination $file.name
            if ($provenance) {
                Write-AmeRuntimeProvenance $entries[0] $file $path
                continue
            }
            $inputStream = $null
            $outputStream = $null
            try {
                $inputStream = $entries[0].Open()
                $outputStream = [IO.File]::Open($path, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write)
                $buffer = [byte[]]::new(65536)
                $total = 0L
                while (($read = $inputStream.Read($buffer, 0, $buffer.Length)) -gt 0) {
                    $total += $read
                    if ($total -gt $file.length) { throw "Runtime archive entry exceeds its admitted size" }
                    $outputStream.Write($buffer, 0, $read)
                }
            } finally {
                if ($null -ne $outputStream) { $outputStream.Dispose() }
                if ($null -ne $inputStream) { $inputStream.Dispose() }
            }
            Assert-AmeClassificationRuntimeArtifact $path $file
        }
    } finally {
        $archive.Dispose()
    }
    Assert-AmeClassificationRuntimeDirectory $Destination $Manifest
}
