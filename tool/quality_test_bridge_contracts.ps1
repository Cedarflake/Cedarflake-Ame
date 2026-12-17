$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "quality/quality_bridge_contracts.ps1")

$contract = [AmeAsyncBridgeContract]::new("catalog", "load", "load", "crateLoad", "String", "")
$fixture = @{
    RustApi = 'pub fn load() -> Result<String, Error> { Ok("} frb(sync) {".to_owned()) }'
    DartApi = 'Future<String> load() => RustLib.instance.api.crateLoad();'
    DartGenerated = @'
@override Future<String> crateLoad() {
  return handler.executeNormal(NormalTask(() { return "} handler.executeSync() {"; }));
}
@override Future<String> nextMethod() { return handler.executeNormal(NormalTask()); }
'@
    RustGenerated = @'
fn wire__crate__api__catalog__load_impl() {
  FLUTTER_RUST_BRIDGE_HANDLER.wrap_normal::<Codec>(TaskInfo { mode: FfiCallMode::Normal }, || {});
}
fn wire__next_impl() {
  FLUTTER_RUST_BRIDGE_HANDLER.wrap_normal::<Codec>(TaskInfo { mode: FfiCallMode::Normal }, || {});
}
'@
}

function Assert-Fixture {
    param([hashtable]$Sources)
    Assert-AmeAsyncBridgeContract $contract `
        (ConvertTo-AmeBridgeCode $Sources.RustApi Rust) `
        (ConvertTo-AmeBridgeCode $Sources.DartApi Dart) `
        (ConvertTo-AmeBridgeCode $Sources.DartGenerated Dart) `
        (ConvertTo-AmeBridgeCode $Sources.RustGenerated Rust)
}

function Assert-Rejected {
    param([string]$Name, [string]$Field, [string]$Value)
    $changed = $fixture.Clone()
    $changed[$Field] = $Value
    try { Assert-Fixture $changed } catch { return }
    throw "Bridge guardrail accepted $Name"
}

Assert-Fixture $fixture
Assert-Rejected "target executeSync borrowing next executeNormal" DartGenerated (
    $fixture.DartGenerated.Replace('executeNormal(NormalTask(()', 'executeSync(SyncTask(()')
)
Assert-Rejected "target normal marker only in a string" DartGenerated (
    $fixture.DartGenerated.Replace('return handler.executeNormal(NormalTask(() { return "} handler.executeSync() {"; }));', 'return "handler.executeNormal(NormalTask())";')
)
Assert-Rejected "target normal marker only in a comment" DartGenerated (
    $fixture.DartGenerated.Replace('return handler.executeNormal(NormalTask(() { return "} handler.executeSync() {"; }));', '/* return handler.executeNormal(NormalTask()); */ return missing();')
)
Assert-Rejected "missing generated method" DartGenerated (
    $fixture.DartGenerated.Replace("crateLoad()", "differentName()")
)
Assert-Rejected "duplicated generated method" DartGenerated ($fixture.DartGenerated + "`n" + $fixture.DartGenerated)
Assert-Rejected "missing source method" RustApi 'pub fn other() {}'
Assert-Rejected "duplicated source method" RustApi ($fixture.RustApi + "`n" + $fixture.RustApi)
Assert-Rejected "synchronous Rust annotation" RustApi ("#[flutter_rust_bridge::frb(sync)]`n" + $fixture.RustApi)
Assert-Rejected "non-Future Dart wrapper" DartApi ($fixture.DartApi.Replace("Future<String>", "String"))
Assert-Rejected "Dart wrapper calls another wire" DartApi ($fixture.DartApi.Replace("api.crateLoad()", "api.nextMethod()"))
Assert-Rejected "duplicated Dart wrapper" DartApi ($fixture.DartApi + "`n" + $fixture.DartApi)
Assert-Rejected "missing Rust wire" RustGenerated ($fixture.RustGenerated.Replace("catalog__load_impl", "catalog__other_impl"))
Assert-Rejected "duplicated Rust wire" RustGenerated ($fixture.RustGenerated + "`n" + $fixture.RustGenerated)
Assert-Rejected "Rust sync wire borrowing following normal wire" RustGenerated (
    [regex]::new([regex]::Escape(
        "FLUTTER_RUST_BRIDGE_HANDLER.wrap_normal::<Codec>(TaskInfo { mode: FfiCallMode::Normal }, || {});"
    )).Replace($fixture.RustGenerated,
        "FLUTTER_RUST_BRIDGE_HANDLER.wrap_sync::<Codec>(TaskInfo { mode: FfiCallMode::Sync }, || {});", 1)
)
Assert-Rejected "malformed generated body" DartGenerated ($fixture.DartGenerated -replace '}\r?\n@override', '@override')

