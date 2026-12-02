$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "release/release_classification_runtime.ps1")

function Assert-RuntimeRejected {
    param([scriptblock]$Action, [string]$Expected)
    $failure = $null
    try { & $Action | Out-Null } catch { $failure = $_ }
    if ($null -eq $failure -or $failure.Exception.Message -notmatch $Expected) {
        throw "Classification runtime did not reject the expected violation: $Expected"
    }
}

function Set-FixtureArchiveDigest {
    $fixture.archive.length = (Get-Item -LiteralPath $zipPath).Length
    $fixture.archive.sha256 = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash
}

$repository = Split-Path -Parent $PSScriptRoot
$scratch = Join-Path $repository ("build/runtime-distribution-test-" + [Guid]::NewGuid().ToString("N"))
$manifest = Get-AmeClassificationRuntimeManifest
$fixture = $manifest | ConvertTo-Json -Depth 10 | ConvertFrom-Json
$zipPath = Join-Path $scratch "fixture.zip"
$destination = Join-Path $scratch "prepared"
$rejected = Join-Path $scratch "rejected"
$linked = Join-Path $scratch "linked"
$utf8 = [Text.UTF8Encoding]::new($false)
$ownedFiles = [Collections.Generic.List[string]]::new()
$ownedDirectories = [Collections.Generic.List[string]]::new()
[void][IO.Directory]::CreateDirectory($scratch)
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
try {
    $archive = [IO.Compression.ZipFile]::Open($zipPath, [IO.Compression.ZipArchiveMode]::Create)
    try {
        $metadataEntry = $archive.CreateEntry('Microsoft.ML.OnnxRuntime.nuspec')
        $writer = [IO.StreamWriter]::new($metadataEntry.Open(), $utf8)
        try { $writer.Write('<package><metadata><version>1.2.3</version><repository commit="abc123"/></metadata></package>') }
        finally { $writer.Dispose() }
        foreach ($file in $fixture.files) {
            $bytes = $utf8.GetBytes("fixed runtime fixture: $($file.name)")
            if ($file.name -ceq 'VERSION_NUMBER') { $bytes = $utf8.GetBytes("1.2.3`r`n") }
            if ($file.name -ceq 'GIT_COMMIT_ID') { $bytes = $utf8.GetBytes("abc123 `r`n") }
            $file.length = $bytes.Length
            $hash = [Security.Cryptography.SHA256]::Create()
            try { $file.sha256 = ([BitConverter]::ToString($hash.ComputeHash($bytes))).Replace('-', '').ToLowerInvariant() }
            finally { $hash.Dispose() }
            if ($null -ne $file.PSObject.Properties['nuspecField']) { continue }
            $entry = $archive.CreateEntry($fixture.archive.prefix + $file.entry)
            $stream = $entry.Open()
            try { $stream.Write($bytes, 0, $bytes.Length) } finally { $stream.Dispose() }
        }
        [void]$archive.CreateEntry("../not-selected.pdb")
    } finally { $archive.Dispose() }
    Set-FixtureArchiveDigest
    foreach ($directory in @($destination, $rejected)) {
        $ownedDirectories.Add($directory)
        foreach ($file in $fixture.files) { $ownedFiles.Add((Join-Path $directory $file.name)) }
    }
    Expand-AmeClassificationRuntimeArchive $zipPath $destination $fixture
    Assert-AmeClassificationRuntimeDirectory $destination $fixture
    if (Test-Path -LiteralPath (Join-Path $scratch "not-selected.pdb")) {
        throw "Runtime preparation extracted an unselected archive entry"
    }
    Assert-RuntimeRejected { Expand-AmeClassificationRuntimeArchive $zipPath $destination $fixture } 'new directory'
    $runtime = Join-Path $destination $fixture.files[0].name
    $retained = [IO.File]::ReadAllBytes($runtime)
    $changed = [byte[]]$retained.Clone()
    $changed[0] = $changed[0] -bxor 1
    [IO.File]::WriteAllBytes($runtime, $changed)
    Assert-RuntimeRejected { Assert-AmeClassificationRuntimeDirectory $destination $fixture } 'pinned length or digest'
    [IO.File]::WriteAllBytes($runtime, $retained)
    [IO.File]::WriteAllBytes($runtime, $retained[0..($retained.Length - 2)])
    Assert-RuntimeRejected { Assert-AmeClassificationRuntimeDirectory $destination $fixture } 'pinned length or digest'
    [IO.File]::WriteAllBytes($runtime, $retained)
    $extra = Join-Path $destination 'unexpected.pdb'
    $ownedFiles.Add($extra)
    [IO.File]::WriteAllBytes($extra, $retained)
    Assert-RuntimeRejected { Assert-AmeClassificationRuntimeDirectory $destination $fixture } 'exactly the admitted payload'
    Remove-Item -LiteralPath $extra

    $companionPath = Join-Path $destination 'msvcp140.dll'
    $ownedFiles.Add($companionPath)
    [IO.File]::WriteAllBytes($companionPath, $retained)
    $companion = [pscustomobject]@{
        name = 'msvcp140.dll'
        length = $retained.Length
        sha256 = (Get-FileHash -LiteralPath $companionPath -Algorithm SHA256).Hash
    }
    Assert-RuntimeRejected { Assert-AmeClassificationRuntimeDirectory $destination $fixture } 'exactly the admitted payload'
    Assert-AmeClassificationRuntimeDirectory $destination $fixture -CompanionFiles @($companion)
    [IO.File]::WriteAllBytes($companionPath, $changed)
    Assert-RuntimeRejected {
        Assert-AmeClassificationRuntimeDirectory $destination $fixture -CompanionFiles @($companion)
    } 'pinned length or digest'
    Remove-Item -LiteralPath $companionPath
    Assert-RuntimeRejected {
        Assert-AmeClassificationRuntimeDirectory $destination $fixture -CompanionFiles @($companion)
    } 'exactly the admitted payload'

    $fixture.archive.sha256 = '0' * 64
    Assert-RuntimeRejected { Expand-AmeClassificationRuntimeArchive $zipPath $rejected $fixture } 'pinned length or digest'
    if (Test-Path -LiteralPath $rejected) { throw "Rejected archive created extraction state" }
    Set-FixtureArchiveDigest
    $archive = [IO.Compression.ZipFile]::Open($zipPath, [IO.Compression.ZipArchiveMode]::Update)
    try { $archive.GetEntry($fixture.archive.prefix + 'LICENSE').Delete() } finally { $archive.Dispose() }
    Set-FixtureArchiveDigest
    Assert-RuntimeRejected { Expand-AmeClassificationRuntimeArchive $zipPath $rejected $fixture } 'missing, duplicate or wrong-sized entry'

    New-Item -ItemType Junction -Path $linked -Target $destination | Out-Null
    Assert-RuntimeRejected { Assert-AmeClassificationRuntimeDirectory $linked $fixture } 'reparse points'
    $hostPath = (Get-Process -Id $PID).Path
    $preparationScript = Join-Path $PSScriptRoot "release_prepare_classification_runtime.ps1"
    $failureOutput = (& $hostPath -NoProfile -NonInteractive -ExecutionPolicy Bypass `
        -File $preparationScript -OutputDirectory $repository 2>&1) | Out-String
    if ($LASTEXITCODE -ne 1 -or $failureOutput -notmatch (
        ': error AME_CLASSIFICATION_RUNTIME: Classification runtime build storage must be below the repository build directory'
    )) {
        throw "Runtime preparation must reject unsafe output and expose the cause through MSBuild"
    }
    Write-Host "Classification runtime package guardrails passed"
} finally {
    if (Test-Path -LiteralPath $linked) { [IO.Directory]::Delete($linked, $false) }
    foreach ($path in $ownedFiles) {
        if (Test-Path -LiteralPath $path) {
            Assert-AmeClassificationRuntimeLocalPath $path
            Remove-Item -LiteralPath $path -Force
        }
    }
    foreach ($path in $ownedDirectories) {
        if (Test-Path -LiteralPath $path) { [IO.Directory]::Delete($path, $false) }
    }
    if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Force }
    [IO.Directory]::Delete($scratch, $false)
}
