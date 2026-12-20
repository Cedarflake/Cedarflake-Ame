$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'quality_common.ps1')
. (Join-Path $PSScriptRoot 'acceptance_scratch_storage.ps1')
. (Join-Path $PSScriptRoot 'release/release_store_identity.ps1')
. (Join-Path $PSScriptRoot 'release/release_store_api.ps1')
. (Join-Path $PSScriptRoot 'release/release_store_batch.ps1')
. (Join-Path $PSScriptRoot 'release/release_store_artifacts.ps1')
. (Join-Path $PSScriptRoot 'release/release_store_release_notes.ps1')

function New-StoreTestReleaseNotes {
    param([string]$Root)
    $directory = Join-Path $Root 'v0.1.0-beta.1'
    [void][IO.Directory]::CreateDirectory($directory)
    @{ releaseTag = 'v0.1.0-beta.1'; languages = @{ en = 'en-us'; 'en-us' = 'en-us'; ja = 'ja-jp'; 'ja-jp' = 'ja-jp'; 'zh-hans' = 'zh-hans' } } |
        ConvertTo-Json | Set-Content -LiteralPath (Join-Path $directory 'release.json') -Encoding utf8
    foreach ($locale in @('en-us', 'ja-jp', 'zh-hans')) {
        [IO.File]::WriteAllText((Join-Path $directory "$locale.txt"), "Update $locale`n• Library reliability.", [Text.UTF8Encoding]::new($false))
    }
}

function New-StoreTestListings {
    $listings = [ordered]@{}
    foreach ($language in @('en', 'en-us', 'ja', 'ja-jp', 'zh-hans')) {
        $listings[$language] = @{
            baseListing = @{ title = 'Ame'; description = 'Keep this listing'; releaseNotes = 'Previous release'
                images = @(@{ id = '123'; fileStatus = 'Uploaded'; imageType = 'Screenshot' }) }
            platformOverrides = @{ Windows81 = @{ description = 'Keep platform text' } }
        }
    }
    return ($listings | ConvertTo-Json -Depth 8 | ConvertFrom-Json)
}

function Assert-StoreRejected {
    param([scriptblock]$Action, [string]$Reason, [string]$ExpectedMessage)
    $rejected = $false
    try { & $Action | Out-Null } catch {
        if ($ExpectedMessage -and $_.Exception.Message -notmatch $ExpectedMessage) { throw }
        $rejected = $true
    }
    if (-not $rejected) { throw "Store boundary admitted $Reason" }
}

function New-StoreTestArchive {
    param([string]$Path, [string]$Manifest, [string]$Content, [switch]$ExtraExecutable)
    $archive = [IO.Compression.ZipFile]::Open($Path, [IO.Compression.ZipArchiveMode]::Create)
    try {
        $entries = @{
            'AppxManifest.xml' = $Manifest; 'cedarflake_ame.exe' = $Content; 'data/app.so' = $Content
            'AppxBlockMap.xml' = '<BlockMap />'; '[Content_Types].xml' = '<Types />'
        }
        if ($ExtraExecutable) { $entries['unadmitted.dll'] = 'unexpected' }
        foreach ($name in $entries.Keys) {
            $writer = [IO.StreamWriter]::new($archive.CreateEntry($name).Open(), [Text.UTF8Encoding]::new($false))
            try { $writer.Write($entries[$name]) } finally { $writer.Dispose() }
        }
    } finally { $archive.Dispose() }
}

