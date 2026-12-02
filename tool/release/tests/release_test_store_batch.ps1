$ErrorActionPreference = 'Stop'

Invoke-AmeAcceptanceScratch -Name 'store-publication-batch' -Action {
    param($scratch)
    $notesRoot = Join-Path $scratch 'release-notes'
    New-StoreTestReleaseNotes $notesRoot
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
    $inputs = @{ PackageDirectory = $directories.x64; CompanionPackageDirectory = $directories.arm64; Architecture = 'all'; ReleaseNotesRoot = $notesRoot }
    $fixture = @{
        Requests = [Collections.Generic.List[string]]::new()
        HasOtherDraft = $false; FailBinding = $false; FailUpload = $false; ChangeCompanion = $false
        PendingId = '9999'; PublishedId = '1000'; PendingResponseId = '9999'
        ChangeNotesAt = ''; PublishedResponseId = '1000'
        Draft = $null
    }
    function New-StoreBatchDraft {
        [pscustomobject]@{
            id = '1234'; status = 'PendingCommit'; notesForCertification = "Existing review notes`nAme package SHA-256: $('c' * 64)"
            targetPublishMode = 'Manual'; fileUploadUrl = 'https://example.blob.core.windows.net/package?fixture'
            listings = New-StoreTestListings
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
                lastPublishedApplicationSubmission = @{ id = $fixture.PublishedId }
                pendingApplicationSubmission = $(if ($fixture.HasOtherDraft) { @{ id = $fixture.PendingId } } else { $null })
            }
        }
        if ($path.EndsWith('/submissions') -and $Method -eq 'Post') {
            return ($fixture.Draft | ConvertTo-Json -Depth 20 | ConvertFrom-Json)
        }
        if ($path.EndsWith('/commit')) { $fixture.Draft.status = 'Certification'; return @{} }
        if ($path.EndsWith('/status')) { return @{ status = $fixture.Draft.status } }
        if (-not $fixture.HasOtherDraft -and $path.EndsWith('/submissions/1000')) {
            $published = $fixture.Draft | ConvertTo-Json -Depth 20 | ConvertFrom-Json
            $published.id = $fixture.PublishedResponseId
            return $published
        }
        if ($fixture.HasOtherDraft -and $path.EndsWith("/submissions/$($fixture.PendingId)")) {
            $pending = $fixture.Draft | ConvertTo-Json -Depth 20 | ConvertFrom-Json
            $pending.id = $fixture.PendingResponseId
            return $pending
        }
        if ($Method -eq 'Put') {
            if ($fixture.FailBinding) { throw 'Controlled binding interruption' }
            $fixture.Draft = [Text.Encoding]::UTF8.GetString($Body) | ConvertFrom-Json
            if ($fixture.ChangeNotesAt -ceq 'Put') { $fixture.Draft.listings.'ja-jp'.baseListing.releaseNotes = 'Changed during update' }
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
        if ($fixture.ChangeNotesAt -ceq 'Upload') { $fixture.Draft.listings.'ja-jp'.baseListing.releaseNotes = 'Changed during upload' }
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
                & (Join-Path $PSScriptRoot '../../release_submit_store.ps1') @inputs -Operation Submit -OutputDirectory (Join-Path $scratch "reject-$case")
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
                & (Join-Path $PSScriptRoot '../../release_submit_store.ps1') @invalidInputs -Operation Submit -OutputDirectory (Join-Path $scratch 'invalid-inputs')
            } 'incomplete or ambiguous architecture inputs'
        }
        if ($fixture.Requests.Count -ne 0) { throw 'Invalid architecture inputs contacted Store' }

        foreach ($case in @('missing', 'empty', 'overlong', 'wrong-version', 'unmapped-language', 'published-id')) {
            New-StoreTestReleaseNotes $notesRoot
            $fixture.Draft = New-StoreBatchDraft
            $notesDirectory = Join-Path $notesRoot 'v0.1.0-beta.1'
            switch ($case) {
                'missing' { [IO.File]::Move((Join-Path $notesDirectory 'ja-jp.txt'), (Join-Path $notesDirectory 'missing.txt')) }
                'empty' { [IO.File]::WriteAllText((Join-Path $notesDirectory 'ja-jp.txt'), ' ', [Text.UTF8Encoding]::new($false)) }
                'overlong' { [IO.File]::WriteAllText((Join-Path $notesDirectory 'ja-jp.txt'), ('x' * 1501), [Text.UTF8Encoding]::new($false)) }
                'wrong-version' {
                    $path = Join-Path $notesDirectory 'release.json'
                    $manifest = Get-Content -LiteralPath $path -Raw -Encoding utf8 | ConvertFrom-Json
                    $manifest.releaseTag = 'v0.1.0-beta.2'
                    $manifest | ConvertTo-Json | Set-Content -LiteralPath $path -Encoding utf8
                }
                'unmapped-language' { $fixture.Draft.listings | Add-Member -NotePropertyName fr -NotePropertyValue $fixture.Draft.listings.en }
                'published-id' { $fixture.PublishedResponseId = '9999' }
            }
            $fixture.Requests.Clear()
            Assert-StoreRejected {
                & (Join-Path $PSScriptRoot '../../release_submit_store.ps1') @inputs -Operation Submit -OutputDirectory (Join-Path $scratch "notes-$case")
            } "invalid release notes: $case"
            Assert-NoStoreBatchMutation
        }
        $fixture.PublishedResponseId = '1000'
        New-StoreTestReleaseNotes $notesRoot

        $fixture.Draft = New-StoreBatchDraft
        $retainedListings = $fixture.Draft.listings | ConvertTo-Json -Depth 20 | ConvertFrom-Json
        $output = Join-Path $scratch 'submitted'
        & (Join-Path $PSScriptRoot '../../release_submit_store.ps1') @inputs -Operation Submit -OutputDirectory $output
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
            $draft.listings.'en-us'.baseListing.description -cne 'Keep this listing' -or
            $draft.listings.'en-us'.baseListing.images[0].id -cne '123' -or
            $draft.listings.'en-us'.platformOverrides.Windows81.description -cne 'Keep platform text' -or
            $draft.pricing.marketSpecificPricings.US -cne 'Free' -or
            $draft.enterpriseLicensing -cne 'Online' -or $draft.applicationCategory -cne 'PhotoAndVideo' -or
            -not $draft.notesForCertification.StartsWith('Existing review notes') -or $draft.targetPublishMode -cne 'Immediate') {
            throw 'Batch replacement changed a listing, policy or unrelated architecture'
        }
        foreach ($language in @('en', 'en-us', 'ja', 'ja-jp', 'zh-hans')) {
            $locale = switch ($language) { 'en' { 'en-us' }; 'ja' { 'ja-jp' }; default { $language } }
            if ($draft.listings.$language.baseListing.releaseNotes -cne "Update $locale`n• Library reliability.") {
                throw "Submitted release notes did not reach the $language base listing"
            }
        }
        $actualListings = $draft.listings | ConvertTo-Json -Depth 20 | ConvertFrom-Json
        foreach ($language in @('en', 'en-us', 'ja', 'ja-jp', 'zh-hans')) {
            $actualListings.$language.baseListing.PSObject.Properties.Remove('releaseNotes')
            $retainedListings.$language.baseListing.PSObject.Properties.Remove('releaseNotes')
        }
        if (($actualListings | ConvertTo-Json -Depth 20) -cne ($retainedListings | ConvertTo-Json -Depth 20)) {
            throw 'Release notes changed another listing field or image'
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
            & (Join-Path $PSScriptRoot '../../release_submit_store.ps1') -PackageDirectory $directories[$architecture] `
                -Architecture $architecture -Operation Status -SubmissionId 1234 -OutputDirectory (Join-Path $scratch "status-$architecture")
            Assert-NoStoreBatchMutation
        }
        $fixture.Requests.Clear()
        & (Join-Path $PSScriptRoot '../../release_submit_store.ps1') @inputs -Operation Submit -SubmissionId 1234 -OutputDirectory (Join-Path $scratch 'resumed')
        Assert-NoStoreBatchMutation
        $fixture.Draft.status = 'Published'
        $fixture.Requests.Clear()
        & (Join-Path $PSScriptRoot '../../release_submit_store.ps1') @inputs -Operation Submit -SubmissionId 1234 -OutputDirectory (Join-Path $scratch 'published-retry')
        Assert-NoStoreBatchMutation
        $boundCertification = $fixture.Draft.notesForCertification
        $fixture.Draft.notesForCertification = (@($boundCertification.Split("`n") | Where-Object {
            -not $_.StartsWith('Ame Store release notes SHA-256: ')
        })) -join "`n"
        $fixture.Requests.Clear()
        & (Join-Path $PSScriptRoot '../../release_submit_store.ps1') -PackageDirectory $directories.x64 -Architecture x64 `
            -Operation Status -SubmissionId 1234 -ReleaseNotesRoot (Join-Path $scratch 'absent-notes') `
            -OutputDirectory (Join-Path $scratch 'legacy-published-status')
        Assert-NoStoreBatchMutation
        $fixture.Draft.notesForCertification = $boundCertification
        $fixture.Requests.Clear()
        Assert-StoreRejected {
            & (Join-Path $PSScriptRoot '../../release_submit_store.ps1') -PackageDirectory $directories.x64 -Architecture x64 `
                -Operation Submit -SubmissionId 1234 -OutputDirectory (Join-Path $scratch 'partial-resume')
        } 'single-package recovery of a dual-package submission'
        Assert-NoStoreBatchMutation

        $fixture.Draft = New-StoreBatchDraft
        $fixture.FailBinding = $true
        $fixture.Requests.Clear()
        $unbound = Join-Path $scratch 'binding-failed'
        Assert-StoreRejected {
            & (Join-Path $PSScriptRoot '../../release_submit_store.ps1') @inputs -Operation Submit -OutputDirectory $unbound
        } 'interrupted package-binding update'
        $record = Get-Content -LiteralPath (Join-Path $unbound 'store-submission.json') -Raw -Encoding utf8 | ConvertFrom-Json
        if ($record.submissionId -cne '1234' -or $record.packages.Count -ne 2 -or
            @($fixture.Requests | Where-Object { $_ -ceq 'Upload batch' -or $_ -like 'Post */commit' }).Count -ne 0) {
            throw 'Binding failure lost the exact draft ID or started publication'
        }
        $fixture.FailBinding = $false
        $fixture.Requests.Clear()
        Assert-StoreRejected {
            & (Join-Path $PSScriptRoot '../../release_submit_store.ps1') @inputs -Operation Submit -SubmissionId 1234 `
                -OutputDirectory (Join-Path $scratch 'unbound-recovery')
        } 'automatic adoption of an unbound draft'
        Assert-NoStoreBatchMutation

        $fixture.Draft = New-StoreBatchDraft
        $fixture.FailUpload = $true
        $fixture.Requests.Clear()
        $interrupted = Join-Path $scratch 'interrupted'
        Assert-StoreRejected {
            & (Join-Path $PSScriptRoot '../../release_submit_store.ps1') @inputs -Operation Submit -OutputDirectory $interrupted
        } 'interrupted batch upload'
        $record = Get-Content -LiteralPath (Join-Path $interrupted 'store-submission.json') -Raw -Encoding utf8 | ConvertFrom-Json
        if ($record.submissionId -cne '1234' -or $record.packages.Count -ne 2 -or
            @($fixture.Requests | Where-Object { $_ -like 'Post */commit' }).Count -ne 0) {
            throw 'Upload failure lost recovery identity or committed incomplete work'
        }
        $fixture.FailUpload = $false
        $savedNotes = $fixture.Draft.listings.'ja-jp'.baseListing.releaseNotes
        $fixture.Draft.listings.'ja-jp'.baseListing.releaseNotes = 'Edited after interruption'
        $fixture.Requests.Clear()
        Assert-StoreRejected {
            & (Join-Path $PSScriptRoot '../../release_submit_store.ps1') @inputs -Operation Submit -SubmissionId 1234 -OutputDirectory (Join-Path $scratch 'notes-changed-recovery')
        } 'changed release notes during recovery' 'Store release notes changed'
        Assert-NoStoreBatchMutation
        $fixture.Draft.listings.'ja-jp'.baseListing.releaseNotes = $savedNotes
        $fixture.Requests.Clear()
        & (Join-Path $PSScriptRoot '../../release_submit_store.ps1') @inputs -Operation Submit -SubmissionId 1234 -OutputDirectory (Join-Path $scratch 'upload-resumed')
        if (@($fixture.Requests | Where-Object { $_ -like 'Post */submissions' -or $_ -like 'Put *' }).Count -ne 0 -or
            @($fixture.Requests | Where-Object { $_ -ceq 'Upload batch' }).Count -ne 1 -or
            @($fixture.Requests | Where-Object { $_ -like 'Post */commit' }).Count -ne 1) {
            throw 'Pending batch recovery did not reuse its exact draft and both packages'
        }

        foreach ($phase in @('Put', 'Upload')) {
            $fixture.Draft = New-StoreBatchDraft
            $fixture.ChangeNotesAt = $phase
            $fixture.Requests.Clear()
            Assert-StoreRejected {
                & (Join-Path $PSScriptRoot '../../release_submit_store.ps1') @inputs -Operation Submit -OutputDirectory (Join-Path $scratch "changed-notes-$phase")
            } "release notes changed during $phase" 'Store release notes changed'
            if (@($fixture.Requests | Where-Object { $_ -like 'Post */commit' }).Count -ne 0 -or
                ($phase -ceq 'Put' -and @($fixture.Requests | Where-Object { $_ -ceq 'Upload batch' }).Count -ne 0)) {
                throw 'Changed release notes reached upload or commit'
            }
        }
        $fixture.ChangeNotesAt = ''

        $fixture.Draft = New-StoreBatchDraft
        $fixture.ChangeCompanion = $true
        $fixture.Requests.Clear()
        Assert-StoreRejected {
            & (Join-Path $PSScriptRoot '../../release_submit_store.ps1') @inputs -Operation Submit -OutputDirectory (Join-Path $scratch 'changed-during-upload')
        } 'companion replaced during upload'
        if (@($fixture.Requests | Where-Object { $_ -like 'Post */commit' }).Count -ne 0) { throw 'Changed companion was committed' }
        $fixture.ChangeCompanion = $false
        $fixture.HasOtherDraft = $true
        $fixture.Draft = New-StoreBatchDraft
        $fixture.Draft.notesForCertification = 'private-certification-notes'
        $fixture.Draft.fileUploadUrl = 'https://example.blob.core.windows.net/package?sig=private-upload-sas'
        $fixture.Draft.listings.'en-us'.baseListing.description = 'private-listing-content'
        $beforeConflict = $fixture.Draft | ConvertTo-Json -Depth 20
        foreach ($publishedId in @('1000', '9999')) {
            $fixture.PublishedId = $publishedId
            $fixture.Requests.Clear()
            $conflictOutput = Join-Path $scratch "conflict-$publishedId"
            $messages = @(Assert-StoreRejected {
                & (Join-Path $PSScriptRoot '../../release_submit_store.ps1') @inputs -Operation Submit -OutputDirectory $conflictOutput
            } 'a pre-existing pending submission' 6>&1)
            Assert-NoStoreBatchMutation
            $requests = @($fixture.Requests | Where-Object { $_ -notlike 'Post */oauth2/token' })
            if ($requests.Count -ne 2 -or @($requests | Where-Object { $_ -cnotlike 'Get *' }).Count -ne 0 -or
                $requests[-1] -cne 'Get /v1.0/my/applications/9NRXBZ70WGVX/submissions/9999') {
                throw 'Conflict inspection must only GET the application and its exact pending submission'
            }
            $diagnosticPath = Join-Path $conflictOutput 'store-submission-conflict.json'
            $diagnosticJson = Get-Content -LiteralPath $diagnosticPath -Raw -Encoding utf8
            $diagnostic = $diagnosticJson | ConvertFrom-Json
            if ($diagnostic.pendingSubmissionId -cne '9999' -or $diagnostic.pendingStatus -cne 'PendingCommit' -or
                $diagnostic.lastPublishedSubmissionId -cne $publishedId -or
                $diagnostic.pendingIsLastPublished -ne ($publishedId -ceq '9999') -or $diagnostic.packages.Count -ne 3) {
                throw 'Conflict record lost the pending and published submission relationship'
            }
            if ($diagnostic.packages[0].fileName -cne 'old-x64.msix' -or
                $diagnostic.packages[0].version -cne '1.1.3.0' -or $diagnostic.packages[0].architecture -cne 'x64' -or
                $diagnostic.packages[0].fileStatus -cne 'Uploaded') { throw 'Conflict record lost package metadata' }
            $logged = $messages -join "`n"
            if ($logged -notmatch '"pendingSubmissionId":"9999"' -or $logged -notmatch '"pendingStatus":"PendingCommit"') {
                throw 'Conflict metadata was not printed in the job log'
            }
            foreach ($privateValue in @('fixture-token', 'private-certification-notes', 'private-upload-sas', 'private-listing-content')) {
                if ($diagnosticJson.Contains($privateValue) -or $logged.Contains($privateValue)) {
                    throw 'Conflict diagnostics disclosed a private submission field'
                }
            }
            $allowed = @('format', 'pendingSubmissionId', 'pendingStatus', 'lastPublishedSubmissionId', 'pendingIsLastPublished', 'packages')
            if (@($diagnostic.PSObject.Properties.Name | Where-Object { $_ -cnotin $allowed }).Count -ne 0 -or
                @($diagnostic.packages | ForEach-Object { $_.PSObject.Properties.Name } | Where-Object {
                    $_ -cnotin @('fileName', 'version', 'architecture', 'fileStatus')
                }).Count -ne 0) { throw 'Conflict record contains fields outside the diagnostic allowlist' }
            if (($fixture.Draft | ConvertTo-Json -Depth 20) -cne $beforeConflict) { throw 'Conflict inspection changed the draft' }
        }
        foreach ($case in @(
            @{ Name = 'invalid-pending-id'; Pending = '../1234'; Response = '9999'; Reads = 0 },
            @{ Name = 'mismatched-response-id'; Pending = '9999'; Response = '1234'; Reads = 1 }
        )) {
            $fixture.PendingId = $case.Pending
            $fixture.PendingResponseId = $case.Response
            $fixture.Requests.Clear()
            $rejectedOutput = Join-Path $scratch $case.Name
            Assert-StoreRejected {
                & (Join-Path $PSScriptRoot '../../release_submit_store.ps1') @inputs -Operation Submit -OutputDirectory $rejectedOutput
            } $case.Name
            Assert-NoStoreBatchMutation
            if (@($fixture.Requests | Where-Object { $_ -like 'Get */submissions/*' }).Count -ne $case.Reads -or
                (Test-Path -LiteralPath (Join-Path $rejectedOutput 'store-submission-conflict.json'))) {
                throw 'Unvalidated conflict identity reached a request or retained diagnostic'
            }
        }
    } finally {
        foreach ($name in $credentials.Keys) { [Environment]::SetEnvironmentVariable($name, $credentials[$name]) }
    }
}
Write-Host 'Store dual-architecture admission, upload, recovery and preservation contracts passed'
