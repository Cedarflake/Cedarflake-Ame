$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '../release_dispatch.ps1')
. (Join-Path $PSScriptRoot '../release_store_dispatch.ps1')

function Assert-DispatchRejected([scriptblock]$Action, [string]$Reason) {
    try { & $Action | Out-Null } catch { return }
    throw "Release accepted $Reason"
}

$main = 'refs/heads/main'
$branch = 'refs/heads/codex/validation'
foreach ($target in @('build', 'github', 'github-and-store', 'store', 'validate')) {
    $request = Get-AmeReleaseRequest -Target $target -Ref $main -Publisher 'Configured only for signing'
    if ($request.architectures -cne 'all' -or $request.signing_mode -cne 'unsigned' -or $request.publisher -or
        ($request.build -ceq 'true') -ne ($target -cne 'validate') -or
        ($request.publish_github -ceq 'true') -ne ($target -cin @('github', 'github-and-store')) -or
        ($request.store_mode -ceq 'submit') -ne ($target -cin @('store', 'github-and-store'))) {
        throw "Incorrect publication authority for $target"
    }
    if ($target -cne 'validate') {
        Assert-DispatchRejected { Get-AmeReleaseRequest $target $branch } "branch operation $target"
    }
}
Assert-DispatchRejected { Get-AmeReleaseRequest '' $main } 'an empty operation'
Assert-DispatchRejected { Get-AmeReleaseRequest 'github-signed-x64' $main } 'signing without a publisher'
Assert-DispatchRejected { Get-AmeReleaseRequest 'github-arm64' $main -ReuseRun 42 } 'build-only reuse for publication'
$arm = Get-AmeReleaseRequest 'build-arm64' $branch -ReuseRun 42
if ($arm.arm64_reuse_run -cne '42' -or $arm.reuse_run -cne 'none' -or $arm.publish_github -cne 'false') {
    throw 'Branch ARM64 validation escaped build-only scope'
}

$repo = 'Cedarflake/Cedarflake-Ame'
$script:producer = [pscustomobject]@{
    id = 42; run_attempt = 2; head_sha = 'a' * 40; status = 'completed'; conclusion = 'success'
    path = '.github/workflows/release_candidate_windows.yml'; display_title = 'Windows / github-and-store'
    event = 'workflow_dispatch'; head_branch = 'main'
    repository = @{ full_name = $repo }; head_repository = @{ full_name = $repo }
}
function New-StoreFixture([string]$Name, [int]$Id) {
    return [pscustomobject]@{
        id = $Id; name = $Name; expired = $false; size_in_bytes = 100
        digest = 'sha256:' + ('b' * 64); workflow_run = @{ id = 42; head_sha = $script:producer.head_sha }
    }
}
function Read-AmeReleaseApi([string]$Endpoint) {
    if ($Endpoint -ceq "repos/$repo/actions/runs/42") { return $script:producer }
    if ($Endpoint -ceq "repos/$repo/actions/runs/42/artifacts?per_page=100&page=1") {
        return @{ artifacts = $script:artifacts }
    }
    throw "Unexpected release lookup $Endpoint"
}
$x64 = New-StoreFixture 'store-msix-submit-42-2' 21
$arm64 = New-StoreFixture 'store-msix-arm64-submit-42-2' 22
$script:artifacts = @((New-StoreFixture 'store-msix-submit-42-1' 11), $x64, $arm64)
$auto = @{
    Repository = $repo; Operation = 'submit'; PackageRun = '42'
    Automatic = $true; TriggerCommit = $producer.head_sha; TriggerAttempt = '2'
}
$batch = Resolve-AmeStoreInputs @auto
if ($batch.Action -cne 'submit' -or $batch.Architecture -cne 'all' -or
    $batch.Packages.x64.ArtifactId -cne '21' -or $batch.Packages.arm64.ArtifactId -cne '22') {
    throw 'Store did not select the two packages from the requested attempt'
}
$producer.display_title = 'Windows / build'
Assert-DispatchRejected { Resolve-AmeStoreInputs @auto } 'a build-only run'
$producer.display_title = 'Windows / store'
$producer.run_attempt = 3
Assert-DispatchRejected { Resolve-AmeStoreInputs @auto } 'a superseded attempt'
$producer.run_attempt = 2
$script:artifacts += New-StoreFixture $x64.name 23
Assert-DispatchRejected { Resolve-AmeStoreInputs @auto } 'ambiguous x64 packages'
$script:artifacts = @($x64)
Assert-DispatchRejected { Resolve-AmeStoreInputs @auto } 'an incomplete pair'
$script:artifacts += New-StoreFixture 'store-msix-arm64-42-2' 24
Assert-DispatchRejected { Resolve-AmeStoreInputs @auto } 'an unrequested ARM64 package'
Assert-DispatchRejected { Resolve-AmeStoreInputs $repo 'status' '42' } 'status without an ID'
$status = Resolve-AmeStoreInputs $repo 'status' '42' '123'
if ($status.Action -cne 'status' -or $status.Packages.arm64.ArtifactId -cne '24') {
    throw 'Status must select the manual package without requesting publication'
}
$script:artifacts = @(
    (New-StoreFixture 'Cedarflake-Ame-v1.2.0-beta.4-unsigned-42-2' 31)
    (New-StoreFixture 'Cedarflake-Ame-v1.2.0-beta.4-arm64-unsigned-42-2' 32)
)
$prepared = Resolve-AmeStoreInputs $repo 'prepare-arm64' '42'
if ($prepared.Packages.arm64.Tag -cne 'v1.2.0-beta.4' -or $prepared.Packages.arm64.ArtifactId -cne '32') {
    throw 'ARM64 preparation failed to identify the unsigned candidate and its release tag'
}
$script:artifacts = @(
    (New-StoreFixture 'Cedarflake-Ame-v1.2.0-unsigned-42-2' 41)
    (New-StoreFixture 'Cedarflake-Ame-v1.2.0-arm64-unsigned-42-2' 42)
)
foreach ($arch in @('x64', 'arm64')) {
    $prepared = Resolve-AmeStoreInputs $repo "prepare-$arch" '42'
    if ($prepared.Packages[$arch].Tag -cne 'v1.2.0') { throw 'Architecture leaked into the stable version tag' }
}
