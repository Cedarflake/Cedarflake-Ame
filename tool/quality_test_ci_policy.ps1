$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "quality/quality_ci_policy.ps1")

foreach ($paths in @(
    @("lib/features/library/presentation/widgets/example.dart"),
    @("lib/app/presentation/example.dart", "test/example_test.dart", "docs/product/gallery.md")
)) {
    $policy = Get-AmeCiPolicy -ChangedPaths $paths
    if ($policy.Mode -ne "quick" -or $policy.Extended) {
        throw "Presentation changes must use quick checks"
    }
}
if ((Get-AmeCiPolicy -ChangedPaths @('README.md', 'docs/product/gallery.md')).Mode -ne 'documentation') {
    throw "Documentation-only edits must not start product builds or tests"
}
foreach ($paths in @(
    @('tool/release/release_reuse_policy.ps1', 'docs/releases/v1.0.0.md'),
    @('.github/workflows/release_publish_windows.yml'),
    @('.github/workflows/release_maintenance_windows.yml', 'tool/release/release_dispatch.ps1',
        'tool/release/tests/release_test_dispatch.ps1'),
    @('.github/workflows/release_store_windows.yml', 'tool/release/release_store_identity.ps1', 'tool/release_test_store.ps1'),
    @('docs/releases/store/v0.1.0-beta.3/release.json', 'docs/releases/store/v0.1.0-beta.3/en-us.txt'),
    @('tool/release/tests/release_test_store_batch.ps1', 'tool/release/tests/release_test_store_release_notes.ps1'),
    @('tool/release_package_installer_windows.ps1', '.github/workflows/quality_ci.yml')
)) {
    if ((Get-AmeCiPolicy -ChangedPaths $paths).Mode -cne 'release-tooling') {
        throw 'Release-tooling-only changes must use script verification without application builds'
    }
}
if ((Get-AmeCiPolicy -ChangedPaths @('tool/release_publish.ps1', 'rust/src/main.rs')).Mode -cne 'daily') {
    throw 'Release tooling cannot hide changed application source'
}
foreach ($path in @(
    "rust/src/adapters/local_files.rs", "rust/src/domain/mod.rs",
    "lib/features/library/application/query.dart", "lib/app/bootstrap/library.dart",
    "lib/features/library/adapters/rust/query.dart", "lib/src/rust/api/query.dart",
    "windows/runner/main.cpp", "pubspec.lock", "tool/quality/quality_ci_policy.ps1",
    ".github/workflows/quality_ci.yml", "unknown/new_owner.txt"
)) {
    $policy = Get-AmeCiPolicy -ChangedPaths @("test/example_test.dart", $path)
    if ($policy.Mode -ne "daily" -or $policy.Extended) {
        throw "Critical and unknown changes must retain full checks: $path"
    }
}
if ((Get-AmeCiPolicy -ChangedPaths @()).Mode -ne "daily") {
    throw "An unavailable change range cannot select quick checks"
}
foreach ($path in @(
    '.github/workflows/quality_gate_synthetic_windows.yml',
    'tool/performance_build_synthetic.ps1', 'tool/performance_run_synthetic.ps1',
    'tool/performance/performance_synthetic_build.ps1', 'tool/performance/performance_synthetic_worker.ps1'
)) {
    $policy = Get-AmeCiPolicy -ChangedPaths @('README.md', $path)
    if ($policy.Mode -cne 'daily' -or -not $policy.Extended) {
        throw 'Synthetic execution changes must exercise the hosted artifact handoff and workloads'
    }
}
foreach ($request in @("full", "extended")) {
    $policy = Get-AmeCiPolicy -ChangedPaths @("README.md") -Requested $request
    if ($policy.Mode -ne "daily" -or $policy.Extended -ne ($request -eq "extended")) {
        throw "An explicit verification request must retain its workload"
    }
}
$flutter = "name: cedarflake_ame`nversion: 1.2.3+4`ndependencies:"
$nextFlutter = $flutter.Replace('1.2.3+4', '1.2.4+5')
$rust = 'name = "rust_lib_cedarflake_ame"' + "`n" + 'version = "1.2.3"'
$dependency = 'name = "other"' + "`n" + 'version = "0.1.0"'
$lock = "$rust`n$dependency"
$nextLock = $lock.Replace('1.2.3', '1.2.4')
if (-not (Test-AmeVersionOnlyManifest 'pubspec.yaml' $flutter $nextFlutter 'v1.2.4') -or
    -not (Test-AmeVersionOnlyManifest 'rust/Cargo.lock' $lock $nextLock 'v1.2.4')) {
    throw 'An application version bump alone should match its release tag'
}
if ((Test-AmeVersionOnlyManifest 'pubspec.yaml' $flutter $nextFlutter 'v1.2.5') -or
    (Test-AmeVersionOnlyManifest 'pubspec.yaml' $flutter "$nextFlutter`n  another: 1" 'v1.2.4') -or
    (Test-AmeVersionOnlyManifest 'rust/Cargo.lock' $lock $nextLock.Replace('0.1.0', '0.1.1') 'v1.2.4') -or
    (Test-AmeVersionOnlyManifest 'rust/Cargo.toml' $rust ($rust.Replace('1.2.3', '1.2.4') + "`n[features]") 'v1.2.4')) {
    throw 'An untagged version, dependency or feature change bypassed full checks'
}
Write-Output "CI selection preserves critical, unknown and explicitly requested workloads"
