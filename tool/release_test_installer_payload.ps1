$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "release/release_installer_payload.ps1")

function Assert-InstallerRejected {
    param([scriptblock]$Action)
    $rejected = $false
    try { & $Action } catch { $rejected = $true }
    if (-not $rejected) { throw "Unsafe installer fixture was admitted" }
}

foreach ($case in @(
        @('v0.1.0-alpha.1', '0.1.0-alpha.1+1', '0.1.1'),
        @('v0.1.0-alpha.2', '0.1.0-alpha.2+2', '0.1.2'),
        @('v0.1.0-alpha.3', '0.1.0-alpha.3+3', '0.1.3'),
        @('v0.1.0-beta.1', '0.1.0-beta.1+4', '0.1.4'),
        @('v0.1.0', '0.1.0+3', '0.1.3'),
        @('v0.1.1', '0.1.1+4', '0.1.4'),
        @('v255.255.0-rc.1', '255.255.0-rc.1+65535', '255.255.65535')
    )) {
    if ((Get-AmeInstallerVersion -Tag $case[0] -ApplicationVersion $case[1]) -cne $case[2]) {
        throw "MSI upgrade version changed for $($case[0])"
    }
}
foreach ($case in @(
        @('v0.1.0.1', '0.1.0.1+1'), @('v0.1.0-rc.01', '0.1.0-rc.01+1'),
        @('v0.1.0+2', '0.1.0+2'), @('v256.0.0', '256.0.0+1'),
        @('v0.256.0', '0.256.0+1'), @('v0.1.0', '0.1.0+65536'),
        @('v01.2.3', '01.2.3+1'), @('0.1.0', '0.1.0+1'),
        @('v0.1.0', '0.1.0'), @('v0.1.0', '0.1.0+0'),
        @('v0.1.0', '0.1.0+01'), @('v0.1.0', '0.1.0+build.1'),
        @('v0.1.0-alpha.1', '0.1.0+1')
    )) {
    Assert-InstallerRejected { Get-AmeInstallerVersion -Tag $case[0] -ApplicationVersion $case[1] }
}
$firstProduct = Get-AmeInstallerGuid "product/0.1.0"
if ((Get-AmeInstallerGuid 'product/0.1.4' x64) -cne 'B0E516FC-1AA8-591B-A29B-86ABA3FBBF5F' -or
    (Get-AmeInstallerGuid 'product/0.1.4' arm64) -ceq (Get-AmeInstallerGuid 'product/0.1.4' x64)) {
    throw 'Installer architectures must have distinct products and retain the existing x64 upgrade identity'
}
if ($firstProduct -cne (Get-AmeInstallerGuid "product/0.1.0") -or
    $firstProduct -ceq (Get-AmeInstallerGuid "product/0.1.1")) {
    throw "MSI product identity does not separate repair from upgrade"
}

$names = @(
    "cedarflake_ame.exe", "cedarflake_ame_update.exe", "cedarflake_ame_journal_broker.exe", "cedarflake_ame_classification_worker.exe", "rust_lib_cedarflake_ame.dll",
    "flutter_windows.dll", "data/app.so", "data/icudtl.dat", "data/flutter_assets/AssetManifest.bin"
) + @(Get-AmeClassificationRuntimePayloadNames) + @(Get-AmeClassificationModelsPayloadNames) +
    @(Get-AmeMsvcRuntimePayloadPaths)
$files = @($names | ForEach-Object { [pscustomobject]@{ relativePath = $_; length = 1L; sha256 = "a" * 64 } })
Assert-AmeInstallerPayloadNames $files
foreach ($missing in (@('cedarflake_ame_update.exe') + @(Get-AmeClassificationRuntimePayloadNames) + @(Get-AmeClassificationModelsPayloadNames) +
        @(Get-AmeMsvcRuntimePayloadPaths))) {
    $failure = $null
    try { Assert-AmeInstallerPayloadNames @($files | Where-Object { $_.relativePath -cne $missing }) } catch { $failure = $_ }
    if ($null -eq $failure -or $failure.Exception.Message -cne "Installer payload is missing $missing") {
        throw "Installer payload did not reject missing classification file: $missing"
    }
}
foreach ($badPath in @("data/classification-models/unlisted/model.onnx", "../outside.exe", "C:/outside.exe", "data/../outside.exe", "data//x", "data/a:stream", "data/filename.")) {
    $badFiles = $files + [pscustomobject]@{ relativePath = $badPath; length = 1L; sha256 = "a" * 64 }
    Assert-InstallerRejected { Assert-AmeInstallerPayloadNames $badFiles }
}
Assert-InstallerRejected { Assert-AmeInstallerPayloadNames ($files + $files[0]) }
Assert-InstallerRejected { Assert-AmeInstallerPayloadNames $files[1..6] }

