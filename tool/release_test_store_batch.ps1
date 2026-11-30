$ErrorActionPreference = 'Stop'

Invoke-AmeAcceptanceScratch -Name 'store-publication-batch' -Action {
    param($scratch)
    $directories = @{}
    $receipts = @{}
    foreach ($architecture in @('x64', 'arm64')) {
        $directory = Join-Path $scratch $architecture
        [void][IO.Directory]::CreateDirectory($directory)
        $directories[$architecture] = $directory
        $manifestPath = Join-Path $directory 'AppxManifest.xml'
        New-AmeMsixManifest $manifestPath '1.1.4.0' -Architecture $architecture
        $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding utf8
        $content = "candidate-$architecture"
        $hash = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($content))).ToLowerInvariant()
        $receipt = [pscustomobject]@{
            format = 'cedarflake-ame-msix-v1'; sourceCommit = 'a' * 40; dirtyWorktree = $false
            sourceEvidenceFormat = 'cedarflake-ame-unsigned-v1'; releaseTag = 'v0.1.0-beta.1'; architecture = $architecture
            applicationVersion = '0.1.0-beta.1+4'; packageVersion = '1.1.4.0'; identity = Get-AmeMsixIdentity
            fileName = "Cedarflake-Ame-v0.1.0-beta.1-windows-$architecture.msix"; sha256 = ''
            payload = @('cedarflake_ame.exe', 'data/app.so') | ForEach-Object {
                [pscustomobject]@{ relativePath = $_; length = $content.Length; sha256 = $hash }
            }
            generatedPayload = @([pscustomobject]@{
                relativePath = 'AppxManifest.xml'; length = [Text.Encoding]::UTF8.GetByteCount($manifest)
                sha256 = (Get-FileHash -LiteralPath $manifestPath -Algorithm SHA256).Hash.ToLowerInvariant()
            })
        }
        $package = Join-Path $directory $receipt.fileName
        New-StoreTestArchive $package $manifest $content
        $receipt.sha256 = (Get-FileHash -LiteralPath $package -Algorithm SHA256).Hash.ToLowerInvariant()
        $receipt | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $directory 'msix-package.json') -Encoding utf8
        $receipts[$architecture] = $receipt
    }
    $inputs = @{ PackageDirectory = $directories.x64; CompanionPackageDirectory = $directories.arm64; Architecture = 'all' }
    $fixture = @{
        Requests = [Collections.Generic.List[string]]::new()
        HasOtherDraft = $false; FailBinding = $false; FailUpload = $false; ChangeCompanion = $false
        Draft = $null
    }
    function New-StoreBatchDraft {
        [pscustomobject]@{
            id = '1234'; status = 'PendingCommit'; notesForCertification = "Existing review notes`nAme package SHA-256: $('c' * 64)"
            targetPublishMode = 'Manual'; fileUploadUrl = 'https://example.blob.core.windows.net/package?fixture'
            listings = @{ 'en-us' = @{ title = 'Ame'; description = 'Keep this listing' } }
            pricing = @{ priceId = 'Free'; marketSpecificPricings = @{ US = 'Free' } }
            enterpriseLicensing = 'Online'; applicationCategory = 'PhotoAndVideo'
            applicationPackages = @(
                [pscustomobject]@{ fileName = 'old-x64.msix'; architecture = 'x64'; version = '1.1.3.0'; fileStatus = 'Uploaded' }
                [pscustomobject]@{ fileName = 'old-arm64.msix'; architecture = 'ARM64'; version = '1.1.3.0'; fileStatus = 'Uploaded' }
                [pscustomobject]@{ fileName = 'other-x86.msix'; architecture = 'x86'; version = '1.1.3.0'; fileStatus = 'Uploaded' }
            )
        }
    }
    function Invoke-RestMethod {
        param($Method, $Uri, $Headers, $TimeoutSec, $MaximumRedirection, $ContentType, $Body)
        $fixture.Requests.Add("$Method $(([uri]$Uri).AbsolutePath)")
        if ($Uri -like 'https://login.microsoftonline.com/*') { return @{ access_token = 'fixture-token' } }
        $path = ([uri]$Uri).AbsolutePath
        if ($path -eq '/v1.0/my/applications/9NRXBZ70WGVX') {
            return [pscustomobject]@{
                lastPublishedApplicationSubmission = @{ id = '1000' }
                pendingApplicationSubmission = $(if ($fixture.HasOtherDraft) { @{ id = '9999' } } else { $null })
            }
        }
        if ($path.EndsWith('/submissions') -and $Method -eq 'Post') {
            return ($fixture.Draft | ConvertTo-Json -Depth 20 | ConvertFrom-Json)
        }
        if ($path.EndsWith('/commit')) { $fixture.Draft.status = 'Certification'; return @{} }
        if ($path.EndsWith('/status')) { return @{ status = $fixture.Draft.status } }
        if ($Method -eq 'Put') {
            if ($fixture.FailBinding) { throw 'Controlled binding interruption' }
            $fixture.Draft = [Text.Encoding]::UTF8.GetString($Body) | ConvertFrom-Json
        }
        return ($fixture.Draft | ConvertTo-Json -Depth 20 | ConvertFrom-Json)
    }
    function Invoke-WebRequest {
        param($Method, $Uri, $InFile, $ContentType, $Headers, $TimeoutSec, $MaximumRedirection)
        if ($Method -ne 'Put' -or $Headers['x-ms-blob-type'] -cne 'BlockBlob') { throw 'Batch did not use the blob upload contract' }
        $zip = [IO.Compression.ZipFile]::OpenRead($InFile)
        try {
            if ($zip.Entries.Count -ne 2) { throw 'Batch ZIP must contain exactly the two admitted MSIX packages' }
            foreach ($receipt in $receipts.Values) {
                $entry = $zip.GetEntry($receipt.fileName)
                if ($null -eq $entry) { throw 'Batch ZIP lost an architecture' }
                $stream = $entry.Open()
                try { $hash = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($stream)) }
                finally { $stream.Dispose() }
                if ($hash -ine $receipt.sha256) { throw 'Batch ZIP changed the admitted package bytes' }
            }
        } finally { $zip.Dispose() }
        $fixture.Requests.Add('Upload batch')
        if ($fixture.FailUpload) { throw 'Controlled upload interruption' }
        if ($fixture.ChangeCompanion) {
            $fixture.Draft.applicationPackages[-1].fileName = 'replacement.msix'
        }
    }
    function Assert-NoStoreBatchMutation {
        if (@($fixture.Requests | Where-Object { $_ -match '^(Post /v1|Put |Upload)' }).Count -ne 0) {
            throw 'Rejected or read-only batch operation changed Store state'
        }
    }
    $credentials = @{}
    foreach ($name in @('AME_STORE_TENANT_ID', 'AME_STORE_CLIENT_ID', 'AME_STORE_CLIENT_SECRET')) {
        $credentials[$name] = [Environment]::GetEnvironmentVariable($name)
        [Environment]::SetEnvironmentVariable($name, '00000000-0000-0000-0000-000000000001')
    }
    try {
        $companionReceiptPath = Join-Path $directories.arm64 'msix-package.json'
        foreach ($case in @('sourceCommit', 'releaseTag', 'applicationVersion', 'packageVersion', 'identity', 'architecture', 'sha256')) {
            $changed = $receipts.arm64 | ConvertTo-Json -Depth 8 | ConvertFrom-Json
            switch ($case) {
                'sourceCommit' { $changed.sourceCommit = 'b' * 40 }
                'releaseTag' {
                    $changed.releaseTag = 'v0.1.0-beta.2'
                    $changed.applicationVersion = '0.1.0-beta.2+4'
                    $changed.fileName = 'Cedarflake-Ame-v0.1.0-beta.2-windows-arm64.msix'
                }
                'applicationVersion' { $changed.applicationVersion = '0.1.0-beta.1+5'; $changed.packageVersion = '1.1.5.0' }
                'packageVersion' { $changed.packageVersion = '1.1.5.0' }
                'identity' { $changed.identity.familyName = 'another_family' }
                'architecture' { $changed.architecture = 'x64' }
                'sha256' { $changed.sha256 = 'f' * 64 }
            }
            $changed | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $companionReceiptPath -Encoding utf8
            $fixture.Requests.Clear()
            Assert-StoreRejected {
                & (Join-Path $PSScriptRoot 'release_submit_store.ps1') @inputs -Operation Submit -OutputDirectory (Join-Path $scratch "reject-$case")
            } "batch with mismatched $case"
            if ($fixture.Requests.Count -ne 0) { throw 'Invalid batch reached authentication or Store before admission' }
            foreach ($architecture in @('x64', 'arm64')) {
                $path = Join-Path $directories[$architecture] $receipts[$architecture].fileName
                $released = [IO.File]::Open($path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::None)
                $released.Dispose()
            }
        }
        $receipts.arm64 | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $companionReceiptPath -Encoding utf8
        foreach ($invalidInputs in @(
            @{ PackageDirectory = $directories.x64; Architecture = 'all' },
            @{ PackageDirectory = $directories.x64; Architecture = 'x64'; CompanionPackageDirectory = $directories.arm64 },
            @{ PackageDirectory = $directories.x64; Architecture = 'all'; CompanionPackageDirectory = (Join-Path $scratch 'missing') }
        )) {
            Assert-StoreRejected {
                & (Join-Path $PSScriptRoot 'release_submit_store.ps1') @invalidInputs -Operation Submit -OutputDirectory (Join-Path $scratch 'invalid-inputs')
            } 'incomplete or ambiguous architecture inputs'
        }
        if ($fixture.Requests.Count -ne 0) { throw 'Invalid architecture inputs contacted Store' }

        $fixture.Draft = New-StoreBatchDraft
        $output = Join-Path $scratch 'submitted'
        & (Join-Path $PSScriptRoot 'release_submit_store.ps1') @inputs -Operation Submit -OutputDirectory $output
        foreach ($pattern in @('Post */submissions', 'Put */submissions/1234', 'Upload batch', 'Post */commit')) {
            if (@($fixture.Requests | Where-Object { $_ -like $pattern }).Count -ne 1) {
                throw "Batch must perform exactly one $pattern"
            }
        }
        $draft = $fixture.Draft
        if ($draft.applicationPackages.Count -ne 5 -or
            $draft.applicationPackages[0].fileStatus -cne 'PendingDelete' -or
            $draft.applicationPackages[1].fileStatus -cne 'PendingDelete' -or
            $draft.applicationPackages[2].fileStatus -cne 'Uploaded' -or
            $draft.listings.'en-us'.description -cne 'Keep this listing' -or
            $draft.pricing.marketSpecificPricings.US -cne 'Free' -or
            $draft.enterpriseLicensing -cne 'Online' -or $draft.applicationCategory -cne 'PhotoAndVideo' -or
            -not $draft.notesForCertification.StartsWith('Existing review notes') -or $draft.targetPublishMode -cne 'Immediate') {
            throw 'Batch replacement changed a listing, policy or unrelated architecture'
        }
        $record = Get-Content -LiteralPath (Join-Path $output 'store-submission.json') -Raw -Encoding utf8 | ConvertFrom-Json
        if ($record.format -cne 'cedarflake-ame-store-submission-batch-v1' -or $record.packages.Count -ne 2 -or
            $record.submissionId -cne '1234' -or $record.status -cne 'Certification') { throw 'Batch recovery receipt lost its shared identity' }
        foreach ($architecture in @('x64', 'arm64')) {
            Assert-AmeStoreSubmissionIdentity $draft $receipts[$architecture]
            $record = Get-Content -LiteralPath (Join-Path $output "store-submission-$architecture.json") -Raw -Encoding utf8 | ConvertFrom-Json
            if ($record.format -cne 'cedarflake-ame-store-submission-v1' -or $record.submissionId -cne '1234' -or
                $record.packageSha256 -cne $receipts[$architecture].sha256 -or $record.architecture -cne $architecture) {
                throw 'Batch submission lost its compatible per-package recovery receipt'
            }
            $fixture.Requests.Clear()
            & (Join-Path $PSScriptRoot 'release_submit_store.ps1') -PackageDirectory $directories[$architecture] `
                -Architecture $architecture -Operation Status -SubmissionId 1234 -OutputDirectory (Join-Path $scratch "status-$architecture")
            Assert-NoStoreBatchMutation
        }
        $fixture.Requests.Clear()
        & (Join-Path $PSScriptRoot 'release_submit_store.ps1') @inputs -Operation Submit -SubmissionId 1234 -OutputDirectory (Join-Path $scratch 'resumed')
        Assert-NoStoreBatchMutation
        $fixture.Requests.Clear()
        Assert-StoreRejected {
            & (Join-Path $PSScriptRoot 'release_submit_store.ps1') -PackageDirectory $directories.x64 -Architecture x64 `
                -Operation Submit -SubmissionId 1234 -OutputDirectory (Join-Path $scratch 'partial-resume')
        } 'single-package recovery of a dual-package submission'
        Assert-NoStoreBatchMutation

        $fixture.Draft = New-StoreBatchDraft
        $fixture.FailBinding = $true
        $fixture.Requests.Clear()
        $unbound = Join-Path $scratch 'binding-failed'
        Assert-StoreRejected {
            & (Join-Path $PSScriptRoot 'release_submit_store.ps1') @inputs -Operation Submit -OutputDirectory $unbound
        } 'interrupted package-binding update'
        $record = Get-Content -LiteralPath (Join-Path $unbound 'store-submission.json') -Raw -Encoding utf8 | ConvertFrom-Json
        if ($record.submissionId -cne '1234' -or $record.packages.Count -ne 2 -or
            @($fixture.Requests | Where-Object { $_ -ceq 'Upload batch' -or $_ -like 'Post */commit' }).Count -ne 0) {
            throw 'Binding failure lost the exact draft ID or started publication'
        }
        $fixture.FailBinding = $false
        $fixture.Requests.Clear()
        Assert-StoreRejected {
            & (Join-Path $PSScriptRoot 'release_submit_store.ps1') @inputs -Operation Submit -SubmissionId 1234 `
                -OutputDirectory (Join-Path $scratch 'unbound-recovery')
        } 'automatic adoption of an unbound draft'
        Assert-NoStoreBatchMutation

        $fixture.Draft = New-StoreBatchDraft
        $fixture.FailUpload = $true
        $fixture.Requests.Clear()
        $interrupted = Join-Path $scratch 'interrupted'
        Assert-StoreRejected {
            & (Join-Path $PSScriptRoot 'release_submit_store.ps1') @inputs -Operation Submit -OutputDirectory $interrupted
        } 'interrupted batch upload'
        $record = Get-Content -LiteralPath (Join-Path $interrupted 'store-submission.json') -Raw -Encoding utf8 | ConvertFrom-Json
        if ($record.submissionId -cne '1234' -or $record.packages.Count -ne 2 -or
            @($fixture.Requests | Where-Object { $_ -like 'Post */commit' }).Count -ne 0) {
            throw 'Upload failure lost recovery identity or committed incomplete work'
        }
        $fixture.FailUpload = $false
        $fixture.Requests.Clear()
        & (Join-Path $PSScriptRoot 'release_submit_store.ps1') @inputs -Operation Submit -SubmissionId 1234 -OutputDirectory (Join-Path $scratch 'upload-resumed')
        if (@($fixture.Requests | Where-Object { $_ -like 'Post */submissions' -or $_ -like 'Put *' }).Count -ne 0 -or
            @($fixture.Requests | Where-Object { $_ -ceq 'Upload batch' }).Count -ne 1 -or
            @($fixture.Requests | Where-Object { $_ -like 'Post */commit' }).Count -ne 1) {
            throw 'Pending batch recovery did not reuse its exact draft and both packages'
        }

        $fixture.Draft = New-StoreBatchDraft
        $fixture.ChangeCompanion = $true
        $fixture.Requests.Clear()
        Assert-StoreRejected {
            & (Join-Path $PSScriptRoot 'release_submit_store.ps1') @inputs -Operation Submit -OutputDirectory (Join-Path $scratch 'changed-during-upload')
        } 'companion replaced during upload'
        if (@($fixture.Requests | Where-Object { $_ -like 'Post */commit' }).Count -ne 0) { throw 'Changed companion was committed' }
        $fixture.ChangeCompanion = $false
        $fixture.HasOtherDraft = $true
        $fixture.Requests.Clear()
        Assert-StoreRejected {
            & (Join-Path $PSScriptRoot 'release_submit_store.ps1') @inputs -Operation Submit -OutputDirectory (Join-Path $scratch 'foreign-draft')
        } 'a foreign pending draft'
        Assert-NoStoreBatchMutation
    } finally {
        foreach ($name in $credentials.Keys) { [Environment]::SetEnvironmentVariable($name, $credentials[$name]) }
    }
}
Write-Host 'Store dual-architecture admission, upload, recovery and preservation contracts passed'
