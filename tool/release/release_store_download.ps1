$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

class AmeStoreDownload {
    [string]$PackageFullName
    [string]$ContentVersion
    [uri]$Uri
    [long]$Length
    [string]$Sha256
}

function Get-AmeStoreContentCategory {
    param([object]$Catalog, [object]$Receipt)
    if ($Catalog.Product.ProductId -cne $Receipt.identity.storeId) { throw 'Store catalog returned another product' }
    $fullName = "$($Receipt.identity.name)_$($Receipt.packageVersion)_$($Receipt.architecture)__$($Receipt.identity.familyName.Split('_')[-1])"
    $categories = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($display in $Catalog.Product.DisplaySkuAvailabilities) {
        foreach ($package in $display.Sku.Properties.Packages) {
            if ($package.PackageFullName -cne $fullName) { continue }
            $fulfillment = $package.FulfillmentData
            if ($package.PackageFormat -cne 'Msix' -or $fulfillment.ProductId -cne $Receipt.identity.storeId -or
                $fulfillment.PackageFamilyName -cne $Receipt.identity.familyName -or
                $fulfillment.WuCategoryId -cnotmatch '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$') {
                throw 'Published Store package identity is invalid'
            }
            [void]$categories.Add($fulfillment.WuCategoryId)
        }
    }
    if ($categories.Count -ne 1) { throw 'The requested Store version and architecture are not uniquely available; retry after publication' }
    return @($categories)[0]
}

function Select-AmeStoreDownload {
    param([object[]]$Files, [object]$Receipt, [string]$ContentVersion)
    $fullName = "$($Receipt.identity.name)_$($Receipt.packageVersion)_$($Receipt.architecture)__$($Receipt.identity.familyName.Split('_')[-1])"
    $matches = @($Files | Where-Object FileMoniker -CEQ $fullName)
    if ($matches.Count -ne 1) { throw 'Store delivery has no unique package at the requested version and architecture' }
    $file = $matches[0]
    $uri = [uri]$file.Url
    if (-not $uri.IsAbsoluteUri -or $uri.Scheme -cnotin @('http', 'https') -or
        $uri.Host -cne 'storeapps.f.tlu.dl.delivery.mp.microsoft.com' -or
        -not $uri.IsDefaultPort -or $uri.UserInfo -or $uri.Fragment) { throw 'Store returned an unexpected download address' }
    $hash = [Convert]::FromBase64String($file.Hashes.Sha256)
    if ($hash.Length -ne 32 -or $file.SizeInBytes -le 0 -or $file.SizeInBytes -gt 2GB) {
        throw 'Store download size or digest is invalid'
    }
    $architecture = if ($Receipt.architecture -ceq 'x64') { 'Amd64' } else { 'Arm64' }
    if (@($file.ApplicabilityDetails.Architectures) -cnotcontains $architecture) { throw 'Store download applicability differs' }
    $download = [AmeStoreDownload]::new()
    $download.PackageFullName = $fullName
    $download.ContentVersion = $ContentVersion
    $download.Uri = $uri
    $download.Length = $file.SizeInBytes
    $download.Sha256 = [Convert]::ToHexString($hash).ToLowerInvariant()
    return $download
}

function Get-AmeStoreDownload {
    param([object]$Receipt)
    $catalog = Invoke-RestMethod -Uri "https://displaycatalog.mp.microsoft.com/v7.0/products/$($Receipt.identity.storeId)?market=US&languages=en-US" -TimeoutSec 30
    $category = Get-AmeStoreContentCategory $catalog $Receipt
    $content = "https://storeapps.api.cdp.microsoft.com/api/v2/contents/storeapps/namespaces/default/names/$category"
    $latest = Invoke-RestMethod -Uri "$content/versions/latest?action=select" -Method Post `
        -ContentType 'application/json' -Body '{"TargetingAttributes":{}}' -TimeoutSec 30
    $version = [string]$latest.ContentId.Version
    if ($latest.ContentId.Namespace -cne 'default' -or $latest.ContentId.Name -cne $category -or
        $version -cnotmatch '^[0-9]+(\.[0-9]+){3}$') { throw 'Store delivery content identity is invalid' }
    $files = Invoke-RestMethod -Uri "$content/versions/$version/files?action=GenerateDownloadInfo" `
        -Method Post -ContentType 'application/json' -Body '' -TimeoutSec 30
    return Select-AmeStoreDownload @($files) $Receipt $version
}

function Assert-AmeStoreTransport {
    param([string]$Path, [AmeStoreDownload]$Download)
    $file = Get-Item -LiteralPath $Path
    if ($file.Length -ne $Download.Length -or
        (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -ine $Download.Sha256) {
        throw 'Store package differs from the delivery size or SHA-256 digest'
    }
}

function Receive-AmeStoreDownload {
    param([AmeStoreDownload]$Download, [string]$Path)
    $destination = Assert-AmeAcceptanceScratchPath $Path
    if (Test-Path -LiteralPath $destination) {
        Assert-AmeStoreTransport $destination $Download
        Write-Host "Reusing verified Store download: $([IO.Path]::GetFileName($destination))"
        return
    }
    $partial = Assert-AmeAcceptanceScratchPath "$destination.partial"
    $ProgressPreference = 'SilentlyContinue'
    # Delivery URLs may use HTTP. The independently retrieved HTTPS digest is mandatory
    # before promoting the file; package signature and payload admission follow separately.
    Invoke-WebRequest -Uri $Download.Uri -OutFile $partial -Resume -TimeoutSec 300
    Assert-AmeStoreTransport $partial $Download
    [IO.File]::Move($partial, $destination, $false)
}
