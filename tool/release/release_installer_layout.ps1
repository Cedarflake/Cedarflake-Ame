$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'release_msvc_runtime.ps1')

function Assert-AmeInstallerLayout {
    param([Parameter(Mandatory = $true)]$Model, [Parameter(Mandatory = $true)]$Receipt,
        [ValidateSet('x64', 'arm64')][string]$Architecture = 'x64')

    function Require([bool]$Condition, [string]$Reason) {
        if (-not $Condition) { throw "Installer policy: $Reason" }
    }
    $directories = @{}
    foreach ($row in $Model.Directory) { $directories[$row.Directory] = $row }
    Require ($directories.AmeProductFolder.Directory_Parent -ceq 'ProgramFiles64Folder' -and
        $directories.AmeProductFolder.DefaultDir.Split('|')[-1] -ceq 'Cedarflake Ame' -and
        $directories.AMEAPPDIR.Directory_Parent -ceq 'AmeProductFolder' -and
        $directories.AMEAPPDIR.DefaultDir.Split('|')[-1] -ceq 'Application' -and
        $directories.AmeBrokerFolder.Directory_Parent -ceq 'AmeProductFolder' -and
        $directories.AmeBrokerFolder.DefaultDir.Split('|')[-1] -ceq 'Journal Broker') 'fixed destination changed'
    $components = @{}
    foreach ($row in $Model.Component) {
        $attributes = '256'
        if ($row.Component -cin @('AmeInstallationSettings', 'AmeImageAssociations', 'AmeStartMenu', 'AmeDesktop')) { $attributes = '260' }
        Require ($row.Attributes -ceq $attributes -and $row.Condition -ceq '') 'conditional or non-64-bit component'
        $directory = $row.Directory_
        $depth = 0
        while ($directory -cne 'AmeProductFolder') {
            Require (++$depth -le 32 -and $directories.ContainsKey($directory)) 'component is outside the fixed product tree'
            $directory = $directories[$directory].Directory_Parent
        }
        $components[$row.Component] = $row
    }
    Require ($components.AmeBroker.Directory_ -ceq 'AmeBrokerFolder' -and
        $components.AmeBroker.KeyPath -ceq 'AmeBrokerExecutable') 'broker component destination changed'
    $features = @{}
    foreach ($feature in $Model.Feature) { $features[$feature.Feature] = $feature }
    Require ($features.Count -eq 3 -and $features.Ame.Level -ceq '1' -and
        $features.Ame.Attributes -ceq '24' -and $features.Ame.Directory_ -ceq 'AMEAPPDIR' -and
        $features.AmeStartMenuFeature.Level -ceq '1' -and $features.AmeStartMenuFeature.Attributes -ceq '8' -and
        $features.AmeDesktopFeature.Level -ceq '2' -and $features.AmeDesktopFeature.Attributes -ceq '8' -and
        $features.AmeStartMenuFeature.Feature_Parent -ceq 'Ame' -and $features.AmeDesktopFeature.Feature_Parent -ceq 'Ame' -and
        $Model.FeatureComponents.Count -eq $components.Count) 'mandatory product or optional shortcut choices changed'
    $assigned = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($row in $Model.FeatureComponents) {
        $owner = 'Ame'
        if ($row.Component_ -ceq 'AmeStartMenu') { $owner = 'AmeStartMenuFeature' }
        if ($row.Component_ -ceq 'AmeDesktop') { $owner = 'AmeDesktopFeature' }
        Require ($row.Feature_ -ceq $owner -and $components.ContainsKey($row.Component_) -and
            $assigned.Add($row.Component_)) 'unowned or multiply assigned feature component'
    }
    $payload = @{}
    foreach ($file in $Receipt.payload.files) { $payload[$file.relativePath] = $file }
    $brokerRuntime = @(Get-AmeMsvcRuntimePayloadNames -Architecture $Architecture)
    Require ($Model.File.Count -eq $payload.Count + $brokerRuntime.Count) 'package file count differs from verified payload'
    $installed = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($file in $Model.File) {
        $component = $components[$file.Component_]
        Require ($null -ne $component -and $component.KeyPath -ceq $file.File) 'file is not its component key'
        $name = $file.FileName.Split('|')[-1]
        $directory = $component.Directory_
        $depth = 0
        while ($directory -notin @('AMEAPPDIR', 'AmeBrokerFolder')) {
            Require (++$depth -le 32 -and $directories.ContainsKey($directory)) 'payload destination is outside owned directories'
            $parent = $directories[$directory]
            $name = $parent.DefaultDir.Split('|')[-1] + '/' + $name
            $directory = $parent.Directory_Parent
        }
        Require ($directory -cne 'AmeBrokerFolder' -or
            $name -ceq 'cedarflake_ame_journal_broker.exe' -or $name -cin $brokerRuntime) 'unexpected broker payload'
        Require ($directory -ceq 'AmeBrokerFolder' -or $name -cne 'cedarflake_ame_journal_broker.exe') 'broker outside its protected directory'
        Require ($payload.ContainsKey($name) -and $installed.Add("$directory/$name")) 'unknown or duplicate installed file'
        Require ([long]$file.FileSize -eq [long]$payload[$name].length) 'installed file length differs from verified payload'
    }
    foreach ($name in $brokerRuntime) {
        Require ($installed.Contains("AMEAPPDIR/$name") -and
            $installed.Contains("AmeBrokerFolder/$name")) 'missing application or broker runtime'
    }
    foreach ($row in $Model.RemoveFile) {
        Require ($row.FileName -ceq '' -and $row.InstallMode -ceq '2' -and
            $components.ContainsKey($row.Component_) -and $directories.ContainsKey($row.DirProperty)) 'uninstall may remove only owned empty folders'
    }
    Require ($Model.Shortcut.Count -eq 2) 'shortcut choices are incomplete'
    foreach ($shortcut in $Model.Shortcut) {
        $destination = @{ AmeStartMenu = 'ProgramMenuFolder'; AmeDesktop = 'DesktopFolder' }
        Require ($destination.ContainsKey($shortcut.Shortcut) -and
            $shortcut.Directory_ -ceq $destination[$shortcut.Shortcut] -and
            $shortcut.Component_ -ceq $shortcut.Shortcut -and $shortcut.Target -ceq '[#AmeApplicationExecutable]' -and
            $shortcut.Arguments -ceq '' -and $shortcut.WkDir -ceq 'AMEAPPDIR') 'application shortcut changed'
    }
    $registration = 'SOFTWARE\Cedarflake\Ame\Capabilities'
    $progId = 'SOFTWARE\Classes\Cedarflake.Ame.Image'
    $icon = '"[#AmeApplicationExecutable]",0'
    $associations = @{
        'SOFTWARE\RegisteredApplications|Cedarflake Ame' = $registration
        "$registration|ApplicationName" = 'Cedarflake Ame'
        "$registration|ApplicationDescription" = 'Cedarflake Ame'
        "$registration|ApplicationIcon" = $icon
        "$progId|" = 'Cedarflake Ame'
        "$progId\DefaultIcon|" = $icon
        "$progId\shell\open|MultiSelectModel" = 'Single'
        "$progId\shell\open\command|" = '"[#AmeApplicationExecutable]" "%1"'
    }
    foreach ($extension in '.bmp', '.gif', '.jpeg', '.jpg', '.png', '.webp') {
        $associations["$registration\FileAssociations|$extension"] = 'Cedarflake.Ame.Image'
        $associations["SOFTWARE\Classes\$extension\OpenWithProgids|Cedarflake.Ame.Image"] = ''
    }
    Require ($Model.Registry.Count -eq (3 + $associations.Count)) 'unexpected installation registry ownership'
    foreach ($entry in $Model.Registry) {
        if ($entry.Component_ -ceq 'AmeImageAssociations') {
            $key = "$($entry.Key)|$($entry.Name)"
            Require ($entry.Root -ceq '2' -and $associations.ContainsKey($key) -and
                $entry.Value -ceq $associations[$key]) 'unexpected image association or default takeover'
            if ($entry.Key -ceq 'SOFTWARE\RegisteredApplications') {
                Require ($components.AmeImageAssociations.KeyPath -ceq $entry.Registry) 'association key path changed'
            }
            $associations.Remove($key)
            continue
        }
        $settings = @{
            AmeInstallationSettings = @('InstallFolder', '[AMEAPPDIR]')
            AmeStartMenu = @('StartMenu', '#1')
            AmeDesktop = @('Desktop', '#1')
        }
        Require ($settings.ContainsKey($entry.Component_)) 'unowned installation setting'
        $expected = $settings[$entry.Component_]
        Require ($entry.Root -ceq '2' -and $entry.Key -ceq 'SOFTWARE\Cedarflake\Ame\Installer' -and
            $entry.Name -ceq $expected[0] -and $entry.Value -ceq $expected[1] -and
            $components[$entry.Component_].KeyPath -ceq $entry.Registry) 'installation setting differs from exact ownership'
    }
    Require ($associations.Count -eq 0) 'missing image association'
    Require ($Model.Media.Count -gt 0 -and $Model.Media.Count -le $Model.File.Count) 'payload must be embedded'
    foreach ($media in $Model.Media) {
        Require ($media.Cabinet.Length -gt 1 -and $media.Cabinet.StartsWith('#')) 'payload must be embedded'
    }

    $directoryAcl = 'O:BAG:BAD:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;OICI;0x1200A9;;;BU)'
    $fileAcl = 'O:BAG:BAD:P(A;;FA;;;SY)(A;;FA;;;BA)(A;;0x1200A9;;;BU)'
    $brokerSid = 'S-1-5-80-2098581772-366539847-2170527201-1913264099-3006267874'
    $permissions = @{}
    foreach ($row in $Model.MsiLockPermissionsEx) {
        $key = $row.Table + '/' + $row.LockObject
        Require (-not $permissions.ContainsKey($key) -and $row.Condition -ceq '') 'ambiguous or conditional permissions'
        $expected = ''
        switch -CaseSensitive ($row.Table) {
            'File' {
                $expected = $fileAcl
                $file = @($Model.File | Where-Object File -CEQ $row.LockObject)
                if ($file.Count -eq 1 -and $components[$file[0].Component_].Directory_ -ceq 'AmeBrokerFolder') {
                    $expected += "(A;;0x1200A9;;;$brokerSid)"
                }
            }
            'CreateFolder' {
                $expected = $directoryAcl
                if ($row.LockObject -ceq 'AmeBrokerFolder') { $expected += "(A;OICI;0x1200A9;;;$brokerSid)" }
            }
            'ServiceInstall' { $expected = 'O:BAG:BAD:(A;;CCDCLCSWRPWPDTLOCRSDRCWDWO;;;SY)(A;;CCDCLCSWRPWPDTLOCRSDRCWDWO;;;BA)(A;;CCLCRPLO;;;IU)' }
            default { throw "Installer policy: unexpected permission target" }
        }
        Require ($row.SDDLText -ceq $expected) 'permissions differ from exact allowlist'
        $permissions[$key] = $true
    }
    foreach ($file in $Model.File) { Require ($permissions.ContainsKey('File/' + $file.File)) 'missing file permissions' }
    foreach ($component in $Model.Component) {
        Require ($permissions.ContainsKey('CreateFolder/' + $component.Directory_)) 'missing directory permissions'
    }
    Require ($permissions.ContainsKey('ServiceInstall/AmeJournalBroker')) 'missing service permissions'
}
