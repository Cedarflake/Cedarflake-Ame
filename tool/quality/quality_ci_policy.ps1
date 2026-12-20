$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot '../release/release_reuse_policy.ps1')

function Get-AmeCiPolicy {
    param(
        [string[]]$ChangedPaths,
        [ValidateSet("auto", "full", "extended")][string]$Requested = "auto",
        [string]$MainPush,
        [string]$BaseRevision
    )

    if ($Requested -ne "auto" -or $ChangedPaths.Count -eq 0) {
        return [pscustomobject]@{
            Mode = "daily"
            Extended = $Requested -eq "extended"
        }
    }

    foreach ($path in $ChangedPaths) {
        $normalized = $path.Replace('\', '/')
        if ($normalized -ceq '.github/workflows/quality_gate_synthetic_windows.yml' -or
            $normalized -cmatch '^tool/(?:performance/)?performance_(build_synthetic|run_synthetic|synthetic_[^/]+)\.ps1$') {
            return [pscustomobject]@{ Mode = "daily"; Extended = $true }
        }
    }

    # Known release tooling and presentation/documentation edits have scoped
    # checks. Unknown owners retain full regression, including deletions/renames.
    $documentationOnly = $true
    $releaseOnly = $true
    foreach ($path in $ChangedPaths) {
        $normalized = $path.Replace('\', '/')
        if ($normalized -cmatch '^(docs/[^\r\n]+\.md|[^/]+\.md)$') { continue }
        if (-not (Test-AmeReleaseToolingPath $normalized)) { $releaseOnly = $false; break }
        $documentationOnly = $false
    }
    if ($MainPush -and (Test-AmeTaggedVersionPush -Base $BaseRevision -Head $MainPush -Paths $ChangedPaths)) {
        . (Join-Path $PSScriptRoot '../release/release_dispatch.ps1')
        $tag = Resolve-AmeReleaseTag
        Write-Host "Tagged version and notes only ($tag). Windows release owns the full checks."
        return [pscustomobject]@{ Mode = 'release-tooling'; Extended = $false }
    }
    if ($releaseOnly -and -not $documentationOnly) {
        return [pscustomobject]@{ Mode = 'release-tooling'; Extended = $false }
    }
    $documentationOnly = $true
    foreach ($path in $ChangedPaths) {
        $normalized = $path.Replace('\', '/')
        $presentation = $normalized -cmatch '^lib/(app/presentation|features/[^/]+/presentation)/[^\r\n]+\.dart$'
        $flutterTest = $normalized -cmatch '^test/[^\r\n]+\.dart$'
        $documentation = $normalized -cmatch '^(docs/[^\r\n]+\.md|[^/]+\.md)$'
        if (-not ($presentation -or $flutterTest -or $documentation)) {
            return [pscustomobject]@{ Mode = "daily"; Extended = $false }
        }
        if (-not $documentation) { $documentationOnly = $false }
    }
    if ($documentationOnly) {
        return [pscustomobject]@{ Mode = "documentation"; Extended = $false }
    }
    return [pscustomobject]@{ Mode = "quick"; Extended = $false }
}

function Test-AmeVersionOnlyManifest {
    param([string]$Path, [string]$Before, [string]$After, [string]$Tag)

    # In Cargo.lock only the application package may change, never a dependency.
    $pattern = if ($Path -ceq 'pubspec.yaml') {
        '(?m)^version: (?<version>[0-9A-Za-z.-]+)\+(?<build>[1-9][0-9]*)$'
    } else {
        '(?m)^name = "rust_lib_cedarflake_ame"\nversion = "(?<version>[0-9A-Za-z.-]+)"$'
    }
    $old = [regex]::Matches($Before, $pattern)
    $new = [regex]::Matches($After, $pattern)
    if ($old.Count -ne 1 -or $new.Count -ne 1 -or
        $old[0].Groups['version'].Value -ceq $new[0].Groups['version'].Value -or
        'v' + $new[0].Groups['version'].Value -cne $Tag) { return $false }
    $expected = $Before.Remove($old[0].Index, $old[0].Length).Insert($old[0].Index, $new[0].Value)
    return $expected.Equals($After, [StringComparison]::Ordinal)
}

function Test-AmeTaggedVersionPush {
    param([string]$Base, [string]$Head, [string[]]$Paths)

    $manifests = @('pubspec.yaml', 'rust/Cargo.toml', 'rust/Cargo.lock')
    if ($Base -cnotmatch '^[0-9a-f]{40}$' -or $Head -cnotmatch '^[0-9a-f]{40}$' -or
        @($manifests | Where-Object { $_ -cnotin $Paths }).Count -ne 0) { return $false }
    $tags = @(git tag --points-at $Head --list 'v*')
    if ($LASTEXITCODE -ne 0 -or $tags.Count -ne 1 -or
        $tags[0] -cnotmatch '^v[0-9]+\.[0-9]+\.[0-9]+(?:-[0-9A-Za-z.-]+)?$') { return $false }
    $tag = $tags[0]
    if ("docs/releases/$tag.md" -cnotin $Paths -or "docs/releases/store/$tag/release.json" -cnotin $Paths) {
        return $false
    }
    $locales = '^docs/releases/store/' + [regex]::Escape($tag) + '/[a-z]{2,3}(?:-[a-z0-9]{2,8})*\.txt$'
    foreach ($path in $Paths) {
        if ($path -cin $manifests -or $path -cin @('docs/releases/README.md', "docs/releases/$tag.md",
            "docs/releases/store/$tag/release.json") -or $path -cmatch $locales) { continue }
        return $false
    }
    $modeChanges = @(git diff --summary $Base $Head -- $manifests)
    if ($LASTEXITCODE -ne 0 -or $modeChanges.Count -ne 0) { return $false }
    foreach ($path in $manifests) {
        $before = (git show "${Base}:$path") -join "`n"
        if ($LASTEXITCODE -ne 0) { return $false }
        $after = (git show "${Head}:$path") -join "`n"
        if ($LASTEXITCODE -ne 0 -or -not (Test-AmeVersionOnlyManifest $path $before $after $tag)) { return $false }
    }
    return $true
}
