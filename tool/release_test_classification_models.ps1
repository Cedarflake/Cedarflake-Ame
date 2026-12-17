$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'release/release_classification_models.ps1')
. (Join-Path $PSScriptRoot 'acceptance_scratch_storage.ps1')

function Assert-ModelPackageRejected {
    param([scriptblock]$Action)
    $rejected = $false
    try { $null = & $Action } catch { $rejected = $true }
    if (!$rejected) { throw 'Unsafe model package was admitted' }
}

$manifest = Get-AmeClassificationModelsManifest
Assert-AmeClassificationModelsManifest $manifest
if (@(Get-AmeClassificationModelsPayloadNames).Count -ne 13) { throw 'Installer model inventory is incomplete' }
foreach ($uri in @('http://huggingface.co/file', 'https://user@huggingface.co/file', 'https://huggingface.co:444/file', 'https://huggingface.co.invalid/file')) {
    Assert-ModelPackageRejected { Assert-AmeModelDownloadUri ([Uri]$uri) $manifest.package }
}
Assert-AmeModelDownloadUri ([Uri]'https://cas-bridge.xethub.hf.co/file') $manifest.package
foreach ($family in Get-AmeModelPackages $manifest) {
    $url = [Uri]::new("$($family.baseUrl)/$($family.files[0].remote)")
    Assert-AmeModelDownloadUri $url $family.package $url
    Assert-ModelPackageRejected { Assert-AmeModelDownloadUri ([Uri]'https://example.org/file') $family.package $url }
}
Assert-ModelPackageRejected { Assert-AmeModelDownloadUri ([Uri]'https://media.githubusercontent.com/other') $family.package $url }
$untrusted = $manifest | ConvertTo-Json -Depth 8 | ConvertFrom-Json
$untrusted.photoIndexes[0].bundleDirectory = 'data/../escape'
Assert-ModelPackageRejected { Get-AmeModelPackages $untrusted }


