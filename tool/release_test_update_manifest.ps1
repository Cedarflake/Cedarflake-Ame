$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'acceptance_scratch_storage.ps1')
. (Join-Path $PSScriptRoot 'release/release_update_manifest.ps1')

Invoke-AmeAcceptanceScratch -Name 'update-manifest' -Action {
    param($directory)
    $pubspec = Join-Path $directory 'pubspec.yaml'
    $cargo = Join-Path $directory 'Cargo.toml'
    [IO.File]::WriteAllText($pubspec, "name: fixture`nversion: 1.2.3-beta.1+8`n", [Text.UTF8Encoding]::new($false))
    [IO.File]::WriteAllText($cargo, "[package]`nname = `"fixture`"`nversion = `"1.2.3-beta.1`"`n", [Text.UTF8Encoding]::new($false))
    $fixtures = @(
        @{ Architecture = 'x64'; OtherArchitecture = 'arm64';
            Installer = 'Cedarflake-Ame-v1.2.3-beta.1-windows-x64.msi';
            Portable = 'CedarflakeAme-1.2.3-beta.1-full.nupkg';
            OtherPortable = 'CedarflakeAme-1.2.3-beta.1-arm64-full.nupkg' },
        @{ Architecture = 'arm64'; OtherArchitecture = 'x64';
            Installer = 'Cedarflake-Ame-v1.2.3-beta.1-windows-arm64.msi';
            Portable = 'CedarflakeAme-1.2.3-beta.1-arm64-full.nupkg';
            OtherPortable = 'CedarflakeAme-1.2.3-beta.1-full.nupkg' }
    )
    foreach ($fixture in $fixtures) {
        $output = Join-Path $directory $fixture.Architecture
        [void][IO.Directory]::CreateDirectory($output)
        $installer = Join-Path $output $fixture.Installer
        $portable = Join-Path $output $fixture.Portable
        $otherPortable = Join-Path $output $fixture.OtherPortable
        [IO.File]::WriteAllText($installer, 'installer fixture', [Text.UTF8Encoding]::new($false))
        [IO.File]::WriteAllText($portable, 'portable fixture', [Text.UTF8Encoding]::new($false))
        [IO.File]::WriteAllText($otherPortable, 'other architecture', [Text.UTF8Encoding]::new($false))
        $write = @{ Tag = 'v1.2.3-beta.1'; PubspecPath = $pubspec; CargoManifestPath = $cargo;
            Architecture = $fixture.Architecture; InstallerPath = $installer; OutputDirectory = $output }
        $rejected = $false
        try { Write-AmeUpdateManifest @write -PortablePackagePath $otherPortable | Out-Null }
        catch {
            if ($_.Exception.Message -cne 'Application update packages do not match their release identity') { throw }
            $rejected = $true
        }
        if (-not $rejected) { throw 'Update metadata writer admitted the other architecture package' }
        $path = Write-AmeUpdateManifest @write -PortablePackagePath $portable
        $original = [IO.File]::ReadAllText($path, [Text.Encoding]::UTF8)
        $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
        $read = @{ Directory = $output; Tag = 'v1.2.3-beta.1'; Architecture = $fixture.Architecture; ExpectedSha256 = $hash }
        $manifest = Assert-AmeUpdateManifest @read
        if ($manifest.build -ne 8 -or $manifest.architecture -cne $fixture.Architecture -or
            $manifest.installed.file_name -cne $fixture.Installer -or
            $manifest.portable.file_name -cne $fixture.Portable -or $manifest.portable.size -ne 16) {
            throw 'Update manifest lost architecture, package identity, build or package size'
        }
        foreach ($case in @('changed-package', 'wrong-tag', 'wrong-architecture', 'wrong-package', 'changed-manifest')) {
            $parameters = $read.Clone()
            $expectedError = 'Application update manifest has a different release identity'
            switch ($case) {
                'changed-package' {
                    [IO.File]::WriteAllText($portable, 'changed', [Text.UTF8Encoding]::new($false))
                    $expectedError = 'Application update package differs from its manifest'
                }
                'wrong-tag' { $parameters.Tag = 'v1.2.4' }
                'wrong-architecture' { $manifest.architecture = $fixture.OtherArchitecture }
                'wrong-package' { $manifest.portable.file_name = $fixture.OtherPortable }
                'changed-manifest' {
                    $parameters.ExpectedSha256 = '0' * 64
                    $expectedError = 'Application update manifest differs from its package provenance'
                }
            }
            if ($case -in @('wrong-architecture', 'wrong-package')) {
                [IO.File]::WriteAllText($path, ($manifest | ConvertTo-Json -Depth 4), [Text.UTF8Encoding]::new($false))
                $parameters.ExpectedSha256 = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
            }
            $rejected = $false
            try { Assert-AmeUpdateManifest @parameters | Out-Null }
            catch {
                if ($_.Exception.Message -cne $expectedError) { throw }
                $rejected = $true
            }
            if (-not $rejected) { throw "Update metadata admitted $case for $($fixture.Architecture)" }
            [IO.File]::WriteAllText($portable, 'portable fixture', [Text.UTF8Encoding]::new($false))
            [IO.File]::WriteAllText($path, $original, [Text.UTF8Encoding]::new($false))
            $manifest = $original | ConvertFrom-Json
        }
    }
}
Write-Host 'Application update metadata fixtures passed'
