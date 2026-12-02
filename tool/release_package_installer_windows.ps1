[CmdletBinding(DefaultParameterSetName = 'Quality')]
param(
    [Parameter(Mandatory = $true)][string]$Tag,
    [Parameter(Mandatory = $true, ParameterSetName = 'Quality')][string]$BundlePath,
    [Parameter(Mandatory = $true, ParameterSetName = 'Quality')][string]$UnsignedEvidencePath,
    [ValidateSet('x64', 'arm64')][string]$Architecture = 'x64',
    [Parameter(Mandatory = $true, ParameterSetName = 'Candidate')][string]$CandidateRoot,
    [Parameter(Mandatory = $true, ParameterSetName = 'Candidate')][string]$SourceCommit,
    [Parameter(ParameterSetName = 'Candidate')][ValidateSet('unsigned', 'signed')][string]$SigningMode = 'unsigned',
    [Parameter(ParameterSetName = 'Candidate')][string]$ExpectedBrokerPublisher = '',
    [Parameter(Mandatory = $true)][string]$WixSdkPackagePath,
    [Parameter(Mandatory = $true)][string]$WixSdkDirectory,
    [Parameter(Mandatory = $true)][string]$WixUiPackagePath,
    [Parameter(Mandatory = $true)][string]$WixUiDirectory,
    [Parameter(Mandatory = $true)][string]$WixBootstrapperPackagePath,
    [Parameter(Mandatory = $true)][string]$WixBootstrapperDirectory,
    [Parameter(Mandatory = $true)][string]$CMakePath,
    [Parameter(Mandatory = $true)][string]$OutputDirectory,
    [switch]$AcceptWixBinaryEula,
    [switch]$MsiOnly,
    [string]$ModelSourceDirectory,
    [string]$PubspecPath,
    [string]$CargoManifestPath,
    [string]$ModelMetadataDirectory,
    [string]$CabinetCachePath
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "quality_common.ps1")
. (Join-Path $PSScriptRoot "quality/quality_unsigned_windows_payload.ps1")
. (Join-Path $PSScriptRoot "release/release_installer_payload.ps1")
. (Join-Path $PSScriptRoot "release/release_installer_source.ps1")
. (Join-Path $PSScriptRoot "release/release_installer_toolchain.ps1")
. (Join-Path $PSScriptRoot "release/release_installer_database.ps1")
. (Join-Path $PSScriptRoot "release/release_installer_policy.ps1")
. (Join-Path $PSScriptRoot "release_test_installer_policy.ps1")
. (Join-Path $PSScriptRoot "release/release_installer_bundle.ps1")

