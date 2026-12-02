. (Join-Path $PSScriptRoot '../release_store_retrieval.ps1')

& {
    Assert-StoreRejected {
        & (Join-Path $PSScriptRoot '../../release_retrieve_store.ps1') -PackageRun 1 -PackageArtifact 1 `
            -OutputDirectory (Join-Path (Get-AmeRepositoryRoot) 'build/test/derived/temporary/store-retrieval/cache')
    } 'output inside disposable storage' 'cannot be inside disposable scratch storage'

    $identity = Get-AmeMsixIdentity
    $receipt = [pscustomobject]@{ identity = $identity; packageVersion = '1.1.7.0'; architecture = 'x64' }
    $category = '8354d101-8897-4ce8-9d7e-d3337d96ffe8'
    $package = [pscustomobject]@{
        PackageFullName = 'Cedarflake.Cedarflake-Ame_1.1.7.0_x64__t341beqjcwv0y'; PackageFormat = 'Msix'
        FulfillmentData = @{ ProductId = $identity.storeId; PackageFamilyName = $identity.familyName; WuCategoryId = $category }
    }
    $catalog = [pscustomobject]@{ Product = @{ ProductId = $identity.storeId
        DisplaySkuAvailabilities = @(@{ Sku = @{ Properties = @{ Packages = @($package) } } }) } }
    if ((Get-AmeStoreContentCategory $catalog $receipt) -cne $category) { throw 'Published candidate was not selected' }
    $receipt.architecture = 'arm64'
    Assert-StoreRejected { Get-AmeStoreContentCategory $catalog $receipt } 'another architecture' 'not uniquely available'
    $receipt.architecture = 'x64'
    $receipt.packageVersion = '1.1.6.0'
    Assert-StoreRejected { Get-AmeStoreContentCategory $catalog $receipt } 'a newer published version' 'not uniquely available'
    $receipt.packageVersion = '1.1.7.0'
    $package.FulfillmentData.ProductId = 'another-product'
    Assert-StoreRejected { Get-AmeStoreContentCategory $catalog $receipt } 'foreign package fulfillment' 'identity is invalid'
    $package.FulfillmentData.ProductId = $identity.storeId

    $file = [pscustomobject]@{
        FileMoniker = $package.PackageFullName; SizeInBytes = 7
        Hashes = @{ Sha256 = [Convert]::ToBase64String([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes('package'))) }
        Url = 'http://storeapps.f.tlu.dl.delivery.mp.microsoft.com/filestreamingservice/files/package.msix'
        ApplicabilityDetails = @{ Architectures = @('Amd64') }
    }
    $download = Select-AmeStoreDownload @($file) $receipt '0.0.1.2'
    if ($download.Length -ne 7 -or $download.PackageFullName -cne $package.PackageFullName) { throw 'Delivery package binding changed' }
    Assert-StoreRejected { Select-AmeStoreDownload @($file, $file) $receipt '0.0.1.2' } 'ambiguous delivery files' 'no unique package'
    foreach ($address in @('https://example.org/package.msix', 'http://storeapps.f.tlu.dl.delivery.mp.microsoft.com.evil.test/p',
        'http://storeapps.f.tlu.dl.delivery.mp.microsoft.com:81/p', 'file:///C:/package.msix')) {
        $file.Url = $address
        Assert-StoreRejected { Select-AmeStoreDownload @($file) $receipt '0.0.1.2' } 'a foreign delivery address' 'unexpected download address'
    }
    $file.Url = $download.Uri.AbsoluteUri
    $file.ApplicabilityDetails.Architectures = @('Arm64')
    Assert-StoreRejected { Select-AmeStoreDownload @($file) $receipt '0.0.1.2' } 'conflicting applicability' 'applicability differs'

    Invoke-AmeAcceptanceScratch -Name store-download-contract -Action {
        param($scratch)
        $path = Join-Path $scratch 'package.msix'
        [IO.File]::WriteAllText($path, 'package', [Text.UTF8Encoding]::new($false))
        function Invoke-WebRequest { throw 'A completed download must not contact the transport again' }
        Receive-AmeStoreDownload $download $path
        [IO.File]::WriteAllText($path, 'changed', [Text.UTF8Encoding]::new($false))
        Assert-StoreRejected { Receive-AmeStoreDownload $download $path } 'a corrupted cached package' 'delivery size or SHA-256'
        if ([IO.File]::ReadAllText($path) -cne 'changed') { throw 'Rejected cache was overwritten' }
        $newPath = Join-Path $scratch 'fresh.msix'
        function Invoke-WebRequest {
            param($Uri, $OutFile, [switch]$Resume, $TimeoutSec)
            if (-not $Resume) { throw 'Partial transfers must be resumable' }
            [IO.File]::WriteAllText($OutFile, 'package', [Text.UTF8Encoding]::new($false))
        }
        Receive-AmeStoreDownload $download $newPath
        if ([IO.File]::ReadAllText($newPath) -cne 'package' -or (Test-Path "$newPath.partial")) {
            throw 'Verified transfer was not promoted intact'
        }
        function Invoke-WebRequest {
            param($Uri, $OutFile, [switch]$Resume, $TimeoutSec)
            [IO.File]::WriteAllText($OutFile, 'truncated', [Text.UTF8Encoding]::new($false))
        }
        $badPath = Join-Path $scratch 'bad.msix'
        Assert-StoreRejected { Receive-AmeStoreDownload $download $badPath } 'a corrupted transfer' 'delivery size or SHA-256'
        if (Test-Path $badPath) { throw 'Unverified transfer was promoted' }
    }
}

Write-Host 'Store delivery identity, version, architecture, transport digest and cache boundaries passed'