& {
    $response = [Net.Http.HttpResponseMessage]::new([Net.HttpStatusCode]::Conflict)
    try {
        $failure = [Management.Automation.ErrorRecord]::new(
            [Microsoft.PowerShell.Commands.HttpResponseException]::new('Request failed', $response),
            'StoreConflict', [Management.Automation.ErrorCategory]::InvalidOperation, $null)
        function Invoke-RestMethod { throw $failure }
        foreach ($body in @(
            @{ code = 'Conflict'; message = 'Create failed'; details = @(@{ code = 'Unsupported'; message = 'Unsupported feature' }); ignored = 'private-response' },
            @{ error = @{ code = 'Conflict'; message = 'Unsupported feature' }; ignored = 'private-response' }
        )) {
            $failure.ErrorDetails = [Management.Automation.ErrorDetails]::new(($body | ConvertTo-Json))
            $message = ''
            try { Invoke-AmeStoreRequest Post 'applications/9NRXBZ70WGVX/submissions' 'fixture-token' }
            catch { $message = $_.Exception.Message }
            if ($message -notmatch 'HTTP 409' -or $message -notmatch 'Unsupported feature' -or
                $message.Contains('private-response')) { throw 'Store request lost its safe error diagnostic' }
        }
        $failure.ErrorDetails = [Management.Automation.ErrorDetails]::new((@{
            code = 'Conflict'
            message = "fixture-token https://example.blob.core.windows.net/upload?sig=private Bearer private-token`nretry"
        } | ConvertTo-Json))
        $message = Get-AmeStoreRequestFailure $failure 'fixture-token'
        if ($message -match 'fixture-token|sig=private|private-token|[\r\n]') {
            throw 'Store error diagnostic disclosed credentials or control characters'
        }
        $failure.ErrorDetails = [Management.Automation.ErrorDetails]::new('<html>private-response</html>')
        if ((Get-AmeStoreRequestFailure $failure '') -cne 'HTTP 409') {
            throw 'An unstructured Store response entered the diagnostic'
        }
    } finally { $response.Dispose() }
}

$run = [pscustomobject]@{
    id = 123; head_sha = 'a' * 40; status = 'completed'; conclusion = 'success'
    event = 'workflow_dispatch'; head_branch = 'main'; path = '.github/workflows/release_store_windows.yml'
    repository = @{ full_name = 'Cedarflake/Cedarflake-Ame' }; head_repository = @{ full_name = 'Cedarflake/Cedarflake-Ame' }
}
$artifact = [pscustomobject]@{
    id = 456; name = 'store-msix-123-1'; expired = $false; size_in_bytes = 100
    digest = 'sha256:' + ('b' * 64); workflow_run = @{ id = 123; head_sha = 'a' * 40 }
}
Assert-AmeStoreArtifactProducer $run $artifact 'Cedarflake/Cedarflake-Ame' Msix
foreach ($field in @('head_branch', 'conclusion', 'path')) {
    $prior = $run.$field
    $run.$field = 'untrusted'
    Assert-StoreRejected { Assert-AmeStoreArtifactProducer $run $artifact 'Cedarflake/Cedarflake-Ame' Msix } $field
    $run.$field = $prior
}
$artifact.workflow_run.id = 999
Assert-StoreRejected { Assert-AmeStoreArtifactProducer $run $artifact 'Cedarflake/Cedarflake-Ame' Msix } 'another artifact producer'
$artifact.workflow_run.id = 123
foreach ($case in @(
    @{ Kind = 'Candidate'; Architecture = 'x64'; Workflow = 'release_candidate_windows'; Name = 'Cedarflake-Ame-v0.1.0-beta.1-unsigned-123-1' },
    @{ Kind = 'Candidate'; Architecture = 'arm64'; Workflow = 'release_candidate_windows'; Name = 'Cedarflake-Ame-v0.1.0-beta.1-arm64-unsigned-123-1' },
    @{ Kind = 'Msix'; Architecture = 'x64'; Workflow = 'release_store_windows'; Name = 'store-msix-123-1' },
    @{ Kind = 'Msix'; Architecture = 'arm64'; Workflow = 'release_store_windows'; Name = 'store-msix-arm64-123-1' },
    @{ Kind = 'Msix'; Architecture = 'x64'; Workflow = 'release_candidate_windows'; Name = 'store-msix-123-1' },
    @{ Kind = 'Msix'; Architecture = 'arm64'; Workflow = 'release_candidate_windows'; Name = 'store-msix-arm64-123-1' }
)) {
    $run.path = ".github/workflows/$($case.Workflow).yml"
    $artifact.name = $case.Name
    Assert-AmeStoreArtifactProducer $run $artifact 'Cedarflake/Cedarflake-Ame' $case.Kind 'v0.1.0-beta.1' -Architecture $case.Architecture
    $otherArchitecture = if ($case.Architecture -ceq 'x64') { 'arm64' } else { 'x64' }
    Assert-StoreRejected {
        Assert-AmeStoreArtifactProducer $run $artifact 'Cedarflake/Cedarflake-Ame' $case.Kind 'v0.1.0-beta.1' -Architecture $otherArchitecture
    } 'an artifact for another architecture'
    $run.path = '.github/workflows/quality_gate_windows.yml'
    Assert-StoreRejected {
        Assert-AmeStoreArtifactProducer $run $artifact 'Cedarflake/Cedarflake-Ame' $case.Kind 'v0.1.0-beta.1' -Architecture $case.Architecture
    } 'another workflow producer'
    $run.path = ".github/workflows/$($case.Workflow).yml"
    $run.head_branch = 'codex/arm64-release'
    Assert-StoreRejected {
        Assert-AmeStoreArtifactProducer $run $artifact 'Cedarflake/Cedarflake-Ame' $case.Kind 'v0.1.0-beta.1' -Architecture $case.Architecture
    } 'a branch-only validation artifact'
    $run.head_branch = 'main'
}
$run.path = '.github/workflows/release_candidate_windows.yml'
$artifact.name = 'store-msix-123-1'
$run.status = 'in_progress'
Assert-StoreRejected { Assert-AmeStoreArtifactProducer $run $artifact 'Cedarflake/Cedarflake-Ame' Msix } 'an unfinished release'
$run.status = 'completed'

