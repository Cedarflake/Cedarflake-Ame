$ErrorActionPreference = 'Stop'

Invoke-AmeAcceptanceScratch -Name 'store-release-notes' -Action {
    param($scratch)
    New-StoreTestReleaseNotes $scratch
    $submission = [pscustomobject]@{
        listings = New-StoreTestListings
        notesForCertification = 'Keep certification instructions'
    }
    $notes = Read-AmeStoreReleaseNotes $scratch 'v0.1.0-beta.1' $submission
    Set-AmeStoreReleaseNotes $submission $notes
    Assert-AmeStoreReleaseNotes $submission $notes
    $originalMarker = $notes.Marker
    $textPath = Join-Path $scratch 'v0.1.0-beta.1/en-us.txt'
    [IO.File]::WriteAllText($textPath, "Update en-us`r`n• Library reliability.`r`n", [Text.UTF8Encoding]::new($true))
    $normalized = Read-AmeStoreReleaseNotes $scratch 'v0.1.0-beta.1' $submission
    if ($normalized.Marker -cne $originalMarker) { throw 'UTF-8 BOM or checkout newlines changed the notes binding' }
    $submission.listings.'en-us'.baseListing.releaseNotes = "Update en-us`r`n• Library reliability."
    Assert-AmeStoreReleaseNotes $submission $normalized

    [IO.File]::WriteAllText($textPath, ('x' * 1500), [Text.UTF8Encoding]::new($false))
    $boundary = Read-AmeStoreReleaseNotes $scratch 'v0.1.0-beta.1' $submission
    if ($boundary.Languages['en-us'].Length -ne 1500) { throw 'Valid release notes were truncated' }
    Assert-StoreRejected { Assert-AmeStoreReleaseNotes $submission $boundary } 'local text changed on retry' 'binding differs'
    foreach ($bytes in @(
        [byte[]]@(0xC3, 0x28),
        [Text.Encoding]::Unicode.GetBytes('not UTF-8'),
        [Text.Encoding]::UTF8.GetBytes("text`0hidden")
    )) {
        [IO.File]::WriteAllBytes($textPath, $bytes)
        Assert-StoreRejected { Read-AmeStoreReleaseNotes $scratch 'v0.1.0-beta.1' $submission } 'invalid text encoding or controls'
    }
    New-StoreTestReleaseNotes $scratch
    $submission.notesForCertification = 'Old submission without a notes binding'
    Assert-StoreRejected { Assert-AmeStoreReleaseNotes $submission $notes } 'unbound submission' 'binding differs'
    Set-AmeStoreReleaseNotes $submission $notes
    $submission.listings.PSObject.Properties.Remove('ja')
    Assert-StoreRejected { Assert-AmeStoreReleaseNotes $submission $notes } 'a language removed during submission' 'languages changed'
}

$root = Join-Path $PSScriptRoot '../../../docs/releases/store'
foreach ($directory in Get-ChildItem -LiteralPath $root -Directory) {
    $submission = [pscustomobject]@{ listings = New-StoreTestListings; notesForCertification = '' }
    $notes = Read-AmeStoreReleaseNotes $root $directory.Name $submission
    if ($notes.Languages.Count -ne 5) { throw 'Versioned Store notes lost an existing listing language' }
}
Write-Host 'Store release notes encoding, limits, binding and versioned inputs passed'
