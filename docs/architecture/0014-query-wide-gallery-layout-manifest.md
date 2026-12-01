# ADR 0014: Query-wide gallery layout manifest and unified navigation

- Status: Accepted for validation
- Date: 2026-08-09
- Last amended: 2026-11-08
- Amends: ADR 0010 and ADR 0011

## Context

The production gallery currently places one bounded asset window between estimated leading and
trailing extents. Unloaded ranges use generic square placeholders, and a distant time-rail target
replaces the materialized window only after the interaction settles.

That model protected the catalog and UI from repeated queries while dragging, but real-library
evidence with 79,013 locations exposed a deeper continuity problem:

- normal wheel scrolling can cross the current window before the next window is ready;
- placeholder geometry differs from the final equal-height justified rows;
- preview completion can change row composition and move content already visible to the user;
- a fast time-rail drag can show a regular square grid or an almost empty canvas for an extended
  period, followed by a second jump when real dimensions and previews arrive;
- window resizing can repeatedly recompute layout, request new decode widths, and correct scroll
  position through separate update paths.

These are not independent rendering defects. Layout identity, catalog-detail availability,
thumbnail availability, and navigation are currently coupled too closely. Further wheel-, drag-,
or resize-specific debounce patches would retain the same unstable model.

ADR 0009 remains authoritative for the unified Material 3 gallery and equal-height rows. ADR 0010
remains authoritative for one gallery `ScrollController`, Material `Slider` interaction semantics,
and WinUI-compatible annotations. ADR 0011 remains authoritative for revision-safe bounded keyset
retrieval. This decision replaces only their interim assumption that an estimated virtual extent
plus one replacement asset window is sufficient presentation state.

## Decision drivers

- The same logical image position must survive wheel scrolling, time-rail dragging, time-rail
  clicking, preview publication, incremental catalog updates, and window resizing.
- Geometry must be deterministic before a thumbnail is decoded.
- A cold cache exposes unloaded final-geometry rectangles with the photo card's neutral background,
  while the gallery remains scrollable and the shared loading signal reports progress.
- Full asset records, paths, and decoded media must remain bounded and lazy.
- Catalog requests and preview work must be cancellable or made harmless through revision and
  generation checks.
- Previously unknown dimensions must recover in the current session without requiring a restart,
  while preserving the accepted native-scroll baseline.
- Original media remains read-only and cloud-only placeholders must not be hydrated.

## Decision

### Query-wide compact layout manifest

The Rust application layer owns a revision-bound `GalleryLayoutManifest` for the complete active
query. It is a derived presentation index, not a second catalog and not durable user data.

The manifest contains only the fields needed to establish stable order and geometry:

- query identity and catalog revision;
- global ordinal and stable location identity, plus a separate group entry key in grouped queries;
- orientation-corrected aspect ratio or an explicit unknown-dimension marker;
- date-group identity and the evidence needed by time annotations;
- media and availability flags that affect inclusion or placeholder presentation.

It must not contain absolute paths, full metadata records, preview bytes, decoded images, analysis
results, or presentation widgets. Rust returns the manifest through bounded, revision-checked
chunks. Flutter stores it in compact typed structures rather than one object graph of full asset
records. A configured internal byte budget and synthetic 79,000-, 250,000-, and 1,000,000-item
measurements determine whether a single compact manifest or a hierarchical block representation is
used. Exceeding the budget must degrade to block summaries plus bounded exact blocks, never to
materializing every asset record.

