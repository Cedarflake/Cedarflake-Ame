[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$PackageDirectory,
    [Parameter(Mandatory)][string]$SourceCommit
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'release/release_store_identity.ps1')
. (Join-Path $PSScriptRoot 'acceptance_scratch_storage.ps1')
if ($env:RUNNER_ENVIRONMENT -ne 'github-hosted' -or
    (Get-CimInstance Win32_OperatingSystem).ProductType -ne 1) {
    throw 'MSIX lifecycle verification requires a disposable hosted Windows client'
}
$architecture = [Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString().ToLowerInvariant()
if ([Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture.ToString().ToLowerInvariant() -cne $architecture) {
    throw 'MSIX lifecycle verification requires a native process'
}
$directory = (Resolve-Path -LiteralPath $PackageDirectory).Path
$storePackageReceipt = Read-AmeStorePackageReceipt (Join-Path $directory 'msix-package.json') -Architecture $architecture
if ($SourceCommit -cnotmatch '^[0-9a-f]{40}$' -or $storePackageReceipt.sourceCommit -cne $SourceCommit) {
    throw 'MSIX does not belong to the selected release source'
}
$identity = Get-AmeMsixIdentity
$package = Join-Path $directory $storePackageReceipt.fileName
# Appx requires this explicit compatibility session; its deserialization notice is expected.
Import-Module Appx -UseWindowsPowerShell -WarningAction SilentlyContinue
if ((Get-AppxPackage -Name $identity.name) -or (Get-Process -Name cedarflake_ame -ErrorAction SilentlyContinue)) {
    throw 'MSIX lifecycle verification requires an unused application identity'
}
$signTool = Get-AmeMsixSdkTool 'signtool.exe'
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class AmeMsixProcessIdentity {
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetPackageFamilyName(IntPtr process, ref uint length, StringBuilder name);
}
'@
Invoke-AmeAcceptanceScratch -Name "msix-lifecycle-$architecture" -Action {
    param($scratch)
    $certificate = $null
    $trustedCertificate = $null
    $app = $null
    $lease = [IO.FileStream]::new($package, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
    try {
        if ((Get-FileHash -LiteralPath $package).Hash -ine $storePackageReceipt.sha256) { throw 'MSIX hash differs from its receipt' }
        Assert-AmeMsixArchive -Path $package -Files (@($storePackageReceipt.payload) + @($storePackageReceipt.generatedPayload))
        $signedPackage = Join-Path $scratch $storePackageReceipt.fileName
        Copy-Item -LiteralPath $package -Destination $signedPackage
        $certificate = New-SelfSignedCertificate -Type Custom -Subject $identity.publisher `
            -KeyUsage DigitalSignature -KeyAlgorithm RSA -KeyLength 2048 -HashAlgorithm SHA256 `
            -CertStoreLocation 'Cert:\CurrentUser\My' -NotAfter (Get-Date).AddDays(1) `
            -TextExtension @('2.5.29.37={text}1.3.6.1.5.5.7.3.3', '2.5.29.19={text}')
        $certificatePath = Join-Path $scratch 'test-signing.cer'
        Export-Certificate -Cert $certificate -FilePath $certificatePath | Out-Null
        $trustedCertificate = Import-Certificate -FilePath $certificatePath -CertStoreLocation 'Cert:\LocalMachine\TrustedPeople'
        & $signTool sign /fd SHA256 /sha1 $certificate.Thumbprint /s My $signedPackage
        if ($LASTEXITCODE -ne 0) { throw 'Temporary MSIX signing failed' }
        Add-AppxPackage -Path $signedPackage
        $installed = Get-AppxPackage -Name $identity.name
        if ($installed.PackageFamilyName -cne $identity.familyName -or
            $installed.Architecture.ToString().ToLowerInvariant() -cne $architecture -or
            $installed.Version.ToString() -cne $storePackageReceipt.packageVersion) {
            throw 'Installed MSIX identity, architecture or version differs from its receipt'
        }
        $executable = Join-Path $installed.InstallLocation 'cedarflake_ame.exe'
        $expectedImage = $storePackageReceipt.payload | Where-Object relativePath -CEQ 'cedarflake_ame.exe'
        if ((Get-FileHash -LiteralPath $executable).Hash -ine $expectedImage.sha256) {
            throw 'Installed MSIX application differs from the admitted candidate'
        }
        $app = Start-Process -FilePath $executable -WorkingDirectory $installed.InstallLocation -PassThru
        $elapsed = [Diagnostics.Stopwatch]::StartNew()
        do {
            Start-Sleep -Milliseconds 250
            $app.Refresh()
            if ($app.HasExited) { throw "Packaged Ame exited before its first window: $($app.ExitCode)" }
            if ($elapsed.Elapsed.TotalSeconds -ge 60) { throw 'Packaged Ame did not show its first window within 60 seconds' }
        } until ($app.MainWindowHandle -ne 0 -and $app.MainWindowTitle -eq 'Cedarflake Ame')
        [uint32]$familyLength = 0
        $familyResult = [AmeMsixProcessIdentity]::GetPackageFamilyName($app.Handle, [ref]$familyLength, $null)
        if ($familyResult -ne 122 -or $familyLength -eq 0 -or $familyLength -gt 4096) {
            throw "Packaged Ame did not acquire its package identity: $familyResult"
        }
        $familyName = [Text.StringBuilder]::new([int]$familyLength)
        $familyResult = [AmeMsixProcessIdentity]::GetPackageFamilyName($app.Handle, [ref]$familyLength, $familyName)
        if ($familyResult -ne 0 -or $familyName.ToString() -cne $identity.familyName) {
            throw 'Running Ame package family differs from the installed Store package'
        }
        if (-not $app.CloseMainWindow() -or -not $app.WaitForExit(30000) -or $app.ExitCode -ne 0) {
            throw 'Packaged Ame did not close cleanly'
        }
        Remove-AppxPackage -Package $installed.PackageFullName
        if (Get-AppxPackage -Name $identity.name) { throw 'MSIX removal left its package registered' }
        if ((Get-FileHash -LiteralPath $package).Hash -ine $storePackageReceipt.sha256) {
            throw 'Lifecycle verification modified the unsigned Store upload package'
        }
        Write-Host "$architecture MSIX installed, opened its native window, closed and uninstalled; unsigned package unchanged."
    } finally {
        try {
            try {
                if ($app) {
                    try {
                        if (-not $app.HasExited) {
                            $app.Kill()
                            if (-not $app.WaitForExit(30000)) { throw 'Packaged Ame could not be retired within 30 seconds' }
                        }
                    } finally { $app.Dispose() }
                }
            } finally {
                $remaining = Get-AppxPackage -Name $identity.name
                if ($remaining) { Remove-AppxPackage -Package $remaining.PackageFullName }
            }
        } finally {
            try {
                if ($trustedCertificate) { Remove-Item -LiteralPath "Cert:\LocalMachine\TrustedPeople\$($trustedCertificate.Thumbprint)" }
            } finally {
                try {
                    if ($certificate) { Remove-Item -LiteralPath "Cert:\CurrentUser\My\$($certificate.Thumbprint)" -DeleteKey }
                } finally { $lease.Dispose() }
            }
        }
    }
}