Invoke-AmeAcceptanceScratch -Name 'classification-model-distribution' -Action {
    param($scratch)
    $source = Join-Path $scratch 'source'
    [void][IO.Directory]::CreateDirectory($source)
    $fixture = $manifest | ConvertTo-Json -Depth 8 | ConvertFrom-Json
    foreach ($family in Get-AmeModelPackages $fixture) {
        $directory = Join-Path $source $family.package
        [void][IO.Directory]::CreateDirectory($directory)
        foreach ($artifact in $family.files) {
            $path = Join-Path $directory $artifact.name
            [IO.File]::WriteAllText($path, "fixture $($artifact.name)", [Text.UTF8Encoding]::new($false))
            $artifact.length = (Get-Item -LiteralPath $path).Length
            $artifact.sha256 = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
        }
    }
    $single = Join-Path $source $fixture.package
    $output = Join-Path $scratch 'prepared'
    New-AmeClassificationModelsDirectory $output $single $fixture
    Assert-AmeClassificationModelsDirectory $output $fixture
    New-AmeClassificationModelsDirectory $output $single $fixture
    foreach ($notice in $fixture.notices) {
        if (!(Test-Path -LiteralPath (Join-Path $output $notice.name))) { throw 'Model attribution was omitted' }
    }
    $tagged = Join-Path $scratch 'tagged-metadata'
    [void][IO.Directory]::CreateDirectory((Join-Path $tagged 'installation'))
    [void][IO.Directory]::CreateDirectory((Join-Path $tagged 'vision'))
    $taggedManifest = $fixture | ConvertTo-Json -Depth 8 | ConvertFrom-Json
    foreach ($family in Get-AmeModelPackages $taggedManifest) {
        foreach ($notice in $family.notices) {
            $file = if ($notice.name -eq 'LICENSE-2.0.txt') { 'installation/LICENSE-2.0.txt' }
                elseif ($family.package -like 'ppocr5-*') { 'vision/NOTICE.txt' }
                elseif ($family.package -like 'yunet-*') { 'vision/people-notice.txt' }
                else { 'installation/NOTICE.txt' }
            $path = Join-Path $tagged $file
            [IO.File]::WriteAllText($path, "tagged attribution $file", [Text.UTF8Encoding]::new($false))
            $notice.length = (Get-Item -LiteralPath $path).Length
            $notice.sha256 = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
        }
    }
    $taggedManifest | ConvertTo-Json -Depth 8 | Set-Content (Join-Path $tagged 'model_distribution.json') -Encoding utf8
    $taggedOutput = Join-Path $scratch 'tagged-payload'
    & (Join-Path $PSScriptRoot 'release_prepare_classification_models.ps1') `
        -OutputDirectory $taggedOutput -SourceDirectory $source -MetadataDirectory $tagged
    if (@(Get-AmeClassificationModelsPayload $taggedOutput -Manifest $taggedManifest).Count -ne 13) {
        throw 'Tagged model metadata did not produce the complete installer inventory'
    }
    foreach ($family in $taggedManifest.photoIndexes) {
        $model = Join-Path (Join-Path $taggedOutput $family.package) $family.files[0].name
        $original = [IO.File]::ReadAllBytes($model)
        [IO.File]::WriteAllBytes($model, [byte[]]::new($original.Length))
        Assert-ModelPackageRejected { Get-AmeClassificationModelsPayload $taggedOutput $taggedManifest }
        [IO.File]::WriteAllBytes($model, $original)
    }
    $first = Join-Path $output $fixture.files[0].name
    [IO.File]::WriteAllText($first, 'damaged', [Text.UTF8Encoding]::new($false))
    Assert-ModelPackageRejected { New-AmeClassificationModelsDirectory $output $single $fixture }
    [IO.File]::Copy((Join-Path $single $fixture.files[0].name), $first, $true)
    $extra = Join-Path $output 'unexpected.txt'
    [IO.File]::WriteAllText($extra, 'unexpected', [Text.UTF8Encoding]::new($false))
    Assert-ModelPackageRejected { Assert-AmeClassificationModelsDirectory $output $fixture }
    Remove-Item -LiteralPath $extra
    $missing = Join-Path $output $fixture.notices[1].name
    Remove-Item -LiteralPath $missing
    Assert-ModelPackageRejected { Assert-AmeClassificationModelsDirectory $output $fixture }
    $invalid = $fixture | ConvertTo-Json -Depth 8 | ConvertFrom-Json
    $invalid.files[0].name = '../outside'
    Assert-ModelPackageRejected { New-AmeClassificationModelsDirectory (Join-Path $scratch 'unsafe') $source $invalid }
    Assert-ModelPackageRejected { New-AmeClassificationModelsDirectory (Split-Path -Parent $PSScriptRoot) $single $fixture }
    $interrupted = Join-Path $scratch 'interrupted'
    $brokenSource = Join-Path $single $fixture.files[1].name
    [IO.File]::WriteAllText($brokenSource, 'truncated', [Text.UTF8Encoding]::new($false))
    Assert-ModelPackageRejected { New-AmeClassificationModelsDirectory $interrupted $single $fixture }
    if ((Test-Path -LiteralPath $interrupted) -or @(Get-ChildItem -LiteralPath $scratch -Force | Where-Object Name -Like '.classification-models-*').Count -ne 0) {
        throw 'Failed model preparation left staging payloads behind'
    }
    $stream = [IO.MemoryStream]::new([byte[]](1, 2, 3, 4))
    try {
        Assert-ModelPackageRejected { Copy-AmeModelArtifactStream $stream (Join-Path $scratch 'oversized') 3 ([Threading.CancellationToken]::None) }
    } finally { $stream.Dispose() }
}
Write-Host 'Model payload reuse, notices, tamper, omission, bounds and interrupted cleanup passed'
