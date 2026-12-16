# ADR 0027: Version the application and broker through Windows Installer

- Status: Accepted
- Date: 2026-10-12
- Last amended: 2026-11-28

## Context and decision drivers

The desktop application and existing journal broker form one installed product. Distributing
PowerShell installation commands does not give ordinary users a maintained upgrade, repair and
uninstall workflow. The installer must preserve the protected broker boundary, support unsigned
local builds, retain user data and restore the preceding installation if an upgrade fails.

## Decision

The MSI owns a single image ProgID, its quoted command, Open With entries and
[registered application capabilities](https://learn.microsoft.com/en-us/windows/win32/shell/default-programs)
for BMP, GIF, JPEG, PNG and WebP. Uninstall removes only those named values. The portable
executable accepts a local file argument without registering itself. Windows owns the default
handler choice. Selecting a different application must survive an Ame upgrade.

Build one language-neutral, per-machine MSI per supported architecture using WiX Toolset 7.0.0.
Windows Installer owns file components, product registration, service installation/configuration/control
and transactional rollback.
Distribute the MSI alongside the portable ZIP. A native WiX Burn executable using
`WixInternalUIBootstrapperApplication` remains available for early elevation and cached maintenance.
The standard bootstrapper detects, plans and applies the per-machine chain before displaying the
MSI's internal interface, requesting elevation at the start. Burn owns package caching and bundle
maintenance; the MSI remains the sole owner of installed files and service registration.
The installed product never invokes PowerShell, `sc.exe`, a downloaded helper or an elevated copy
of the desktop application. Native actions validate protected destinations and existing objects,
then own bounded service startup, its paired rollback stop and restoration of the preceding
service's restricted configuration. MSI retains the installation transaction.

The x64 upgrade identity is `C284E6B0-1484-4926-A94B-C3EC3840DBBD`. The ARM64 installer uses
`293D2430-983F-5117-BB52-64978D653436`. Each family owns its product codes. Both packages
use the same fixed broker service name and check the other family's Windows Installer registration
before mutation. A fresh install requires the native machine architecture. Switching from an
emulated x64 installation requires uninstalling it first with data removal left unchecked to retain
the user's catalog.
Same-architecture upgrades and repairs use the existing transactional lifecycle. The release tag and application
retain their full semantic version, including prerelease identifiers. MSI `ProductVersion` uses
`major.minor.build`, with the positive numeric build suffix from Flutter's `pubspec.yaml` as its
third component. For example, `0.1.0-alpha.1+1` produces MSI version `0.1.1`. Increment the build
number for every distributed revision within a major/minor line, including the transition from
prerelease to stable; patch changes must not reset it. MSI filenames and receipts retain the full
release tag. Reject mismatched versions, missing/non-numeric build numbers and values outside
MSI's 255/255/65535 limits. This replaces stable-only admission so prereleases have distinct,
ordered upgrade identities instead of losing their suffix during conversion.
The product code is stable for an exact version and changes for an upgrade; component identities
are stable for their installed paths. The package embeds its complete bounded payload.

The MSI carries the pinned smart-album models (ADR 0034), text detection and recognition models
([ADR 0046](0046-local-photo-observations.md)) and face detection and comparison models
([ADR 0049](0049-local-people-albums.md)). Each family has its own license and attribution files.
The installer builder composes those independently verified files with the passing
application manifest and records the combined payload in its receipt. It can also consume an
immutable release-candidate manifest after its runtime gate has passed; it reverifies its exact
tag, source, files and executable identities in the selected unsigned or signed channel without
rebuilding the application. Every hosted release builds this MSI alongside the portable ZIP; both
packages must pass before publication. The existing component and
ACL generator owns every model file; no installer-time network request or model custom action is
added. Installed clients verify and read the models in place. Portable builds omit this separate
payload and retain explicit managed download with restart recovery.

Schedule major-upgrade removal after `InstallExecute` and before `InstallFinalize`, inside the
rollback transaction. Run that first `InstallExecute` immediately after queuing preceding-service
recovery and before `ProcessComponents`; no incoming files or product registration have changed.
The old installer therefore validates its own single product and broker. `InstallFinalize` executes
the remaining incoming installation script. The former `afterInstallInitialize` position forbids
prior script-generating actions and cannot queue that recovery; a late `InstallExecute` would expose
two registered products to the published Alpha 3 admission, which correctly rejects ambiguity.
Reject downgrades and disabled rollback. Repair reinstalls owned components and revalidates
service configuration and protected ACLs. The package owns its installed files, service,
product registration and shortcuts. Source directories and original media never belong to uninstall.
Removal of unknown files or recursive deletion of the installation directory is not part of uninstall.

The full MSI interface, including Setup maintenance, offers an initially unchecked option to delete
the current account's default Ame data, shared across distributions under ADR 0045. Explicitly selected external catalog
and cache directories, along with earlier default directories outside the shared root, remain
untouched. Basic and silent removal retain data unless the option is explicitly supplied. Repair and major
upgrade preserve unified data and exclude cleanup even when that property is present.

A separate native owner validates the request and current-account SID before uninstall starts,
then revalidates the SID and acquires the application's per-user single-instance mutex at commit.
Resolve only the fixed default root from the operating system's KnownFolder path; no installer
property may supply a deletion path. Pin ancestors and entries against replacement and refuse
reparse traversal. Cleanup runs with the calling user's identity, never as LocalSystem. Cancellation
and rollback before commit retain data. Cleanup failure after commit reports remaining data and
does not roll back an uninstall after data have already been removed. Elevation using another
account is rejected by comparing the effective token with both MSI's user SID and the interactive
session account before cleanup is admitted.

Keep the broker beneath the native process's `FOLDERID_ProgramFiles` in fixed `Cedarflake Ame/Journal Broker`
directories. The application defaults to the sibling `Application` directory and may use another
local protected installation directory selected through a native MSI path field and folder browser.
Reject volume roots, overlap with the protected broker, redirected/reparse destinations, untrusted parent
ownership and writable ACLs before mutation. A new destination must be empty; an existing nonempty
destination must belong to the registered application component. Preserve ADR 0024's
LocalSystem own-process demand-start service, restricted SID, exact required privileges and
ordinary-client access. Native MSI ACL tables contain complete descriptors; no installer property
substitution supplies principals or access masks. The broker validates its actual process token
before creating any production pipe, including a start during incomplete MSI service configuration.

Before changing an existing service, bind its fixed path, account, start/type, restricted SID,
privileges and description to the registered product's protected cached MSI and registered broker
component path. An existing broker must match that cached identity. A missing broker remains
repairable through this independently registered ownership; a missing service may be recreated.
After file installation and service configuration, hash the actual protected broker through one
read-shared handle (at most 128 MiB) and require the incoming package identity before starting it.
A new SCM description with old, locked or restart-delayed bytes cannot establish successful upgrade.

WiX warning WIX1149 applies broadly to `ServiceConfig`; its suggested Util replacement configures
failure actions and cannot configure the required SID/privilege fields. The package admits only
native `MsiServiceConfig` types 5 and 6 and no failure-action table. The builder narrowly suppresses
WIX1149 while retaining all other warnings as errors. Mandatory deferred SCM readback verifies the
exact restricted SID and privilege allowlist before service start; any mismatch aborts the MSI
transaction. Actual install/repair/upgrade/rollback fixtures remain necessary for this native path.

Do not use the standard `StartServices` retry loop for readiness. The native operation makes one
SCM start request, reads terminal failures immediately and checks MSI cancellation every 100 ms
during a ten-second readiness window. The synchronous SCM call itself remains subject to Windows
service-manager scheduling. A rollback action stops only the matching protected incoming broker
before MSI restores the previous components. MSI retains stop/removal and registration rollback.
Before major-upgrade removal, admission captures the preceding broker identity and running state
from its validated registration in a private rollback property. A native rollback action is queued
before `RemoveExistingProducts`, so it runs after MSI restores the old files and registration.
`ServiceInstall` rollback does not restore the `MsiServiceConfig` SID and privilege fields; the
`service_rollback` owner fills only those missing fields. It checks the old protected executable
hash, fixed registration and service ACL before changing them, rejects unexpected configuration,
revalidates the complete policy, and restarts the old broker only when it was previously active.
Rollback recovery ignores the original install cancellation while retaining the startup deadline.
Normal admission continues to reject missing SID/privilege configuration. The rollback snapshot
contains no caller-supplied paths, accounts, privileges or permission descriptors.
Use `MSIFASTINSTALL=1` and Burn `DisableSystemRestore=yes` to omit this package's restore-point
creation; retain MSI and bundle transactional rollback, file costing and normal progress messages.
These properties do not change machine-wide restore-point or security settings.

The portable ZIP remains supported under ADR 0015 and does not install a service. Existing script
entrypoints remain historical diagnostic/recovery tools, not the user-facing installer or an MSI
custom action. Adoption of a legacy script installation requires a separately proven migration;
an unknown service or unregistered nonempty installation tree is rejected. General automatic
update discovery/download, downgrade and catalog rollback remain outside this decision.

The MSI installs ADR 0015's app-local MSVC runtime with the application and copies its three required
DLLs into the protected broker directory. Each broker runtime file is a versioned MSI component
with the broker SID's read/execute access and the same restricted write ownership as the executable.
Both destinations bind to the immutable candidate's runtime bytes; repair, upgrade and uninstall
remain standard MSI component operations. A system-wide VC++ installer is not added to Ame's chain.

### Installer language

Each installation, repair or uninstall defaults to the invoking user's current Windows preferred
UI languages, in order. Support English (`en-US`, LANGID `1033`), Simplified Chinese (`zh-CN`,
`2052`) and Japanese (`ja-JP`, `1041`), with English as the final fallback. An explicit Traditional
Chinese preference does not select Simplified Chinese. This selection belongs to the MSI session,
including direct MSI invocation and cached maintenance, and does not read or persist the desktop
application's language preference. The admitted language value passes across elevation through
`AME_INSTALLER_LANGUAGE`; it cannot alter installation or data-removal policy.

Keep `ProductLanguage` and the Template Summary language at `0`, with stable English package
metadata. Major-upgrade matching ignores language so an earlier package language cannot hide an
installed product. Build the three WiX cultures from identical installation inputs, using Ame's
`.wxl` catalogs and WiX's stock dialog, error and progress translations. The package builder retains
the localized presentation rows in a bounded catalog and requires action, control-event and
installation semantics to remain identical across cultures.

An immediate native action loads only the selected presentation rows as temporary data in the
active session before either the UI or execute sequence consumes them. Initialization belongs to
each active database and is idempotent within it; localized rows and their initialization state are
never written back to the cached MSI. Keep the target-table allowlist fixed and translate
LaunchCondition and Type 19 messages through dedicated session properties. Runtime transforms are
excluded: Windows Installer forbids applying a transform from a custom action, and an installed
transform list would retain the initial choice during maintenance. `MS Shell Dlg` supplies the
neutral dialog font. Native admission and cleanup messages use localized Error-table templates
with original technical details as record arguments.

## Dependency, licensing and alternatives

WiX 7.0.0 is pinned to upstream source commit
`b8977d6f88e7b68e000bac226a2814f236770570`. The official `WixToolset.Sdk` NuGet package SHA-256 is
`AF8F72FB2550E9C2CF00B6EAF5E3ED811514AA2B3F344DFA342540AF39676979`.
The matching `WixToolset.UI.wixext` package is pinned to SHA-256
`1716C2CBED4613A7291B5775630CF4D0DCA597568BA1128CEC5FDA1903F05BD1` at the same source commit.
Compose its stock localized dialogs for installation, repair and removal; do not display its
placeholder product license. [Ame's end-user terms](../../EULA.md) retain the applicable open-source
licenses; this installation flow does not add a license-acceptance page. The first interactive
installation page contains a `PathEdit`, a stock folder browser and two native `CheckBox` controls;
no feature tree, welcome page or launch splash precedes these choices. These standard Windows Installer
controls retain native keyboard and accessibility behavior. The stock feature tree hides ordinary
directory and shortcut choices behind component-state menus; the composed options page addresses
that product gap without replacing the install engine or folder picker.

A mandatory core feature owns the application and broker. Independent optional features own
Start Menu and desktop shortcuts; Start Menu is initially selected and desktop is initially
unselected. Initialize the checkboxes from costed feature states after `MigrateFeatureStates`;
publish explicit `AddLocal` or `Remove` decisions before leaving the options page. Returning from
confirmation preserves the selected values, and shortcut-choice initialization never runs in the
execute sequence. Windows Installer migrates feature choices across upgrades. A product-owned HKLM
setting restores the selected application directory before costing; the cached MSI and registered executable
component independently bind that location for repair and upgrade admission. No UI extension DLL is
installed with the product.
The matching `WixToolset.Bal.wixext` package is pinned to SHA-256
`0F30C29F9E53A6C6ACDEA2CE0D1F0833153883FA3D16ED8DFF75005EDD7FE876` at the same source commit.
Its native internal-UI bootstrapper requires no additional runtime and owns the repair payload cache.
Its .NET Framework tool runs with the existing Windows build toolchain; the application and
installed product have no WiX or .NET SDK runtime dependency.

WiX source uses MS-RL. Its precompiled binaries additionally have the Open Source Maintenance Fee
agreement: revenue-generating use with annual gross revenue of at least USD 10,000 requires the
upstream maintenance arrangement. This personal, non-revenue development workflow does not
authorize a subscription or payment. A future commercial build operator must assess that condition
or build WiX from source under MS-RL; the package builder requires explicit binary-EULA acceptance
instead of silently accepting it. These build-tool terms do not add an Ame end-user license or
require users of the generated MSI to install or subscribe to WiX.

MSIX would add a signing/deployment prerequisite to the present unsigned acceptance path. NSIS and
Inno Setup would require more application-owned service and failed-upgrade restoration logic.
Direct MSI database generation would duplicate mature compiler and validation capabilities.
Wrapping the former scripts in an executable would preserve their separate transaction owner and
does not satisfy the installed-product lifecycle.

## Validation and consequences

[ADR 0043](0043-application-update-coordination.md) adds application-initiated updates through the
same MSI transaction. An unelevated shipped helper verifies and leases the downloaded MSI, waits
for Ame's joined shutdown and process exit, then starts Windows Installer with elevation. It records
the installation outcome before restarting Ame as the original ordinary user. Silent update mode
retains the costed installation directory and migrated shortcut features; repair and removal remain
Windows Installer operations. Portable updates do not install or change this service.

Inspect actual MSI tables and reject unsafe actions, directory changes, identities, versions and
sequence drift. Exercise a fresh install, two different product versions, repair, uninstall and
injected upgrade failure after old-product removal and after service configuration. Compare exact
files, service description, process token and ACLs after success and rollback. Verify early service
start fails closed and user data remains untouched. Then verify the ordinary client can use the
installed broker and reopen its retained profile. Compilation alone proves none of these outcomes.
Verify direct MSI installation, repair and cached removal in all three languages, Windows preference
order and fallback, formatted native errors, and readable controls. Preserve shortcut choices and
data-removal defaults throughout those checks.

The fixed upgrade identity and component paths become compatibility commitments. An unsigned MSI
can trigger Windows publisher warnings; signing remains a separate distribution qualification.
Stop/restart deadlines and locked files must fail visibly rather than report a completed upgrade.
Replacing WiX later may retain the same MSI identities and standard tables, subject to the same
lifecycle fixtures. Reverting a failed package uses MSI rollback, not source or catalog rollback.

## References

- [WiX releases](https://docs.firegiant.com/wix/whatsnew/releasenotes/)
- [WiX maintenance agreement](https://docs.firegiant.com/wix/osmf/)
- [WiX major-upgrade scheduling](https://docs.firegiant.com/wix/schema/wxs/majorupgrade/)
- [Windows Installer service configuration](https://learn.microsoft.com/en-us/windows/win32/msi/msiserviceconfig-table)
- [Windows Installer exact ACLs](https://learn.microsoft.com/en-us/windows/win32/msi/msilockpermissionsex-table)
- [SCM required-privilege behavior](https://learn.microsoft.com/en-us/windows/win32/api/winsvc/ns-winsvc-service_required_privileges_infow)
- [Named-pipe caller impersonation requirements](https://learn.microsoft.com/en-us/windows/win32/api/namedpipeapi/nf-namedpipeapi-impersonatenamedpipeclient)
- [WiX internal-UI bootstrapper](https://docs.firegiant.com/wix/schema/bal/wixinternaluibootstrapperapplication/)
- [MSI optional restore-point creation](https://learn.microsoft.com/en-us/windows/win32/msi/msifastinstall)
- [Burn chain rollback and restore-point policy](https://docs.firegiant.com/wix/schema/wxs/chain/)
- [Windows Installer native checkbox behavior](https://learn.microsoft.com/en-us/windows/win32/msi/checkbox-control)
- [Windows Installer path control](https://learn.microsoft.com/en-us/windows/win32/msi/pathedit-control)
- [Windows Installer language-neutral packages](https://learn.microsoft.com/en-us/windows/win32/msi/productlanguage)
- [Windows Installer session-local custom-action data](https://learn.microsoft.com/en-us/windows/win32/msi/accessing-the-current-installer-session-from-inside-a-custom-action)
- [Windows Installer transform lifetime](https://learn.microsoft.com/en-us/windows/win32/msi/applying-transforms)