$asset = [pscustomobject]@{ name = 'ame.msix'; state = 'uploaded'; digest = 'sha256:' + ('a' * 64) }
if ((Get-AmeStoreAssetDisposition @() 'ame.msix' ('a' * 64)) -cne 'upload' -or
    (Get-AmeStoreAssetDisposition @($asset) 'ame.msix' ('a' * 64)) -cne 'retained') { throw 'Store asset retry is not idempotent' }
Assert-StoreRejected { Get-AmeStoreAssetDisposition @($asset) 'ame.msix' ('b' * 64) } 'replacement of another build'
Assert-StoreRejected { Get-AmeStoreAssetDisposition @($asset, $asset) 'ame.msix' ('a' * 64) } 'ambiguous existing assets'
foreach ($state in @('PendingCommit', 'CommitStarted', 'PendingPublication', 'Certification')) {
    if ((Get-AmeStoreStatusDisposition $state) -cne 'pending') { throw 'Unpublished Store state admitted publication' }
}
if ((Get-AmeStoreStatusDisposition 'Published') -cne 'published' -or
    (Get-AmeStoreStatusDisposition 'CertificationFailed') -cne 'failed') { throw 'Store terminal outcome differs' }
Assert-StoreRejected { Get-AmeStoreStatusDisposition 'UnexpectedState' } 'unknown Store state'