if (-not $AcceptWixBinaryEula) {
    throw "Read WiX 7 OSMFEULA.txt and explicitly pass -AcceptWixBinaryEula before using its binary toolchain"
}
if ([Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString() -ine $Architecture -or
    [Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture.ToString() -ine $Architecture) {
    throw "MSI packaging and native policy tests require a native Windows $Architecture process"
}
$repository = Get-AmeRepositoryRoot
if ([string]::IsNullOrWhiteSpace($PubspecPath)) { $PubspecPath = Join-Path $repository 'pubspec.yaml' }
& (Join-Path $PSScriptRoot "release_validate_version.ps1") -Tag $Tag `
    -PubspecPath $PubspecPath -CargoManifestPath $CargoManifestPath
$applicationVersion = [regex]::Match(
    [IO.File]::ReadAllText($PubspecPath, [Text.Encoding]::UTF8),
    '(?m)^version:\s*["'']?(?<version>[^\s"'']+)["'']?\s*$'
).Groups['version'].Value
$version = Get-AmeInstallerVersion -Tag $Tag -ApplicationVersion $applicationVersion
$sourceArguments = if ($PSCmdlet.ParameterSetName -ceq 'Candidate') {
    @{
        CandidateRoot = $CandidateRoot; Tag = $Tag; SourceCommit = $SourceCommit; Architecture = $Architecture
        SigningMode = $SigningMode; ExpectedBrokerPublisher = $ExpectedBrokerPublisher
    }
} else {
    @{ BundlePath = $BundlePath; UnsignedEvidencePath = $UnsignedEvidencePath; Architecture = $Architecture }
}
$installerSource = Get-AmeInstallerSource @sourceArguments
$bundle = $installerSource.Root
$output = [IO.Path]::GetFullPath($OutputDirectory)
$buildRoot = Join-Path $repository "build"
if (-not $output.StartsWith($buildRoot + '\', [StringComparison]::OrdinalIgnoreCase)) {
    throw "Installer output must be a dedicated directory beneath repository build storage"
}
if (-not [string]::IsNullOrWhiteSpace($CabinetCachePath)) {
    $CabinetCachePath = [IO.Path]::GetFullPath($CabinetCachePath)
    if (-not $CabinetCachePath.StartsWith($buildRoot + '\', [StringComparison]::OrdinalIgnoreCase)) {
        throw "Installer cabinet cache must remain beneath repository build storage"
    }
    Assert-AmeUnsignedBuildPath $CabinetCachePath
}
foreach ($path in @($bundle, $output, $CMakePath)) {
    Assert-AmeUnsignedBuildPath $path
}
$msi = Join-Path $output "Cedarflake-Ame-$Tag-windows-$Architecture.msi"
if (Test-Path -LiteralPath $msi) { throw "Installer output already exists; preserve the previous package" }
Assert-AmeInstallerPayloadNames $installerSource.Files -RequireModels $false -Architecture $Architecture
$toolLock = Enter-AmeRepositoryToolLock
$leases = [Collections.Generic.List[IDisposable]]::new()
try {
    [void][IO.Directory]::CreateDirectory($output)
    if (-not [string]::IsNullOrWhiteSpace($CabinetCachePath)) {
        [void][IO.Directory]::CreateDirectory($CabinetCachePath)
    }
    $wix = Get-AmeInstallerWixTool -PackagePath $WixSdkPackagePath -SdkDirectory $WixSdkDirectory
    $wixUi = Get-AmeInstallerWixUi -PackagePath $WixUiPackagePath -Directory $WixUiDirectory
    foreach ($entry in $installerSource.Files) {
        $path = Join-Path $bundle $entry.relativePath
        Assert-AmeUnsignedBuildPath $path
        $stream = [IO.FileStream]::new($path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
        $leases.Add($stream)
        if ($stream.Length -ne $entry.length -or
            (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ine $entry.sha256) {
            throw "Installer payload differs from its verified Release manifest"
        }
        if ([IO.Path]::GetExtension($path) -in @('.exe', '.dll')) {
            Assert-AmeWindowsPeImage -Path $path -Architecture $Architecture
        }
    }
    $modelManifest = Get-AmeClassificationModelsManifest -MetadataDirectory $ModelMetadataDirectory
    $modelDirectory = Join-Path $buildRoot "classification-models/$($modelManifest.package)"
    & (Join-Path $PSScriptRoot 'release_prepare_classification_models.ps1') `
        -OutputDirectory $modelDirectory -SourceDirectory $ModelSourceDirectory -MetadataDirectory $ModelMetadataDirectory
    $modelFiles = @(Get-AmeClassificationModelsPayload $modelDirectory -Manifest $modelManifest)
    foreach ($entry in $modelFiles) {
        $path = Join-Path $modelDirectory ([IO.Path]::GetFileName($entry.relativePath))
        $leases.Add([IO.FileStream]::new($path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read))
        Assert-AmeClassificationRuntimeArtifact $path $entry
    }
    $installerFiles = @($installerSource.Files) + $modelFiles
    Assert-AmeInstallerPayloadNames $installerFiles -ModelManifest $modelManifest -Architecture $Architecture
    $platform = if ($Architecture -eq 'arm64') { 'ARM64' } else { 'x64' }
    $nativeBuild = Join-Path $output "native"
    Invoke-AmeChecked $CMakePath @("-S", (Join-Path $repository "windows/installer"), "-B", $nativeBuild,
        "-A", $platform)
    Invoke-AmeChecked $CMakePath @("--build", $nativeBuild, "--config", "Release", "--parallel", "1")
    & (Join-Path $nativeBuild "Release/ame_installer_policy_test.exe")
    if ($LASTEXITCODE -ne 0) { throw "Installer native policy tests failed" }
    $admission = Join-Path $nativeBuild "Release/ame_installer_admission.dll"
    Assert-AmeWindowsPeImage -Path $admission -Architecture $Architecture
    $leases.Add([IO.FileStream]::new($admission, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read))
    $generated = Join-Path $output "application_files.wxs"
    New-AmeInstallerApplicationSource -Files $installerFiles -BundlePath $bundle -OutputPath $generated `
        -ModelDirectory $modelDirectory -ModelManifest $modelManifest -Architecture $Architecture
    $broker = @($installerSource.Files | Where-Object { $_.relativePath -ceq "cedarflake_ame_journal_broker.exe" })[0]
    $identity = "AMEJBID3|protocol=5|max_frame=1048576|sha256=" + ([string]$broker.sha256).ToUpperInvariant()
    $productCode = Get-AmeInstallerGuid "product/$version" $Architecture
    $upgradeCode = $script:AmeInstallerFamilies.$Architecture
    $sources = @((Join-Path $repository "windows/installer/package.wxs"),
        (Join-Path $repository "windows/installer/ui.wxs"),
        (Join-Path $repository "windows/installer/options.wxs"), $generated)
    foreach ($source in $sources) {
        $leases.Add([IO.FileStream]::new($source, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read))
    }
    # WIX1149 also warns on SID/privilege configuration; its suggested Util replacement only
    # supports failure actions. ADR 0027 limits native rows to types 5/6 and requires SCM readback.
    $arguments = @("-acceptEula", "wix7", "build", "-arch", $Architecture, "-wx", "-sw1149", "-ct", "1",
        "-ext", $wixUi,
        "-d", "ProductVersion=$version", "-d", "ProductCode=$productCode",
        "-d", "UpgradeCode=$upgradeCode", "-d", "Architecture=$platform",
        "-d", "BrokerPath=$(Join-Path $bundle 'cedarflake_ame_journal_broker.exe')",
        "-d", "BrokerIdentity=$identity", "-d", "AdmissionDll=$admission",
        "-d", "ApplicationIcon=$(Join-Path $repository 'windows/runner/resources/app_icon.ico')")
    if ([string]::IsNullOrWhiteSpace($CabinetCachePath)) {
        $CabinetCachePath = Join-Path $output 'cabinets'
        [void][IO.Directory]::CreateDirectory($CabinetCachePath)
    }
    $arguments += @('-cc', $CabinetCachePath)
    $localizedPackages = [ordered]@{}
    foreach ($culture in $script:AmeInstallerLanguages.Keys) {
        $localizedMsi = $msi
        if ($culture -cne 'en-US') { $localizedMsi = Join-Path $output "localization/$culture.msi" }
        $catalog = Join-Path $repository "windows/installer/localization/$culture.wxl"
        $leases.Add([IO.FileStream]::new($catalog, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read))
        Invoke-AmeChecked $wix ($arguments + @('-culture', $culture, '-loc', $catalog,
            '-intermediatefolder', (Join-Path $output "intermediate/$culture"), '-out', $localizedMsi) + $sources)
        $localizedPackages[$culture] = $localizedMsi
    }
    $dtf = Join-Path $WixSdkDirectory 'tools/net472/WixToolset.Dtf.WindowsInstaller.dll'
    Merge-AmeInstallerLanguages -Packages $localizedPackages -DtfAssemblyPath $dtf
    $receipt = [ordered]@{
        format = "cedarflake-ame-msi-v1"
        status = "built_not_installed"
        sourceCommit = $installerSource.SourceCommit
        dirtyWorktree = $installerSource.DirtyWorktree
        sourceEvidenceFormat = $installerSource.EvidenceFormat
        releaseTag = $Tag
        applicationVersion = $applicationVersion
        productVersion = $version
        productCode = $productCode
        upgradeCode = $upgradeCode
        packageSha256 = (Get-FileHash -LiteralPath $msi -Algorithm SHA256).Hash
        admissionSha256 = (Get-FileHash -LiteralPath $admission -Algorithm SHA256).Hash
        brokerIdentity = $identity
        payload = [ordered]@{ machine = "windows-$Architecture"; configuration = 'Release'; fileCount = $installerFiles.Count; files = $installerFiles }
        createdUtc = [DateTime]::UtcNow.ToString("o")
    }
    foreach ($language in $script:AmeInstallerLanguages.Values) {
        $model = Read-AmeInstallerDatabase -PackagePath $msi -DtfAssemblyPath $dtf -Language $language
        Assert-AmeInstallerPolicy $model ([pscustomobject]$receipt)
        Test-AmeInstallerPolicyRegressions $model ([pscustomobject]$receipt)
    }
    & (Join-Path $PSScriptRoot 'release_test_installer_ui.ps1') -PackagePath $msi `
        -DtfAssemblyPath (Join-Path $WixSdkDirectory 'tools/net472/WixToolset.Dtf.WindowsInstaller.dll')
    $receipt.databasePolicy = "passed"
    if (-not $MsiOnly -and $Architecture -eq 'x64') {
        $wixBootstrapper = Get-AmeInstallerWixBootstrapper -PackagePath $WixBootstrapperPackagePath `
            -Directory $WixBootstrapperDirectory
        $setup = New-AmeInstallerBundle -Wix $wix -BootstrapperExtension $wixBootstrapper -PackagePath $msi `
            -Version $version -Tag $Tag -OutputDirectory $output -Repository $repository
        $receipt.setupFile = [IO.Path]::GetFileName($setup)
        $receipt.setupSha256 = (Get-FileHash -LiteralPath $setup -Algorithm SHA256).Hash
    }
    [IO.File]::WriteAllText((Join-Path $output "package.json"), ($receipt | ConvertTo-Json -Depth 8), [Text.UTF8Encoding]::new($false))
    Write-Host "Windows Installer package built: $msi"
} finally {
    foreach ($lease in $leases) { $lease.Dispose() }
    Exit-AmeRepositoryToolLock $toolLock
}
