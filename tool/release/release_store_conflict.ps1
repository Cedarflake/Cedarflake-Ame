$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

class AmeStoreSubmissionConflict {
    [string]$format = 'cedarflake-ame-store-submission-conflict-v1'
    [string]$pendingSubmissionId
    [string]$pendingStatus
    [string]$lastPublishedSubmissionId
    [bool]$pendingIsLastPublished
    [object[]]$packages
}

function Get-AmeStoreConflictText {
    param([object]$Value)
    if ($null -ne $Value -and $Value -isnot [string]) {
        throw 'Store conflict metadata contains a non-text field'
    }
    return $Value
}

function Get-AmeStoreSubmissionConflict {
    [OutputType([AmeStoreSubmissionConflict])]
    param([object]$Application, [string]$AppPath, [string]$Token)
    $pendingId = [string]$Application.pendingApplicationSubmission.id
    $publishedId = [string]$Application.lastPublishedApplicationSubmission.id
    if ($pendingId -cnotmatch '^[1-9][0-9]*$' -or $publishedId -cnotmatch '^[1-9][0-9]*$') {
        throw 'Store returned an invalid submission ID in the conflicting application state'
    }
    $pending = Invoke-AmeStoreRequest Get "$AppPath/submissions/$pendingId" $Token
    if ([string]$pending.id -cne $pendingId) { throw 'Store returned another pending submission identity' }
    $result = [AmeStoreSubmissionConflict]::new()
    $result.pendingSubmissionId = $pendingId
    $result.pendingStatus = Get-AmeStoreConflictText $pending.status
    $result.lastPublishedSubmissionId = $publishedId
    $result.pendingIsLastPublished = $pendingId -ceq $publishedId
    # Project only diagnostic metadata; a submission also contains private notes and upload credentials.
    $result.packages = @($pending.applicationPackages | ForEach-Object {
        $package = [ordered]@{}
        foreach ($field in @('fileName', 'version', 'architecture', 'fileStatus')) {
            $property = $_.PSObject.Properties[$field]
            $package[$field] = if ($property) { Get-AmeStoreConflictText $property.Value } else { $null }
        }
        [pscustomobject]$package
    })
    return $result
}

function Save-AmeStoreSubmissionConflict {
    param([string]$OutputDirectory, [AmeStoreSubmissionConflict]$Conflict)
    $json = $Conflict | ConvertTo-Json -Depth 5
    $path = Join-Path $OutputDirectory 'store-submission-conflict.json'
    [IO.File]::WriteAllText($path, "$json`n", [Text.UTF8Encoding]::new($false))
    Write-Host ($Conflict | ConvertTo-Json -Depth 5 -Compress)
}
