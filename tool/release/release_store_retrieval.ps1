$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'release_store_identity.ps1')
. (Join-Path $PSScriptRoot 'release_store_artifacts.ps1')
. (Join-Path $PSScriptRoot 'release_store_download.ps1')

function Read-AmeStoreRetrievalReceipt {
    param([string]$Repository, [string]$RunId, [string]$ArtifactId,
        [string]$Architecture, [string]$CacheDirectory, [string]$ScratchDirectory)
    $run = Read-AmeReleaseApi "repos/$Repository/actions/runs/$RunId"
    $artifact = Read-AmeReleaseApi "repos/$Repository/actions/artifacts/$ArtifactId"
    Assert-AmeStoreArtifactProducer $run $artifact $Repository Msix -Architecture $Architecture
    $cache = Assert-AmeAcceptanceScratchPath (Join-Path $CacheDirectory "$ArtifactId.zip")
    [void][IO.Directory]::CreateDirectory($CacheDirectory)
    if (-not (Test-Path -LiteralPath $cache)) {
        $partial = Assert-AmeAcceptanceScratchPath "$cache.partial"
        $ProgressPreference = 'SilentlyContinue'
        $token = $env:GH_TOKEN
        if (-not $token) {
            $token = (& gh auth token) -join ''
            if ($LASTEXITCODE -ne 0 -or -not $token) { throw 'GitHub authentication is required for the candidate artifact' }
        }
        try {
            Invoke-WebRequest -Uri "https://api.github.com/repos/$Repository/actions/artifacts/$ArtifactId/zip" `
                -Headers @{ Authorization = "Bearer $token"; Accept = 'application/vnd.github+json' } `
                -OutFile $partial -Resume -TimeoutSec 300
            if ('sha256:' + (Get-FileHash -LiteralPath $partial -Algorithm SHA256).Hash.ToLowerInvariant() -cne $artifact.digest) {
                throw 'Store candidate transport digest changed'
            }
            [IO.File]::Move($partial, $cache, $false)
        } finally { $token = $null }
    }
    $lease = [IO.FileStream]::new($cache, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
    try {
        if ('sha256:' + (Get-FileHash -LiteralPath $cache -Algorithm SHA256).Hash.ToLowerInvariant() -cne $artifact.digest) {
            throw 'Cached Store candidate differs from its GitHub artifact digest'
        }
        $archive = [IO.Compression.ZipArchive]::new($lease, [IO.Compression.ZipArchiveMode]::Read, $true)
        try {
            $entries = @($archive.Entries | Where-Object FullName -CEQ 'msix-package.json')
            if ($entries.Count -ne 1 -or $entries[0].Length -gt 1MB) { throw 'Store candidate has no unique bounded receipt' }
            $path = Join-Path $ScratchDirectory "msix-package-$Architecture.json"
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entries[0], $path, $false)
        } finally { $archive.Dispose() }
    } finally { $lease.Dispose() }
    return Read-AmeStorePackageReceipt $path -Architecture $Architecture
}

function Invoke-AmeStoreRetrieval {
    param([string]$Repository, [object]$Receipt, [string]$RunId, [string]$ArtifactId,
        [string]$OutputDirectory, [string]$ScratchDirectory, [switch]$Publish)
    Assert-AmeStoreReleaseTag $Repository $Receipt
    $download = Get-AmeStoreDownload $Receipt
    $fileName = "Cedarflake-Ame-$($Receipt.releaseTag)-windows-$($Receipt.architecture)-store.msix"
    $destination = Join-Path $OutputDirectory $fileName
    Receive-AmeStoreDownload $download $destination
    $lease = [IO.FileStream]::new($destination, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
    try {
        Assert-AmeStoreTransport $destination $download
        Assert-AmeStoreDownload $destination $Receipt $ScratchDirectory
        $signedReceipt = [ordered]@{
            format = 'cedarflake-ame-store-signed-v2'; storeId = $Receipt.identity.storeId
            packageRun = $RunId; packageArtifact = $ArtifactId
            releaseTag = $Receipt.releaseTag; sourceCommit = $Receipt.sourceCommit
            applicationVersion = $Receipt.applicationVersion; packageVersion = $Receipt.packageVersion
            architecture = $Receipt.architecture; unsignedPackageSha256 = $Receipt.sha256
            storePackageFullName = $download.PackageFullName; storeContentVersion = $download.ContentVersion
            fileName = $fileName; length = $lease.Length; sha256 = $download.Sha256
            retrievedAt = [DateTimeOffset]::UtcNow.ToString('o')
        }
        $receiptPath = Assert-AmeAcceptanceScratchPath (Join-Path $OutputDirectory "store-signed-$($Receipt.architecture).json")
        [IO.File]::WriteAllText($receiptPath, ($signedReceipt | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
        if ($Publish) { Publish-AmeStoreAsset $Repository $Receipt $destination }
        Write-Output $destination
    } finally { $lease.Dispose() }
}
