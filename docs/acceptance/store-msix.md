# Microsoft Store package verification

The [Store distribution plan](../plans/store-msix.md) owns implementation steps; the
[roadmap](../roadmap.md#microsoft-store-distribution) owns disposition;
[ADR 0045](../architecture/0045-microsoft-store-distribution.md) owns package and data behavior.

The direct-directory startup passed the unsigned Release, catalog-free bridge smoke and installed
client checks below. The MSI lifecycle matrix and visible Setup maintenance also passed below.

## Shared data lifecycle probe — 2026-11-27

An isolated Windows 11 build 26100 guest deployed two temporary, signed MSIX versions using the
reserved identity. The fixture included an executable only to satisfy manifest admission; it did
not launch a complete Ame application. Certificate trust existed only inside the disposable guest.

A newly created standard user performed direct filesystem access, package installation, upgrade,
uninstall and reinstall without an elevated token. Five scenarios passed:

- Data created beneath the package family's `LocalState/Ame` before first installation survived.
- Upgrade preserved data written after installation.
- Uninstall removed the shared data.
- Unpackaged writes after uninstall survived a later installation.
- Uninstall after reinstallation removed those data again.

The ordinary-user report is `build/test/derived/msix-data-probe-standard/result.json`; its owner
receipt records retirement of the exact guest. An earlier elevated deployment probe observed the
same data behavior, but did not satisfy the ordinary-user requirement and its harness rejected that
evidence. These probes cover directory lifecycle only; installed-client observations are recorded
below. Native worker qualification and Store certification retain their separate boundaries.

## Installed client observations — 2026-11-27

An earlier full-client package was installed and activated with the reserved package identity under
the disposable guest's ordinary interactive account. Portable and MSIX clients opened the same
unified data, including the dark theme, favorite `01.png` and the `msix` album containing `01.png`,
and enforced one shared application instance. Both clients caught up images added while Ame was
closed.

The packaged UI recycled `04.png` into the Windows Recycle Bin. The remaining source-image hashes
were unchanged. Settings showed Store-managed updates in Chinese, English and Japanese, and the
Open Store action invoked the fixed Store handler. Microsoft Store was absent from the Sandbox, so
the destination product page was not opened there.

Evidence is retained beneath `build/test/derived/msix-client`, including `install_current.json`,
`portable_shared.json`, `singleton-observation.json`, `store_catchup.json`,
`packaged_offline_sync.json` and `file-operation-observation.json`, alongside the shared-data
snapshots. The first snapshot failed in the harness's `Copy-Item` operation on a long preview path,
as recorded in `migrated_snapshot.json`. A subsequent
`robocopy` snapshot succeeded at `migrated_complete`; the failure belonged to the snapshot operation.

The final icon resource index uses the existing Windows icon artwork, scaled assets and unplated
target-size variants. A real package upgrade retained the existing library, and the taskbar showed
the transparent gradient Ame icon. The resource map resolves the manifest's `Files/Assets` paths.

The direct-directory build was deployed as isolated test version `1.1.7.0`. It started with a fresh
library without importing earlier defaults. Through Settings, the ordinary user selected an external
catalog directory, restarted, imported five fixture images and favorited one image. Uninstall
removed the shared default root; all 14 external catalog/cache/source files retained their SHA-256
hashes, including the five originals. The earlier external-preview-only uninstall also retained its
three cache artifacts and five originals. Reports are `direct-upgrade.json`, `direct-uninstall.json`,
`direct-external-before.json`, `direct-external-after.json` and `external-cache-uninstall.json`.

The final harness initially read a JSON array as one nested array under Windows PowerShell 5;
correcting that read completed the per-file comparison without another uninstall. The test account's
membership was restored, temporary certificate trust removed, and the owned client guest retired.
The MSI lifecycle results are recorded below.

## Store update selection

The targeted application and presentation run passed 15 checks covering direct delivery and Store
selection, exclusion of direct preferences/results/downloads, coalesced Store launches, shutdown
joining and launch-failure recovery. The direct-directory unsigned Windows Release build, three
native runner lifecycle cases, two engine-retirement cases and catalog-free bridge smoke passed.
Packaged settings and Store-handler observations are recorded above.

## Package and removal boundaries

The Windows SDK built a 424,145,664-byte x64 MSIX from the admitted direct-directory Release payload.
Its SHA-256 is `e19df6858f5e6dc451878c015cb411e6cfc3e7b1f9fca3ad695633e3b679b457`.
Archive verification matched 72 payload files and 62 generated files by length and SHA-256.
The package version is `1.1.4.0`; it declares only `runFullTrust`. Package admission checks cover Store version mapping,
required worker retention, deployment-helper exclusion, duplicate and escaping archive paths,
missing entries and changed bytes. This is an intermediate dirty-worktree build, not a publishable
release candidate. It includes the same pinned models and license notices as the existing
distributions. The earlier model-free packaging probe is superseded by this complete payload.

The native MSI policy executable passed 99 cases, including the new current-account removal
boundaries. Its temporary files were constrained to leased scratch storage. This establishes the
native policy and filesystem cases. Installed-package verification follows below.

The first MSI fixture attempts exposed harness errors: a released process handle hid the observer's
exit code, an obsolete runtime entry remained in its file inventory, and the alternate-account
assertion expected English action text in a Chinese MSI log. The real alternate-account removal
returned 1603 from `AmePrepareUserDataRemoval` with the expected account-identity denial. The next
assertion incorrectly required a continuously running broker: its production host exits successfully
after ten idle seconds. The fixture now records the service state and exit codes while retaining
registration, identity and data-hash checks. Failed attempts and their retired guest receipts remain
in `build/test/derived/msi-data-cleanup-*`; they are not counted as complete lifecycle runs.

The retained `msi-data-cleanup-lifecycle` guest completed fresh installation, alternate-administrator
cleanup rejection, repair of a missing installed file, a real `0.1.4` to `0.1.5` major upgrade,
default uninstall with data retained, full-UI cancellation after selecting data removal, and explicit
default-data removal. Each retaining case verified eight file hashes under an ordinary observer
token; deletion retained all four external/cache/source/sibling files. Cancellation returned 1602;
alternate-account removal returned 1603. The combined evidence is `remaining/result.json`, linked to
the original case logs. MSI inputs were `B8AE0E0A8DC5F238413237A9A31A0E0BCDFF8076566EE9A3631510399068CE5C`
and successor `1856506DB2C84C6F41202A45F35CFA32E92420823A2FCA2410AF001707D8D0C7`.

The first cancellation invocation used `msiexec /x` without `/qf`; Windows selected basic UI and
completed an ordinary uninstall with data retained. That result establishes default retention,
not cancellation. The full-UI continuation separately established cancellation. Setup delegates
maintenance to the MSI's full interface; direct basic/silent MSI removal retains data unless the
explicit removal property is supplied.

Full UI exposed missing Chinese glyphs with the previous Segoe UI TextStyle. The installer now
uses Microsoft's Simplified Chinese UI font, Microsoft YaHei UI. The refreshed MSI digest is
`B1E6B72086D85F6FCC1B0245EBFA106B83D753F47774ACC53675B1AB00C1CFBF`.
Its Setup bundle installed successfully from the guest's local filesystem. Actual maintenance
displayed readable Chinese, the initially unchecked option and complete data-scope text; selected
removal returned zero and removed the disposable default marker. The native 99 cases, 42 rejecting
MSI policy cases and 16 checkbox transitions also passed for this build. A first launch directly
from the Sandbox mapped directory returned `0x8007139F` before producing a Burn log; the identical
binary ran successfully after copying into the guest. `readable-local.json`, `readable-Remove.json`
and the associated Burn/MSI logs retain these results. The owned guest was retired after verification.

## Hosted verification

[Quality run 45947420779](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/45947420779)
targets `eb54aa3a`. Its Remaining component rejected four stale production-factory entries and the
new preferences-directory query missing from the dependency inventory. The retained composition
policy now names the exact shared-directory and distribution-adapter factories under ADR 0045;
the immutable legacy inventory and dependency rules are unchanged. The focused boundary suite
passed all 26 cases, including rejecting parser fixtures.

[Quality run 46003864327](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46003864327)
passed for final PR head `7879e3c043b4e569f8512fa9893d162596cc0436`: Static, all four Rust groups,
Flutter tests, Windows scan, accessibility, production-bundle verification and the aggregate Windows
Gate. [PR 76](https://github.com/Cedarflake/Cedarflake-Ame/pull/76) was squash-merged on 2026-11-27 as
`76f9a154d59e7a9264ee3a7775f3b76f8095fe1f`. The merge tree matches the tested PR head exactly.
Store submission and published-package qualification retain the separate boundary below.

## Beta 1 upload package — 2026-11-29

[Store preparation run 46190696829](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46190696829)
completed successfully at tooling commit `fe71bb3b98580423efa5a7bcd11bc8b0e949aec3`. It admitted
unsigned candidate artifact `15280865362` from successful
[release run 46186439414](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46186439414),
bound to source `54c213944be7a4ba0fc57142494791e2ca9203aa` and tag `v0.1.0-beta.1`.

Artifact `15281785848` contains the unsigned MSIX and package receipt. Its archive SHA-256 is
`7623bbc09d015f67f99c82ecd8d1bec76712cdbccd6ed52974c95a46b5f82019`.
`Cedarflake-Ame-v0.1.0-beta.1-windows-x64.msix` is 405,523,896 bytes, with SHA-256
`82cde82bae98de6afe929879ca64af5fc8a466d9b7d804358b737d55cd0e507f`.
Application version `0.1.0-beta.1+4` maps to Store version `1.1.4.0`.

The downloaded artifact passed producer identity and transport-digest admission, receipt and
release-tag validation, manifest identity checks and complete payload verification for 70 application
and model files and 62 generated package files. The package retains the admitted offline models and
excludes the direct-update and service executables. Existing isolated installer/lifecycle evidence above remains
applicable; this check did not submit to Partner Center or publish an unsigned MSIX on GitHub.
This Beta 1 preparation is superseded by the Beta 2 submission below. Microsoft signing and
signed-package retrieval remain subject to Store certification and publication.

## Beta 2 upload packages — 2026-11-29

Both unsigned packages bind tag `v0.1.0-beta.2` to source
`3ad8601ea1e48ceee2b3167125807505ea162413`, application version `0.1.0-beta.2+5` and Store version
`1.1.5.0`. The x64 package was prepared from candidate artifact `15297199707` by successful
[Store run 46232694356](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46232694356).
The ARM64 package was produced and exercised by successful
[release run 46229091154](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46229091154).

| Architecture | Store artifact ID | MSIX bytes | MSIX SHA-256 |
| --- | --- | ---: | --- |
| x64 | `15298044912` | 405,515,796 | `4e760bd71086990c7d3ac57d8bac840e4cfbf01116fd5967af8b45fa6a74c11d` |
| ARM64 | `15298044036` | 403,905,926 | `b18bacc38b07092da0ff6692fee6aa99c3d869266816f4beb0dcdf79f5835bc0` |

Local downloads passed producer and transport-digest admission, receipt/tag binding, manifest
identity and complete payload verification: 70 application/model files for x64, 66 for ARM64 and
62 generated files in each package. The native ARM64 installation, activation and uninstall check
passed in the release run. Both unchanged unsigned archives replaced the draft's Beta 1 package,
passed Partner Center validation and were saved before the submission recorded below.

## Localized listing materials — 2026-11-29

The isolated Beta 2 client supplied six matching scenes in English, Simplified Chinese and Japanese:
library, search, albums, duplicate groups, viewer and year-based file organization. Native capture
produced 18 client-area PNGs at 1584 × 891; Screenshot Studio exported matching 1920 × 1080 promotional
images with the same composition, rounded corners and light theme. Original and exported images
were checked for language, legibility, scene consistency and unwanted desktop or window borders.

The import folder contains 18 images, the 300 × 300 logo and a listing CSV. Its five language columns
map English variants to the English images, Japanese variants to the Japanese images and Simplified
Chinese to its own images. All 30 screenshot references resolve to the intended PNGs, each below
50 MB. Descriptions reflect the bundled models and omit release-specific versions and hardware
requirements. English privacy text matches the current privacy policy; saved Beta 2 certification
notes identify both packages and describe bundled models and folder-relocation recovery.

All five listing entries were saved with six screenshots and localized captions in the same order:
library, search, albums, duplicate groups, viewer and year-based file organization. Existing-image
CSV reordering and page dragging did not change the stored order; replacing images in their intended
positions and updating captions did. The final exported listing confirmed all 30 captions in order
and no unintended text changes; the 12 replaced image references had new asset identifiers.

## Beta 2 Store submission — 2026-11-29

Partner Center accepted submission `1152921505702522913` for product `9NRXBZ70WGVX`, containing
the validated x64 and ARM64 Beta 2 packages at Store version `1.1.5.0`. Pricing and availability,
properties, age ratings, packages, all five localized listings and submission options showed complete.
The saved certification notes were reopened and verified before submission.

The overview showed the submission step complete, preprocessing active and the product status
`In certification`. Publication is configured to begin immediately after certification passes.
The subsequent publication check is recorded below; retrieval of the matching signed packages
remains pending.

## Beta 3 Store submission — 2026-11-30

Beta 2 publication was reported in Partner Center and confirmed by the Store API returning a
last-published submission during the Beta 3 CI attempt. WinGet also resolved the public product.

Beta 3 retains source `8b9fec9f434f8fcba7e1f7190c9f559959f26118`, application `0.1.0-beta.3+6`
and Store version `1.1.6.0`. The x64 package is artifact `15352765716` from successful
[preparation run 46365366192](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46365366192).
The ARM64 package is artifact `15350743504` from successful
[candidate run 46358689516](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46358689516),
including its isolated installation, activation and uninstall checks.

[Submission run 46389098523](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46389098523)
at tooling `3b265a87246748502d445b0b4b9964e6d71e9251` completed successfully. It admitted both
immutable artifacts, created submission `1152921505702546965`, uploaded the two packages and
committed it once. Microsoft returned `CommitStarted`. Artifact `15362651689` retains the batch
receipt and both architecture receipts, binding the package digests to this submission and source.
The subsequent read-only
[status run 46389690320](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46389690320)
revalidated the same batch and returned `CommitStarted` at 09:23 UTC. This records submission
acceptance; Store processing and publication follow separately.

The earlier read-only
[inspection run 46367825097](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46367825097)
identified an unsubmitted Beta 2 draft, `1152921505702545117`; the user removed it before this
submission. Live CI then exposed an omitted optional `pendingApplicationSubmission` property and
HTTP 400 `InvalidParameterValue`: `Only JSON content is accepted`. The submission entrypoint now
accepts an absent pending property; the request adapter explicitly declares JSON for bodyless
create/commit requests, overriding PowerShell's form-content default. Structured HTTP failures
retain bounded, credential-redacted diagnostics. The affected fixtures and
[release-tooling CI 46389058913](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46389058913)
passed before the successful live submission. Existing Store descriptions and screenshots were
retained.

Hosted signed-package retrieval remains blocked: the Store submission API exposes package metadata
and an upload URL, but no signed-package download method. WinGet requires Windows user WAM
authentication, including with `--skip-license`; the submission service principal cannot supply that
session. No local or self-hosted runner substitutes for the requested hosted flow. The
[distribution plan](../plans/store-msix.md#store-signed-github-release-asset) owns resumption.

## Beta 4 Store submission — 2026-12-02

Beta 4 uses source `9a7abc873857e780dc28bcc8fe646e89ff7b5895`, application `0.1.0-beta.4+7`
and Store version `1.1.7.0`. The x64 package is artifact `15560262292` from successful
[preparation run 46786818438](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46786818438).
The ARM64 package is artifact `15558576899` from successful
[candidate run 46779202859](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46779202859),
including its native MSIX lifecycle checks.

[Submission run 46787153226](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46787153226)
at tooling `8ab0c7018ed901ca8cff0633404de9d5a030b015` admitted both packages, wrote the versioned
English, Simplified Chinese and Japanese release notes, uploaded the batch and committed submission
`1152921505702567962`. Microsoft returned `CommitStarted`. Artifact `15558638982` retains the batch
and per-architecture receipts. Existing listing fields and screenshots were preserved. Store
processing and publication remain pending; the GitHub release is already published.

## Beta 5 Store submission — 2026-12-04

Beta 5 uses source `45c483efc4ee022b266c493926491115445166dc`, application `0.1.0-beta.5+8`
and Store version `1.1.8.0`. The x64 package is artifact `15807675498` from successful
[preparation run 47261151027](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/47261151027).
The ARM64 package is artifact `15804087705` from successful
[candidate run 47252729551](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/47252729551),
including native MSIX lifecycle verification.

[Submission run 47261385020](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/47261385020)
at tooling `e7c072515b34934cf78223a77101239e3477bba1` admitted both packages, verified the versioned
English, Simplified Chinese and Japanese release notes, uploaded the batch and committed submission
`1152921505702591296`. Microsoft returned `CommitStarted`. Receipt artifact `15807346172` binds
x64 package SHA-256 `3c501a5fab7fa3a0421cc863f5abbc044459bc4e046570340438e7ec6ea781cf` and
ARM64 package SHA-256 `4e441a902c7e4effe859de56512c9450718ad058610cff34e63e3ac8695491b7`.
Existing listing fields and screenshots were preserved. Certification and Store publication remain
pending; the corresponding GitHub release is published.

## Beta 6 Store submission — 2026-12-16

[Submission run 49597999765](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/49597999765)
submitted both architectures from `08748db79df9323a8c057a5fdc127206f603c687` as
`0.1.0-beta.6+9` (Store `1.1.9.0`). The workflow verified the English, Simplified Chinese
and Japanese release notes and retained existing screenshots and other listing fields.
Microsoft returned `CommitStarted` for submission `1152921505702722301`. Receipt artifact
`16908850982` records the following packages. Certification and publication are pending.

| Architecture | Producer | Artifact | MSIX SHA-256 |
| --- | --- | --- | --- |
| x64 | [Preparation](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/49597105644) | `16906113547` | `affdddd97e0927c28ff88dbc3320512599fe9ab29b44ef68d76cb01d5e332e5c` |
| ARM64 | [Candidate](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/49575839679) | `16901338922` | `ee1093aab23dcaf82ee441524891e6cba17a6016eb0f53fc80a1974e6e5fa8f7` |

## Beta 8 Store submission — 2026-12-20

[Submission run 50613891366](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/50613891366)
submitted both packages from the [Beta 8 build](unsigned-windows-release.md#beta-8-release-qualification--2026-12-20)
with English, Japanese and Simplified Chinese notes. Receipt `17360809517` binds
`0.1.0-beta.8+11` to Store version `1.1.11.0` and submission `1152921505702774115`.
Microsoft returned `CommitStarted` at submission time.

| Architecture | Artifact | MSIX SHA-256 |
| --- | --- | --- |
| x64 | `17361290747` | `785d0c2959fa252d389322f6d893db45de48cd4924f801b4b15c3c5c1c6315f7` |
| ARM64 | `17360581204` | `5f7b312f25fc2505997641cc42fb7a6cbd99bd4622a1bbf5ee38904a21247035` |

## Beta 9 Store submission — 2026-12-26

[Submission run 51919865602](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/51919865602)
submitted both [Beta 9 packages](unsigned-windows-release.md#beta-9-release-qualification--2026-12-26)
from [Windows run 51912434443](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/51912434443).
Receipt `17900996933` binds `0.1.0-beta.9+12` to Store version `1.1.12.0` and submission
`1152921505702840650`.

The [Microsoft Store](https://apps.microsoft.com/detail/9NRXBZ70WGVX) listed `1.1.12.0` for
x64 and ARM64 in China, Japan and the United States. The public Simplified Chinese, Japanese
and English release notes matched the [published text](../releases/store/v0.1.0-beta.9/).
Microsoft's delivery service returned one matching package per architecture.

| Architecture | Artifact | MSIX SHA-256 |
| --- | --- | --- |
| x64 | `17901205641` | `89ffccb668d1d6732a886c43eb0fe3f28a0025327c66920f9e38799e7f4a4b49` |
| ARM64 | `17900057942` | `a45ed201478742899807ccf4b91af18f17fc399a171990600476da83fd28b8bd` |

## Beta 10 Store submission — 2026-12-28

[Submission run 52270607355](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/52270607355)
submitted both [Beta 10 packages](unsigned-windows-release.md#beta-10-release-qualification--2026-12-28)
from [Windows run 52258911753](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/52258911753).
Receipt `18039718868` binds `0.1.0-beta.10+13` to Store version `1.1.13.0` and submission
`1152921505702862981`.

The [Microsoft Store](https://apps.microsoft.com/detail/9NRXBZ70WGVX) listed `1.1.13.0` for
x64 and ARM64 in China, Japan and the United States. The Simplified Chinese, Japanese and
English release notes matched the [versioned text](../releases/store/v0.1.0-beta.10/).
The delivery service returned one matching package per architecture.

| Architecture | Artifact | MSIX SHA-256 |
| --- | --- | --- |
| x64 | `18040315104` | `af8df0ec1ed9d777bbd648db8abfdfa077d6912fc5b4637821de73ea53de2fc5` |
| ARM64 | `18036518690` | `f062eb7cb86e7fbd91abf6dbfc2123fd3e2591e3a1839efb0151a96317abcc8c` |

## Beta 11 Store submission — 2026-12-29

[Submission run 52361543805](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/52361543805)
submitted the x64 and ARM64 [Beta 11 packages](unsigned-windows-release.md#beta-11-release-qualification--2026-12-29)
from [Windows run 52348812799](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/52348812799).
Receipt `18076383962` binds application `0.1.0-beta.11+14`, Store version `1.1.14.0` and
submission `1152921505702868942` to the same release commit.
The submission receipt recorded `CommitStarted`. Publication and Store delivery were not
verified for this release.

| Architecture | Artifact | MSIX SHA-256 |
| --- | --- | --- |
| x64 | `18075524644` | `feedb7098d2c8e23c5435eb7fc3b8a3c701434deff1f280e2447a5eef405814a` |
| ARM64 | `18076201205` | `4f811b0d5d3a7b1b56fa429f6958cb85f9008d3ea297c3de9118c238d2ff44bc` |

## ARM64 Store distribution — 2026-11-29

Tooling `fe6b498b` extends package preparation, submission and signed-package retrieval to ARM64.
Both architectures use the reserved product identity and version mapping. Package receipts and
artifact admission bind the requested architecture, source and tag; replacing one architecture
in a Store submission retains the other architecture. Tagged model metadata is exported with the
application version metadata rather than taken from the tooling checkout.

The MSIX payload and Store transport fixtures passed for x64 and ARM64, including wrong-architecture
and tampered-input rejection, submission resumption and retention of other packages. Exported Beta 1
metadata matched the selected source and mapped to Store version `1.1.4.0`.

The native ARM64 package job creates a separate unsigned Store artifact. Its isolated lifecycle
probe signs a temporary copy, installs it, checks the running application's package family and
native window, closes it and uninstalls it. The probe removes its temporary certificate and
checks that the original unsigned upload package remains unchanged.
[Native run 46199646247](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46199646247)
created the ARM64 MSIX successfully but stopped before certificate creation: the scratch helper's
receipt shadowed the package receipt in PowerShell's dynamic scope. A distinct package-receipt
binding now passes through the actual scratch callback and complete archive validation in a local
read-only probe.

[Run 46204738278](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46204738278), tooling
`4c35a9b993760b645979034afebdf212fb409401`, passed the complete native ARM64 lifecycle. The
temporary signed copy installed as `1.1.4.0`, opened its native window with the reserved package
family, exited normally and uninstalled. The original unsigned package was unchanged, and the
temporary certificate and private key were removed. Artifact `15288410232`
(`store-msix-arm64-46204738278-1`) contains the upload package and its receipt: 403,696,785 bytes,
archive SHA-256 `94e790ed5f6fbd0da749106700bcf01ac01e5c10b1435d3ada25daab5b6a604b`.
That tooling check did not submit the ARM64 package to Partner Center. The subsequent Beta 2
submission is recorded above; Microsoft-signed package retrieval remains pending.

The Store workflow, artifact owner, submission API and preparation entrypoint contain 116, 94,
122 and 30 production lines. The isolated lifecycle probe contains 124 verification lines;
dedicated Store and MSIX payload suites contain 254 and 93 lines. None has inline tests.

## Review boundaries

### Store publication tooling — 2026-11-27

The new Store workflow and local retrieval entrypoint passed PowerShell parsing and pinned
actionlint. Package fixtures passed exact identity/version/build admission and foreign executable
rejection. Controlled HTTP transport exercised the submission entrypoint: one upload and commit,
read-only resumption after commit, rejection of an unrelated draft without mutation, and rejection
of a mismatched submission ID. Initial fixture runs exposed PowerShell dynamic-scope collisions
with the scratch helper; fixture state now uses one named object, and the corrected cases passed.
The existing MSIX payload checks and CI selection fixtures also passed.

Production owners are separated into package/signature admission (144 lines), submission API and
payload preparation (119), artifact provenance/publication (86), submission entrypoint (61),
candidate preparation (27) and authenticated retrieval (132). The workflow is 106 lines and the
dedicated contract suite is 200 lines. No product runtime or existing MSI/portable publisher is
changed by this follow-up.

The 2026-11-27 tooling verification did not submit to Partner Center. The subsequent Beta 2
submission is recorded above. WAM-authenticated download, Microsoft-signed Ame package installation
and Release attachment upload remain unverified; the
[Store procedure](quality/store-release.md) defines that remaining validation. Local fixtures
do not establish Store certification or offline-license compatibility.

The changed update controller contains 327 production lines, with no inline tests; the new Store
delivery suite contains 124 dedicated test lines. Distribution selection is a separate owner from
download orchestration. MSI cleanup is split by account identity (134 lines), filesystem cleanup
(127 lines) and MSI action lifecycle (93 lines), with 200 dedicated filesystem/policy test lines.
Package assembly contains 118 lines and icon/resource generation 57 lines. These counts describe
the reviewed handwritten owners, not additional acceptance gates.
