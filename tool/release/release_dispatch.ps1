$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Resolve-AmeReleaseTag {
    param([string]$Tag)
    if ($Tag) { return $Tag }

    $manifest = [IO.File]::ReadAllText((Join-Path $PSScriptRoot '../../pubspec.yaml'))
    $versionLine = '(?m)^version:[ \t]*["'']?([0-9A-Za-z.-]+)(\+[0-9A-Za-z.-]+)?["'']?[ \t]*\r?$'
    $versions = [regex]::Matches($manifest, $versionLine)
    if ($versions.Count -ne 1) { throw 'Expected one application version in pubspec.yaml' }
    $tag = 'v' + $versions[0].Groups[1].Value
    & (Join-Path $PSScriptRoot '../release_validate_version.ps1') -Tag $tag
    $taggedManifest = git show "refs/tags/${tag}:pubspec.yaml"
    if ($LASTEXITCODE -ne 0) { throw "Create the release tag $tag before running the Windows build" }
    $taggedVersions = [regex]::Matches(($taggedManifest -join "`n"), $versionLine)
    if ($taggedVersions.Count -ne 1 -or
        $taggedVersions[0].Groups[1].Value -cne $versions[0].Groups[1].Value -or
        $taggedVersions[0].Groups[2].Value -cne $versions[0].Groups[2].Value) {
        throw "The application version or build number in $tag differs from the project version"
    }
    return $tag
}

function Get-AmeReleaseRequest {
    param([string]$Target, [string]$Ref, [string]$Publisher, [string]$ReuseRun)

    $operations = @('build', 'github', 'github-and-store', 'store', 'validate',
        'build-x64', 'build-arm64', 'github-x64', 'github-arm64',
        'validate-signed-x64', 'build-signed-x64', 'github-signed-x64')
    if ($Target -cnotin $operations) { throw 'Select a supported Windows release operation' }
    $validate = $Target -cin @('validate', 'validate-signed-x64')
    if ($Ref -cne 'refs/heads/main' -and -not $validate -and $Target -cne 'build-arm64') {
        throw 'Only validation and ARM64 build checks can run outside main'
    }
    $signed = $Target.EndsWith('-signed-x64', [StringComparison]::Ordinal)
    if ($signed -and ([string]::IsNullOrWhiteSpace($Publisher) -or $Publisher -match '[\r\n]')) {
        throw 'Configure AME_WINDOWS_EXPECTED_PUBLISHER for signed x64 releases'
    }
    $architectures = if ($Target -cmatch '-(x64|arm64)$') { $Matches[1] } else { 'all' }
    $publish = $Target -cin @('github', 'github-and-store', 'github-x64', 'github-arm64', 'github-signed-x64')
    $store = if ($Target -cin @('github-and-store', 'store')) { 'submit' }
        elseif ($Target -cin @('build', 'build-x64')) { 'prepare' }
        else { 'none' }

    if (-not $ReuseRun) { $ReuseRun = 'auto' }
    if ($ReuseRun -cnotmatch '\A(?:auto|none|[1-9][0-9]*)\z') { throw 'Select auto, none or one previous run ID' }
    $armRun = 'none'
    if ($architectures -ceq 'arm64') {
        if ($ReuseRun -cmatch '^[1-9]') {
            if ($Target -cne 'build-arm64') { throw 'ARM64 run reuse is limited to build-only checks' }
            $armRun = $ReuseRun
        }
        $ReuseRun = 'none'
    }
    return [ordered]@{
        architectures = $architectures
        build = (-not $validate).ToString().ToLowerInvariant()
        publish_github = $publish.ToString().ToLowerInvariant()
        store_mode = $store
        signing_mode = if ($signed) { 'signed' } else { 'unsigned' }
        publisher = if ($signed) { $Publisher } else { '' }
        reuse_run = $ReuseRun
        arm64_reuse_run = $armRun
    }
}