# Opaque methods are resolved inside their exact owner, not an unrelated impl/class.
$contract = [AmeAsyncBridgeContract]::new("viewer_source", "close", "close", "crateClose", "void", "ViewerSourceReadLease")
$opaque = @{
    RustApi = 'impl ViewerSourceReadLease { pub fn close(&self) -> Result<(), Error> { Ok(()) } }'
    DartApi = 'abstract class ViewerSourceReadLease implements RustOpaqueInterface { Future<void> close(); }'
    DartGenerated = @'
@override Future<void> crateClose() { return handler.executeNormal(NormalTask()); }
class ViewerSourceReadLeaseImpl extends RustOpaque implements ViewerSourceReadLease {
  Future<void> close() => RustLib.instance.api.crateClose(that: this);
}
'@
    RustGenerated = 'fn wire__crate__api__viewer_source__ViewerSourceReadLease_close_impl() { FLUTTER_RUST_BRIDGE_HANDLER.wrap_normal::<Codec>(TaskInfo { mode: FfiCallMode::Normal }, || {}); }'
}
Assert-Fixture $opaque
$fixture = $opaque
Assert-Rejected "wrong opaque owner" RustApi ($opaque.RustApi.Replace("impl ViewerSourceReadLease", "impl DifferentLease"))
Assert-Rejected "duplicate opaque owner" RustApi ($opaque.RustApi + "`n" + $opaque.RustApi)
Assert-Rejected "opaque sync annotation" RustApi ($opaque.RustApi.Replace("pub fn", "#[flutter_rust_bridge::frb(sync)] pub fn"))
Assert-Rejected "opaque implementation delegates another method" DartGenerated ($opaque.DartGenerated.Replace("api.crateClose(that:", "api.anotherClose(that:"))
Assert-Rejected "opaque implementation is a no-op" DartGenerated ($opaque.DartGenerated.Replace("=> RustLib.instance.api.crateClose(that: this);", "{ return Future<void>.value(); }"))
Assert-Rejected "opaque implementation executes sync despite normal wire" DartGenerated ($opaque.DartGenerated.Replace("=> RustLib.instance.api.crateClose(that: this);", "async { handler.executeSync(SyncTask()); }"))
Assert-Rejected "opaque implementation method is missing" DartGenerated ($opaque.DartGenerated.Replace("Future<void> close()", "Future<void> other()"))
Assert-Rejected "opaque implementation method is duplicated" DartGenerated ($opaque.DartGenerated.Replace("Future<void> close() => RustLib.instance.api.crateClose(that: this);", "Future<void> close() => RustLib.instance.api.crateClose(that: this);`nFuture<void> close() => RustLib.instance.api.crateClose(that: this);"))
Assert-Rejected "opaque implementation forwards another lease" DartGenerated ($opaque.DartGenerated.Replace("that: this", "that: other"))
Assert-Rejected "opaque implementation is not Future" DartGenerated ($opaque.DartGenerated.Replace("Future<void> close()", "void close()"))

$parameterized = $opaque.Clone()
$parameterized.DartGenerated = $opaque.DartGenerated.Replace(
    "that: this);", "that: this, operationId: operationId, categoryId: categoryId);"
)
Assert-Fixture $parameterized
$fixture = $parameterized
Assert-Rejected "opaque implementation changes an argument" DartGenerated (
    $parameterized.DartGenerated.Replace("categoryId: categoryId", "categoryId: other")
)
Assert-Rejected "opaque implementation replaces the lease after an argument" DartGenerated (
    $parameterized.DartGenerated.Replace("categoryId: categoryId", "categoryId: categoryId, that: other")
)

$fixture = $opaque
Assert-Rejected "ordinary Rust method uses an async wire" RustGenerated (
    $opaque.RustGenerated.Replace("wrap_normal", "wrap_async")
)
$asyncOpaque = $opaque.Clone()
$asyncOpaque.RustApi = $opaque.RustApi.Replace("pub fn", "pub async fn")
$asyncOpaque.RustGenerated = $opaque.RustGenerated.Replace("wrap_normal", "wrap_async")
Assert-Fixture $asyncOpaque
$fixture = $asyncOpaque
Assert-Rejected "async Rust method uses a normal wire" RustGenerated $opaque.RustGenerated
Assert-Rejected "async Rust method uses a sync wire" RustGenerated (
    $asyncOpaque.RustGenerated.Replace("wrap_async", "wrap_sync")
)
Assert-Rejected "async Rust wire uses sync call mode" RustGenerated (
    $asyncOpaque.RustGenerated.Replace("FfiCallMode::Normal", "FfiCallMode::Sync")
)
Assert-Rejected "async Rust wire contains another handler" RustGenerated (
    $asyncOpaque.RustGenerated.Replace("|| {}", "|| { FLUTTER_RUST_BRIDGE_HANDLER.wrap_normal::<Codec>(); }")
)