Grouped queries retain compact UTF-8 entry keys separately from source identities, as defined by
[ADR 0033](0033-structured-gallery-filters.md#group-membership-and-continuation). Include their bytes
and offsets in the storage plan. Layout, selection and viewer-origin matching use entry keys when
two groups share a cover; previews continue to share the physical source cache.

The manifest is invalidated by query identity or catalog revision. A newer revision is assembled
separately and published atomically; a partial manifest never replaces the last trustworthy one.

Preview decoding may recover capture metadata that changes the effective chronological key.
Publishing such metadata advances the catalog revision in the same transaction as the guarded
location update. Old time anchors, cursors and manifests then lose authority together. An unchanged
effective time key does not advance the revision merely because preview bytes, dimensions or engine
evidence changed; dimension recovery retains the separate geometry-evidence contract below.

### Deterministic layout snapshot

Initial and replacement gallery queries return their bounded detail window, optional stable-anchor
resolution, timeline and compact layout in one typed `GalleryQuerySnapshot` from one SQLite read
transaction. A time intent resolved against a newer revision uses the same snapshot boundary.
Compact layout rows are encoded in 4096-item blocks inside that transaction; concurrent WAL
publications cannot invalidate the read between blocks. Inline transfer is bounded by a 64 MiB
estimate at 192 bytes per item; larger queries retain the chunk protocol and need separate scale
validation. Flutter validates and publishes the coherent result once. A metadata-only revision
with identical ordered identities, dimensions and date groups reuses the existing row geometry.
Within the inline budget, chronological and name-sorted snapshots select ordered compact rows once
and derive the timeline and encoded layout from that selection. Detail windows use indexed location reads
against the same transaction. A validated catalog session may retain ordered membership for up to
eight folded queries without metadata filters within a combined 64 MiB budget, keyed by the complete typed query,
query identity and catalog revision. Revisions normally retire retained membership. A classification
transaction may preserve ordinary Library, Favorites and Album selections without organization
queues only when the transaction starts at the cache's observed revision and commits a newer one.
The known transaction may publish multiple classification changes atomically; those writes do not
change the retained selections. Missing edges, other writers and
classification-dependent queries invalidate membership; late readers cannot restore older entries.
Every returned page, timeline and cursor uses its current read revision, and old cursors remain stale.
Similarity/group filters and semantic manifests retain their direct read path.
Each reuse reads dimensions and detail windows in the current transaction and rebuilds timeline
geometry sums: preview dimension recovery does not advance the ordering revision. Dense unfiltered
Library selections reconcile dimensions in bounded active-source order; sparse and scoped selections
retain bounded indexed lookups. Counts and selected identities must match the read snapshot. This replaces
transaction-only membership lifetime to avoid repeating unchanged grouping on navigation; it does
not reuse source state, previews or operation authority. Other sort modes and larger scopes retain
their bounded query paths. Remove this derived cache to return to the original read path.

Ordinary paging remains a bounded read without timeline aggregation. Removal refresh uses the
coherent snapshot boundary as well: splitting its page and timeline would temporarily collapse
the global scroll range. Removing a root outside the currently selected root preserves the displayed
projection until replacement; scopes affected by removal immediately exclude its visible assets.

Folder branches own their data revision separately from the gallery invalidation revision. A
scope-matching first folder page may be newer than the gallery. A current cursor yields an explicit
`Append`; an obsolete cursor in the same scope yields a complete first window with `Replace`, all
inside one read transaction. Cross-scope cursors and mixed-revision append results remain errors.

`GalleryLayoutSnapshot` derives all row geometry from one manifest, viewport width, selected layout,
and density setting. It records row membership, item rectangles, cumulative row offsets, date
anchors, and total extent in compact arrays.

- Equal-height justified rows are computed across detail-page boundaries, not independently inside
  each loaded page.
- An unknown aspect ratio uses one documented stable fallback until trustworthy dimensions arrive
  through a newer catalog revision or a compatible bounded geometry-evidence epoch. Preview
  readiness alone never supplies layout dimensions.
- The unloaded slot, failed-preview state, and decoded thumbnail use the exact same item rectangle.
- Publishing or evicting a preview must not change row membership, item bounds, total extent, or the
  user's scroll position.
- A preview decode that recovers valid dimensions for an item whose catalog dimensions were unknown
  may publish separate geometry evidence. Compatible updates are validated against revision, query,
  global ordinal, and stable location identity. The first compatible update after native scrolling
  becomes idle freezes one geometry-evidence epoch: the actual card nearest the viewport center and
  the logical rows visible at that moment. Any evidence inside that frozen range arms a quiet
  boundary, while a bounded maximum delay prevents a continuous stream from postponing publication
  indefinitely. The coalesced evidence creates one replacement layout snapshot. Reflow from that
  replacement cannot widen the same epoch or promote newly exposed rows. Evidence recovered only by
  directional or guard prefetch remains deferred until native scrolling establishes a later visible
  epoch. An explicit timeline interaction invalidates the previous visible epoch before moving the
  viewport; the first usable metrics at the target establish a new center-card epoch, so target
  dimensions do not wait for a synthetic or manual scroll. Updates never reflow one tile per
  completion, and no geometry batch publishes while user scrolling is active.
- Only a query, sort, filter, layout, density, catalog revision, compatible geometry-evidence epoch,
  or viewport-width change may create a new layout snapshot.

Image width and height remain durable catalog columns and are the authoritative source for aspect
ratio after restart; reopening Ame must not decode source media merely to recover tile proportions.
Completed layout snapshots may be retained as rebuildable cache data, but the cache key must include
query identity, catalog revision, sort and filter identity, layout algorithm version, density, and
the exact effective viewport width. A cache miss recomputes from the manifest, and a cached snapshot
may never override newer catalog dimensions.

The existing generic square placeholder slivers are removed after this snapshot owns the complete
visible range. An unloaded item paints the photo card's neutral background and corner radius inside
its final rectangle, without pointer actions or button semantics. The same key and rectangle remain
when details and preview pixels arrive. This presentation amendment on 2026-10-15 replaces the
previous transparent-slot treatment so distant jumps expose their existing geometry immediately.
It adds no estimated squares, shimmer, size transition, or per-item progress indicators. The shared
two-pixel top loading line remains the only progress indicator for a pending visible detail range.
When a time-rail request has already positioned an unchanged query-wide layout, detail completion
preserves that exact position, including its fraction within a row; a changed layout or revision
continues to resolve the semantic anchor.

### Logical viewport anchor

The stable navigation value is a `GalleryViewportAnchor`, not a raw pixel offset. It contains:

- query identity and catalog revision;
- stable location identity of the actual card nearest the anchor point when still present, never
  merely the first item in its row;
- global ordinal as a fallback;
- fractional vertical position inside the target card;
- fractional position inside the viewport.

Pixels are derived from the current layout snapshot. A resize or compatible catalog refresh
re-resolves the same anchor and applies one layout-time correction before the new snapshot is
painted. If the location disappeared, the nearest surviving ordinal becomes the explicit fallback.
The same atomic replacement and anchor correction apply when a bounded geometry-evidence epoch
replaces unknown fallback ratios with trustworthy dimensions.

The first query-wide manifest may finish after the initial detail window and time rail are already
interactive. Ownership transfer from the temporary window layout to the query-wide wall must
migrate the loaded visible logical item into the new scroll position. If that item is no longer in
the active window, the current window start is the fallback. The newly attached scroll position's
default pixel zero is never accepted as navigation intent, so a completed first timeline seek
cannot be pulled back to the top by late manifest publication. The temporary wall and query-wide
wall retain the same `CustomScrollView` element and `ScrollController`; the first query-wide sliver
applies the anchor delta as a layout-time scroll-offset correction before painting. A post-frame
`jumpTo` is not part of the transfer because it would expose an intermediate blank or wrong frame.

### One navigation coordinator

Flutter's `Scrollable` and its attached `ScrollPosition` own native relative movement from wheel,
touchpad, keyboard, accessibility actions, and ballistic activity. Those deltas take effect
immediately through the framework and must not be converted into an asynchronous application intent
queue.

Mouse-wheel signals may retain a short decelerating tail on that same `ScrollPosition`: move most
of each delta immediately, then finish at most 24 logical pixels over 90 ms without increasing the
input's total distance. The pinned Flutter SDK resolves wheel signals through
`ScrollPosition.pointerScroll`; its default implementation applies them immediately, while
`ScrollPhysics` supplies drag/ballistic behavior. The gallery therefore uses a narrow position
subclass and framework `DrivenScrollActivity`, preserving native signal admission, axis modifiers,
notifications, semantics and touchpad pan/zoom handling. Repeated same-direction input keeps its
endpoint only in the current activity; reversal, pointer down, direct navigation, layout correction,
viewer entry and disposal retire that activity. Reduced-motion preferences and non-mouse signals
retain immediate native movement. No extra timer, application queue or canonical position is added.

One `GalleryNavigationCoordinator` owns programmatic position changes and their asynchronous
lifecycle. It accepts three typed intents:

- continuous direct manipulation from the annotated time rail;
- discrete jumps from time annotations, search results, sources, or restored state;
- relayout caused by viewport or presentation-setting changes.

The coordinator observes the logical anchor produced by native scrolling, arbitrates only
programmatic writers proven to conflict, and guards their detail requests with latest-wins
generations. It keeps interaction state separate from data readiness. There is no scrub-only
controller, loaded-window scroll position, or second canonical offset. Rail labels, the primary
line, visible date headings, page prefetch, and restored position all derive from the same logical
anchor and layout snapshot.

During a held rail gesture, one admitted detail read may finish while the newest pending target
replaces earlier pending demand. Pointer movement does not cancel that read. Query replacement,
native user movement and a newer gesture retire its authority. Same-query revisions preserve the
Material pointer and remap its date target through the current layout; completion cannot align an
older target over the still-held pointer. Passive demand rechecks whether adjacent paging already
supplied its target before issuing another read, and never writes the scroll position.

The newest explicit time target retains navigation ownership across its catalog load and layout
alignment. Passive visible-range reports, including initial `ScrollMetricsNotification` delivery
and callbacks from geometry that was current before the target loaded, may request compatible
details but cannot invalidate or replace that owner. A newer explicit target replaces it. Native
user movement sends one explicit cancellation to the application boundary; programmatic anchor
correction, manifest takeover, resize, and dimension recovery do not impersonate that cancellation.

### Interaction contracts

| Input | Position behavior | Detail loading | Preview behavior |
| --- | --- | --- | --- |
| Wheel, touchpad, keyboard | Native relative scrolling on the one `Scrollable`; the coordinator observes but does not enqueue deltas | Prefetch bounded pages before and after the viewport; never replace the complete visible model | Visible work expands from the center card toward both sides; expensive decode and recovered geometry may wait for native scrolling to become idle |
| Time-rail drag | Update the exact manifest-backed position at most once per frame | Latest-wins target page requests at a measured bounded cadence; release promotes the final target | Reuse cached previews; otherwise paint the final-geometry card background behind the shared loading line |
| Time-rail click or other distant jump | Jump directly to the resolved anchor without animating through the library | Request the target page and guard pages with highest priority | Publish cached or newly decoded previews without changing geometry |
| Window resize | Preserve the logical anchor while one latest layout snapshot replaces the previous snapshot atomically | Reuse already loaded details; discard obsolete width computations | Reuse decode-width buckets and request only missing sizes after layout stabilizes |

`Scrollable.recommendDeferredLoadingForContext`, `ScrollPosition.isScrollingNotifier`, and
`ScrollController.onAttach` from the repository-pinned Flutter SDK may be used to schedule expensive
preview work. They must not defer manifest geometry or convert the gallery into a different layout.

### Bounded asset-detail windows

ADR 0011 keyset queries continue to retrieve full `LibraryAsset` details in bounded pages. The
long-term presentation boundary is a small revision-bound page cache indexed by global range rather
than one page or an ever-growing merged list becoming the gallery itself.

The current implementation is known to merge preceding and following pages into `state.assets` and
to rebuild maps, sets, or lists across all retained details on each page publication. Profiling does
not decide whether that growth exists; it measures retained memory, garbage collection, copy cost,
frame impact, and whether repeated movement stabilizes inside the target 79,013-location workload.
The current interaction remains the comparison baseline until a cache proves parity.

- Current, preceding, following, and target guard pages are retained under an explicit memory
  budget.
- A cache uses high and low watermarks with hysteresis so ordinary scrolling does not repeatedly
  evict and reload nearby details.
- Eviction does not replace the layout snapshot and must preserve nearby return, rapid reversal,
  and distant-jump behavior at least as well as the retained-list baseline.
- Requests carry query revision, range, priority, and navigation generation.
- Obsolete responses may populate a compatible cache but must never publish a stale active range or
  move the viewport.
- Catalog failures retain the last trustworthy snapshot and expose a bounded stale or failed state.

Page size, guard distance, and prefetch horizon are benchmarked values, not widget constants.

### Preview store and scheduling

Preview state is removed from the collection object that owns layout. A `PreviewStore` publishes
changes by stable location identity, allowing one tile to repaint without replacing the complete
asset list or recomputing rows.

Preview pixel publication and geometry evidence remain distinct. When compatible preview work is
also the first successful media inspection for a previously unknown dimension, the controller may
emit a compact geometry update carrying query, catalog revision, global ordinal, stable location
identity, and orientation-corrected width and height. Flutter coalesces these updates behind a
quiet boundary and a maximum latency boundary. Sparse visible evidence therefore publishes after the
quiet boundary without waiting for an arbitrary minimum count; continuous evidence remains bounded
by the maximum delay. Only evidence intersecting the frozen visible range of the current idle
recovery epoch enters that active batch; geometry produced by the batch cannot expand its own
eligibility range. Other compatible evidence stays query-bounded until subsequent native movement
establishes a new epoch. Flutter overlays each published batch on the compact manifest without
copying its base storage and publishes the replacement snapshot with the actual center-card anchor
correction above. A ready, failed, retried, evicted, or regenerated preview with already-known
dimensions emits no geometry update.

The first usable viewport metrics publish visible range, center-out preview demand, and the logical
center position without waiting for a wheel or drag event. Scroll notifications continue to update
directional demand afterward; a missing initial scroll event is not used as a reason to leave the
first viewport idle.

ADR 0005 owns preview artifact identity, bounded physical-pixel variants, storage accounting,
reclamation, cleanup, recovery, and preview-root transition. This ADR owns the separation between
preview publication and deterministic gallery geometry plus the demand-priority contract below.

The scheduler uses explicit priorities:

1. the current viewer item;
2. visible gallery items;
3. near-viewport items in the current movement direction;
4. retained guard pages;
5. optional idle warming within the cache budget.

Within one priority, the latest gallery demand order is significant. Stationary visible work starts
at the actual center card and expands by ordinal distance toward both sides. Recomputing the same
demand membership around a different center must reorder pending work; an older insertion sequence
cannot keep control merely because the set of locations did not change.

Queued work is cancellable. Active work carries a generation and its result is ignored when the
query, revision, target width, or source state is no longer compatible. Concurrency is bounded and
measured separately for local files and cloud-backed roots. No scheduler action may recall an
offline placeholder.

### Visible-detail loading feedback

A distant native scroll or time jump keeps the manifest's final item rectangles and immediately
submits the visible ordinal range to the latest-wins detail loader. Submission itself is observable:
the gallery reuses its original two-pixel top `LinearProgressIndicator` while the request is
pending, waiting behind another bounded catalog operation, or active. A direct timeline or
scrollbar jump outside the loaded detail window publishes that state synchronously, before the
catalog request drains; it cannot depend on a later scroll notification. It must not add a capsule
over the wall, animate unloaded slots, create one spinner per unloaded slot, intercept
scrolling, fabricate file actions for unknown details, or replace the wall with a paginated layout.
The indication clears on compatible detail publication, supersession, cancellation, failure, or
query/revision replacement. Loaded tiles replace their static slots with the same keys and
rectangles.

Catalog-session preparation belongs outside this interaction loop. Detail-window completion may
reconcile and touch preview evidence through ADR 0005's validated-session owner, but it may not run
the complete migration/schema contract for every visible-range request.

### Resize computation

Resize events may produce at most one pending layout request per frame, and only the newest viewport
width is eligible to publish. The old snapshot remains coherent until the replacement is ready.
Layout and anchor correction publish as one transaction from the presentation's perspective.

The layout algorithm first receives focused profiling in Dart using compact typed arrays. Moving it
to an isolate or the Rust application layer requires measured evidence that transfer and
synchronization cost is lower than the UI-thread cost; it is not assumed in advance.

## Migration sequence

1. Add the manifest contract, revision handling, chunked Rust query, compact Flutter storage, and
   memory and query benchmarks without changing the visible gallery.
2. Separate preview readiness from `LibraryAsset` collection replacement and prove that a preview
   publication cannot change layout geometry.
3. Render the existing equal-height gallery from a complete `GalleryLayoutSnapshot`; use identical
   rectangles for unloaded, failed, and ready preview states.
4. Profile the known retained-detail growth, then introduce the bounded asset-detail page cache only
   after a high/low-watermark design preserves the current interaction baseline while retaining ADR
   0011 keyset and stale-revision behavior.
5. Keep wheel, touchpad, keyboard, accessibility, and ballistic movement on Flutter's native
   `Scrollable`. Trace time-rail, restoration, resize, search, source, and other programmatic
   writers; consolidate only conflicts supported by evidence, with latest-wins request generations
   and priority prefetch.
6. Add atomic logical-anchor preservation for live window resizing and decode-width reuse.
7. Remove aggregate unloaded geometry, generic square placeholder slivers, settle-only wheel seeks,
   and other superseded compensating paths only after parity tests pass.

Each step must remain independently testable and must not require source-media changes or a full
preview build.

## Validation gates

This decision becomes **Accepted** only when all of the following pass:

- A deterministic fixture proves preview pending, ready, failed, retry, and eviction transitions do
  not change any row or item rectangle.
- A deterministic unknown-dimension fixture proves that several compatible recovered dimensions
  coalesce into one replacement geometry, sparse evidence publishes after the quiet boundary,
  continuous evidence cannot exceed the bounded deadline, offscreen guard evidence and rows exposed
  only by that reflow remain deferred, stale query or identity evidence is ignored, no geometry
  publishes during active native scrolling, and the actual viewport-center card remains within two
  logical pixels.
- Normal wheel scrolling through page boundaries does not replace the gallery with a square grid,
  blank canvas, or different row composition.
- Native wheel, touchpad, keyboard, accessibility, and ballistic movement adds no asynchronous
  coordinator hop and does not regress the frozen interaction baseline.
- Rapid drag, drag reversal, repeated distant clicks, and release publish only the latest compatible
  target; stale requests, old visible-range reports, and late layout callbacks cannot move the
  viewport back to an earlier target.
- Time-rail input and its primary line update within one display frame while catalog and preview
  work remains bounded.
- A distant cold-cache jump immediately shows the shared two-pixel top loading line and static
  final-geometry card backgrounds, and remains scrollable; source-backed tiles fill in without
  another layout transition, row-top correction, or intermediate estimated layout.
- Live resize preserves the logical item and viewport fraction with no more than two logical pixels
  of post-layout drift after settling.
- Profile-mode frame evidence on the project workstation records P95 build and raster times within
  the 60 Hz frame budget for wheel, scrub, and resize scenarios, and records every UI-thread stall
  over 50 ms for investigation rather than hiding it in an average.
- Long-session evidence records retained detail count, process working set, garbage-collection
  behavior, page-publication copy time, and whether repeated forward and reverse movement reaches a
  stable resource range.
- Synthetic 79,000-, 250,000-, and 1,000,000-item manifests record build time, peak memory, retained
  bytes per item, resize recomputation time, page-cache bounds, and cancellation behavior.
- The authorized 79,013-location library passes slow wheel, fast wheel, time-rail drag and reversal,
  annotation click, repeated resize, preview failure, missing root, and stale-revision scenarios.
- Focused unit, widget, accessibility, bridge, migration, Windows Debug and Release, and repository
  quality gates pass serially.
- Source-byte samples, source entries, and cloud-placeholder availability remain unchanged.

R2b product acceptance and this ADR's final **Accepted** status are separate decisions. R2b may
accept the measured target-library experience while this record remains **Accepted for validation**
for an untriggered scale adaptation. No optional structural migration may be claimed complete or
enabled merely to make the statuses match.

Replacement conditions:

- If the compact manifest exceeds its measured memory budget, replace only its storage
  representation with a hierarchical block index while preserving exact visible-block geometry and
  the native-scroll and programmatic-coordinator contract.
- If Dart layout misses the frame and resize gates, move the pure layout calculation behind a
  measured isolate or Rust port without moving widget, gesture, or scroll ownership out of Flutter.
- If any step cannot preserve the single authoritative scroll position, stop and revise this ADR
  rather than adding another synchronization state.

## Consequences and risks

- Ame retains compact query-wide presentation evidence while keeping full records and media bounded.
  This intentionally trades a small measured memory cost for stable geometry and continuous input.
- Cold caches still cannot display source pixels instantly. The guaranteed outcome is a responsive
  gallery with final geometry, not an impossible zero-latency full-library preview build.
- Catalogs with missing dimensions may initially use stable square fallback geometry. Compatible
  recovery produces a controlled batched reflow after demand settles; this is an explicit recovery
  transition rather than a preview-ready side effect.
- Resize now has one potentially expensive deterministic calculation. Coalescing, typed storage,
  profiling, and an explicit computation replacement boundary prevent per-widget work from
  becoming the architecture.
- A manifest revision is derived and rebuildable. Its failure cannot invalidate the last published
  catalog or durable user decisions.
- This decision removes interaction-specific patching pressure, but migration must be incremental;
  deleting the current fallback before the new path passes parity would recreate the blank-gallery
  failure.
- The user-reported acceptable 2026-08-10 interaction is a preservation baseline, not proof that
  retained details are already bounded. Structural work begins only after measurement and ships
  only when it preserves or improves that baseline.
- Source media remains read-only, and no new permission to scan, hydrate, move, rename, or delete a
  source is introduced.

## Evidence available at acceptance-for-validation

- The authorized catalog contains 79,013 active locations across the two read-only roots.
- A 2026-08-09 interaction recording and the user's direct observations show wheel-induced layout
  repacking, slow placeholder fill, a square placeholder wall during rapid time navigation, and a
  square-to-justified transition when details arrive.
- ADR 0010 already records the missing compact query-wide layout index as the remaining continuity
  gap; the new evidence confirms that the gap is release-blocking rather than optional.
- The repository-pinned Flutter SDK exposes the framework scroll-activity and deferred-loading
  primitives named above, so the design can preserve framework-owned scrolling and accessibility.
