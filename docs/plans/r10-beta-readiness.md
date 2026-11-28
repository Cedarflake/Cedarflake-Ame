# R10 large-library maturity and Beta readiness

Status: scoped execution plan. The [roadmap](../roadmap.md#r10--beta-readiness) owns activation,
slice status and the release decision. The
[product scope](../product/organization-workflows.md#r10---large-library-maturity-and-release-readiness)
owns R10's boundaries. The proposed first Beta is `v0.1.0-beta.1` on Windows 11 x64.

## Outcome and retained foundation

Make the delivered catalog, discovery and organization workflows suitable for sustained Beta use.
Prioritize observed responsiveness, bounded resource use, recovery and upgrading an existing library.
Preserve the current Material surfaces, SigLIP 2 integration and Windows file-operation policies.

File operations, album/year movement, MSI/ZIP packaging and analysis-worker admission are delivered.
R10-01 through R10-04 are complete; reuse their evidence and focus new work on the candidate's affected
boundaries. The [supported prerelease baseline](../architecture/0002-rust-owned-catalog-and-media-boundaries.md#supported-prerelease-baseline)
owns database compatibility after retirement of the earlier Alpha migrations.

Start from current source and the owning evidence below. Historical pending CI and superseded
failures are not new blockers without a current failure or missing affected verification.

| Area | Existing owner | Candidate coverage |
| --- | --- | --- |
| Gallery, smart albums and review navigation | [R10 responsiveness](../acceptance/r10-responsiveness.md), [ADR 0014](../architecture/0014-query-wide-gallery-layout-manifest.md) | Release input-to-usable-content latency, continuous held dragging and resource stability during background publication |
| Semantic discovery and workers | [R10 resources](../acceptance/r10-resource-recovery.md), [ADR 0041](../architecture/0041-resource-aware-analysis-scheduling.md) | Completed-index query costs and pressure/recovery behavior |
| Synchronization and storage | [Current performance procedures](../acceptance/quality/performance-and-real-library.md), [ADR 0005](../architecture/0005-storage-governance-and-budget.md) | Target-scale catch-up, authoritative recovery, combined-root use and cache enforcement |
| Installation and upgrades | [ADR 0027](../architecture/0027-windows-installer-lifecycle.md), [Release evidence](../acceptance/unsigned-windows-release.md) | Supported-baseline data retention and recovery after interrupted package replacement |
| Diagnosis and version display | [Diagnostics evidence](../acceptance/r10-diagnostics.md) | Usable local export and consistent build identity across About, licenses and packages |

## Execution slices

### R10-01 — Responsiveness and release baseline

Use the retained `local-primary` library and existing compatible analysis data. Compare the same
queries and workload before and after each optimization; record process-cold and warm results
separately. Release establishes startup and query latency; Profile establishes frame timing.

Cover startup, primary/secondary sidebar switches, albums and smart categories, exact/similar/ignored
views, organization entry/resume/exit, semantic search, viewer opening/closing and filmstrip paging.
Measure from input to usable content, retaining query/bridge/layout timings only to locate the cost.
Include classification and synchronization publishing while the user navigates.

Working targets for the project workstation are a usable retained gallery within five seconds of a
fresh process and warm navigation P95 within one second. Measure at least five fresh launches and
20 warm switches per affected path. Separate model cold initialization, first import and unavailable
sources; they must preserve usable controls and truthful feedback. Record a required target change
in the roadmap before treating a slower result as accepted.

Exercise both layouts with a continuous multi-second timeline hold, distant movement and reversal.
The viewport must follow before release, preserve dates and anchors, and never let an old request
restore an earlier position. Use ADR 0014's frame/resize criteria; fix measured owning costs without
adding navigation waits, whole-library invalidation or another scroll authority.

Exit evidence: the before/after interaction table, affected regressions and observed desktop paths.
Reuse the accepted viewer/selection behavior unless an affected change requires another check.

### R10-02 — Resources, interruption and sustained use

Run one bounded 60-minute mixed browsing/search/analysis session. Record the client and worker
memory separately, GPU allocation where available, retained image/detail counts, cache growth,
cancellation and shutdown. Repeated navigation must settle into a bounded resource range; extend
the run only when a concrete leak or unresolved trend needs more observation.

Complete or reuse a compatible target-library semantic index once, then measure warm queries and
restart reuse. Exercise the existing GPU/CPU serial fallback and memory-pressure thresholds without
starting a separate constrained-device optimization project. Verify preview eviction, cleanup and
model/feature storage separately from durable decisions and file-operation history.

Reuse current ADR 0024 reliability entrypoints for cold/warm scanning, closed-app catch-up,
authoritative recovery and combined `local-primary`/`cloud-primary` reads. Bind available roots through
the ignored local-context mapping and existing read-only safeguards. Record unavailable roots as
an evidence gap; do not substitute the retired direct-USN harness or hydrate cloud placeholders.
Use disposable Sandbox files for mutation, locked-file, missing-root and interruption scenarios.
R2c-M applies the separate startup and cached-read targets through its
[timing boundary](../acceptance/quality/performance-and-real-library.md#startup-and-cached-read-targets).

Reuse targeted worker, catalog, migration and R8/R9 recovery cases. Verify restarting after a worker
failure or interrupted application retains completed work and exposes actionable unfinished work.
Keep the accepted Windows recycle race and recurrence-only pause observation at their existing scope.

Measure 79,000-, 250,000- and 1,000,000-item compact manifests with the existing benchmark. Implement
hierarchical storage or a layout isolate only if ADR 0014's measured replacement conditions trigger.

Exit evidence: bounded resource results, target-scale recovery timings and successful restart of the
affected workflows. Existing fixture budgets apply to their own processes, not to total model memory.

### R10-03 — Upgrade and compatibility

In disposable Windows Sandbox, use successive package versions on the supported database baseline.
Populate representative catalog, favorite, album, representative/retained-image, organization and
file-operation records, then upgrade to the candidate. Check repair, uninstall and portable
replacement, including model/runtime discovery and the installed broker.

Interrupt package replacement at its controlled boundaries and verify recovery of the preceding
installation with current-format data intact. Verify rejection of unsupported database versions
under ADR 0002. Retired Alpha migration paths and their backup receipts are outside the supported
baseline; future schema changes retain the repository's migration and data-preservation rules.

Use the shared default directories under the
[Store storage contract](../architecture/0045-microsoft-store-distribution.md), retaining custom
storage selection. Earlier default directories remain untouched and are not automatically imported.

Make About, licenses, diagnostics, executable metadata, package receipts and release notes obtain
their version from the same build identity. The Flutter build number must increase across Alpha to
Beta so the existing MSI version mapping remains monotonic.

The first Beta retains documented MSI upgrades and portable-package replacement. The subsequently
accepted [application updater](../architecture/0043-application-update-coordination.md) supplies in-app download and explicit restart;
manual upgrade remains the recovery route.

Exit evidence: preserved representative records, working installed/portable clients, recovery results
and consistent version reporting. Reuse unchanged installer guardrails instead of recreating them.

### R10-04 — Diagnostics and recovery

Add one diagnostics-export action to the existing Settings/About surface and retain diagnosis when
startup fails. Define a narrow application export contract and platform adapter before connecting UI.
The export should include build/OS/Flutter engine identity, CPU and memory, graphics adapters and
drivers, display scaling, selected analysis runtime, storage/schema versions,
bounded task/error summaries and recent relevant logs, with native error-code namespaces intact.

Default exports omit images, catalog contents and credentials, and replace personal paths/account
names with logical labels. Bound log bytes and collection time. The user chooses a local destination;
the result uses existing feedback and folder-opening controls. The accepted format is a local ZIP
with a readable summary and structured JSON under [ADR 0044](../architecture/0044-local-diagnostic-export.md).
Preview the affected surface during this slice, without adding a task center or redesigning Settings.

Exit evidence: an exported bundle that explains a representative failure, no unintended personal
content, and a working destination/retry path.

### R10-05 — Beta candidate and publication

Verify the Windows GIF repair with one complete matching Flutter SDK before selecting the candidate.
The [historical reproduction](https://github.com/Cedarflake/Cedarflake-Ame/blob/140f1ed95eef4a8f914ff9258fe1e61798e87ac7/docs/acceptance/material-ui-migration.md#windows-gif-playback-regression-2026-11-22)
defines the affected path: sustained playback of the reproducing GIF, consecutive filmstrip
selections among GIFs and static images, viewer close/reopen and normal shutdown. Retain the
production renderer/thread policy and enabled overlay, inspect native exceptions and EGL
context-loss output, preserve source hashes, and run the affected lifecycle/image-I/O checks.
Report local x64 playback and ARM64 build coverage separately. Use the complete SDK throughout;
do not combine engine, Dart or runtime artifacts from different revisions. Use the complete SDK at
`06f1c24345a29b26fc388ca8072f2b03a36a4d82`, selected after the local graphics comparison.
The candidate's remaining hosted and packaging gates qualify this toolchain for release.

Select one candidate after the preceding slices close. Run applicable full regression, native Windows
integration, synthetic workloads and the existing release-candidate build once for that revision.
Investigate failures at their owner; do not reduce checks to obtain a release or restart all work
after an unrelated notes/publisher repair.

The selected `v0.1.0-beta.1` tag remains immutable while the synthetic CI owner is repaired on
`codex/ci-synthetic-build`: compile its five workloads once, bind the artifact to source and tooling,
then execute cases independently with their existing assertions and resource limits. Qualify the
new workflow before resuming release construction; retain completed application acceptance.

Prepare `docs/releases/v0.1.0-beta.1.md` with changes since Alpha 3, including R9 and viewer copying,
upgrade instructions and remaining accepted limits. Publish an unsigned GitHub prerelease with both
MSI and portable ZIP from one verified candidate. Retain the current model payload differences,
checksums, immutable tag/package checks and [artifact reuse](../architecture/0015-windows-release-distribution.md) workflow.
Verify downloaded packages and the release body before recording publication.

Bind the selected source and version to one immutable tag, with notes and trusted release tooling
on `main` before dispatch. The fresh unsigned `release_candidate_windows.yml` path owns candidate
gates, packaging and automatic publication; `validate_only` does not build or qualify a candidate.
Verify the downloaded MSI, ZIP, full portable update package and update metadata with the existing
published verifier, then record final asset identities and the release-body comparison in
[release acceptance](../acceptance/unsigned-windows-release.md).

Generate the Store MSIX upload package with the Beta release from the admitted release payload under
the [Store distribution plan](store-msix.md). Store submission and later attachment of the matching
Store-signed package retain their separate publication authority.

## Working order and exit decision

Start with R10-01's baseline, then R10-02's bounded resources/recovery, R10-03's upgrade path and
R10-04's diagnostics. Finish R10-05 after each owning result is available. Commit independently
reversible repairs with their focused evidence; use an implementation branch when R10 is activated.
This planning change does not start those workloads or publish the Beta.

The roadmap may declare first-Beta readiness when normal workflows meet the agreed responsiveness
targets, no known blocking correctness/data-loss failure remains, resource/recovery and upgrade
evidence is complete, diagnostics are usable, and the exact candidate's applicable gates pass.
Record accepted nonblocking limitations in its release notes rather than relabeling them as fixed.

Code signing, new locales, official Expressive migration and the previously deferred constrained-device
work do not block the first Beta. Locale infrastructure remains conditional on stable copy and an
explicit locale decision. Million-item architecture changes remain measurement-triggered.
Do not expand ordinary PR CI with the long session or real-library workload; retain scoped development
checks and run the maturity/release workloads through their existing acceptance and release owners.