$rustLiteral = @'
pub fn test<'a>(value: &'a str) { let brace = '}'; let text = r##" } /* literal */ "##; /* outer /* nested */ comment */ }
'@
$masked = ConvertTo-AmeBridgeCode $rustLiteral Rust
if ($masked.Length -ne $rustLiteral.Length -or $masked -match 'literal|comment') {
    throw "Bridge lexer lost source offsets or admitted literal/comment evidence"
}
Get-AmeBridgeClosingDelimiter $masked ($masked.IndexOf('{')) '{' '}' | Out-Null
$contracts = @(Get-AmeAsyncBridgeContracts)
if ($contracts.Count -ne 44 -or
    @($contracts | Where-Object Module -eq "similar_images").Count -ne 1 -or
    @($contracts | Where-Object Module -eq "similar_image_review").Count -ne 7 -or
    @($contracts | Where-Object Module -eq "viewer_source").Count -ne 8 -or
    @($contracts | Where-Object Module -eq "classification").Count -ne 4 -or
    @($contracts | Where-Object Module -eq "classification_settings").Count -ne 4 -or
    @($contracts | Where-Object Module -eq "classification_installation").Count -ne 2 -or
    @($contracts | Where-Object Module -eq "classification_maintenance").Count -ne 1 -or
    @($contracts | Where-Object Module -eq "classification_review").Count -ne 2 -or
    @($contracts | Where-Object Module -eq "classification_progress").Count -ne 0 -or
    @($contracts | Where-Object Module -eq "classification_retry").Count -ne 1) {
    throw "The complete asynchronous bridge contract roster changed unexpectedly"
}
foreach ($method in @("recognize_library", "recognize_external")) {
    $recognition = @($contracts | Where-Object {
        $_.Module -eq "viewer_source" -and $_.RustName -eq $method -and
        $_.Owner -eq "ViewerTextRecognition" -and $_.ReturnType -eq "PhotoText"
    })
    if ($recognition.Count -ne 1) {
        throw "Viewer text recognition must retain its asynchronous $method contract"
    }
}
$handoffContracts = @($contracts | Where-Object {
    $_.Module -eq "classification" -and $_.RustName -eq "run" -and
    $_.Owner -eq "DesktopClassificationSession" -and
    $_.ReturnType -eq "PreparedClassificationMaintenance?"
})
$maintenanceContracts = @($contracts | Where-Object {
    $_.Module -eq "classification_maintenance" -and $_.RustName -eq "commit" -and
    $_.Owner -eq "PreparedClassificationMaintenance" -and $_.ReturnType -eq "bool"
})
if ($handoffContracts.Count -ne 1 -or $maintenanceContracts.Count -ne 1) {
    throw "Classification maintenance must retain its asynchronous handoff and publication contracts"
}
foreach ($installationMethod in @("prepare", "commit")) {
    $installationContracts = @($contracts | Where-Object {
        $_.Module -eq "classification_installation" -and
        $_.RustName -eq $installationMethod -and
        $_.Owner -eq "DesktopModelInstallation" -and $_.ReturnType -eq "void"
    })
    if ($installationContracts.Count -ne 1) {
        throw "Model installation must retain its asynchronous $installationMethod contract"
    }
}
$queryContracts = @($contracts | Where-Object {
    $_.Module -eq "catalog" -and $_.RustName -eq "load_library_query_snapshot" -and
    $_.ReturnType -eq "GalleryQuerySnapshot"
})
if ($queryContracts.Count -ne 1) {
    throw "The atomic gallery query must retain its asynchronous bridge contract"
}
$timeContracts = @($contracts | Where-Object {
    $_.Module -eq "catalog" -and $_.RustName -eq "load_library_time_snapshot" -and
    $_.ReturnType -eq "GalleryTimeSnapshot"
})
if ($timeContracts.Count -ne 1) {
    throw "The atomic date intent must retain its asynchronous bridge contract"
}
$duplicateLocationContracts = @($contracts | Where-Object {
    $_.Module -eq "exact_duplicates" -and $_.RustName -eq "load_gallery_duplicate_locations" -and
    $_.ReturnType -eq "GalleryDuplicateLocationPage"
})
if ($duplicateLocationContracts.Count -ne 1) {
    throw "Gallery duplicate locations must retain their asynchronous bridge contract"
}
Write-Output "Bridge method-boundary guardrails passed."
