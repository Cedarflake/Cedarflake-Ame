$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '../../quality_common.ps1')
. (Join-Path $PSScriptRoot '../../quality/quality_workflow_contract.ps1')
$repository = Get-AmeRepositoryRoot

function Read-Workflow([string]$Name) {
    [IO.File]::ReadAllText((Join-Path $repository ".github/workflows/$Name"), [Text.Encoding]::UTF8)
}
function Require-Text([string]$Source, [string[]]$Required, [string[]]$Forbidden) {
    foreach ($text in $Required) {
        if (-not $Source.Contains($text)) { throw "Windows publication contract is missing: $text" }
    }
    foreach ($text in $Forbidden) {
        if ($Source.IndexOf($text, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
            throw "Windows publication contract admits: $text"
        }
    }
}

$entry = Read-Workflow 'release_candidate_windows.yml'
$package = Read-Workflow 'release_package_windows.yml'
$publisher = Read-Workflow 'release_publish_windows.yml'
$published = Read-Workflow 'release_verify_published.yml'
$packageCall = Get-AmeWorkflowJobBlock $entry 'package_windows'
$publishCall = Get-AmeWorkflowJobBlock $entry 'publish_windows'
$verifyCall = Get-AmeWorkflowJobBlock $entry 'verify_published'
$packageJob = Get-AmeWorkflowJobBlock $package 'package_windows'
$publishJob = Get-AmeWorkflowJobBlock $publisher 'publish_windows'
$prepareJob = Get-AmeWorkflowJobBlock $entry 'release_prepare'
$candidateCall = Get-AmeWorkflowJobBlock $entry 'release_windows'

Require-Text $prepareJob @(
    'contents: read', 'actions: read', 'persist-credentials: false',
    'ref: ${{ github.workflow_sha }}', 'release_prepare_reuse.ps1', 'release_validate_reuse.ps1'
) @('contents: write', 'secrets:', 'gh release ', 'AME_SIGNING_PFX')
foreach ($call in @($candidateCall, $packageCall, (Get-AmeWorkflowJobBlock $entry 'native_arm64'))) {
    Require-Text $call @("needs.release_prepare.outputs.build == 'true'") @()
}
foreach ($call in @($packageCall, (Get-AmeWorkflowJobBlock $entry 'package_arm64'))) {
    Require-Text $call @('store_mode: ${{ needs.release_prepare.outputs.store_mode }}') @()
}

Require-Text $packageCall @(
    '- release_request', '- release_windows', 'contents: read',
    'uses: ./.github/workflows/release_package_windows.yml',
    'source_commit: ${{ needs.release_prepare.outputs.source_commit }}',
    'trusted_workflow_commit: ${{ needs.release_request.outputs.trusted_workflow_commit }}',
    'verified_bundle_artifact: ${{ needs.release_windows.outputs.verified_bundle_artifact || needs.release_prepare.outputs.reuse_artifact }}',
    'manifest_sha256: ${{ needs.release_prepare.outputs.manifest_sha256 }}'
) @('contents: write', 'secrets:', 'steps:')
Require-Text $packageJob @(
    'contents: read', 'ref: ${{ inputs.source_commit }}', 'persist-credentials: false',
    'ref: ${{ inputs.trusted_workflow_commit }}', 'path: build/release-source',
    'git merge-base --is-ancestor $applicationCommit $env:AME_TRUSTED_WORKFLOW_COMMIT',
    'Reused candidate manifest changed after provenance verification',
    '-PubspecPath build/release-source/pubspec.yaml', '-CargoManifestPath build/release-source/rust/Cargo.toml',
    '-ModelMetadataDirectory build/release-source/rust/src/adapters/classification_runtime',
    "format = 'cedarflake-ame-release-packages-v1'", 'workflowCommit = $env:AME_TRUSTED_WORKFLOW_COMMIT',
    'runId = $env:GITHUB_RUN_ID; runAttempt = $env:GITHUB_RUN_ATTEMPT',
    'archiveSha256 = $env:AME_ARCHIVE_SHA256', 'installerSha256 = $env:AME_INSTALLER_SHA256',
    'manifest.sourceCommit -cne $env:AME_SOURCE_COMMIT', 'cedarflake-ame-signed-v1',
    'release_verify_windows_candidate.ps1', 'release_package_portable_windows.ps1',
    'release_prepare_installer_toolchain.ps1', 'release_package_installer_windows.ps1',
    '-SigningMode $env:AME_RELEASE_SIGNING_MODE', '-ExpectedBrokerPublisher $env:AME_EXPECTED_PUBLISHER',
    'archive_sha256:', 'installer_sha256:', 'Upload immutable ZIP and MSI'
) @('contents: write', 'AME_SIGNING_PFX', 'Set-AuthenticodeSignature', 'gh release ')
Require-Text $publishCall @(
    '- release_request', '- release_windows', '- package_windows', 'contents: write',
    'uses: ./.github/workflows/release_publish_windows.yml',
    'source_commit: ${{ needs.release_prepare.outputs.source_commit }}',
    'trusted_workflow_commit: ${{ needs.release_request.outputs.trusted_workflow_commit }}',
    'package_artifact: ${{ needs.package_windows.outputs.package_artifact || needs.release_prepare.outputs.reuse_artifact }}',
    'archive_sha256: ${{ needs.package_windows.outputs.archive_sha256 || needs.release_prepare.outputs.archive_sha256 }}',
    'installer_sha256: ${{ needs.package_windows.outputs.installer_sha256 || needs.release_prepare.outputs.installer_sha256 }}',
    "github.ref == 'refs/heads/main'"
) @('secrets:', 'steps:')
Require-Text $publishJob @(
    'contents: write', 'Download immutable ZIP and MSI', "github.ref == 'refs/heads/main'",
    "github.event.inputs.target == 'github-and-store' && inputs.architecture == 'x64'",
    'AME_NOTES_COMMIT: ${{ inputs.trusted_workflow_commit }}',
    'Read versioned release notes', '--notes-file',
    'Publication requires ZIP, MSI, update package and metadata',
    'AME_UPDATE_MANIFEST_SHA256',
    'repos/$env:GITHUB_REPOSITORY/git/ref/tags/$env:AME_RELEASE_TAG',
    'repos/$env:GITHUB_REPOSITORY/git/tags/$objectSha',
    'GitHub release tag moved after candidate verification',
    'Release package changed immediately before publication',
    "'--verify-tag', '--draft'", 'gh release upload',
    'Release requires both verified ZIP and MSI assets', '--draft=false'
) @('actions/checkout@', './tool/', '.\\tool\\', 'git ', 'flutter ', 'dart ', 'cargo ',
    'Set-AuthenticodeSignature', 'AME_SIGNING_PFX', '--clobber')
if ([regex]::Matches($entry, '(?m)^\s+contents: write\s*$').Count -ne 2 -or
    [regex]::Matches($publisher, '(?m)^\s+contents: write\s*$').Count -ne 1) {
    throw 'Only the shared publisher and its two architecture callers may receive content-write permission'
}
$armPublisher = Get-AmeWorkflowJobBlock $entry 'publish_arm64'
Require-Text $armPublisher @(
    'contents: write', "needs.release_prepare.outputs.publish_github == 'true'", "github.ref == 'refs/heads/main'",
    "needs.package_arm64.result == 'success'", "needs.publish_windows.result == 'success'",
    'uses: ./.github/workflows/release_publish_windows.yml', 'architecture: arm64'
) @('steps:', 'secrets:')
Require-Text $publishCall @("needs.release_prepare.outputs.publish_github == 'true'", "needs.package_arm64.result == 'success'") @()
Require-Text (Read-Workflow 'release_native_arm64.yml') @(
    'runs-on: windows-11-arm', 'contents: read', 'persist-credentials: false',
    'quality_windows_preview.ps1', 'release_stage_native_candidate.ps1',
    'git -C build/release-tooling merge-base --is-ancestor $env:AME_SOURCE_COMMIT $env:AME_TOOLING_COMMIT'
) @('contents: write', 'secrets:', 'gh release ')
Require-Text $verifyCall @(
    '- publish_windows', '- package_windows', 'contents: read',
    'uses: ./.github/workflows/release_verify_published.yml',
    'release_tag: ${{ needs.release_prepare.outputs.release_tag }}',
    'expected_broker_publisher: ${{ needs.release_prepare.outputs.publisher }}',
    'archive_sha256: ${{ needs.package_windows.outputs.archive_sha256 || needs.release_prepare.outputs.archive_sha256 }}',
    'installer_sha256: ${{ needs.package_windows.outputs.installer_sha256 || needs.release_prepare.outputs.installer_sha256 }}'
) @('contents: write', 'runs-on:', 'steps:', 'secrets:', 'actions: write', 'GH_TOKEN')
Require-Text $published @(
    'release:', 'workflow_call:',
    'AME_RELEASE_TAG: ${{ inputs.release_tag || github.event.release.tag_name }}',
    'AME_EXPECTED_PUBLISHER: ${{ inputs.expected_broker_publisher || vars.AME_WINDOWS_EXPECTED_PUBLISHER }}',
    '--pattern $artifactName', '--pattern $installerName', 'Assert-AmePublishedPackages',
    '-ExpectedArchiveSha256 $env:AME_ARCHIVE_SHA256', '-ExpectedInstallerSha256 $env:AME_INSTALLER_SHA256',
    'release_verify_portable_signatures.ps1'
) @('contents: write', 'workflow_dispatch:')
$submission = Get-AmeWorkflowJobBlock (Read-Workflow 'release_store_windows.yml') 'submission'
Require-Text $submission @(
    'environment: windows-production-signing', "github.ref == 'refs/heads/main'",
    "github.event.workflow_run.conclusion == 'success'", 'github.event.workflow_run.head_repository.full_name == github.repository',
    "github.event.workflow_run.event == 'workflow_dispatch'", "github.event.workflow_run.head_branch == 'main'",
    'ref: ${{ github.workflow_sha }}', 'Resolve-AmeStoreInputs', 'Assert-AmeStoreReleaseTag', 'Receive-AmeStoreArtifact'
) @('contents: write', 'actions: write', 'secrets: inherit')
& (Join-Path $PSScriptRoot 'release_test_dispatch.ps1')
& (Join-Path $PSScriptRoot '../../release_test_reuse.ps1')
Write-Host 'Windows package and publication workflow contracts passed'
