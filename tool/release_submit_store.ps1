[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$PackageDirectory,
    [Parameter(Mandatory)][string]$OutputDirectory,
    [ValidateSet('x64', 'arm64', 'all')][string]$Architecture = 'x64',
    [string]$CompanionPackageDirectory,
    [ValidateSet('Submit', 'Status')][string]$Operation = 'Status',
    [string]$SubmissionId,
    [string]$ReleaseNotesRoot = (Join-Path $PSScriptRoot '../docs/releases/store')
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'release/release_store_identity.ps1')
. (Join-Path $PSScriptRoot 'release/release_store_api.ps1')
. (Join-Path $PSScriptRoot 'release/release_store_batch.ps1')
. (Join-Path $PSScriptRoot 'release/release_store_conflict.ps1')
. (Join-Path $PSScriptRoot 'release/release_store_release_notes.ps1')
. (Join-Path $PSScriptRoot 'acceptance_scratch_storage.ps1')
$batch = Open-AmeStoreSubmissionBatch -PackageDirectory $PackageDirectory -Architecture $Architecture `
    -CompanionPackageDirectory $CompanionPackageDirectory
try {
    $output = Assert-AmeAcceptanceScratchPath $OutputDirectory
    [void][IO.Directory]::CreateDirectory($output)
    $token = Get-AmeStoreAccessToken
    $appPath = "applications/$($batch.Receipts[0].identity.storeId)"
    if ($SubmissionId) {
        if ($SubmissionId -cnotmatch '^[1-9][0-9]*$') { throw 'Invalid Store submission ID' }
        $submission = Invoke-AmeStoreRequest Get "$appPath/submissions/$SubmissionId" $token
        if ([string]$submission.id -cne $SubmissionId) { throw 'Store returned another submission identity' }
        Assert-AmeStoreSubmissionBatch $submission $batch -ForMutation:($Operation -eq 'Submit')
        if ($Operation -eq 'Submit') {
            $releaseNotes = Read-AmeStoreReleaseNotes $ReleaseNotesRoot $batch.Receipts[0].releaseTag $submission
            Assert-AmeStoreReleaseNotes $submission $releaseNotes
        }
    } else {
        if ($Operation -ne 'Submit') { throw 'Status requires the recorded submission ID' }
        $application = Invoke-AmeStoreRequest Get $appPath $token
        if (-not $application.PSObject.Properties['lastPublishedApplicationSubmission'] -or
            -not $application.lastPublishedApplicationSubmission) { throw 'Complete the first Store publication in Partner Center' }
        if ($application.PSObject.Properties['pendingApplicationSubmission'] -and $application.pendingApplicationSubmission) {
            $conflict = Get-AmeStoreSubmissionConflict $application $appPath $token
            Save-AmeStoreSubmissionConflict $output $conflict
            throw "Existing Store submission $($conflict.pendingSubmissionId) blocks a new draft; inspect store-submission-conflict.json. No draft was changed"
        }
        $publishedId = [string]$application.lastPublishedApplicationSubmission.id
        if ($publishedId -cnotmatch '^[1-9][0-9]*$') { throw 'Store returned an invalid published submission ID' }
        $published = Invoke-AmeStoreRequest Get "$appPath/submissions/$publishedId" $token
        if ([string]$published.id -cne $publishedId) { throw 'Store returned another published submission identity' }
        $releaseNotes = Read-AmeStoreReleaseNotes $ReleaseNotesRoot $batch.Receipts[0].releaseTag $published
        $submission = Invoke-AmeStoreRequest Post "$appPath/submissions" $token
        $SubmissionId = [string]$submission.id
        if ($SubmissionId -cnotmatch '^[1-9][0-9]*$') { throw 'Store returned an invalid draft ID' }
        Save-AmeStoreSubmissionBatchReceipt $output $batch $SubmissionId 'PendingCommit'
        $submission = Set-AmeStoreSubmissionBatch $submission $batch
        Set-AmeStoreReleaseNotes $submission $releaseNotes
        $submission = Invoke-AmeStoreRequest Put "$appPath/submissions/$SubmissionId" $token $submission
        if ([string]$submission.id -cne $SubmissionId) { throw 'Store returned another submission identity' }
        Assert-AmeStoreSubmissionBatch $submission $batch -ForMutation
        Assert-AmeStoreReleaseNotes $submission $releaseNotes
    }
    Save-AmeStoreSubmissionBatchReceipt $output $batch $SubmissionId $submission.status
    if ($Operation -eq 'Submit' -and $submission.status -ceq 'PendingCommit') {
        Assert-AmeStoreReleaseNotes $submission $releaseNotes
        Invoke-AmeAcceptanceScratch -Name 'store-submission-upload' -Action {
            param($scratch)
            Send-AmeStorePackageArchive $submission.fileUploadUrl $batch.PackagePaths (Join-Path $scratch 'upload.zip')
        }
        # Re-read the exact draft before commit; never let a changed listing select another package.
        $current = Invoke-AmeStoreRequest Get "$appPath/submissions/$SubmissionId" $token
        if ([string]$current.id -cne $SubmissionId) { throw 'Store returned another submission identity' }
        Assert-AmeStoreSubmissionBatch $current $batch -ForMutation
        Assert-AmeStoreReleaseNotes $current $releaseNotes
        if ($current.status -cne 'PendingCommit') { throw 'Store draft changed during upload; inspect its recorded status' }
        Invoke-AmeStoreRequest Post "$appPath/submissions/$SubmissionId/commit" $token | Out-Null
    }
    $status = Invoke-AmeStoreRequest Get "$appPath/submissions/$SubmissionId/status" $token
    Save-AmeStoreSubmissionBatchReceipt $output $batch $SubmissionId $status.status
    $disposition = Get-AmeStoreStatusDisposition $status.status
    Write-Host "Store submission $SubmissionId`: $($status.status)"
    if ($disposition -ceq 'failed') { throw 'Store submission failed; inspect its certification report in Partner Center' }
} finally { $batch.Dispose() }
