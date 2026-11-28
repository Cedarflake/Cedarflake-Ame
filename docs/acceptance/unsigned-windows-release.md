# Unsigned Windows publication verification

Date: 2026-11-05

Scope: [PR 49](https://github.com/Cedarflake/Cedarflake-Ame/pull/49), initially
`4c472aa99ec1a49e4d42f4c7338d224566acd2de`, with the corrections accompanying this record.
[ADR 0015](../architecture/0015-windows-release-distribution.md) owns the release policy.

PR 49 extends the existing candidate and publication pipeline with unsigned verification.
The overlapping PR 50 was closed; it added a separate unsigned publication workflow.

Two defects were corrected before integration: literal `__DOLLAR__` placeholders prevented
artifact/source outputs from being evaluated, and the installer guardrail still expected two
tag-bound checkouts after unsigned verification added a third. The latter caused Static job
`127200558945` to fail. Output mutation cases now reject both literal placeholders; the existing
trust checks retain exact tag/source binding for both channels.

Focused checks passed on the corrected working tree:

- Windows PowerShell 5.1 installer guardrails, including ACL, identity and uninstall fixtures.
- Hosted gate contract, portable archive and publication policy regressions.
- All workflow files through the repository entrypoint with pinned actionlint 1.7.12.
- Unsigned candidate admission with a bounded manifest fixture and locally built application and
  broker binaries. Tampered bytes, a different source commit and an unlisted file were rejected.
  Other payload entries were structural fixtures; this was not a packaged application launch.
- Whitespace checks for the affected patch.

Checks used repository locking and leased scratch storage. They did not install a service, access
real-library sources, sign binaries or publish a release. Full hosted candidate execution and
post-publication verification remain the release workflow's responsibility; no release was
dispatched during this review. The user's merge instruction permits integration before CI finishes.

## Alpha MSI supplement — 2026-11-06

The supplemental `v0.1.0-alpha.1` MSI uses the exact application payload from successful
[release run 42210989286](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/42210989286),
source `ab9146fdfbe2eb44436394dbcc36a31dea14e273`. Candidate admission rechecked the tag, source,
complete file manifest and executable identities. Application runtime evidence remains that run's
evidence; this supplement does not rebuild or relaunch the application against the real catalog.

The MSI contains 41 files, including the pinned classification models, tokenizer and notices.
Its size is 369,717,248 bytes; SHA-256 is
`bda9182efd714d1437d7edec6d071c15728c1754da08ff1dbac049ef8c0f1dfb`.
Application version `0.1.0-alpha.1+1` maps to MSI `ProductVersion` `0.1.1` under
[ADR 0027](../architecture/0027-windows-installer-lifecycle.md). The existing portable asset and
version tag remain unchanged.

Version-admission regressions passed in PowerShell 7 and Windows PowerShell 5.1. Native installer
policy, actual MSI database validation, 28 rejecting mutations and 16 native option transitions
passed. The model-bearing package has four embedded cabinets; the layout guard now verifies every
cabinet rather than incorrectly requiring exactly one, and rejects missing or detached payloads.

Explicitly authorized Windows 11 host acceptance completed fresh installation, forced repair and
uninstall with exit code 0 for all three operations. Installed and repaired payload hashes, model
files, registered version, running service identity, restricted SID and required privileges matched
the receipt. Uninstall removed the service, product registration and installation directory.
All 20 existing catalog/model data files retained their paths, lengths and SHA-256 hashes. No
source-media access was needed. This run qualifies the supplemental package's install/repair/remove
path; historical upgrade and rollback coverage is not replayed or relabeled as a new result.

## Mandatory hosted ZIP and MSI — 2026-11-07

Release orchestration now requires one read-only packaging workflow to emit both ZIP and MSI from
the verified candidate. The installer retains its pinned models and selected signature channel.
The publisher admits exactly those two files, creates new releases as drafts and makes them public
only after both remote digests match. Published verification downloads and checks both attachments.

The actual publisher script passed isolated transaction fixtures in PowerShell 7 and Windows
PowerShell 5.1, including a missing MSI, conflicting or absent digest, partial upload, failed lookup,
paginated assets and repeated publication. Partial upload retained a draft; conflicting or missing
inputs produced no release mutation. Published-download checks rejected a missing or changed MSI.
The complete installer guardrails and pinned actionlint 1.7.12 passed. The downloaded Alpha candidate
also passed the generalized unsigned verifier. Pinned WiX acquisition was exercised from retained
NuGet packages through extraction, digest checks, compiler identity and builder argument binding.

The candidate entry is 155 lines; packaging and publication own 214 and 202 lines respectively.
The affected dedicated checks contain 183 publication-transaction lines and 86 workflow-contract
lines. Moving the publication contract reduced the pre-existing installer guardrail to 1,915 lines;
unrelated portions were retained. These owners contain no inline test code. No application rebuild,
service installation, tag change or replacement of the existing Alpha assets was needed for these
orchestration checks. Hosted execution for the new commit remains to be checked after submission.

## Versioned release notes — 2026-11-09

The publisher now reads `docs/releases/<tag>.md` from the dispatch's immutable workflow commit.
The actual workflow script passed isolated publication fixtures in PowerShell 7 and Windows
PowerShell 5.1: Markdown and Chinese text survived unchanged, repeated publication updated the
body without replacing either package, and missing, empty or mismatched notes stopped all writes.
The publication contract and pinned actionlint 1.7.12 also passed. These checks made no remote writes.

The candidate and publisher contain 157 and 231 production lines; their dedicated publication
and wiring checks contain 213 and 89 lines, with no inline tests. Complete CI passed at `37e0da65`
in run `42509982166`. The Alpha 2 draft body matches the versioned document; final publication
reads the same owner automatically.

Alpha 2 run `42508623527` passed the candidate, complete regression and synthetic-workload gates.
ZIP creation also passed, but MSI creation stopped before compilation because CMake discovery
returned multiple application paths to one string parameter. The packager now selects the first
application in PATH order. An isolated two-executable PATH fixture reproduced the old parameter
binding failure and accepted the corrected selection; publication wiring and actionlint passed.
Application source and the tag remained unchanged by this packaging correction.

Run `42517797115` then passed the same application gates but exposed the hosted image's migration
to Visual Studio 2026: the installer requires the Visual Studio 2022 CMake generator. Packaging now
uses the supported `windows-2022` image; application build and runtime verification retain their
existing host. The [upstream image inventory](https://github.com/actions/runner-images/blob/main/images/windows/Windows2022-Readme.md)
confirms Visual Studio 2022, its C++ toolchain and the Windows SDK.

The manifest-verified candidate from that run produced a complete local validation MSI with Visual
Studio 2022, embedded models, native policy checks, database rejection cases and native option-state
evaluation. Native checks used leased scratch storage after the default temporary directory rejected
fixture creation. No installation or service registration ran, and this local package is not a release
attachment. The candidate's Flutter notices also contain Ame's Apache 2.0 license entry.

Run `42524891369` passed every candidate, regression, performance and package gate and uploaded
both packages. Publication then stopped because GitHub's tag lookup returns published releases,
not drafts. The publisher now discovers drafts through the authenticated paginated release list
and rejects ambiguous matching releases. Faithful draft responses reproduced the failure in the
existing transaction fixture; the corrected workflow passed it in PowerShell 7 and Windows
PowerShell 5.1, including existing drafts, later release pages and duplicate-tag rejection.
The publisher contains 252 production lines and its transaction fixture 233 dedicated test lines,
with no inline tests. Fix `953b58f3` retains every package and source-identity check.

Alpha 2 is [public](https://github.com/Cedarflake/Cedarflake-Ame/releases/tag/v0.1.0-alpha.2).
After authorized removal of the accidental empty duplicate, publication resumed from the original
draft and its existing CI-uploaded attachments. The corrected production lookup rechecked both
remote digests and the unchanged source tag against the successful candidate and packaging jobs;
no application rebuild, package replacement or new upload occurred. The original run retains its
publication failure. The independent
[published-download verification](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/42535241863)
passed, and the public body matches `docs/releases/v0.1.0-alpha.2.md` after line-ending normalization.

| Asset | Bytes | SHA-256 |
| --- | --- | --- |
| Portable ZIP | 47,395,283 | `f832aec57f7fd3f0fc096f7403d8e58a3d8d9eb77f34225cd5f19f39d4b8a373` |
| MSI | 383,852,544 | `69245cd49430b75daa5ab5f04c66812636b9dd765d10799fcad570867735dd4e` |

## Release artifact continuation — 2026-11-09

Release-only CI now runs workflow/script, packaging and publication fixtures without rebuilding
the application. The release entry selects fresh gates, a verified application candidate, or the
verified ZIP/MSI pair according to changed tooling. Selection and byte verification have a read-only
mode; the existing main-only publication transaction retains its attachment and tag guards.

Local PowerShell 7 fixtures passed reuse-stage selection, successful prerequisite admission,
expired/wrong-run/wrong-attempt rejection, receipt binding, changed package/transport bytes and
archive traversal rejection. Existing release-script checks, pinned actionlint 1.7.12 and PowerShell
syntax checks passed. Tagged-model fixtures verify that repackaging uses the selected tag's model
metadata and notices. The first local fixture run could not create a sandboxed directory junction;
the same isolated check passed with that filesystem operation permitted. No service was installed.

The entry, packaging and publication workflows contain 241, 279 and 264 production lines. Reuse
policy, GitHub transport/selection, preparation and byte verification contain 93, 153, 65 and 30
production lines. Their dedicated reuse and workflow-contract fixtures contain 169 and 109 lines.
Model distribution, installer payload and installer orchestration contain 154, 170 and 164 production
lines; model fixtures contain 82 test lines. These owners have no inline tests.

At `5d39533e`, [CI 42541578902](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/42541578902)
selected release tooling and skipped the application gate. Its release-script job passed in 24 seconds.
[Read-only run 42541591029](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/42541591029)
selected candidate artifact `13635930403` from run `42524891369`, bound to Alpha 2 source
`1b6995b20f6596cfb4935b2313c35bb8b3d5d854`. Selection, download, digest and payload verification passed
in a 36-second job. Build, packaging, publication and published-download jobs were all skipped.
The retained run predates package receipts, so complete-pair reuse is covered by the isolated
receipt/byte fixtures rather than this hosted candidate run. No release, tag or attachment changed.

The R8 full run at `bb617233` exposed a Windows PowerShell 5.1 fixture failure: loading only
`System.IO.Compression.FileSystem` did not resolve `ZipArchive`, and failed construction retained
the already-open transport stream. The fixture now loads its direct assembly and encloses
construction in the stream's cleanup lifetime. Scratch aggregation includes both original causes
in its visible message. The full installer-guardrail entry and scratch safety checks passed in an
explicit 5.1 subprocess on 2026-11-10; its process-only execution option changed no persistent policy.
The combined-error fixture verifies both diagnostics without weakening busy-file or reparse guards.

## Alpha 3 publication — 2026-11-12

[Alpha 3](https://github.com/Cedarflake/Cedarflake-Ame/releases/tag/v0.1.0-alpha.3) was published as
an unsigned prerelease at `2026-11-11T18:17:57Z`. Tag `v0.1.0-alpha.3` remains bound to source
`e70b10e87936f335d7c85aa31a9ac17838c91980`; the release workflow used
`579d692634f67c6a56c3e26b28bc5af6bc9a2e7a` for trusted release tooling and notes.

[Run 43061469412](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/43061469412) passed
candidate build and runtime verification, all Daily components, all synthetic workloads,
ZIP/MSI packaging, publication and verification of both downloaded public assets. Both packages
come from the same verified candidate. The MSI includes the pinned offline models and uses
installer version `0.1.3` for application version `0.1.0-alpha.3+3`.

The public release is no longer a draft, both assets report `uploaded`, and the body matches
[`docs/releases/v0.1.0-alpha.3.md`](../releases/v0.1.0-alpha.3.md) after line-ending normalization.
The GitHub API digests and verified published package sizes are:

| Asset | Bytes | SHA-256 |
| --- | --- | --- |
| Portable ZIP | 47,862,449 | `f11f62f0c87c0d25f20e377040a989d4e117b2740792f991896e76538e38e2a1` |
| MSI | 384,208,896 | `7232636a4d5a3588ea18179a1e08c0cdeda771d997b4d28414456db36fd735c1` |

## Beta 1 preparation — 2026-11-26

Preparation started from `3e8400f823480b9cf7d15b138ff028785f10ba93` on
`codex/r10-beta-candidate`. Flutter application version `0.1.0-beta.1+4` and Rust version
`0.1.0-beta.1` agree with the proposed tag; MSI version `0.1.4` follows published Alpha 3's `0.1.3`.
The [draft notes](../releases/v0.1.0-beta.1.md) describe changes since Alpha 3, the installed and
portable packages, application updates and the supported current-data boundary.

The preflight retained an unresolved Windows image-playback crash. The
[historical GIF evidence at `140f1ed9`](https://github.com/Cedarflake/Cedarflake-Ame/blob/140f1ed95eef4a8f914ff9258fe1e61798e87ac7/docs/acceptance/material-ui-migration.md#windows-gif-playback-regression-2026-11-22)
contains the standalone reproduction and graphics diagnosis. The
[2026-11-28 comparison](#windows-graphics-patch-validation--2026-11-28) passed local playback and
viewer checks with the complete Flutter master SDK at `06f1c243`, subsequently adopted for Beta.
The [release qualification](#beta-1-release-qualification--2026-11-29) records candidate status. The
[R10-05 plan](../plans/r10-beta-readiness.md#r10-05--beta-candidate-and-publication) owns the playback,
navigation, shutdown and affected regression checks.

Retain unchanged [R10a](r10-responsiveness.md#r10a-closeout),
[R10b](r10-resource-recovery.md#r10b-closeout--2026-11-15),
[application-update](application-updates.md#integration--2026-11-26) and
[diagnostics](r10-diagnostics.md#integration--2026-11-26) results at their recorded revisions.
[Historical R10c results](https://github.com/Cedarflake/Cedarflake-Ame/blob/140f1ed95eef4a8f914ff9258fe1e61798e87ac7/docs/acceptance/r10-upgrade-compatibility.md#upgrade-and-recovery-matrix)
retain the former Alpha migration qualification. Final-package data retention instead follows the
[current supported baseline](prerelease-compatibility.md) and [Store lifecycle](store-msix.md),
including custom storage and no automatic import from earlier default directories.

The Beta tag is now fixed; Release publication, final candidate gates, downloaded asset
verification and release-body comparison remain pending under the
[roadmap](../roadmap.md#r10--beta-readiness). The main-only release workflow publishes automatically
after its full gates; `validate_only` does not qualify a release. The Store upload package is due
with Beta, while Store submission and signed-package attachment retain separate authorization.

## Windows graphics patch validation — 2026-11-28

The complete Flutter SDK used by Kazumi 2.4.7 passed the local Windows x64 reproduction and Ame
viewer checks on source `7744d9a5`, which incorporates current `main` at `9fc2d6e3`.
No application rendering workaround was added.

The comparison used official framework commit `06f1c24345a29b26fc388ca8072f2b03a36a4d82`, reporting
Flutter `3.51.0-1.0.pre-357` and Dart `3.15.0-177.0.dev`, with engine content hash
`8704787395874d2ec76656b8703cc5ddb1ec3527`. Its Windows EGL manager enables D3D11 multithread
protection during initialization. The complete SDK supplied Dart, engine, headers,
libraries and assets; engine binaries were not mixed across SDK revisions.

| Check | Observed result |
| --- | --- |
| Installed Flutter 3.50.0, framework `ab2912035e160d9cad6306df307576da6128ebdb`, engine `371f77202a73e8dff57a8b3bff75bca55c090aee` | The unchanged standalone GIF reproducer exited with `0xC0000005` after 15.309 s and 19.407 s in two runs |
| Complete patched SDK, same reproducer and GIF | More than three minutes of playback, frame counter reached 4,700, and maximization/restoration retained playback; no native exception or EGL context-loss output |
| Ame with patched SDK and five copied media fixtures | 449.080 s session, normal application exit code 0, no forced termination or native/EGL error |
| Existing image stream, navigation lifecycle and filmstrip checks | All 30 cases passed |
| Existing Windows runner lifecycle checks | All three cases passed |
| Existing real-engine retirement checks | Both explicit-destroy and scope-exit cases passed; actual image I/O thread retained normal priority |

The Ame session covered the previously reported PNG, three existing GIFs and the synthetic
33-frame reproducer. Checks included thumbnail-strip expansion/collapse, consecutive GIF/static
selections, viewer close/reopen, maximization, minimization/restoration and a window-width change.
Frames continued to change after restoration. The specific PNG did not reproduce the earlier
filmstrip crash; this observation does not identify that deferred report's original cause.

The real UI used the production entrypoint with in-memory preferences and the existing test-storage
override. SHA-256 checks confirmed all five original files and their fixture copies were unchanged.
The Rust library hash remained identical between old/new SDK builds. Production Skia, separate UI
thread and image-I/O priority policies were retained. The new SDK still emits its warning about
future removal of unmerged platform/UI threads.

Local Flutter-driven linking/resource installation encountered output-access failures. Direct
MSBuild linking and the existing CMake install step completed the same compiled bundle. This is
runtime verification of that bundle, not a clean release-build qualification. The standalone
monitor's final receipt failed on a variable-name collision after the requested close; its frame
log and visible playback are retained, without claiming a recorded exit code for that run. The
corrected monitor recorded the full Ame session's exit code above.

Temporary `test_api` 0.7.15 and regenerated localization changes were restored to the repository's
stable baseline after verification. Raw build, playback, hash and test evidence remains ignored
under `build/test/derived/r10-flutter-patch`. The Debug engine SHA-256 is
`6B8CDF94D3E060E47FB36A49C9BBF6BE0E590E61559203C2ED51B82D059F2984`.
This validates the complete patched SDK on this Windows x64 graphics environment; ARM64,
Release/Profile performance, hosted candidate gates and release SDK adoption remain outside this
check. No Beta package or release was published.

## Beta SDK adoption and Release verification — 2026-11-28

The Beta branch selects the complete Flutter revision above in its Windows quality and release
workflows. The matching lockfile uses `test_api` 0.7.15; localization delegates were regenerated
with that SDK. `Get-AmeToolchain` resolves both Flutter and Dart from an explicitly selected,
prepared `FLUTTER_ROOT` and rejects incomplete roots. Its focused check covered successful
selection and rejection without silently falling back to another installation.

The standard `flutter build windows --release --no-pub --verbose` command completed successfully
in 62.745 s after cleaning stale generated native outputs from the preceding SDK build. The fresh
build reported zero MSBuild warnings and errors. Its Release engine matches the selected SDK's
SHA-256 `06687DFABF0B50CA45A5A2D3F58BA30F35060C17E760FDFE2ACA09A2ADFEB374`.
The application executable hash is
`5F98AE6F32F7F847CC21E20B3967B95830DBE78B0E8C2B058B96A58422C957BD`.

That actual AOT bundle ran for 413.207 s in a fresh Windows Sandbox with vGPU enabled and networking
disabled. The session imported the five copied fixtures through the folder picker, played all four
GIFs, switched between GIFs and the reported PNG through the thumbnail strip, expanded/collapsed
the strip on that PNG, and closed/reopened the viewer. Settings displayed `0.1.0-beta.1+4`.
Closing the application returned exit code 0 without forced termination. No native exception or
EGL context-loss output appeared; the existing unmerged-thread warning remained visible, and image
I/O reported normal priority. All guest and read-only host sample hashes remained unchanged.
The owned Sandbox was retired after the result was collected.

The Sandbox launch token was elevated, so this session establishes Release rendering and normal
shutdown, not standard-user installer acceptance. Retain the separate installer lifecycle evidence.
Raw local receipts remain ignored under `build/test/derived/r10-flutter-patch`.

The first hosted attempt stopped during Flutter checkout on Windows path lengths before product
checks. The workflow now enables `core.longpaths` only for the SDK checkout step.
[Quality / CI run 46159895414](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46159895414)
passed for `ca56c57720e64d63ba043403a88cf40d64ae3c61`: Static, Flutter, all four Rust partitions,
Windows scan, accessibility, production build/payload verification and the aggregate gate succeeded.
Subsequent changes before candidate selection update documentation only. Candidate publication,
synthetic release workloads and Store packaging remain governed by the R10 plan and their release
workflows; this branch CI run is not a published-package receipt.

## Beta 1 release qualification — 2026-11-29

The failed media job's single retry also stopped during compilation after 1,800,035 ms, before
executing any test. Its observed Cargo-primary peak was 580,665,344 bytes; neither attempt measured
the complete compiler tree. Publication remains pending. The follow-up CI change compiles once
with bounded parallelism and hands the executable to five independent workers; it retains the
candidate tag and all workload assertions. The release candidate must pass the updated workflow.

Focused CI-tool checks passed for exact workload/result admission, hosted dependency and failure
propagation, actionlint, and owned-process timeout, output, memory and cleanup behavior. Real Git
fixtures accepted three valid source/tooling combinations and rejected eight invalid combinations;
artifact fixtures accepted two handoffs and rejected 32 invalid cases. These checks do not establish
the new hosted compilation duration. The affected execution owners have 177 lines (common), 73
(runner), 52 (build/source admission), 54 (build entrypoint), and 163 (artifact); none contain inline
tests. Dedicated protocol, source and artifact tests have 89, 108 and 156 lines respectively.

[PR 80](https://github.com/Cedarflake/Cedarflake-Ame/pull/80) passed
[extended CI 46183305043](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46183305043)
at tested merge `114d6ef522bff703f44050274d1c418bbd789db1`, including all Daily components,
production-bundle verification and five synthetic workloads. The single two-job Cargo build took
811,492 ms with a 580,575,232-byte Cargo-primary peak. All workers used artifact `15279051670`
and manifest SHA-256 `d6b1bbaeb122fd9cdd7cf4b4d391b90be55919172239537ed74124bc72070737`.
The seven-format test completed in 0.75 seconds with seven unchanged sources and seven warm-cache
reuses. This is hosted synthetic coverage, not a Windows 11 client latency measurement.
The change merged as `c637ce7a2407519be72d95fc51bfb3a0b5105079`; its branch was deleted after
tree comparison. [Candidate run 46186439414](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46186439414)
uses that immutable tooling revision with the unchanged Beta tag; publication remains pending.

[PR 79](https://github.com/Cedarflake/Cedarflake-Ame/pull/79) was squash-merged as
`54c213944be7a4ba0fc57142494791e2ca9203aa`, with a tree identical to candidate
`36649d8c21768effd5b2f93c542908f5f4a40040`. The immutable `v0.1.0-beta.1` tag selects that merge.
[Main CI](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46174073426) passed all selected
checks, including production-bundle verification. The candidate branch was removed locally and
remotely after confirming its content matched the tag.

[Release candidate run 46174188906](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46174188906)
retained unsigned artifact `15275273366`, with archive SHA-256
`9c79f05955b363b25298584c2370fff80988e16eb7f7dfc289896c2b3a836ec9`.
Its initial attempt passed the build, runtime verification, all eight Daily components and four
synthetic workloads. The media-format job stopped during compilation after 1,800,033 ms, before
running its test. Its final compiler output was the Ame Rust library, with no compiler diagnostic;
the Cargo process peaked at 606,334,976 bytes against its 8 GiB bound. The other four synthetic jobs
compiled the same source with the same arguments successfully. Only the failed media job and its
dependent steps were retried, retaining the original time and workload limits.

The passing synthetic results include 10,000 files scanned cold in 7,478 ms, pause in 16 ms and
cancellation in 62 ms; 50,000 identities published atomically in 468 ms with no partial observations;
and 1,000,000 journal records handled in 1,287 ms with at most 4,095 retained records. High-resolution
JPEG scaled decoding took 55.215 ms versus 97.202 ms for full decoding and resizing. These hosted
fixtures retain their own workload boundaries; real-library and desktop timings remain in the
existing R10 responsiveness and resource records.

## MSI localization — 2026-11-28

Implementation `b290318a67d6b3831052ceada0067c727d4af6cd` follows the single language-neutral package decision in
[ADR 0027](../architecture/0027-windows-installer-lifecycle.md#installer-language). Native installer
code compiled with MSVC `/W4 /WX`; all 107 native policy cases passed, including preferred-language
ordering and English fallback.

Production `package.wxs`, `ui.wxs`, `options.wxs` and the existing generated application authoring
compiled with pinned WiX 7 for English, Simplified Chinese and Japanese. The merged diagnostic MSI
passed the database policy and all 47 rejecting policy cases for each of its 1033, 2052 and 1041
language projections. Inputs used the current payload files' actual lengths and hashes. The retained
receipt at `build/msi-localization/product-diagnostic-local-temp/diagnostic.json` is explicitly
`diagnosticOnly=true`; this package has no release-payload qualification.

The current `tool/release_test_installer_ui.ps1` passed against that actual merged product MSI.
Each language initializer ran twice in its session and produced the expected complete control
catalog and native error entries, with data deletion still unselected. All 16 shortcut-choice
transitions passed. These checks opened native installer sessions without executing installation.
English, Simplified Chinese and Japanese installation and removal dialogs were also visually
checked through native read-only preview; labels, long removal explanations and buttons fit.

A separate language-only fixture exercised real Windows Installer operations in a disposable
Sandbox. Three cycles rotated the selected language between installation, cached repair and cached
uninstall, covering all nine operation/language combinations. All returned 0 and initialized the
requested session language. The retained result is
`build/msi-localization/sandbox-results-network/result.json`. The fixture contains disposable
registry components and the production UI/localization action, without installing Ame or its broker
on the host.

An earlier four-minute harness deadline stopped after its first successful cycle while Windows
Software Restriction Policy was verifying the next installation. The completed run allowed eight
minutes and retained default Sandbox networking; each new installation still spent about two
minutes in Windows package verification. No Windows security setting or product policy was changed.
These local results do not qualify a published release. Hosted integration is recorded below.

Physical source sizes at that implementation revision are:

| Owner | Production lines | Dedicated test lines |
| --- | ---: | ---: |
| `windows/installer/localization.cpp` / `localization.h` | 207 / 18 | 0 |
| `windows/installer/admission.cpp` / `user_data_cleanup_actions.cpp` | 147 / 93 | 0 |
| `windows/installer/package.wxs` / `ui.wxs` / `options.wxs` | 145 / 47 / 80 | 0 |
| `windows/installer/localization/en-US.wxl` / `zh-CN.wxl` / `ja-JP.wxl` | 35 / 35 / 35 | 0 |
| `tool/release_installer_localization.ps1` | 203 | 0 |
| `tool/release_installer_database.ps1` / `release_installer_policy.ps1` | 107 / 143 | 0 |
| `tool/release_package_installer_windows.ps1` / `release_verify_installer_windows.ps1` | 204 / 32 | 0 |
| `windows/installer/tests/localization_test.cpp` / `policy_test.cpp` | 0 | 27 / 95 |
| `tool/release_test_installer_policy.ps1` / `release_test_installer_ui.ps1` | 0 | 141 / 101 |

These owners contain no inline tests. Counts include blank lines and describe the full affected
files, not only the localization additions.

[PR 78](https://github.com/Cedarflake/Cedarflake-Ame/pull/78) was merged as
`d33e453e66a3f89531ca4b02df5909cade193126` after
[Quality / CI run 46128014083](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46128014083)
passed for the implementation revision above. All selected static, Flutter, Rust, Windows scan,
accessibility and production-build jobs passed. The merged tree matches the checked head.
Local `main` was synchronized, and `codex/msi-localization` was deleted locally and remotely.
