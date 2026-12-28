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
The [release notes](../releases/v0.1.0-beta.1.md) describe changes since Alpha 3, the installed and
portable packages, application updates and the supported current-data boundary.

The preflight retained an unresolved Windows image-playback crash. The
[historical GIF evidence at `140f1ed9`](https://github.com/Cedarflake/Cedarflake-Ame/blob/140f1ed95eef4a8f914ff9258fe1e61798e87ac7/docs/acceptance/material-ui-migration.md#windows-gif-playback-regression-2026-11-22)
contains the standalone reproduction and graphics diagnosis. The
[2026-11-28 comparison](#windows-graphics-patch-validation--2026-11-28) passed local playback and
viewer checks with the complete Flutter master SDK at `06f1c243`, subsequently adopted for Beta.
The [release qualification](#beta-1-release-qualification--2026-11-29) records the final candidate,
packaging and publication results; the graphics comparison below records playback, navigation,
shutdown and affected regression coverage.

Retain unchanged [R10a](r10-responsiveness.md#r10a-closeout),
[R10b](r10-resource-recovery.md#r10b-closeout--2026-11-15),
[application-update](application-updates.md#integration--2026-11-26) and
[diagnostics](r10-diagnostics.md#integration--2026-11-26) results at their recorded revisions.
[Historical R10c results](https://github.com/Cedarflake/Cedarflake-Ame/blob/140f1ed95eef4a8f914ff9258fe1e61798e87ac7/docs/acceptance/r10-upgrade-compatibility.md#upgrade-and-recovery-matrix)
retain the former Alpha migration qualification. Final-package data retention instead follows the
[current supported baseline](prerelease-compatibility.md) and [Store lifecycle](store-msix.md),
including custom storage and no automatic import from earlier default directories.

The fixed Beta tag passed candidate qualification, publication, downloaded-asset verification and
release-body comparison. The [Store upload package](store-msix.md#beta-1-upload-package--2026-11-29)
is prepared; Store submission and signed-package attachment retain separate authorization.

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
Subsequent changes before candidate selection update documentation only. The
[final qualification](#beta-1-release-qualification--2026-11-29) records the separate release,
synthetic-workload and publication results.

## Beta 1 release qualification — 2026-11-29

[Beta 1](https://github.com/Cedarflake/Cedarflake-Ame/releases/tag/v0.1.0-beta.1) was published
as a prerelease on 2026-11-28 at 21:14:49 UTC. Application version `0.1.0-beta.1+4`, MSI version
`0.1.4` and Store package version `1.1.4.0` identify the same application source.

[PR 79](https://github.com/Cedarflake/Cedarflake-Ame/pull/79) merged as
`54c213944be7a4ba0fc57142494791e2ca9203aa`, with a tree identical to candidate
`36649d8c21768effd5b2f93c542908f5f4a40040`. The immutable `v0.1.0-beta.1` tag selects that source.
Its [main CI](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46174073426) passed,
and the candidate branch was deleted after tree comparison.

[Release run 46186439414](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46186439414)
passed the candidate build, runtime verification, all eight Daily components, five synthetic
workloads, packaging, publication and downloaded-package verification. It used trusted workflow
commit `c637ce7a2407519be72d95fc51bfb3a0b5105079` with the fixed tag source. The build log reports
Flutter `3.51.0-1.0.pre-357`, framework `06f1c24345a29b26fc388ca8072f2b03a36a4d82`, engine hash
`8704787395874d2ec76656b8703cc5ddb1ec3527` and Dart `3.15.0-177.0.dev`.
Unsigned candidate artifact `15280865362` has archive SHA-256
`13f73065f8ad68487d29bdece8cccef9e6d847193cae1c2103009d75e1f15088`.

The published verifier downloaded the final packages and checked their payload, version, protocol
and expected digests. Release `461864829` is public and marked prerelease. Its body matches
`docs/releases/v0.1.0-beta.1.md` at the immutable workflow commit after line-ending normalization.

| Release asset | Asset ID | Bytes | SHA-256 |
| --- | --- | ---: | --- |
| `Cedarflake-Ame-v0.1.0-beta.1-windows-x64-portable.zip` | `806023957` | 53,902,214 | `b4375e6a503fc3921c37e0619131af4eef2f77c75aaab56749d79a5f5c91b178` |
| `Cedarflake-Ame-v0.1.0-beta.1-windows-x64.msi` | `806023958` | 385,576,960 | `b35905eb1d51c6583a9df1c7a614cf0494d9664ba07272d4c816bc661c1b16f8` |
| `CedarflakeAme-0.1.0-beta.1-full.nupkg` | `806023962` | 52,759,809 | `2d720440748b65ecb051a7556954ccdf71581525af5faa5da7822aebf341f979` |
| `ame-update-windows-x64.json` | `806023961` | 474 | `c154ad484c444b1528dbe060e90745fe30dbf492a5a3612bf23555cc2ab61e96` |

Store upload-package provenance and its separate publication boundary are recorded in
[Store acceptance](store-msix.md#beta-1-upload-package--2026-11-29).

### Shared synthetic compilation

The earlier [release run 46174188906](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46174188906)
failed its media job during compilation before tests, after 1,800,033 ms; one focused retry failed
after 1,800,035 ms. The other four workers compiled the same source successfully. Their passing
workloads and the candidate identity were retained while the compilation owner was corrected.

[PR 80](https://github.com/Cedarflake/Cedarflake-Ame/pull/80) compiles the executable once with
bounded parallelism and hands it to five isolated workers, retaining all workload assertions and
limits. Its [extended CI](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46183305043)
passed at tested merge `114d6ef522bff703f44050274d1c418bbd789db1`; the build took 811,492 ms.
The change merged as `c637ce7a2407519be72d95fc51bfb3a0b5105079`, whose
[main CI](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46186389378) also passed.
Its branch was deleted after tree comparison.

The final candidate's shared build took 797,241 ms with two Cargo jobs and a 589,078,528-byte
Cargo-primary peak; this does not measure the complete compiler tree. All five workers passed
using executable artifact `15280822765` and manifest SHA-256
`925da1dfbf11dd00f87b4d092b3bc6fc9772042b26195afe8fc68720fa6b29d5`.
These hosted fixtures retain their own workload boundaries; desktop latency and real-library
measurements remain in the existing R10 responsiveness and resource records.

Focused CI-tool checks passed for workload/result admission, hosted dependency and failure
propagation, actionlint, and owned-process timeout, output, memory and cleanup behavior. Real Git
fixtures accepted three valid source/tooling combinations and rejected eight invalid combinations;
artifact fixtures accepted two handoffs and rejected 32 invalid cases. Execution owners have
177 lines (common), 73 (runner), 52 (build/source admission), 54 (build entrypoint), and 163
(artifact), with no inline tests. Dedicated protocol, source and artifact tests have 89, 108 and
156 lines respectively.

## Beta 2 release qualification — 2026-11-29

[Beta 2](https://github.com/Cedarflake/Cedarflake-Ame/releases/tag/v0.1.0-beta.2) is published as
a prerelease from tag source and workflow commit `3ad8601ea1e48ceee2b3167125807505ea162413`, with
application version `0.1.0-beta.2+5`. It retains the complete Flutter SDK qualified above.
The [folder-recovery record](r10-resource-recovery.md#interrupted-folder-relocation-2026-11-29)
owns the defect reproduction, preserved-data checks and affected client verification.

[Release run 46229091154](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46229091154)
passed both native candidate builds, runtime verification, all eight Daily components, five
synthetic workloads, packaging, publication and both downloaded-package verification jobs.
The ARM64 window appeared in 1,302 ms; its two packaged bridge checks, installer/update handoff
and MSIX installation, activation and uninstall checks passed on the native runner.

All eight public assets report `uploaded`. The release body matches the tagged Beta 2 notes,
including the upgrade Alert. The Beta 1 defect notice links to Beta 2 while retaining its edited
title, Alert formatting and remaining release content. Verified installer and portable digests are:

| Asset | Bytes | SHA-256 |
| --- | ---: | --- |
| x64 portable ZIP | 53,897,157 | `391c654cce033bad55e02d54a9e593fe0df79842b72b0850c22a6d7cc04c13af` |
| x64 MSI | 385,572,864 | `d6dec31c503213689cf39d97007dc9a66d10b65e03ecbe210afee2f07337140f` |
| ARM64 portable ZIP | 51,940,064 | `37f16087c0bb00e503772bbf4fca02f9c6393d8c0cd015e1f76d5e21ec7b3500` |
| ARM64 MSI | 384,507,904 | `5c9d94e681d0ff520d11554ec8aef79e4205c1a48f1fb92641508459c9ac0496` |

The architecture-specific update manifests and packages passed the same published-download
admission. Store package provenance and submission remain in [Store acceptance](store-msix.md).

## Beta 3 release qualification — 2026-11-30

[Beta 3](https://github.com/Cedarflake/Cedarflake-Ame/releases/tag/v0.1.0-beta.3) was published by
[release run 46358689516](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46358689516)
from tag and workflow source `8b9fec9f434f8fcba7e1f7190c9f559959f26118`, with application version
`0.1.0-beta.3+6`. Both architectures retain the qualified Flutter SDK `06f1c243`.

Both native builds, runtime checks, all Daily components, five synthetic workloads, package
validation, publication and downloaded-release checks passed. ARM64 MSIX installation, activation
and uninstall also passed. The public prerelease contains eight uploaded assets: MSI, portable ZIP,
update package and update metadata for each architecture. Its body matches the tagged release notes.
MSI maps to `0.1.6`; Store package preparation maps the same application build to `1.1.6.0`.
The [Store acceptance record](store-msix.md) owns subsequent MSIX submission and signing status.

## Beta 4 release qualification — 2026-12-02

[Beta 4](https://github.com/Cedarflake/Cedarflake-Ame/releases/tag/v0.1.0-beta.4) was published by
[release run 46779202859](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46779202859)
from tagged source `9a7abc873857e780dc28bcc8fe646e89ff7b5895`, using workflow tooling
`c462663c36e3f015065167c0c4e6fe4d84469629`. Application `0.1.0-beta.4+7` maps to MSI `0.1.7`
and Store `1.1.7.0`, retaining the qualified Flutter SDK `06f1c243`.

Both native builds, runtime checks, all Daily components, synthetic workloads, packaging and
downloaded-release verification passed. ARM64 installer, update handoff and MSIX lifecycle checks
also passed. The public prerelease contains eight uploaded assets: MSI, portable ZIP, update package
and update metadata for each architecture. The final public body was synchronized with the versioned
notes at `8ab0c701`, including Chinese headings, download guidance and the Beta 3 comparison link.
The [Store acceptance record](store-msix.md) owns MSIX submission and publication status.

## Beta 5 release qualification — 2026-12-04

[Beta 5](https://github.com/Cedarflake/Cedarflake-Ame/releases/tag/v0.1.0-beta.5) was published by
[release run 47252729551](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/47252729551)
from source and workflow commit `45c483efc4ee022b266c493926491115445166dc`.
Application `0.1.0-beta.5+8` maps to MSI `0.1.8` and Store `1.1.8.0`;
the qualified Flutter SDK remains `06f1c243`.

[Quality / CI run 47252715051](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/47252715051)
and the release workflow passed without retries. Both native builds, all Daily components,
runtime and synthetic-workload checks, packaging, and published-download verification passed.
ARM64 installation, update handoff and MSIX lifecycle checks also passed.

The public prerelease contains eight assets. Its body matches
[the versioned notes](../releases/v0.1.0-beta.5.md) at the source commit after line-ending
normalization. GitHub reports each attachment as uploaded with the SHA-256 below; the published
verification jobs independently downloaded and admitted the corresponding packages.
The [Store submission record](store-msix.md#beta-5-store-submission--2026-12-04) owns the
separate CI submission of both architectures and the localized release notes.

| Published asset | SHA-256 |
| --- | --- |
| `ame-update-windows-arm64.json` | `75919cc2457179d5694e4408cac7be9b2d43749ba31d5c68332531dbc61473cd` |
| `ame-update-windows-x64.json` | `aeebea8602dd5a02201dae5e6f984dece4b845a29b66039587a23ce80b3a17a6` |
| `Cedarflake-Ame-v0.1.0-beta.5-windows-arm64-portable.zip` | `8a9e58c891e2227e7e7a55f1f8e72babb5c512e47483a6cf0f63c17ee3908794` |
| `Cedarflake-Ame-v0.1.0-beta.5-windows-arm64.msi` | `f991fe364200ca160d7fd7702a3496348dabfa3a169ffad00343645b0f5ac5d1` |
| `Cedarflake-Ame-v0.1.0-beta.5-windows-x64-portable.zip` | `59078c5c6d1bad1a1cf09bc6a6b5162bcee587978eeffeb586b288d458d8f1e1` |
| `Cedarflake-Ame-v0.1.0-beta.5-windows-x64.msi` | `8983c6c71805d81936f9feee7707662174e19ad1cdf7d1c2adf06a791cb53816` |
| `CedarflakeAme-0.1.0-beta.5-arm64-full.nupkg` | `0f10d7bc8347616fd8875916672896b68f1127fea8f47dc0e76278071b5ff037` |
| `CedarflakeAme-0.1.0-beta.5-full.nupkg` | `1d372b8c9bd3724fbc1fe8057d804670ae58146e35db4be6235aa68923f9f801` |

## Beta 6 release qualification — 2026-12-16

[Beta 6](https://github.com/Cedarflake/Cedarflake-Ame/releases/tag/v0.1.0-beta.6) was published by
[release run 49575839679](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/49575839679)
from `08748db79df9323a8c057a5fdc127206f603c687` for both the tag and the workflow.
Application `0.1.0-beta.6+9` maps to MSI `0.1.9` and Store `1.1.9.0`. The published body matches
the [versioned notes](../releases/v0.1.0-beta.6.md) after line-ending normalization.

The release gate passed the runtime, Daily and synthetic checks. The first Windows scan job
exceeded its 900-second build deadline before the test started. On a fresh runner the unchanged
job built in 884 seconds and ran in 74 seconds. ARM64 installation, update handoff and MSIX
verification passed. Download verification covered all eight assets.
The [Store submission](store-msix.md#beta-6-store-submission--2026-12-16) lists both MSIX packages.

The separate [push workflow](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/49575719747)
failed because the accessibility job exceeded its 900-second deadline. Its final build took
865 seconds and both accessibility probes reported success. The release workflow's accessibility
job passed on the same commit with a 739-second build.

| Published asset | SHA-256 |
| --- | --- |
| `ame-update-windows-arm64.json` | `c6d3779c090d444d49f3dc90d5ccadb577befd387b345f05ab5932a83046100b` |
| `ame-update-windows-x64.json` | `b2edd0d81dcabd8285ff8be654d7a9a434c51a6706b5a93e8bff9af40f43e793` |
| `Cedarflake-Ame-v0.1.0-beta.6-windows-arm64-portable.zip` | `fd3c9887e77d06ed470191e7980b1f555ce7e21de94bbd99f33f90f22c5b77f0` |
| `Cedarflake-Ame-v0.1.0-beta.6-windows-arm64.msi` | `6cb4bc4b4434059bfdc9f447fe43ace411d50341b0edd90c919ebe8ecbafe7f8` |
| `Cedarflake-Ame-v0.1.0-beta.6-windows-x64-portable.zip` | `93c51519c7b8581967cacf8dd87028a16ccb97af1194c3ca63ff6e72be7618d6` |
| `Cedarflake-Ame-v0.1.0-beta.6-windows-x64.msi` | `702905d6c3f25847eaf4b86ab109cfd1788487489b57d2a1fe2c344739e35a17` |
| `CedarflakeAme-0.1.0-beta.6-arm64-full.nupkg` | `402655ad4d2365144d85e52e1520a65b2b43dec46256210ae4debffefa19da07` |
| `CedarflakeAme-0.1.0-beta.6-full.nupkg` | `7a5038db1d3cb2cf25df39707ec8b0e99070c3c7cdbface02d7459d49b7c10c7` |

## Beta 8 release qualification — 2026-12-20

[Windows run 50607143758](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/50607143758)
published [Beta 8](https://github.com/Cedarflake/Cedarflake-Ame/releases/tag/v0.1.0-beta.8)
from `339c6f313a8e9cf9d13dc5cd346e4c4c1a6da8f7`. The release body matches the
[versioned notes](../releases/v0.1.0-beta.8.md) after line-ending normalization.
The runtime, regression and synthetic checks passed. Both architectures passed published
download verification. The same run produced the [Store packages](store-msix.md#beta-8-store-submission--2026-12-20).

| Published asset | SHA-256 |
| --- | --- |
| `ame-update-windows-arm64.json` | `88b450ed55102abd840c9817c6905fc61cbb5ccd065eef4fca1fdfcc4005dbf6` |
| `ame-update-windows-x64.json` | `0f31c0b8c7e8e78bcba0ca73f8b6fa4b0173d629795820715e446f6645d4fd69` |
| `Cedarflake-Ame-v0.1.0-beta.8-windows-arm64-portable.zip` | `53e4f9c56c6bc4255577619f29f81c99cd04003ede67cb168543d306f1b6293d` |
| `Cedarflake-Ame-v0.1.0-beta.8-windows-arm64.msi` | `ae3dc5c81e64ff22bf873fef368a3a58b7061180e4e9ad8e8e06d8c23362d51e` |
| `Cedarflake-Ame-v0.1.0-beta.8-windows-x64-portable.zip` | `e838e0cff3d201061d70640f43f81cd0008c9bf226fd8286369e87bf57f222f5` |
| `Cedarflake-Ame-v0.1.0-beta.8-windows-x64.msi` | `d243d072b07e6ff77650c82cf2f8485a96f9228e6b2b054024b5ff2dd832a137` |
| `CedarflakeAme-0.1.0-beta.8-arm64-full.nupkg` | `f4fe8794674ab68f9c067bf5860eef05bb515c7460de8145be5306383e4a2472` |
| `CedarflakeAme-0.1.0-beta.8-full.nupkg` | `1b2b7a0cf97d753db3e9d5b426db43d489275c69087671a8518df9a5e2230cfe` |

## Beta 9 release qualification — 2026-12-26

[Windows run 51912434443](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/51912434443)
published [Beta 9](https://github.com/Cedarflake/Cedarflake-Ame/releases/tag/v0.1.0-beta.9)
from `56f506d4651b192ca068c4478871dd0822792eb8` with Flutter 3.50.3. The release body matches
the [versioned notes](../releases/v0.1.0-beta.9.md) after line-ending normalization.
Both architectures passed runtime, packaging and published download checks. The regression
and synthetic workloads passed. Each published update manifest identifies build 12 and
matches the sizes and SHA-256 digests of its MSI and portable update package. The same run
produced the [Store packages](store-msix.md#beta-9-store-submission--2026-12-26).

| Published asset | SHA-256 |
| --- | --- |
| `ame-update-windows-arm64.json` | `860c8ffbc6ace52fa72a3fd9978a13be71f6b42c4020ac7d4aa4913dae2e7ec5` |
| `ame-update-windows-x64.json` | `1f9eebd54cd75003b9b67a0c1ce4f23abc3f3325da8c65d30be8e6a987912667` |
| `Cedarflake-Ame-v0.1.0-beta.9-windows-arm64-portable.zip` | `2a8adffb72daa698f8ef1b2ee2a46987ef6f8e476530924d1c705874db7d4418` |
| `Cedarflake-Ame-v0.1.0-beta.9-windows-arm64.msi` | `3045c178c9df557596a5d811b083f7225003660ec51e28594631bc62a6363820` |
| `Cedarflake-Ame-v0.1.0-beta.9-windows-x64-portable.zip` | `95a8afc59f990adbab0bd90d5ec69b937ccde5b4cd00820fd7902504c5a3dc6c` |
| `Cedarflake-Ame-v0.1.0-beta.9-windows-x64.msi` | `2e6aedc601b703267bc1d0a31a40a84c2535025ddccaf98c7e6e25efd7c3afa4` |
| `CedarflakeAme-0.1.0-beta.9-arm64-full.nupkg` | `cd0a59e0205a678fecdb75c8c5cd7ddf517609eb7ec5da52278a859be1ae36df` |
| `CedarflakeAme-0.1.0-beta.9-full.nupkg` | `9c6f1e616603f94b3bbcfe746cb22ab5b579c280c4443422a7b8d4f26e6d6043` |

## Beta 10 release qualification — 2026-12-28

[Windows run 52258911753](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/52258911753)
published [Beta 10](https://github.com/Cedarflake/Cedarflake-Ame/releases/tag/v0.1.0-beta.10)
from `e77c719841a96dfc5c7fa1f97f9a8c216c79cee0` with Flutter 3.50.3. The release body matches
the [versioned notes](../releases/v0.1.0-beta.10.md) after line-ending normalization.
The regression suite, synthetic workloads and both native runtime checks passed. The workflow
downloaded and verified the published x64 and ARM64 packages. Both update manifests identify
build 13 and match the sizes and SHA-256 digests of the corresponding MSI and portable update
package. The same run produced the [Store packages](store-msix.md#beta-10-store-submission--2026-12-28).

| Published asset | SHA-256 |
| --- | --- |
| `ame-update-windows-arm64.json` | `43258a463a9daf33f6d269a8e8652040e0de99c3e8a8d1f53f40ae5c5da554a6` |
| `ame-update-windows-x64.json` | `10006217cc57f3f570a1257a13d9b0f958e1663288f84a39277809e7f5868f78` |
| `Cedarflake-Ame-v0.1.0-beta.10-windows-arm64-portable.zip` | `43dae088ff56c5caf99a268136a6100677fc1ff2447d218076a0de65d140df9b` |
| `Cedarflake-Ame-v0.1.0-beta.10-windows-arm64.msi` | `77e2fbf4acbf333d2d24d22777c82ffab99c8241e23cd148d72ad172f8814bce` |
| `Cedarflake-Ame-v0.1.0-beta.10-windows-x64-portable.zip` | `6e4477ae8140c57c17d10266db3488ba15d72291e7e407245639f9954069672e` |
| `Cedarflake-Ame-v0.1.0-beta.10-windows-x64.msi` | `33f3842f79eac1a6648f57f22993987756859745783818ce34aa1dc094825683` |
| `CedarflakeAme-0.1.0-beta.10-arm64-full.nupkg` | `050c49434b1439faa37b1715079dfc3a23ec618d3f6728d94f9bc23c43dfd53b` |
| `CedarflakeAme-0.1.0-beta.10-full.nupkg` | `74297eb28631a4530ddef88b7d0d8bbadd139aa64eca01865a6adf44edf2cf3a` |

## Beta 11 release qualification — 2026-12-29

[Windows run 52348812799](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/52348812799)
published [Beta 11](https://github.com/Cedarflake/Cedarflake-Ame/releases/tag/v0.1.0-beta.11)
from `0867cc1cf340684cb3021edf6147b0fa8baa6174` with Flutter 3.50.3. The published body matches
the [release notes](../releases/v0.1.0-beta.11.md) after line-ending normalization.

The regression suite, synthetic workloads and x64 and ARM64 runtime checks passed. The workflow
verified both sets of published packages. Each update manifest identifies build 14 and matches
the sizes and SHA-256 digests of its MSI and portable update package. The
[Store receipt](store-msix.md#beta-11-store-submission--2026-12-29) covers both MSIX files.

| Published asset | SHA-256 |
| --- | --- |
| `ame-update-windows-arm64.json` | `7a1f4ab959a83ef83a182e2d90ffcd63a2bad610fa43ee545a63911f80f3a765` |
| `ame-update-windows-x64.json` | `861549c1cf023b408e6dccfd67486cd8956f0f5195361601edc87f405b21a2de` |
| `Cedarflake-Ame-v0.1.0-beta.11-windows-arm64-portable.zip` | `b09987663aefc9b97d29e8a84b1d06eb757e156f1624279f903e764ca279f989` |
| `Cedarflake-Ame-v0.1.0-beta.11-windows-arm64.msi` | `7d76c1bde198bcff9cfe97ae1cd498d7310b0556241535dbd4b5afd07b16690d` |
| `Cedarflake-Ame-v0.1.0-beta.11-windows-x64-portable.zip` | `9f51dbc395f668f6dc3329b60d21e1dff01b791b4096ef82eb18a764317a1c42` |
| `Cedarflake-Ame-v0.1.0-beta.11-windows-x64.msi` | `9d498f719936adf10afed0f7ece080cc77b90ed2427e8b73d812db03631aaf21` |
| `CedarflakeAme-0.1.0-beta.11-arm64-full.nupkg` | `be7a1447b14d46d961934e1b2c519525ac38adf39ece352a1b6617227b43d0d1` |
| `CedarflakeAme-0.1.0-beta.11-full.nupkg` | `4ccd26c0a47a8ba5cfc4d6ae4746f68841ccd727c973165f9550ccad79c52c78` |

## ARM64 release qualification — 2026-11-29

The ARM64 distribution change retains immutable Beta 1 source
`54c213944be7a4ba0fc57142494791e2ca9203aa` and the complete Flutter SDK recorded above.
Native candidate construction, package assembly and package lifecycle checks run on
`windows-11-arm`. Feature-branch qualification is build-only and cannot publish assets.

Focused checks passed for architecture-specific update manifests, candidate admission,
publication contracts and the publication transaction's x64 and ARM64 cases. Existing runtime,
model, vocabulary, portable-archive and broker guardrail fixtures passed. Changed PowerShell
scripts parsed successfully and pinned actionlint accepted the workflows. These checks cover
the packaging contracts; native package qualification is recorded separately below.

Initial native attempts exposed three build-host issues before runtime checks: shallow Flutter
history reported an unknown framework version; a nested source checkout exceeded the Windows
linker's path limit; and a compiler-only Rust override mixed toolchains. The native job now checks
out full SDK history, builds the unchanged application at the workspace root and binds Cargokit's
`stable` alias to the complete pinned Rust 1.97.1 toolchain in job-private storage. A local rustup
probe verified Cargo, rustc and target discovery through that alias.

[Native qualification run 46197243796](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46197243796)
uses tooling `fe6b498b38d28beb1930a40565095c12597b6010`. Native candidate construction passed:
63 Release files were admitted as `windows-arm64`, the first Release window appeared in 1,288 ms
and closed normally, and both runner-accent and packaged-release-bridge catalog tests passed.
Candidate artifact `15284976872` contains 49,419,503 bytes with archive SHA-256
`3cedfa56924d9ccbd012a511a967dd68a384f627eb4bb716fae472f749dedc3c`.
Packaging stopped before its runtime tests because the updater build passed MSVC's `/utf-8`
option to ring's ARM64 clang assembler through `CFLAGS`. Tooling `e5c6e94d` confines that option
to the MSVC `CL` environment instead and restores the previous value afterward. A local MSVC
probe passed with a UTF-8 compile-time string assertion; the pinned updater's native transaction
and portability checks remain the integration proof.

[Follow-up run 46199646247](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46199646247)
passed native candidate verification, all three updater transaction cases and the portable-engine
fixtures. The ARM64 MSI passed 107 native installer cases, the valid package plus 47 rejecting
database cases in each language projection, and 16 checkbox transitions. Actual installation,
repair of a removed file, service removal and update-handoff checks passed on the native client.
MSIX assembly also succeeded; its lifecycle probe stopped at receipt validation before installation
because the scratch helper's local receipt shadowed the package receipt. The probe now uses a
distinct package-receipt binding, verified locally through the real scratch callback and existing
MSIX archive without creating a certificate or installing a package.

[Packaging qualification run 46204738278](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46204738278)
passed at tooling `4c35a9b993760b645979034afebdf212fb409401`. It reused candidate `15285439956`
from the successful native job in run `46199646247`, after checking its digest, producing attempt,
source and unchanged native inputs. Current packaging revalidated every candidate file and passed
the portable, MSI and update-handoff checks above. The ARM64 MSIX installed, opened its native
window with the expected package family, closed normally and uninstalled; its unsigned upload
package remained unchanged. The package job completed in 21 minutes 47 seconds.

The retained package receipt binds portable ZIP SHA-256
`5048b9a80a0b1bc8b189e16e76d222dc0f4077022ffeccc87b01bcdc291e880e`, MSI SHA-256
`4074e0f2b292e2b49c8fdc421ef7afcbed6d8b90576a961a07f10c452f64d067` and update-manifest SHA-256
`fe40e746ee3c8c8a5adcba3caf87af111f1f847df0a539f618c47c0165b40d4a` to the immutable Beta 1 source.
This run was build-only; no ARM64 assets have been added to the published release.
The pinned download action emitted the upstream
[`DEP0005` ZIP-extraction warning](https://github.com/actions/toolkit/issues/2003).
Artifact SHA-256 verification and native lifecycle checks succeeded; the warning remains visible
in the hosted log and is outside the application and installer compilation results.

Production workflow sizes are 387 lines (candidate), 135 (native build), 360 (package),
301 (publication) and 190 (published verification). Candidate staging, candidate verification,
update metadata and downloaded-package admission contain 50, 165, 101 and 69 production lines;
updater construction contains 122 lines. Native candidate reuse admission and preparation contain
79 and 50 production lines, with 117 dedicated boundary-test lines. Its positive prior-run API
check, incompatible-input cases and changed-artifact rejection passed.
The dedicated update metadata, publication transaction and publication contract suites contain
82, 253 and 121 lines. These owners have no inline tests.

ARM64 MSIX provenance and Store-specific verification belong to
[Store acceptance](store-msix.md#arm64-store-distribution--2026-11-29).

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

## Stable Flutter 3.50.3

Windows x64 used the [complete stable SDK](../architecture/0001-flutter-rust-desktop-stack.md#windows-sdk-and-renderer)
with Dart 3.14.3. The Debug runner's `flutter_windows.dll` matched the SDK artifact byte for byte.
The existing Skia choice and Windows image I/O scheduling stayed in place.

- The original 33-frame GIF reproducer ran for 190.397 seconds. Its frame counter reached 4,400,
  the process exited normally and the GIF hash stayed unchanged. No EGL or native fault was logged.
  The [3.50.0 comparison](#windows-graphics-patch-validation--2026-11-28) failed within 20 seconds.
- The offline Windows Sandbox viewer opened all five fixtures, including the reported PNG. It
  toggled the filmstrip and exercised maximize, restore, resize and minimize. Ten center-frame
  samples were distinct both before and after the window transitions. The process exited with
  code 0, no graphics fault and matching source hashes.
- Three window lifecycle cases and two real-engine retirement cases passed, including explicit
  destruction and scope exit.
- Two file-open requests to the Debug application entry point reused one process and one HWND.
  The displayed pixels changed to the second PNG, and Left returned to the first. Both file
  hashes matched and both invocations exited successfully.

These checks cover local Windows x64. Hosted builds and ARM64 use the release gates.
