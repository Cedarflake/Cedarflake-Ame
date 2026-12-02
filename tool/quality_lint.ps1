[CmdletBinding()]
param([switch]$PresentationOnly)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "quality_common.ps1")

$repositoryRoot = Get-AmeRepositoryRoot
$toolchain = Get-AmeToolchain
$toolLock = Enter-AmeRepositoryToolLock

Push-Location $repositoryRoot
try {
    Invoke-AmeChecked $toolchain.Flutter @("gen-l10n")
    & (Join-Path $PSScriptRoot "quality_verify_localizations.ps1")
    Invoke-AmeChecked $toolchain.Dart @("run", "tool/localization/check_source.dart")
    Invoke-AmeChecked $toolchain.Git @("diff", "--exit-code", "--", "lib/app/presentation/l10n/generated")
    if ($PresentationOnly) {
        Invoke-AmeChecked $toolchain.Dart @(
            "format", "--output=none", "--set-exit-if-changed",
            "lib", "test", "integration_test", "tool/dependency-boundaries", "tool/localization"
        )
        & (Join-Path $PSScriptRoot "quality_verify_dependencies.ps1")
        Invoke-AmeChecked $toolchain.Dart @("analyze", "--fatal-infos", "--fatal-warnings")
        return
    }
    $powerShellFiles = @(Get-ChildItem -LiteralPath "tool" -Filter "*.ps1" -File -Recurse)
    Assert-AmeToolScriptNames (
        $powerShellFiles | Select-Object -ExpandProperty Name
    )
    $workflowFiles = @(
        Get-ChildItem -LiteralPath ".github\workflows" -File |
            Where-Object { $_.Extension -in @(".yml", ".yaml") }
    )
    Assert-AmeWorkflowNames (
        $workflowFiles | Select-Object -ExpandProperty Name
    )
    $powerShellPaths = $powerShellFiles |
        Select-Object -ExpandProperty FullName
    Invoke-AmePowerShellSyntaxCheck $powerShellPaths
    & (Join-Path $PSScriptRoot "quality_test_naming_contract.ps1")
    & (Join-Path $PSScriptRoot "quality_test_bridge_contracts.ps1")
    & (Join-Path $PSScriptRoot "quality_test_hosted_parallel_contract.ps1")
    & (Join-Path $PSScriptRoot "quality_test_rust_partition_contract.ps1")
    & (Join-Path $PSScriptRoot "quality_test_hosted_extended_contract.ps1")
    & (Join-Path $PSScriptRoot "quality_test_ci_policy.ps1")
    & (Join-Path $PSScriptRoot "performance_test_synthetic_guardrails.ps1")
    & (Join-Path $PSScriptRoot "performance_test_synthetic_artifact.ps1")
    & (Join-Path $PSScriptRoot "performance_test_synthetic_source.ps1")
    & (Join-Path $PSScriptRoot "quality_test_unsigned_windows_payload.ps1")
    & (Join-Path $PSScriptRoot "quality_test_library_synchronization_policy.ps1")
    & (Join-Path $PSScriptRoot "acceptance_test_preview_performance_guardrails.ps1")
    & (Join-Path $PSScriptRoot "acceptance_test_scratch_storage.ps1")
    & (Join-Path $PSScriptRoot "acceptance_test_r2c_replacement_guardrails.ps1")
    & (Join-Path $PSScriptRoot "quality_test_windows_powershell_compatibility.ps1")
    & (Join-Path $PSScriptRoot "acceptance_test_r2c_worker_report_guardrail.ps1")
    & (Join-Path $PSScriptRoot "acceptance_test_r2c_change_driven_reliability_guardrails.ps1")
    & (Join-Path $PSScriptRoot "integration_test_windows_accessibility_guardrails.ps1")
    & (Join-Path $PSScriptRoot "integration_test_windows_scan_guardrails.ps1")
    & (Join-Path $PSScriptRoot "integration_test_native_directory_picker.ps1")
    & (Join-Path $PSScriptRoot "integration_test_windows_runner_guardrails.ps1")
    & (Join-Path $PSScriptRoot "release_test_version_validation.ps1")
    & (Join-Path $PSScriptRoot "release_test_update_manifest.ps1")
    & (Join-Path $PSScriptRoot "release_test_installer_payload.ps1")
    & (Join-Path $PSScriptRoot "release_test_msix_payload.ps1")
    & (Join-Path $PSScriptRoot "release_test_store.ps1")
    & (Join-Path $PSScriptRoot "release_test_classification_runtime.ps1")
    & (Join-Path $PSScriptRoot "release_test_classification_models.ps1")
    & (Join-Path $PSScriptRoot "release_test_classification_vocabulary.ps1")
    & (Join-Path $PSScriptRoot "release_test_portable_archive.ps1")
    & (Join-Path $PSScriptRoot "release_test_windows_publication.ps1")
    & (Join-Path $PSScriptRoot "release_test_journal_broker_installer_guardrails.ps1")
    & (Join-Path $PSScriptRoot "release_test_journal_broker_privileges.ps1")
    & (Join-Path $PSScriptRoot "acceptance_test_windows_journal_broker_guardrails.ps1")
    Invoke-AmeJsonSyntaxCheck @(
        (Join-Path $repositoryRoot ".vscode\extensions.json"),
        (Join-Path $repositoryRoot ".vscode\settings.json")
    )
    & (Join-Path $PSScriptRoot "quality_generate_library_synchronization_policy.ps1") -Check
    & (Join-Path $PSScriptRoot "quality_format.ps1") -Check
    & (Join-Path $PSScriptRoot "quality_verify_dependencies.ps1")
    Invoke-AmeChecked $toolchain.Cargo @(
        "clippy",
        "--locked",
        "--manifest-path",
        "rust\Cargo.toml",
        "--all-targets",
        "--all-features",
        "--",
        "-D",
        "warnings"
    )
    Invoke-AmeChecked $toolchain.Dart @(
        "analyze",
        "--fatal-infos",
        "--fatal-warnings"
    )
} finally {
    Pop-Location
    Exit-AmeRepositoryToolLock $toolLock
}