$root = Join-Path (Split-Path -Parent $PSScriptRoot) ".build"
[void][IO.Directory]::CreateDirectory($root)
$output = Join-Path $root ("installer-payload-test-" + [guid]::NewGuid().ToString("N") + ".wxs")
try {
    New-AmeInstallerApplicationSource -Files $files -BundlePath "C:\bounded-fixture" `
        -ModelDirectory "C:\verified-model-fixture" -OutputPath $output
    [xml]$source = [IO.File]::ReadAllText($output, [Text.Encoding]::UTF8)
    $namespaces = [Xml.XmlNamespaceManager]::new($source.NameTable)
    $namespaces.AddNamespace("w", $script:AmeInstallerNamespace)
    $entries = @($source.SelectNodes("//w:File", $namespaces))
    foreach ($name in Get-AmeClassificationModelsPayloadNames) {
        $relative = $name.Substring('data/classification-models/'.Length).Replace('/', '\')
        $modelPath = Join-Path "C:\verified-model-fixture" $relative
        if (@($entries | Where-Object { $_.Source -ceq $modelPath }).Count -ne 1) {
            throw 'Model installer components must bind the separately verified model payload'
        }
    }
    $expectedFileCount = $files.Count - 1 + @(Get-AmeMsvcRuntimePayloadNames).Count
    $folderCount = @($source.SelectNodes("//w:CreateFolder", $namespaces)).Count
    if ($entries.Count -ne $expectedFileCount -or
        @($entries | Where-Object { $_.Source -like "*cedarflake_ame_journal_broker.exe" }).Count -ne 0 -or
        $source.SelectNodes("//w:Shortcut", $namespaces).Count -ne 2 -or
        $source.SelectNodes("//w:ComponentRef", $namespaces).Count -ne ($expectedFileCount + $folderCount + 2) -or
        $source.SelectNodes("//w:PermissionEx", $namespaces).Count -ne ($expectedFileCount + $folderCount)) {
        throw "MSI generated component, broker exclusion, shortcut or ACL ownership is incomplete"
    }
    foreach ($name in (Get-AmeMsvcRuntimePayloadNames)) {
        $sourcePath = Join-Path 'C:\bounded-fixture' $name
        $copies = @($entries | Where-Object Source -CEQ $sourcePath)
        $brokerCopy = @($copies | Where-Object { $_.ParentNode.ParentNode.Id -ceq 'AmeBrokerFolder' })
        if ($copies.Count -ne 2 -or $brokerCopy.Count -ne 1 -or
            $brokerCopy[0].PermissionEx.Sddl -cnotlike '*S-1-5-80-2098581772-366539847-2170527201-1913264099-3006267874)*') {
            throw 'MSVC runtime must accompany both executables with protected broker access'
        }
    }
    foreach ($name in @('AmeStartMenu', 'AmeDesktop')) {
        $shortcut = $source.SelectSingleNode("//w:Shortcut[@Id='$name']", $namespaces)
        if ($shortcut.Target -cne '[#AmeApplicationExecutable]' -or
            $shortcut.ParentNode.LocalName -cne 'Component' -or
            $source.SelectNodes("//w:ComponentGroup[@Id='${name}Files']/w:ComponentRef", $namespaces).Count -ne 1) {
            throw 'Shortcut choices must own independent components targeting the installed executable'
        }
    }
    $ids = @($source.SelectNodes("//w:Component", $namespaces) | ForEach-Object { $_.Guid })
    if (@($ids | Sort-Object -Unique).Count -ne $ids.Count) { throw "Duplicate MSI component identity" }
} finally {
    if (Test-Path -LiteralPath $output -PathType Leaf) { Remove-Item -LiteralPath $output -Force }
}
Write-Host "Installer version, identity, payload and component guardrails passed"
