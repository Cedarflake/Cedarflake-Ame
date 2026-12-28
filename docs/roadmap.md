# Cedarflake Ame Roadmap

Status: canonical active delivery plan

Last planning update: 2026-12-29

**Feature development is frozen during [stability observation](#stability-observation).**

Ame is a local-first Windows photo library for everyday browsing, intelligent search,
automatic classification, and duplicate cleanup.
Product boundaries belong to the
[workbench contract](product/workbench.md) and [organization workflows](product/organization-workflows.md).

## Delivery sequence

<a id="current-stage-and-acceptance-boundary"></a>

| Stage | Outcome | Status |
| --- | --- | --- |
| R0–R2 | Catalog, browsing and change-driven library updates | Complete; [foundation](acceptance/gallery-foundation.md), [R2c closeout](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/r2c-update-checkpoint.md#r2c-freeze-on-2026-10-16) |
| R3 | Exact duplicates and file locations | Complete; [evidence](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/r3-exact-duplicates.md) |
| <a id="r4-implementation-sequence"></a>R4 | Favorites, albums and organization progress | Complete; [evidence](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/r4-organization.md#r4-merge-verification---2026-10-30) |
| <a id="r5-implementation-sequence"></a>R5 | Metadata, smart albums and initial screening | Complete; [evidence](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/r5-closeout.md) |
| R6 | Similar-image review | Complete; [evidence](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/r6-similar-images.md#r6-closeout) |
| <a id="r7-implementation-sequence"></a>R7 | Structured and semantic search | Complete; [evidence](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/r7-semantic-discovery.md#integrated-verification--2026-11-08) |
| <a id="r8-implementation-sequence"></a>R8 | File operations and recovery | Complete; [evidence](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/r8-file-operations.md#r8-integration--2026-11-11) |
| <a id="r9--album-files-by-year"></a>R9 | Move album files into year-based folders | Complete; [evidence](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/r8-file-operations.md#r9-integration--2026-11-12) |
| R10 | Large-library maturity and first Beta | Complete; [release qualification](acceptance/unsigned-windows-release.md#beta-1-release-qualification--2026-11-29) |

## R10 — Beta readiness

| Slice | Outcome | Status |
| --- | --- | --- |
| R10-01 / R10a | Responsive startup and browsing | Complete; [evidence](acceptance/r10-responsiveness.md) |
| R10-02 / R10b | Bounded resources and interruption recovery | Complete; [evidence](acceptance/r10-resource-recovery.md) |
| R10-03 / R10c | Installation, upgrade and version identity | Complete; [evidence](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/r10-upgrade-compatibility.md) |
| <a id="diagnostics-and-recovery-guidance"></a>R10-04 | Local diagnostics and failure recovery | Complete; [evidence](acceptance/r10-diagnostics.md) |
| R10-05 | Qualify and publish `v0.1.0-beta.1` | Complete; [release qualification](acceptance/unsigned-windows-release.md#beta-1-release-qualification--2026-11-29) |

<a id="beta-candidate-and-publication"></a>

[Beta 1](https://github.com/Cedarflake/Cedarflake-Ame/releases/tag/v0.1.0-beta.1) is published
with MSI, portable ZIP and application-update packages. The selected complete Flutter SDK,
candidate gates and downloaded packages passed their owning checks. The
[release notes](releases/v0.1.0-beta.1.md) describe the delivered functionality and accepted limits.

## Current execution queue

<a id="nightly-maintenance"></a>

### Stability observation

[Beta 10](releases/v0.1.0-beta.10.md) is the starting release. Continue
[nightly maintenance](plans/nightly-maintenance.md) and limit changes to fixes for existing
workflows, data safety, security and reliability, with focused verification. Defer new features,
redesigns, broad refactors and routine dependency upgrades.

Review readiness for a release candidate (RC) after two to four weeks of regular use.
Defer the RC if crashes, data integrity risks, stalled background work or regressions against the
[R10 performance targets](acceptance/quality/performance-and-real-library.md#startup-and-cached-read-targets)
remain unresolved. Lifting the freeze and publishing a release each require an explicit decision.

## Library tools

These workflows remain covered by the R10 large-library budgets during regression checks.

| Order | Scope | Status |
| --- | --- | --- |
| 1 | Open individual images from Windows and browse adjacent files without importing a folder | [Viewer and installed x64 associations verified](acceptance/gallery-foundation.md#open-a-local-image-from-windows) |
| 2 | On this day, with exclusions and slideshow playback | [Desktop verified](acceptance/gallery-foundation.md#on-this-day) |
| 3 · R11 | Directory templates, date filing and batch rename previews | [Desktop and Sandbox verified](acceptance/r8-file-operations.md#r11---templates) |
| 4 | Local text recognition, search, highlighting and copying | [Desktop verified](acceptance/semantic-retrieval-quality.md#image-text-search) |
| 5 | Rule-based albums and saved searches | [Desktop verified](acceptance/semantic-retrieval-quality.md#rule-albums) |
| 6 · R12 | Sharpness, exposure, resolution and explainable similar-image recommendations | [Desktop verified](acceptance/semantic-retrieval-quality.md#photo-quality) |
| 7 · R13 | Capture-time correction, EXIF editing and privacy cleanup | [Desktop and Sandbox verified](acceptance/r8-file-operations.md#r13---metadata-copies) |
| 8 · R14 | Location metadata, local map browsing and place-based organization | [Offline desktop verified](acceptance/semantic-retrieval-quality.md#photo-locations) |
| 9 · R15 | Optional, on-device people albums with user-assigned names | [Offline desktop verified](acceptance/semantic-retrieval-quality.md#people) |

## Microsoft Store distribution

The [Store publication record](acceptance/store-msix.md#beta-10-store-submission--2026-12-28)
confirms x64 and ARM64 availability for the observation baseline. The
[distribution plan](plans/store-msix.md) covers packaging and Store-managed updates.

The remaining [Store-signed Release asset workflow](plans/store-msix.md#store-signed-github-release-asset)
is blocked on a supported unattended download method for hosted CI. The submission API has no
signed-package download endpoint, and WinGet requires Windows user authentication. Revisit
end-to-end verification after the freeze if hosted retrieval becomes available.
Store submission and attaching the signed package remain separately authorized release actions.

## Delivered supporting work

These capabilities are integrated and are not pending work. Their linked records own implementation
details, verification and limitations.

| Capability | Record |
| --- | --- |
| <a id="library-architecture"></a>Independent browsing sessions and background analysis | [Responsiveness](acceptance/r10-responsiveness.md#library-sessions-and-background-work), [recovery](acceptance/r10-resource-recovery.md#library-session-recovery) |
| [Material 3 Expressive controls and group navigation](plans/material-expressive.md) | [Interaction and rendering](acceptance/r10-responsiveness.md#material-3-expressive-controls) |
| Beta 2 folder-relocation recovery and specific blocked-folder notices | [Recovery](acceptance/r10-resource-recovery.md#interrupted-folder-relocation-2026-11-29), [release qualification](acceptance/unsigned-windows-release.md#beta-2-release-qualification--2026-11-29) |
| <a id="arm64-release-distribution"></a>x64 and ARM64 MSI, portable ZIP and update packages | [Beta 2 distribution](acceptance/unsigned-windows-release.md#beta-2-release-qualification--2026-11-29) |
| <a id="msi-localization"></a>MSI installation and maintenance in English, Simplified Chinese and Japanese | [Installer acceptance](acceptance/unsigned-windows-release.md#msi-localization--2026-11-28) |
| Smart-album term editing | [Term editing](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/smart-album-terms.md) |
| <a id="application-updates"></a>Application updates | [Update lifecycle](acceptance/application-updates.md) |
| <a id="desktop-internationalization"></a>Desktop English, Simplified Chinese and Japanese | [Desktop internationalization](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/desktop-internationalization.md) |
| <a id="prerelease-compatibility-cleanup"></a>Retirement of obsolete Alpha migration paths | [Supported baseline](acceptance/prerelease-compatibility.md) |
| <a id="material-desktop-workbench"></a>Material wide-screen workbench | [Workbench](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/material-ui-migration.md) |
| <a id="material-motion-adoption"></a><a id="transition-performance"></a><a id="loading-feedback"></a>Motion, transitions and loading feedback | [Motion](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/material-motion.md) |
| <a id="gallery-group-discovery"></a>Grouped-gallery filters and member actions | [Group discovery](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/r8-file-operations.md#gallery-group-discovery-integration--2026-11-13) |
| <a id="project-organization-after-r5"></a>Feature-module organization O1–O7 | [Handover](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/project-organization-continuity.md#organization-handover--2026-11-04); [dependency contract](architecture/0037-feature-module-dependency-boundaries.md) |

## Deferred work

| Item | Resume condition |
| --- | --- |
| Viewer crash when expanding the thumbnail strip | Original diagnosis deferred; the reported PNG passed the [patched-SDK viewer check](acceptance/unsigned-windows-release.md#windows-graphics-patch-validation--2026-11-28); assess recurrence on the selected release SDK |
| R6 cloud-primary and constrained-client qualification | Retains its separate [R6 closeout scope](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/r6-similar-images.md#r6-closeout) |
| Historical pause timeout | Reopen diagnosis only if it recurs; [retained observation](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/project-organization-continuity.md#pause-timing-diagnosis--2026-11-04) |
| Native Debug termination during R2c recovery | Reopen only upon recurrence; [freeze record](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/r2c-update-checkpoint.md#r2c-freeze-on-2026-10-16) |
| Viewer-return timing during active rehash | Unclassified; reopen if reproduced, retaining the [original observation](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/maintainability-refactor.md) |

### Deferred constrained-device rendering

First-viewer and mode-entry graphics peaks on the constrained cloud-primary client remain deferred.
Resume from the [existing traces](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/r4-organization.md#constrained-device-first-use-rendering---2026-10-30),
preserving accepted controls, motion and full-resolution viewing. Previously rejected warm-up,
reduced-motion and cache approaches need new evidence before another attempt.

## Maintaining this roadmap

Keep milestones, current priorities, real blockers and exit conditions here. Replace obsolete status;
do not append commit histories, CI results, debugging sessions or per-change completion reports.
Detailed steps belong in plans, stable decisions in product/architecture documents and verification
in the [acceptance index](acceptance/README.md). The [documentation standard](development/documentation.md)
owns these boundaries.
