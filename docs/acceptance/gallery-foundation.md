# Gallery foundation acceptance and regression boundaries

Status: active preview and geometry regression requirements.

This contract owns preview/geometry checks and the retained interaction comparison. The
[roadmap](../roadmap.md) owns stage status;
[ADR 0005](../architecture/0005-storage-governance-and-budget.md) and
[ADR 0014](../architecture/0014-query-wide-gallery-layout-manifest.md) own storage and layout decisions.
No new retained-library run is authorized by these historical results.

## Organize navigation

In the Windows x64 Sandbox, Organize opened file history and its own [quality results](semantic-retrieval-quality.md#photo-quality).
The scope menu switched between a one-photo subfolder and its six-photo parent.
The sidebar stayed in place when switching between review and the group list. A visit to Library restored ordinary browsing and kept
the deferred queue for the return to Organize. Explicit exit returned to the previous group
list. At 1100 × 700 the hamburger collapsed and restored the same sidebar, and entering again
started in Pending. The similar-photo detail still showed the resolution recommendation.
Widget coverage includes changing destinations during entry, switching through Albums and
Settings, and opening album conflicts from a notification.

With controlled records on Windows x64, Organize opened the history page and both the gallery
menu and completion notice opened the tray. Records and reports retained independent scroll
positions. A failed read retried from the same cursor on both surfaces. Jumping back from
the end of 325 records fetched the first range without replaying the intervening ranges.

Returning the last photo in a review queue to Pending removed its card and closed the
viewer in Windows Sandbox. The transition test also repaints the viewer in the frame
that removes its card. The viewer fades out in that case and still zooms back to a
visible card when one is available.

## Album navigation and refresh

A Windows x64 run with controlled reads delayed the People list across a rename. The saved
name remained visible when the older read completed. Retrying a failed Places page opened
the requested page and Back restored the previous one. A manual 2× map zoom survived a
resize. In the controller regression, 13 overlapping inspections used one count query.
A catalog change and clearing results each required a fresh read.

With a controlled settings service on Windows x64, retrying a rejected Smart Album edit or
bulk reset reused the original operation ID. Editing the name in the same dialog sent the
revised name with a new operation ID. Reopening and editing a custom term preserved its
category ID across saves.

## On this day

A Windows x64 Debug run with production sync and an isolated catalog imported three images from
different prior years on the same calendar day. Albums showed all three. Playback advanced to a
different image and stopped on request. Hiding one photo left two memories and all three images
in the library. Settings offered both the reset control and the registered folder.
In Windows Sandbox, clicking the folder icon toggled exclusion. The separate Explorer action
resolved the intended folder with a non-ASCII name. The draft survived both a simulated Shell
failure and a successful retry. Cancel discarded the selection. Saving, reopening and clearing
it worked across two registered folders. The [Material list](https://m3.material.io/components/lists/overview)
uses the installed ListTile shape with Ame's shared selection flip. A separate IconButton keeps
Explorer out of CheckboxListTile's merged selection semantics. Pointer checks showed a rounded
row highlight and a separate state layer for the Explorer button.

The catalog fixture covers February 29, screenshot exclusion, hidden assets, excluded roots and
duplicate projection. The playback check covers non-repeating cycles including composite counts.

## Open a local image from Windows

In the x64 Debug runner on 2026-12-16, a second execution with a PNG path opened the production
viewer over an isolated host. Right Arrow decoded the adjacent JPEG with a space and Japanese
characters in its name. Another execution selected the third image. The check required rendered
pixels, the expected filename and position for each image, and return to the host on Escape.
The Rust fixtures cover the bounded 65-entry directory window, replacement and lease release.

In the offline Windows client, a new activation while the information sheet or model prompt
was visible dismissed the overlay and replaced the file in the original viewer. One Escape
returned to the library. Dismissing the model prompt did not enable background recognition.

On 2026-12-17, separate offline x64 Windows Sandbox sessions installed an MSI fixture using
the production image-association component and a guest-signed MSIX fixture built with the
production manifest. Both used the Debug runner. Windows listed Ame for BMP, GIF, JPEG, JPG,
PNG and WebP. Invoking the Shell handler first for a PNG and then for a JPEG with spaces and
non-ASCII characters in their paths decoded both images in the same process. Source hashes
and existing default choices stayed unchanged. Uninstall removed all six registrations.
This checks association wiring only. ARM64 coverage here is limited to manifest tests.

## Viewer menu component admission

The viewer uses the existing `AmePopupMenuButton` with `AmePopupSubmenuItem` entries.
Flat and cascading menus both use `AmePopupMenuRoute` and `AmePopupMenuPanel`, including the
200 ms `AmeMenuTransition`. Flutter `PopupRoute` owns dismissal and route focus;
native `PopupMenuEntry` controls, focus scopes and traversal own item input.
The root route contains focus without preselecting an item on a pointer-opened menu. Hovering a
group retains focus on that group; keyboard entry focuses its first child. Closing a submenu
restores its parent item, and changing parent items retires the previous branch. Submenus open upward
beside the parent row, aligning their last row with it and staying above the toolbar.
Menus clamp within the viewport and flip sides only when needed.

The `material_ui` 1.14.0 implementation exposes only flat `showMenu` routes. Each additional
route blocks its parent with a modal barrier. The common route hosts all visible levels so
hover can switch groups and Escape can return one level. No menu retains a `MenuAnchor` or
`RawMenuAnchor` portal. The owning decision is in
[ADR 0009](../architecture/0009-accepted-unified-gallery-ui-contract.md).

`library_viewer_menu_actions_test.dart` covers all six action routes in Chinese, English and
Japanese at enlarged text, keyboard navigation without viewer shortcuts, submenu bounds,
incremental dismissal/focus, serialized opening, stale failures and retry.
The existing menu, upward-position, scroll-motion, notification and context-menu cases retain
the flat-menu behavior and action ownership checks.
`windows_shell_open_test.dart` rejects invalid paths, missing files and directories before
opening system UI. Client verification additionally opens the same image in its default
application and invokes the Windows application picker. These shell actions read the original
file; clipboard rotation retains its separate viewer behavior.

## Notification scrolling

On Windows, scrolling 35 notifications by 1,995 logical pixels kept the heading at y=86.
Opening the oldest entry and scrolling its 50-line detail kept the title at y=48 and the close
action at y=630.8. Both body regions accepted wheel input. The regression checks compare positions
before and after scrolling, without requiring a specific coordinate. The menu also kept its heading
visible at 382 × 272 with 200% text in English, Simplified Chinese and Japanese.

The [language workflow](../../test/support/desktop_language_workflow.dart) also ran on Windows
at 100% and 150% text with a selected photo and a retained folder notification. Switching
between Simplified Chinese, English and Japanese preserved selection. In English and Japanese,
the existing notification showed the localized folder title and opened the update dialog
with that folder selected. The preference store returned each new choice.

At 1100 × 700 and 150% text, the selection card and progress indicator exposed the same
localized phase and counts in all three languages. The card showed only the phase before
the total was known. Switching from preparation to saving preserved the counts.

## Preview and geometry regression contract

R2b owns two deliberately separate lifecycles:

- **Aspect-ratio evidence**: media inspection records orientation-corrected width and height with
  compatible source state and engine identity. Restart and preview-cache operations reuse those
  dimensions without decoding the source merely to recover layout. An unknown dimension uses one
  stable documented fallback until a complete newer catalog revision or compatible bounded
  geometry-evidence epoch supplies trustworthy evidence. Preview readiness never upgrades layout
  geometry on its own; first-time dimension recovery is coalesced and identity-checked separately.
- **Preview artifacts**: demand moves a compatible artifact through absent, pending, generating,
  ready, failed, stale, and evictable conditions without turning those conditions into layout state.
  Persistent representation may combine states where safe, but failure evidence, stale-publication
  guards, and recovery behavior remain explicit and testable.

R2b proves these contracts through initial scan, explicit rescan, restart, preview demand, cleanup,
and storage transitions. R2c reuses the same retain-or-invalidate semantics when it adds automatic
source-change detection; it does not create a second dimensions or preview lifecycle.

The preview-artifact lifecycle is complete only when all of the following hold:

1. viewer, visible, movement-direction-near, guard, and idle demand use the documented priority
   order with bounded generation and decode concurrency;
2. publication is atomic and guarded by the exact root, active scan, location, source generation,
   source revision, algorithm version, orientation contract, and requested size bucket. Query
   catalog revision remains a separate presentation guard, so an unrelated catalog write does not
   invalidate an otherwise exact source lease;
3. compatible unchanged files and identity-proven renames or moves reuse artifacts, while content
   edits, same-path replacements, and incompatible algorithm or orientation contracts invalidate
   them without exposing stale pixels as current;
4. the preview index can account for artifact path, byte size, bounded size bucket, file identity,
   source revision, source generation, and coarsened last-use evidence without writing persistent
   state on every scroll tick;
5. capacity uses a high watermark and a lower reclamation target so cleanup does not oscillate at
   the configured limit. Temporary and unreferenced files, obsolete algorithms, incompatible or
   superseded size variants, and then least-recently-used distant artifacts are reclaimed in that
   order;
6. the active viewer item, visible items, directional guard demand, and in-flight atomic publication
   are pinned for the current reclamation pass. Eviction never enters the pointer-to-scroll path;
7. startup reconciles reserved bytes, interrupted temporary files, missing ready files, and
   unreferenced artifacts in bounded work. A missing derived file returns to pending demand rather
   than becoming a permanent gallery failure;
8. manual cleanup and preview-location change expose progress, cancellation, completion, and
   failure honestly, preserve source media and durable dimensions, and leave one recoverable active
   storage configuration after restart;
9. size buckets and reclamation thresholds are selected from display-scale, quality, latency,
   storage, and churn measurements. They are bounded policy, not a per-pixel cache-key expansion;
10. fixed fixtures prove EXIF Orientation 1 through 8, unknown-dimension fallback and settled
    recovery, missing and failed previews, manual cleanup, automatic reclamation, restart recovery,
    and cache-boundary repetition without per-preview geometry churn or source-media mutation.

Within the currently accepted ADR 0005 lifecycle, resource-safety work comes first: artifact
accounting, bounded variants, high/low-watermark reclamation, stale-publication guards, and bounded
startup recovery. User-facing manual cleanup and preview-root transition follow only after that core
is stable. Moving either later workflow out of R2b requires an explicit amendment to ADR 0005; this
roadmap does not silently weaken an accepted architecture decision merely to shorten the stage.

R2b does not require every optional ADR 0014 scale adaptation to be enabled merely to complete a
migration checklist. Its acceptance policy is:

1. freeze the current wheel, time-rail, jump, and resize behavior as the comparison baseline;
2. run resource-bounded Profile and long-session observation against a retained catalog without a
   new real-root import;
3. record retained detail count, process working set, garbage collection, page-publication copy
   time, frame timing, programmatic scroll writers, and flat-manifest cost;
4. separately run a bounded, read-only, source-readable preview workload and record cold and warm
   preview latency, cache-byte growth, bucket demand and reuse, reclamation duration, regeneration,
   and boundary churn. A retained-gallery Profile that rejects source-media materialization and a
   catalog-parity run that leaves every preview pending do not satisfy this evidence;
5. implement and validate ADR 0005's preview lifecycle before enabling target cleanup, reclamation,
   or preview-root transition behavior; the accepted aspect-ratio contract remains fixed;
6. change any remaining performance structure only when it exceeds its recorded budget, one
   variable at a time;
7. compare every change with the frozen baseline and reject a nearby-return, reversal, distant-jump,
   resize, or native-input regression;
8. pass current-authorized real-library parity and Windows Release verification before closing R2b.

Profile, builds, tests, scans, and acceptance runs remain serial on the project workstation. They
reuse the retained catalog where the scenario permits, start with bounded durations, and stop at an
explicit memory or runtime limit. Resource exhaustion is neither product acceptance evidence nor a
reason to hide an unexecuted gate.

The timeline slice is accepted only when focused geometry and widget tests plus a real large-library
interaction run prove that dragging moves the gallery every frame, unloaded ranges materialize
without changing the global position, rapid reversals retain the latest target, no stale window
overwrites the current query, and source media remains untouched. Passing analysis or rendering the
rail without this interaction evidence is insufficient.

## Retained acceptance and interaction baseline

R2b implementation, deterministic preview-lifecycle correctness, retained-catalog interaction
Profile, real-library catalog parity, Daily, Windows Release, and bounded source-readable preview
performance gates are complete. R2b was accepted on 2026-08-13. The former USN-based R2c reached its
recorded implementation and audit state on 2026-08-19, then was reopened on 2026-08-21 after the
target token could not use its primary continuity source and automatic fallback caused excessive
recovery work. The R2b interaction and source-safety contracts and accepted R2c incremental
publication contracts remain regression boundaries rather than migration work to repeat.

The frozen R2b interaction comparison revision is
`6d3f0686a91b85402251fe07fcc1690f268effd5`. It remains historical A/B evidence rather than a moving
current-status pointer. R2c must preserve the frozen native interaction contract, but new R2c
behavior establishes task-specific evidence against the current accepted implementation.

R2b Profile evidence reproduced retained-detail growth and triggered one guarded change. The
accepted controller now uses high and low watermarks with hysteresis rather than aggressive
page-by-page eviction; it did not replace the native scroll, time-rail, jump, or resize paths.

On 2026-08-10 the user reported that the current gallery interaction feels acceptable and directed
the project to avoid speculative or migration-driven performance changes that could create a
negative optimization. Remaining ADR 0014 slices are therefore implementation options behind
measured thresholds and behavior-parity gates, not authorization to rewrite the current scroll hot
path merely to complete the migration sequence. Bounded-memory requirements remain binding, but
their production implementation must preserve or improve the reported interaction baseline.

Every conditional interaction change is evaluated one variable at a time against the frozen
baseline in the same build mode. It is rejected when P95 build or raster time leaves the 60 Hz frame
budget, regresses by more than 10 percent, adds UI-thread stalls above 50 ms, increases nearby-return
or reversal placeholder exposure, adds avoidable catalog requests, delays the time-rail position
line beyond one display frame, or exceeds ADR 0014's two-logical-pixel settled resize drift. Profile
evidence compares Profile with Profile; final hand-feel acceptance uses Windows Release. A rejected
change is rolled back instead of being retained behind compensating debounce or synchronization.

The visible Flutter shell is the production surface and must not be discarded or treated as a
fixture-only prototype. R2c is now limited to freshness state, durable incremental change capture,
bounded catch-up, revision-safe delta publication, and explicit fallback reconciliation. It must not
use synchronization work as a reason to rewrite the accepted gallery, preview cache, classification,
or later analysis workflows.