foreach ($storeCase in @(
    @{ Architecture = 'x64'; Other = 'arm64'; Replaced = 'old.msix'; Retained = 'arm.msix' },
    @{ Architecture = 'arm64'; Other = 'x64'; Replaced = 'arm.msix'; Retained = 'old.msix' }
)) {
    Invoke-AmeAcceptanceScratch -Name "store-publication-$($storeCase.Architecture)" -Action {
        param($scratch)
        $notesRoot = Join-Path $scratch 'release-notes'
        New-StoreTestReleaseNotes $notesRoot
        $manifestPath = Join-Path $scratch 'AppxManifest.xml'
        New-AmeMsixManifest $manifestPath '1.1.4.0' -Architecture $storeCase.Architecture
        $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding utf8
        $content = 'candidate-build'
        $hash = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($content))).ToLowerInvariant()
        $receipt = [pscustomobject]@{
            format = 'cedarflake-ame-msix-v1'; sourceCommit = 'a' * 40; dirtyWorktree = $false
            sourceEvidenceFormat = 'cedarflake-ame-unsigned-v1'; releaseTag = 'v0.1.0-beta.1'; architecture = $storeCase.Architecture
            applicationVersion = '0.1.0-beta.1+4'; packageVersion = '1.1.4.0'; identity = Get-AmeMsixIdentity
            fileName = "Cedarflake-Ame-v0.1.0-beta.1-windows-$($storeCase.Architecture).msix"; sha256 = 'b' * 64
            payload = @('cedarflake_ame.exe', 'data/app.so') | ForEach-Object {
                [pscustomobject]@{ relativePath = $_; length = $content.Length; sha256 = $hash }
            }
            generatedPayload = @([pscustomobject]@{
                relativePath = 'AppxManifest.xml'; length = ([Text.Encoding]::UTF8.GetByteCount($manifest))
                sha256 = (Get-FileHash -LiteralPath $manifestPath -Algorithm SHA256).Hash.ToLowerInvariant()
            })
        }
        $package = Join-Path $scratch $receipt.fileName
        New-StoreTestArchive $package $manifest $content
        $receipt.sha256 = (Get-FileHash -LiteralPath $package -Algorithm SHA256).Hash.ToLowerInvariant()
        $receiptPath = Join-Path $scratch 'msix-package.json'
        $receipt | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $receiptPath -Encoding utf8
        $admitted = Read-AmeStorePackageReceipt $receiptPath -Architecture $storeCase.Architecture
        if ($admitted.architecture -cne $storeCase.Architecture -or $admitted.packageVersion -cne '1.1.4.0') {
            throw 'Store admission changed the requested architecture or version'
        }
        Assert-StoreRejected { Read-AmeStorePackageReceipt $receiptPath -Architecture $storeCase.Other } 'a receipt for another architecture'
        Assert-AmeStoreApplicationArchive $package $admitted
        foreach ($case in @('version', 'build', 'extra', 'architecture')) {
            $invalid = Join-Path $scratch "$case.msix"
            $caseManifest = if ($case -ceq 'version') { $manifest.Replace('1.1.4.0', '1.1.5.0') } else { $manifest }
            if ($case -ceq 'architecture') { $caseManifest = $manifest.Replace("ProcessorArchitecture=`"$($storeCase.Architecture)`"", "ProcessorArchitecture=`"$($storeCase.Other)`"") }
            $caseContent = if ($case -ceq 'build') { 'different-build' } else { $content }
            New-StoreTestArchive $invalid $caseManifest $caseContent -ExtraExecutable:($case -ceq 'extra')
            Assert-StoreRejected { Assert-AmeStoreApplicationArchive $invalid $admitted } "wrong downloaded $case"
        }
        foreach ($invalidField in @(
            @{ Name = 'dirtyWorktree'; Value = $true },
            @{ Name = 'architecture'; Value = $storeCase.Other },
            @{ Name = 'fileName'; Value = "Cedarflake-Ame-v0.1.0-beta.1-windows-$($storeCase.Other).msix" }
        )) {
            $original = $receipt.($invalidField.Name)
            $receipt.($invalidField.Name) = $invalidField.Value
            $receipt | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $receiptPath -Encoding utf8
            Assert-StoreRejected { Read-AmeStorePackageReceipt $receiptPath -Architecture $storeCase.Architecture } "a changed $($invalidField.Name)"
            $receipt.($invalidField.Name) = $original
        }
        $receipt | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $receiptPath -Encoding utf8

        $draft = [pscustomobject]@{
            id = '1234'; status = 'PendingCommit'; notesForCertification = 'Existing review notes'
            targetPublishMode = 'Manual'; fileUploadUrl = 'https://example.blob.core.windows.net/package?fixture'
            listings = New-StoreTestListings; pricing = @{ priceId = 'Free' }
            applicationPackages = @(
                [pscustomobject]@{ fileName = 'old.msix'; architecture = 'x64'; version = '1.1.3.0'; fileStatus = 'Uploaded' }
                [pscustomobject]@{ fileName = 'arm.msix'; architecture = 'ARM64'; version = '1.1.3.0'; fileStatus = 'Uploaded' }
            )
        }
        $batch = Open-AmeStoreSubmissionBatch $scratch -Architecture $storeCase.Architecture
        try { $updated = Set-AmeStoreSubmissionBatch $draft $batch }
        finally { $batch.Dispose() }
        Assert-AmeStoreSubmissionIdentity $updated $receipt
        $replaced = @($updated.applicationPackages | Where-Object fileName -CEQ $storeCase.Replaced)
        $retained = @($updated.applicationPackages | Where-Object fileName -CEQ $storeCase.Retained)
        if ($replaced.Count -ne 1 -or $replaced[0].fileStatus -cne 'PendingDelete' -or
            $retained.Count -ne 1 -or $retained[0].fileStatus -cne 'Uploaded' -or
            -not $updated.notesForCertification.StartsWith('Existing review notes') -or
            $updated.listings.'en-us'.baseListing.title -cne 'Ame' -or $updated.pricing.priceId -cne 'Free') {
            throw 'Package replacement changed retained Store content or another architecture'
        }
        $other = $receipt | ConvertTo-Json -Depth 8 | ConvertFrom-Json
        $other.sha256 = 'c' * 64
        Assert-StoreRejected { Assert-AmeStoreSubmissionIdentity $updated $other } 'another submission candidate'
        $wrongArchitecture = $updated | ConvertTo-Json -Depth 8 | ConvertFrom-Json
        $wrongArchitecture.applicationPackages[-1] | Add-Member -NotePropertyName architecture -NotePropertyValue $storeCase.Architecture.ToUpperInvariant()
        Assert-AmeStoreSubmissionIdentity $wrongArchitecture $receipt
        $wrongArchitecture.applicationPackages[-1].architecture = $storeCase.Other
        Assert-StoreRejected { Assert-AmeStoreSubmissionIdentity $wrongArchitecture $receipt } 'another submission architecture'
        $recordPath = Join-Path $scratch 'store-submission.json'
        Save-AmeStoreSubmissionReceipt $recordPath $receipt '1234' 'PendingCommit'
        $record = Get-Content -LiteralPath $recordPath -Raw -Encoding utf8 | ConvertFrom-Json
        if ($record.submissionId -cne '1234' -or $record.packageSha256 -cne $receipt.sha256 -or
            $record.sourceCommit -cne $receipt.sourceCommit -or $record.architecture -cne $receipt.architecture) {
            throw 'Recovery record lost the exact submission identity'
        }

        $storeFixture = @{
            Requests = [Collections.Generic.List[string]]::new(); Draft = $updated
            HasOtherDraft = $false; FileName = $receipt.fileName
        }
        function Invoke-RestMethod {
            param($Method, $Uri, $Headers, $TimeoutSec, $MaximumRedirection, $ContentType, $Body)
            if ($Uri -like 'https://login.microsoftonline.com/*') { return @{ access_token = 'fixture-token' } }
            if ($Method -eq 'Post' -and ($ContentType -notlike 'application/json*' -or $null -ne $Body)) {
                throw 'Store create and commit require JSON content type without a request body'
            }
            $path = ([uri]$Uri).AbsolutePath
            $storeFixture.Requests.Add("$Method $path")
            if ($path -eq '/v1.0/my/applications/9NRXBZ70WGVX') {
                $application = [pscustomobject]@{
                    lastPublishedApplicationSubmission = @{ id = '1000' }
                }
                if ($storeFixture.HasOtherDraft) {
                    $application | Add-Member -NotePropertyName pendingApplicationSubmission -NotePropertyValue @{ id = '9999' }
                }
                return $application
            }
            if ($path.EndsWith('/submissions') -and $Method -eq 'Post') { return $storeFixture.Draft }
            if ($path.EndsWith('/submissions/1000')) {
                $published = $storeFixture.Draft | ConvertTo-Json -Depth 20 | ConvertFrom-Json
                $published.id = '1000'
                return $published
            }
            if ($path.EndsWith('/commit')) { $storeFixture.Draft.status = 'Certification'; return @{} }
            if ($path.EndsWith('/status')) { return @{ status = $storeFixture.Draft.status } }
            if ($path.EndsWith('/submissions/9999')) {
                $pending = $storeFixture.Draft | ConvertTo-Json -Depth 20 | ConvertFrom-Json
                $pending.id = '9999'
                return $pending
            }
            if ($Method -eq 'Put') {
                $storeFixture.Draft = [Text.Encoding]::UTF8.GetString($Body) | ConvertFrom-Json
            }
            return $storeFixture.Draft
        }
        function Invoke-WebRequest {
            param($Method, $Uri, $InFile, $ContentType, $Headers, $TimeoutSec, $MaximumRedirection)
            if ($Method -ne 'Put' -or $Headers['x-ms-blob-type'] -cne 'BlockBlob') { throw 'Submission did not use a blob upload' }
            $zip = [IO.Compression.ZipFile]::OpenRead($InFile)
            try {
                if ($zip.Entries.Count -ne 1 -or $zip.Entries[0].FullName -cne $storeFixture.FileName) {
                    throw 'Submission upload contains unrelated files'
                }
            } finally { $zip.Dispose() }
            $storeFixture.Requests.Add('Upload package')
        }
        $credentials = @{}
        foreach ($name in @('AME_STORE_TENANT_ID', 'AME_STORE_CLIENT_ID', 'AME_STORE_CLIENT_SECRET')) {
            $credentials[$name] = [Environment]::GetEnvironmentVariable($name)
            [Environment]::SetEnvironmentVariable($name, '00000000-0000-0000-0000-000000000001')
        }
        try {
            # Start from a cloned published submission, before this candidate was selected.
            $storeFixture.Draft.applicationPackages = @($storeFixture.Draft.applicationPackages | Select-Object -First 2)
            & (Join-Path $PSScriptRoot 'release_submit_store.ps1') -PackageDirectory $scratch `
                -ReleaseNotesRoot $notesRoot `
                -OutputDirectory (Join-Path $scratch 'submitted') -Operation submit -Architecture $storeCase.Architecture
            if (@($storeFixture.Requests | Where-Object { $_ -like 'Post */commit' }).Count -ne 1 -or
                @($storeFixture.Requests | Where-Object { $_ -ceq 'Upload package' }).Count -ne 1) {
                throw 'Submission did not upload and commit exactly once'
            }
            $storeFixture.Requests.Clear()
            $storeFixture.Draft.notesForCertification = (@($storeFixture.Draft.notesForCertification.Split("`n") | Where-Object {
                -not $_.StartsWith('Ame submission batch SHA-256: ')
            })) -join "`n"
            & (Join-Path $PSScriptRoot 'release_submit_store.ps1') -PackageDirectory $scratch `
                -ReleaseNotesRoot $notesRoot `
                -OutputDirectory (Join-Path $scratch 'resumed') -Operation submit -SubmissionId 1234 -Architecture $storeCase.Architecture
            if (@($storeFixture.Requests | Where-Object { $_ -match '^(Post|Put|Upload)' }).Count -ne 0) {
                throw 'Resuming an in-progress submission repeated mutation'
            }
            $storeFixture.HasOtherDraft = $true
            $storeFixture.Requests.Clear()
            Assert-StoreRejected {
                & (Join-Path $PSScriptRoot 'release_submit_store.ps1') -PackageDirectory $scratch `
                    -OutputDirectory (Join-Path $scratch 'foreign-draft') -Operation submit -Architecture $storeCase.Architecture
            } 'replacement of a pre-existing draft'
            if (@($storeFixture.Requests | Where-Object { $_ -match '^(Post|Put|Upload)' }).Count -ne 0) {
                throw 'Foreign draft refusal mutated Store state'
            }
            $conflict = Get-Content -LiteralPath (Join-Path $scratch 'foreign-draft/store-submission-conflict.json') `
                -Raw -Encoding utf8 | ConvertFrom-Json
            if ($conflict.pendingSubmissionId -cne '9999' -or $conflict.pendingStatus -cne 'Certification' -or
                $conflict.packages.Count -ne 3) { throw 'Single-package refusal did not retain its conflict diagnostic' }
            Assert-StoreRejected {
                & (Join-Path $PSScriptRoot 'release_submit_store.ps1') -PackageDirectory $scratch `
                    -OutputDirectory (Join-Path $scratch 'wrong-id') -Operation status -SubmissionId 5678 -Architecture $storeCase.Architecture
            } 'another submission ID returned by the service'
        } finally {
            foreach ($name in $credentials.Keys) { [Environment]::SetEnvironmentVariable($name, $credentials[$name]) }
        }
    }
}
. (Join-Path $PSScriptRoot 'release/tests/release_test_store_batch.ps1')
. (Join-Path $PSScriptRoot 'release/tests/release_test_store_release_notes.ps1')
. (Join-Path $PSScriptRoot 'release/tests/release_test_store_download.ps1')
Write-Host 'Store provenance, payload, submission and immutable attachment contracts passed'
