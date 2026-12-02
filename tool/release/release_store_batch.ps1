$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

class AmeStoreSubmissionBatch : System.IDisposable {
    [object[]]$Receipts
    [string[]]$PackagePaths
    [IO.FileStream[]]$Leases
    [string]$Marker

    [void] Dispose() {
        foreach ($lease in $this.Leases) { $lease.Dispose() }
        $this.Leases = @()
    }
}

function Open-AmeStoreSubmissionBatch {
    param([Parameter(Mandatory)][string]$PackageDirectory,
        [ValidateSet('x64', 'arm64', 'all')][string]$Architecture = 'x64',
        [string]$CompanionPackageDirectory)
    if (($Architecture -ceq 'all') -ne (-not [string]::IsNullOrWhiteSpace($CompanionPackageDirectory))) {
        throw 'Submitting all architectures requires an ARM64 companion directory; single-architecture operations cannot supply one'
    }
    $directories = @($PackageDirectory)
    $architectures = @($Architecture)
    if ($Architecture -ceq 'all') {
        $directories += $CompanionPackageDirectory
        $architectures = @('x64', 'arm64')
    }
    $batch = [AmeStoreSubmissionBatch]::new()
    $batch.Receipts = @()
    $batch.PackagePaths = @()
    $batch.Leases = @()
    try {
        $identity = Get-AmeMsixIdentity
        $identityFields = @('name', 'publisher', 'publisherDisplayName', 'displayName', 'familyName', 'applicationId', 'storeId')
        for ($index = 0; $index -lt $directories.Count; $index++) {
            $receipt = Read-AmeStorePackageReceipt (Join-Path $directories[$index] 'msix-package.json') `
                -Architecture $architectures[$index]
            foreach ($field in $identityFields) {
                if ($receipt.identity.$field -cne $identity.$field) { throw "Store package identity differs: $field" }
            }
            if ($index -gt 0) {
                foreach ($field in @('releaseTag', 'sourceCommit', 'applicationVersion', 'packageVersion')) {
                    if ($receipt.$field -cne $batch.Receipts[0].$field) { throw "Store submission packages differ: $field" }
                }
            }
            $path = Join-Path $directories[$index] $receipt.fileName
            $batch.Leases += [IO.FileStream]::new($path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
            if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ine $receipt.sha256) { throw 'Store upload package changed' }
            Assert-AmeMsixArchive $path (@($receipt.payload) + @($receipt.generatedPayload))
            Assert-AmeStoreApplicationArchive $path $receipt
            $batch.Receipts += $receipt
            $batch.PackagePaths += $path
        }
        $first = $batch.Receipts[0]
        $identityBinding = [ordered]@{}
        foreach ($field in $identityFields) { $identityBinding[$field] = $identity.$field }
        $binding = [ordered]@{
            releaseTag = $first.releaseTag; sourceCommit = $first.sourceCommit
            applicationVersion = $first.applicationVersion; packageVersion = $first.packageVersion
            identity = $identityBinding
            packages = @($batch.Receipts | ForEach-Object {
                [ordered]@{ architecture = $_.architecture; fileName = $_.fileName; sha256 = $_.sha256 }
            })
        }
        $bytes = [Text.Encoding]::UTF8.GetBytes(($binding | ConvertTo-Json -Depth 8 -Compress))
        $digest = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)).ToLowerInvariant()
        $batch.Marker = "Ame submission batch SHA-256: $digest"
        return $batch
    } catch {
        $batch.Dispose()
        throw
    }
}

function Set-AmeStoreSubmissionBatch {
    param([object]$Submission, [AmeStoreSubmissionBatch]$Batch)
    $architectures = @($Batch.Receipts | ForEach-Object { $_.architecture })
    foreach ($package in $Submission.applicationPackages) {
        if ($package.architecture -iin $architectures) { $package.fileStatus = 'PendingDelete' }
    }
    $Submission.applicationPackages = @($Submission.applicationPackages) + @($Batch.Receipts | ForEach-Object {
        [pscustomobject]@{
            fileName = $_.fileName; fileStatus = 'PendingUpload'
            minimumDirectXVersion = 'None'; minimumSystemRam = 'None'
        }
    })
    $notes = @(([string]$Submission.notesForCertification).Split("`n") | Where-Object {
        $_ -notmatch '^Ame (?:package|submission batch) SHA-256: [0-9a-f]{64}\r?$'
    })
    $markers = @($Batch.Receipts | ForEach-Object { "Ame package SHA-256: $($_.sha256)" })
    $Submission.notesForCertification = ($notes + $markers + $Batch.Marker) -join "`n"
    $Submission.targetPublishMode = 'Immediate'
    return $Submission
}

function Assert-AmeStoreSubmissionBatch {
    param([object]$Submission, [AmeStoreSubmissionBatch]$Batch, [switch]$ForMutation)
    foreach ($receipt in $Batch.Receipts) { Assert-AmeStoreSubmissionIdentity $Submission $receipt }
    if (-not $ForMutation) { return }
    $notes = @(([string]$Submission.notesForCertification).Split("`n") | ForEach-Object { $_.TrimEnd("`r") })
    $markers = @($notes | Where-Object { $_.StartsWith('Ame submission batch SHA-256: ') })
    if ($markers.Count -eq 0 -and $Batch.Receipts.Count -eq 1) {
        # Older single-package submissions predate batch markers; a multi-package draft
        # cannot be resumed with only one of its inputs.
        $packageMarkers = @($notes | Where-Object { $_.StartsWith('Ame package SHA-256: ') })
        if ($packageMarkers.Count -ne 1) { throw 'Store recovery requires every package in the recorded submission' }
    } elseif ($markers.Count -ne 1 -or $markers[0] -cne $Batch.Marker) {
        throw 'Store submission batch differs; resume with all original package inputs'
    }
    $names = @($Batch.Receipts | ForEach-Object { $_.fileName })
    if (@($Submission.applicationPackages | Where-Object {
        $_.fileStatus -ceq 'PendingUpload' -and $_.fileName -cnotin $names
    }).Count -gt 0) { throw 'Store draft contains an upload outside the admitted batch' }
}

function Save-AmeStoreSubmissionBatchReceipt {
    param([string]$OutputDirectory, [AmeStoreSubmissionBatch]$Batch, [string]$SubmissionId, [string]$Status)
    $path = Join-Path $OutputDirectory 'store-submission.json'
    if ($Batch.Receipts.Count -eq 1) {
        Save-AmeStoreSubmissionReceipt $path $Batch.Receipts[0] $SubmissionId $Status
        return
    }
    foreach ($receipt in $Batch.Receipts) {
        Save-AmeStoreSubmissionReceipt (Join-Path $OutputDirectory "store-submission-$($receipt.architecture).json") `
            $receipt $SubmissionId $Status
    }
    $first = $Batch.Receipts[0]
    $record = [ordered]@{
        format = 'cedarflake-ame-store-submission-batch-v1'
        storeId = $first.identity.storeId; submissionId = $SubmissionId; status = $Status
        releaseTag = $first.releaseTag; sourceCommit = $first.sourceCommit
        applicationVersion = $first.applicationVersion; packageVersion = $first.packageVersion
        batchMarker = $Batch.Marker
        packages = @($Batch.Receipts | ForEach-Object {
            [ordered]@{ architecture = $_.architecture; fileName = $_.fileName; packageSha256 = $_.sha256 }
        })
    }
    [IO.File]::WriteAllText($path, ($record | ConvertTo-Json -Depth 8), [Text.UTF8Encoding]::new($false))
}
