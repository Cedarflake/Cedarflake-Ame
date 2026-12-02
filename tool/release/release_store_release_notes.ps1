$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

class AmeStoreReleaseNotes {
    [string]$ReleaseTag
    [Collections.Generic.SortedDictionary[string, string]]$Languages
    [string]$Marker
}

function Read-AmeStoreNotesText {
    param([string]$Path)
    if ((Get-Item -LiteralPath $Path).Length -gt 8KB) { throw "Store release notes file is too large: $Path" }
    $text = [Text.UTF8Encoding]::new($false, $true).GetString([IO.File]::ReadAllBytes($Path))
    return $text.TrimStart([char]0xFEFF).Replace("`r`n", "`n").TrimEnd("`n")
}

function Get-AmeStoreListingLanguages {
    param([object]$Submission)
    if (-not $Submission.PSObject.Properties['listings'] -or $null -eq $Submission.listings) {
        throw 'Store submission has no listings'
    }
    $languages = @($Submission.listings.PSObject.Properties.Name)
    if ($languages.Count -eq 0 -or $languages.Count -gt 100) { throw 'Store listing language count is invalid' }
    foreach ($language in $languages) {
        $listing = $Submission.listings.$language
        if ($language -cnotmatch '^[a-z]{2,3}(?:-[a-z0-9]{2,8})*$' -or
            -not $listing.PSObject.Properties['baseListing'] -or $null -eq $listing.baseListing) {
            throw "Store listing has an invalid language or missing base listing: $language"
        }
    }
    return $languages
}

function Read-AmeStoreReleaseNotes {
    param([string]$Root, [string]$ReleaseTag, [object]$Submission)
    if ($ReleaseTag -cnotmatch '^v[0-9]+\.[0-9]+\.[0-9]+(?:-[0-9A-Za-z.-]+)?$') {
        throw 'Store release notes require an admitted release tag'
    }
    $directory = Join-Path $Root $ReleaseTag
    $manifest = Read-AmeStoreNotesText (Join-Path $directory 'release.json') | ConvertFrom-Json
    if ($manifest.releaseTag -cne $ReleaseTag) { throw 'Store release notes version differs from the package receipt' }
    $texts = [Collections.Generic.Dictionary[string, string]]::new([StringComparer]::Ordinal)
    foreach ($mapping in $manifest.languages.PSObject.Properties) {
        $locale = [string]$mapping.Value
        if ($mapping.Name -cnotmatch '^[a-z]{2,3}(?:-[a-z0-9]{2,8})*$' -or
            $locale -cnotmatch '^[a-z]{2,3}(?:-[a-z0-9]{2,8})*$') { throw 'Store release notes language mapping is invalid' }
        $text = Read-AmeStoreNotesText (Join-Path $directory "$locale.txt")
        if ([string]::IsNullOrWhiteSpace($text) -or $text.Length -gt 1500 -or
            $text -match '[\x00-\x09\x0B-\x1F\x7F]') {
            throw "Store release notes for $locale must contain 1-1500 plain-text characters"
        }
        $texts.Add($mapping.Name, $text)
    }
    $notes = [AmeStoreReleaseNotes]::new()
    $notes.ReleaseTag = $ReleaseTag
    $notes.Languages = [Collections.Generic.SortedDictionary[string, string]]::new([StringComparer]::Ordinal)
    foreach ($language in (Get-AmeStoreListingLanguages $Submission)) {
        if (-not $texts.ContainsKey($language)) { throw "Store release notes have no mapping for $language" }
        $notes.Languages.Add($language, $texts[$language])
    }
    $binding = [ordered]@{ releaseTag = $ReleaseTag; languages = $notes.Languages }
    $bytes = [Text.Encoding]::UTF8.GetBytes(($binding | ConvertTo-Json -Compress))
    $digest = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)).ToLowerInvariant()
    $notes.Marker = "Ame Store release notes SHA-256: $digest"
    return $notes
}

function Assert-AmeStoreReleaseNoteLanguages {
    param([object]$Submission, [AmeStoreReleaseNotes]$Notes)
    $languages = @(Get-AmeStoreListingLanguages $Submission)
    if ($languages.Count -ne $Notes.Languages.Count -or
        @($languages | Where-Object { -not $Notes.Languages.ContainsKey($_) }).Count -ne 0) {
        throw 'Store listing languages changed after release notes admission'
    }
}

function Set-AmeStoreReleaseNotes {
    param([object]$Submission, [AmeStoreReleaseNotes]$Notes)
    Assert-AmeStoreReleaseNoteLanguages $Submission $Notes
    foreach ($language in $Notes.Languages.Keys) {
        $Submission.listings.$language.baseListing | Add-Member -NotePropertyName releaseNotes `
            -NotePropertyValue $Notes.Languages[$language] -Force
    }
    $certification = @(([string]$Submission.notesForCertification).Split("`n") | Where-Object {
        $_ -notmatch '^Ame Store release notes SHA-256: [0-9a-f]{64}\r?$'
    })
    $Submission.notesForCertification = ($certification + $Notes.Marker) -join "`n"
}

function Assert-AmeStoreReleaseNotes {
    param([object]$Submission, [AmeStoreReleaseNotes]$Notes)
    Assert-AmeStoreReleaseNoteLanguages $Submission $Notes
    $markers = @(([string]$Submission.notesForCertification).Split("`n") | ForEach-Object { $_.TrimEnd("`r") } |
        Where-Object { $_.StartsWith('Ame Store release notes SHA-256: ') })
    if ($markers.Count -ne 1 -or $markers[0] -cne $Notes.Marker) {
        throw 'Store submission release notes binding differs; use the original versioned text'
    }
    foreach ($language in $Notes.Languages.Keys) {
        $listing = $Submission.listings.$language.baseListing
        if (-not $listing.PSObject.Properties['releaseNotes'] -or
            ([string]$listing.releaseNotes).Replace("`r`n", "`n") -cne $Notes.Languages[$language]) {
            throw "Store release notes changed for $language"
        }
    }
}
