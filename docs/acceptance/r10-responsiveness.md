# R10a responsiveness evidence

The [roadmap](../roadmap.md#r10--beta-readiness) owns delivery status. This record supports
R10-01 under the [current performance procedures](quality/performance-and-real-library.md).

## Retained-library baseline — 2026-11-14

Baseline: `f1dcd2e27098b9342c8e462ff81ab752331d355d`, Windows x64, retained `local-primary`
catalog with 63,170 locations and 47,926 merged entries. Native measurements use the existing
optimized Profile-bundle DLL through the production Dart/Rust read API. Sources remain unchanged.
These timings locate backend costs; they are not input-to-rendered-content acceptance.

| Read | First process/read (ms) | Subsequent reads (ms) |
| --- | ---: | ---: |
| Merged gallery snapshot | 5,777 | 1,080 / 1,061 |
| Expanded gallery snapshot | 324 | 284 / 275 |
| Smart-album navigation | 1,763 | 901 / 920 |
| Three smart-category snapshots | 1,572 / 1,410 / 1,458 | 1,302–1,444 |
| Pending organization queue | 1,455 | 1,477 / 1,494 |
| Exact groups | 1,585 | 811 / 789 |
| Similar groups | 456 | 413 / 451 |
| Ignored exact / similar groups | 6 / 21 | 6–18 |

The first cold read in the session took 17,237 ms; later fresh-process reads were faster.
Temporary native instrumentation attributed the long startup to initial catalog validation and
the merged layout projection. In the instrumented run, projection cost 1,028 ms, its detail window
another 11 ms, and preview-state reconciliation 82 ms. Instrumentation was removed after diagnosis.

## Scoped similarity relationship validation

Similarity validation previously ran the global `pragma_foreign_key_check` and filtered its output
by table name. Filtering the output still traversed unrelated tables. It now selects similarity
tables first and passes each name into SQLite's table-specific check. The complete catalog check
remains in the catalog's existing validation path, and similarity relationship rejection is unchanged.

The focused upgrade, rollback and orphan-reference cases passed. The new case checks that an
unrelated orphan remains outside similarity ownership while an orphan similarity variant is rejected.
Local fixtures ran under the managed acceptance scratch directory after the host's default Temp
directory denied fixture creation. No fixture fallback or assertion was changed.

## Revision-bound membership reuse

The validated session retains at most eight folded selections within 64 MiB. Each hit refreshes
geometry and details in its current read transaction. Metadata-filtered, group-filtered, semantic
and unfolded queries keep their direct path. A catalog revision change discards retained membership.

The same retained-library API comparison after this change produced:

| Read | Subsequent reads before (ms) | Subsequent reads after (ms) |
| --- | ---: | ---: |
| Merged gallery | 1,080 / 1,061 | 548 / 287 |
| Three smart categories | 1,302–1,444 | 39–84 |
| Favorites | 406 / 400 | 21 / 17 |
| Pending organization queue | 1,477 / 1,494 | 655 / 660 |

Expanded-gallery reads remained 277–281 ms. First-use category grouping and smart-navigation
aggregation remain on their original SQL path; these figures do not claim an improvement there.
The fresh native process's first merged read was 5,690 ms. Complete Release interaction results
appear in the navigation and final-startup sections below.

The focused snapshot cases passed, including reuse across independently opened session readers,
query-key separation, publication invalidation, geometry recovery without a revision change,
concurrent publication and stale ordinary pagination. The work comparison uses a folded query;
the direct unfolded query remains outside this cache.

## Indexed source-state validation

The source-revision row validator previously grouped full source state for every identity. It now
uses the existing identity indexes to select repeated identities before comparing alias state.
Generation, known revision, size, modification time, ready-preview proof and allocation-clock
checks retain their existing semantics, including independent unpublished scans and unknown revisions.

On the same read-only retained catalog, the original and revised SQL both accepted the data. The
first paired reads took 818 / 450 ms; subsequent pairs took 408 / 264 and 403 / 265 ms. These are
isolated SQLite query measurements, not complete startup measurements.

The focused source-revision checks passed: active cross-root and staged within-scan disagreements,
unknown revisions, independent scan observations, precontract repair, damaged markers/structure,
rollback and the v30-to-v31 migration. The extracted validator has 75 lines with no inline tests;
its dedicated boundary fixture has 77 test lines. The existing repair/migration tests remain in place.

## Shared startup relationship audit

The full catalog validator already checks every foreign key in its journal proof. Classification
and dispatch now validate their content after that proof, in the same read transaction, without
repeating the large relationship traversals. Their singleton, payload, dispatch and lease checks
remain unchanged. The startup regression rejects orphan classification and work references; the
clean/read-only and damaged-schema cases also passed.

Five Release launches on the retained catalog took 5,109–5,175 ms from process launch to the first
decoded gallery image. Dart-entry-to-content time was 4,678–4,749 ms, compared with 5,111–5,315 ms
before removing the duplicate audit. The earlier instrument started at Dart entry and only required
gallery tiles, so its figures are not interchangeable with the stricter process-to-decoded-image
measurement. This intermediate build remained above the five-second process target.

## Semantic candidate and result reuse

Completed searches may retain one candidate list within 16 MiB, keyed by the full query and catalog
revision. This contains source identifiers and fingerprint evidence; vector pages keep their existing
bounded reader. Only scopes admitted by the gallery projection cache qualify. Cancellation, partial
reads and oversized lists publish no entry, and late completions cannot replace a newer revision.
Result rendering can reuse the scope's duplicate representatives when every manifest member belongs
to that exact revision's selection. Other queries retain their original filtering path.

The real Release window's two subsequent semantic searches took 700 and 854 ms, compared with
3,079–3,132 ms before reuse. They returned 412 and 493 results with no search error. The first query,
including initial candidate retrieval, took 2,060 ms and returned 1,515 results. These are exploratory
input-to-content readings; the 20-switch acceptance remains separate. The session finished without
Flutter errors at 420 MB client working set. No image vectors or original media were retained here.

The existing relevance/paging and concurrent-publication regressions passed with the cached scope.
They retain old-snapshot consistency, fresh publication visibility and cancellation between bounded
windows. A separate cache boundary check covers its size budget and late older completion.
The new candidate cache has 114 production and 39 inline-test lines; the shared semantic catalog
fixture has 270 dedicated-test lines. The snapshot reader remains 205 production lines.
The existing catalog facade has 2,560 production and 445 test-support lines, with no inline test
bodies; this change only connects the session caches and existing read entrypoints there.

The first process after rebuilding took 12,002 ms, while five subsequent fresh processes took
5,116–5,190 ms. The preceding rebuild also had a 13,979 ms first launch. These outliers remain part
of the startup record; their cause was not isolated. The final-startup section separates these
historical observations from the measured current build.

## Active-root representative lookup

The duplicate representative subquery now joins each root to its active locations using both root
and scan identity. The root-first access path uses the existing classification-publication index,
avoiding a scan of retired locations or the former scattered primary-key reads. Unfingerprinted
items retain their short-circuit path. No index, schema, preferred-image rule or query scope changed.

Paired read-only SQL runs returned identical 47,926-entry sequences. Warm original reads took
1,204 / 1,220 ms; root-first reads took 899 / 889 ms. A plain root predicate also improved this
catalog but selected a full location scan, so the active-root path was retained for catalogs with
historical scans. Existing scoped-representative, publication and unfingerprinted-page checks remain
the correctness coverage for this query adjustment.

Five subsequent fresh Release processes reached decoded gallery content in 4,746–4,846 ms. The
first launch immediately after rebuilding still took 12,378 ms; that separate cold-build condition
needs diagnosis before claiming uniformly fast first use. The query owner has 159 production lines
and no inline tests; no new test body or user-facing behavior was added for the connection predicate.

## Continuous resize and concurrent publication

The initial retained-library Profile run found a 198-pixel equal-height drift during a six-second
window-size round trip. Repeated reflow recaptured a different center card, and a simultaneous query
publication could acknowledge its correction against the preceding width before the queued layout
arrived. The resize owner now retains the same logical card while the scroll position matches it,
exposes that anchor to query capture, and publishes pending geometry and correction together.
Native scrolling still invalidates the retained position; compatible publication rebinds its revision.

The existing resize case now includes incremental shrinking/expansion and a query publication midway.
It reproduced the missing original card before the atomic-publication repair and passed afterward.
All 24 affected resize/header cases passed, including wheel input before and during deferred reflow.
The wall has 1,596 production lines and the reflow owner 377, with no inline tests; their existing
resize test file has 1,364 dedicated-test lines and its shared fixture 241.

The real Profile client exercised 180 size changes per layout through the normal window API.
Catalog revisions advanced during both runs. The original card remained selected as the anchor,
and final geometric drift was 0.8 logical pixels for equal-height and zero for square. The measured
build/raster P95 was 16.88/9.28 ms and 9.33/8.94 ms respectively, with no frame over 50 ms.
This identified temporary per-cell allocations as the remaining equal-height resize cost.
Application-level synthetic held timeline input, wheel input and actual window sizing are recorded
separately from native mouse automation; no hardware-held-drag claim is made for this instrumentation.

The row calculator now stores contiguous 64-bit widths and a row start ordinal instead of one
object per cell. Both loaded and query-wide layouts consume the same values; packing, minimum
widths and 32-bit snapshot storage remain unchanged. The existing geometry/resize cases passed.
A repeated retained-library run measured build/raster P95 of 15.13/9.25 ms for equal-height and
8.82/7.79 ms for square, meeting the 16.67 ms targets. Maximum build/raster was 28.98/11.62 ms
and 15.64/10.70 ms; neither run had a frame over 50 ms. Background revisions advanced in both;
final same-card drift remained 0.8/0 logical pixels, and the client reported no Flutter error.

## Smart-category fixture publication

The full hosted run on `fc7dfb67` found two navigation fixtures changing classification authority or
retained source evidence directly without publishing a catalog revision. Production classification,
archive restoration and source publication advance that revision in the same transaction. The
fixtures now use the existing publication function with their direct state setup; their category,
gallery-membership and command-authority assertions are unchanged. All five existing navigation
cases passed in managed disposable storage. No production invalidation rule changed for this repair.

## Legacy index compatibility

The same hosted run exposed six older-catalog migration failures because the optimized alias proof
forced two index names that those admitted schemas did not always contain. Removing the hints keeps
every predicate and rejection condition; SQLite still selects the narrow identity indexes when
available. Read-only paired runs returned the same result in 258–272 ms. All 25 existing catalog
migration cases passed after the correction, including retained records and invalid-schema rejection.

Two rollback fixtures also applied the latest schema contract to deliberately intermediate versions
65 and 66. They now validate their actual migration version; rollback, retained-object and reopen
assertions are unchanged. All ten matching rollback cases and the legacy v16 queue migration passed.

## Release navigation measurements

The Release client exercised production UI callbacks through usable content and a completed frame.
The earlier interaction pass is a diagnostic single sample per path; it is not a baseline P95.
The later run on `fc7dfb67` excluded priming and retained 20 switches per path (40 returns to the
gallery). Background catalog revisions advanced from 228799 to 228802 and category revision from
983 to 984. The client reported no Flutter errors and a final 490 MiB working set.

| Path | Earlier sample (ms) | Later P95 (ms) |
| --- | ---: | ---: |
| Root / library scope | 1,047 / 1,212 | 404 / 350 |
| Albums workspace | 576 | 70 |
| Three smart categories | 1,562 / 1,887 / 1,752 | 80 / 100 / 124 |
| Favorites / album | 497 / 537 | 51 / 51 |
| Return to gallery workspace | 1,015 | 367 |
| Semantic search / clear | 7,215 / 1,676 | 993 / 518 |
| Enter / exit organization | 2,190 / 1,160 | 855 / 454 |
| Duplicate workspace | 24 | 32 |
| Similar / ignored / exact groups | 408 / 65 / 756 | 408 / 39 / 643 |
| Settings workspace | 17 | 26 |

Every warm P95 met one second. First reads following publication remained slower in the root,
category and semantic paths, with maxima of 1,048, 1,427–1,690 and 1,277 ms. Resume organization is
measured separately against an isolated retained-catalog copy so the user's bookmark is preserved.

The Profile viewer pass opened images in 467–473 ms and closed them in 344–350 ms. Three filmstrip
page arrivals took 533–575 ms. Each layout received 180 application-level held-pointer moves over
about six seconds, including a distant move and reversal before release. Content position changed
while held and remained unchanged after release and settling. Build/raster P95 was 3.64/0.90 ms for
equal-height and 3.72/0.99 ms for square; neither had a frame over 50 ms. Far positions exposed
final card placeholders while details were absent. This is synthetic application input, not a claim
of continuous hardware-mouse verification.

## Resume organization

The isolated retained-library pass initially measured resume P95 at 3,166 ms. Its continuation read
took about 1,347 ms and the following anchored query about 1,393 ms. Current-record lookup now limits
grouping to source versions associated with that record, including published and retained content
matches, before applying the unchanged identity, scope and representative rules. A tuple membership
predicate uses the fingerprint index; a join candidate that scanned unrelated evidence was rejected
by the existing SQLite-work bound. Missing/next-bookmark behavior retains the full ordered query.

An already-admitted unique location reuses the current ordered projection after checking its asset
identity. Organization counts populate lazily within the same bounded query/revision entry, so
geometry-only reads incur no count query. Publication invalidates both membership and counts.

Twenty complete Release-mode resumes on an isolated retained-catalog copy measured 627–732 ms,
P95 653 ms, including the unchanged viewer transition. The optimized native acceptance build enabled
debug assertions solely to honor the existing isolated-storage override. It reported no Flutter
errors and a final 311 MiB working set. The task-owned client exited, scratch storage was removed,
and the saved production DLL was restored and hash-checked. User bookmarks and source media were
preserved.

Existing review, snapshot/publication, anchor-membership and fingerprint-cost cases cover the read
changes. The snapshot reuse case now also exercises asset mismatch and count invalidation. The
group-query, review-query and projection owners contain 253, 126 and 436 production lines, with no
inline tests; the affected dedicated snapshot-cache test has 151 lines. No schema or bridge changed.

## Final startup and synchronization publication

On `2a3662847d742237a9035a31721c806fec12d9a9`, six fresh production Release processes reached
the first decoded image inside a gallery card in 4,954 / 4,869 / 4,833 / 4,817 / 4,823 / 4,820 ms.
Every launch met five seconds, including the first after rebuilding. Measurement begins before
process creation and ends after the gallery image is rendered; branding images do not satisfy it.
No Flutter error was reported. The operating-system file cache was not purged between launches.
The earlier post-build 12–17-second observations were not reproduced in this run; their cause is
not recorded as fixed, and first use on another machine remains outside this workstation result.

The same implementation navigated an isolated retained-catalog copy while the normal synchronization
pipeline imported ten new PNG files, written 600 ms apart into one managed disposable source.
The initial file plus all ten arrivals were present afterward. Published catalog revisions advanced
from 228949 to 228962 during root, gallery, album and category navigation, with observed background
verification and publication phases. Three navigation cycles completed without Flutter errors;
the final client working set was 390 MiB. First category reads during/after the burst reached
1,633–2,738 ms; the separate 20-cycle warm measurements above retain the P95 qualification.
The acceptance native build enabled the existing isolated-storage override, and its source/diff
receipt matched the committed implementation. The owned process exited, temporary source/catalog
were removed, and the production DLL was restored with its hash verified. Original media and the
user's catalog were not mutated by this fixture.

## Recovered-dimension fixture visibility

The hosted Flutter run on `9f35c54f` exposed a deterministic assertion in the two-batch dimension
recovery case. The second batch could finish a card at the viewport edge, then correct row geometry
while preserving the center anchor; the recovered card left the viewport. The assertion compared
only cards common to both visible windows, whose dimensions had not changed. Waiting additional
frames did not change this result. The fixture now completes the retained center card before checking
rendered geometry. Its geometry-change and two-pixel anchor assertions are retained, and the focused
case and its three adjacent geometry cases pass. This changes fixture selection, not production
timing or navigation behavior.

## R10a closeout

Implementation and regression head: `9ff6a47d1c7e4e79492052834a09707435222ebc`, on
`codex/r10a-responsiveness`. The [full hosted run](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/43536711956)
passed all four Rust groups, Flutter tests, Static, Windows Scan, Windows Accessibility, production
Windows build verification and the aggregate Windows Gate. Earlier failed/superseded runs are
retained above as provenance and were replaced by this result. Release and synthetic workloads were
not selected for this responsiveness slice.

The current implementation meets the workstation's five-second fresh-process startup target and
one-second warm-navigation P95 target, including organization resume. Both layouts meet the measured
frame and resize-anchor criteria. Classification publication, disposable-source synchronization,
held timeline movement/reversal, viewer transitions and filmstrip arrivals are recorded above.
Final source review retained complete query/revision admission, bounded cache storage, current
geometry reads, source identity checks and atomic publication. No schema, bridge or visual behavior
change was required.

The historical long first launches and first reads following publication remain the observations
described above. The process-cold measurements do not claim a cold operating-system file cache;
held timeline input is application-level synthetic input. Sustained resource use, interrupted
recovery, upgrade qualification and Beta publication remain in R10-02 through R10-05.

Closeout changes only documentation. Changed-document UTF-8, LF, whitespace and local-link checks
pass; the implementation and test inputs are unchanged from the successful hosted revision.

## R10a integration — 2026-11-14

[PR 64](https://github.com/Cedarflake/Cedarflake-Ame/pull/64) integrated reviewed head
`c9de14a8c4d129d9cf9c2912bbcc885027491cfe` into `main` as
`bf81a19735f33a92ce9de4020da77649c238295b`. Review covered complete query/revision cache admission,
late-reader publication, candidate cancellation and storage bounds, source/relationship validation,
organization-resume grouping and viewport continuity during resize and query publication. No
merge-blocking defect was found in this scope.

The full hosted result above was rechecked against its source commit. The reviewed head differs
from that successful revision only in roadmap and acceptance documentation; the merge tree equals
the reviewed head. Existing client measurements and regressions remain applicable. The additional
PR-triggered run was still pending at merge and is not recorded as a second passing result.

Local `main` was fast-forwarded to the merge, and both local and remote
`codex/r10a-responsiveness` branches were deleted after verifying ancestry. R10-02 through R10-05
and the recorded measurement limitations retain their existing scope.

## Workspace query reuse — 2026-12-01

The real-library return from a selected album measured 1,575 ms from navigation dispatch to the
first frame after query publication, including about 1,480 ms of query work. The earlier Dart
projection cache in `3a9b3b6a` did not address this path: classification publications repeatedly
invalidated its revision, and anchored returns still required full native grouping. That cache and
its dedicated tests were removed. Its isolated read timings do not qualify workspace responsiveness.

The retained native selection now survives committed classification-only changes under
[ADR 0014](../architecture/0014-query-wide-gallery-layout-manifest.md#deterministic-layout-snapshot).
The real reproduction included both prediction publication and terminal failure reporting. In two
observed intervals, a failure count increase coincided with cache invalidation while fingerprints
and rules remained unchanged. Known classification transactions preserve ordinary gallery
membership; smart-album queries and unknown revision gaps still invalidate. Current dimensions,
detail rows, timeline geometry and cursor revisions are read from one current transaction.

Synchronization consumes revisions already covered by the current publication, and exact-analysis
retirement checks the latest revision through a bounded one-row read before requesting another full
refresh. Superseded query waiters settle immediately while their physical reads retain ownership.
Explicit destination navigation keeps the first date row at the start through layout correction;
user scrolling interrupts that position intent. Existing motion and browse restoration rules are retained.

With 63,173 source images and 47,929 folded entries, the rebuilt Windows Debug client on Flutter
framework `06f1c24345` measured these navigation-dispatch-to-first-frame intervals:

| Path | Elapsed time |
| --- | --- |
| Selected album → Gallery | 422 ms; repeated at 393 ms |
| Gallery → Albums → Duplicates → Gallery, final return | 525 ms |
| Settings → Gallery | 64 ms |

These measurements include query publication and the next rendered frame, not completion of every
thumbnail decode. The operating-system cache was not purged. During the check, terminal classification
failures increased from 7,679 to 7,680 while fingerprints and rules remained unchanged; no retained
ordinary-gallery selection was invalidated. Native geometry refresh at that publication took 191 ms.
The real window restored the expected collection, counts and first date row. Cold or genuinely changed
queries still perform their normal reads; this check does not establish a universal latency bound.

Focused regressions cover pure classification commits, terminal failures, rollback, missing revision
edges, stale cursors, current dimensions, exact-fingerprint changes and late completions. The settings
and recovery selection initially ran concurrently: 103 checks passed and three shared-runtime checks
reported `classification_runtime_active`. All five runtime checks passed with the repository's
required `--test-threads=1` setting. This was a local invocation error, not a product workaround.

Primary navigation now publishes the selected workspace before search cleanup or query restoration.
The live client showed the All images sidebar and heading before the album-return query completed,
then restored the expected 63,173 / 47,929 counts and first date. Albums-to-Duplicates return retained
the 12,571-group list without clearing its cards. A controlled page/provider check also covers a real
catalog publication while the page is hidden: it revalidates while retaining the previous payload,
then replaces that payload when the read completes. Member-page departure retains its prior behavior.

Navigation checks cover immediate selection during review and search preparation, newer selections,
failure/retry, album retirement, and a language change made while Settings becomes visible before an
older query finishes. Query-changing controls wait for their destination context; the primary rail
remains available. The latest 19 navigation checks pass, along with the retained synchronization and
duplicate-window checks. Static analysis reports no issues.

An earlier transition check covered an intermediate Albums landing and stable search appearance,
but its entrance-only motion still removed the departing count and timeline abruptly. The renewed
check on 2026-12-02 reproduced this on Gallery/Albums returns. Results now finish their shared exit
before the single mounted gallery adopts the latest destination. Outgoing layout feedback is muted;
only the latest pending position publishes after exit, before the incoming result becomes visible.
Queries and primary navigation continue during that exit.

The four focused transition, first-entry, query-navigation and browse-workspace suites pass. The
transition fixture covers interrupted destinations, one scroll attachment, blocked outgoing actions
and layout feedback, retained scroll position, and reduced motion while a position is pending.
The rebuilt Windows client returned between All images and the 12-image album with their respective
counts and timelines. A captured departure from November retained that scrolled position while its
images and timeline faded, followed by the album's 2026 result. Desktop captures are point-in-time;
the controlled fixture supplies the intermediate-frame and rapid-interruption checks. Same-result
refresh does not restart the transition.

The first native fade-in still lost its low-opacity frames: its initial layout took 70 ms and the
next opacity samples jumped from 9% to 89%. Deferring only until that first layout also left the
post-layout geometry/frame-clock handoff inside the entrance. Entry now stages those frame phases
before starting the unchanged effects spring. The same Debug client's measured opacity samples
then progressed through 0%, 3%, 9%, 17%, 25% and 34% in both directions. These are controller samples,
not a general frame-rate guarantee. All 26 focused checks pass, including pending-entry cancellation
and disposal; temporary logging and frame-collection scripts are excluded from the product.

One gallery-refresh failure notification was observed in the earlier diagnostic client. The underlying
error was not retained, so its cause remains unclassified. The clean rebuilt client and independently
launched process did not reproduce it during the subsequent workspace checks. A separate confirmed
feedback defect is covered: when a later successful query satisfies the pending revision, the old
refresh-failure notice clears without an unnecessary retry. This does not establish the cause of the
initial failure.

The affected Dart refresh, exact-publication and synchronization owners have 186, 132 and 143
production lines, with dedicated tests of 310, 438 and 336 lines. The browse-workspace owner has 234
production lines and 419 dedicated-test lines; the 2,076-line screen connects its presentation to the
existing shell and gallery. The updated screen has 2,094 production lines; result transition and
position handoff have 157 and 34 production lines with 242 dedicated-test lines. The viewport facade
returns to its prior 1,215 lines. Native
cache, projection, geometry and snapshot owners have 202, 451, 90 and 426 production lines. The new
cache and publication-reuse test modules have 173 and 240 lines. There are no new inline test bodies.
Temporary timing instrumentation and the ineffective Dart cache are excluded from delivery.

## Duplicate review returns — 2026-12-02

The real client reproduced two empty-list intervals: exact members returning to their list and
similar groups switching to exact groups. Exact navigation cleared its window before reading;
member-page catalog publications also cleared the hidden payload while retaining its group count.
Both review controllers now retain that payload through member publications and revalidate with
fresh checkpoints on return. Scope changes still invalidate, and explicit failure retry refreshes.

The member-publication regression failed before the additional repair and passed afterward.
The 15 exact/similar review checks pass, including replacement with an empty result and failed-read
retry; the eight unchanged bounded-window checks retain their passing result. The rebuilt Windows
Debug client displayed the existing 12,571-group cards immediately after preview → members → list,
and the similar → exact return retained the loaded cards. Navigation performed no file operations.

The exact controller, similar controller and workspace have 188, 244 and 239 production lines;
the existing dedicated review suites have 500 and 143 lines. No inline tests or additional result
caches were introduced.

## First filmstrip selections — 2026-12-02

A controlled first-selection check reproduced an empty viewer frame when a larger preview acquired
a new path after the visible thumbnail had decoded. The mounted-thumbnail registry now carries its
existing source identity, allowing that same source's decoded pixels to remain until original-image
reveal completes. Source replacement and retry retire the retained placeholder.

The expanded existing viewer check selects three distinct originals once each, holds their reads
independently, and verifies the displayed thumbnail pixels before each original completes. It failed
before the repair and passes afterward; a changed source generation rejects the earlier thumbnail.
All 38 focused viewer-image, filmstrip, scrollbar and transition checks pass.

The rebuilt Windows Debug client was started in a new process and opened seven different images
consecutively through the filmstrip, without revisiting them. The originals range from 2,092 to 4,000
pixels wide; captured loading states retained the selected image's preview. This exercises first
original-image loads in the process, not a purged operating-system disk cache. Per-frame continuity
is established by the controlled check rather than the point-in-time desktop captures.

Both scrollbar buttons now use the matching rounded symbol family. The actual window displays
left/right arrows; each moves the strip while preserving the selected image and count. No source
files were changed, and no additional pixel cache or original-image prefetch was introduced.

The thumbnail-registration, viewer-image and image-reveal owners have 329, 305 and 177 production
lines; the existing viewer-image suite has 758 dedicated-test lines and no inline tests.

## Repeated time-navigation admission — 2026-12-02

The branch's hosted Flutter check exposed a request-sharing regression: a second jump to the same
time target retired the first query waiter before the time-navigation owner reused its catalog read.
Matching pending and active targets now share the explicit query completion, including passive-demand
promotion. Different targets and query replacement retain their supersession behavior.

All 66 checks in the existing controller and time-navigation suites pass, including the unchanged
successful-result expectation from CI and a queued duplicate added to that same scenario. The
navigation owner and viewport have 325 and 1,218 production lines; their existing suites have 270
and 3,587 dedicated-test lines, with no inline tests. The same CI run's Clippy failure was an
unnecessary cast of an already-`u64` layout bound; the cast was removed without changing the bound.

## Concurrent gallery reads — 2026-12-14

When the startup timeline was newer than the first page, its recovery and a synchronization
refresh both requested the same page. With shared query admission, only the position-aware recovery
reads while the refresh waits. The retained-window case kept offset 52,500. Clearing input before
submission restored the interrupted timeline, and the old read's late failure left it intact.

A controlled check covered 768 combinations of revision bursts, publication, completion and
disposal. Repeated status messages at the same revision preserved manual retry and the 250 ms
busy delay. A disposed search could no longer dismiss its successor's retry or resume polling.
The Windows x64 Debug client passed 18 interactions with controlled catalog responses, including
window reactivation, search replacement, workspace switching and notification retry. These
measurements cover query coordination and exclude disk throughput and model accuracy.

The viewport, refresh coordinator and search owner have 1,203, 121 and 374 production lines.
The modified snapshot, time-prefetch, refresh, search and viewer-position suites have 401, 407,
377, 446 and 2,144 dedicated test lines respectively. There are no inline tests.

## Material 3 Expressive controls

The [migration](../plans/material-expressive.md) comparison used the same Windows x64 Profile
runner and pinned SDK for `6858fcf7` and `75ab3c76`, before the rail glyph and filter footer
adjustments below. A synthetic 70,000-item layout supplied a 160-item window and 46 cached
JPEG thumbnails. Each pass collapsed, expanded and reversed the sidebar, entered selection,
checked and unchecked a photo, re-entered and cancelled selection, then switched to Albums
and back. Each version ran in five fresh processes with one first pass after gallery paint and
four repeats per process.

Times show Flutter build / raster work in milliseconds. Budget columns count frames with either
phase over 1/60 or 1/120 second. Flutter timings exclude desktop composition and display latency.

| Version | Frames | First P95 | Repeat P95 | All P95 | Worst | Over 60 Hz budget | Over 120 Hz budget | Peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Before | 10,419 | 6.97 / 1.59 | 6.98 / 1.67 | 6.98 / 1.66 | 21.57 / 45.48 | 18 | 322 | 196.7–212.6 |
| After | 13,888 | 4.00 / 1.06 | 5.24 / 1.28 | 5.06 / 1.25 | 19.94 / 16.67 | 9 | 120 | 206.9–216.4 |

Animating commands adds short frames, which affects the percentiles. Across 250 actions per
version, build time changed from 21.16 to 16.64 seconds and raster time from 10.07 to 11.04 seconds.
Two comparison batches also alternated the baseline and an intermediate build in opposite orders.
The sidebar accounted for 12 frames over the 60 Hz budget on the baseline, 25 on the intermediate
build and six with the stationary rail and search bar outside the animation builder. Median
spacing between builds varied from 6 to 15 ms within a run. These samples measure UI work with
controlled query responses.

The isolated client imported 116 files and found 46 exact groups and 15 similar groups. Each
list kept one live grid and restored the same card after scrolling 347 logical pixels. Both
accepted a return during entry. Toggling group selection kept the preview bounds. Maximizing the
window and restoring it took the similar grid from 869.6 to 1,652 dp and back to 869.6 dp.
The viewer toggled a favorite and assigned an album through its icon picker. The filter sheet
and smart album directory retained their controls across selection and dismissal. All 76 source
fixtures and 116 test copies retained their hashes.

The four selection commands kept their horizontal centers and 4 dp gaps when disabled, enabled,
hovered and keyboard-focused. A temporary dialog probe sampled the 48 dp loading indicator in
both themes. Pixels changed during animation and stayed fixed under reduced motion. Enter
activated the focused command and Escape dismissed the other dialog.

The rail check sampled 296 frames at 8 ms intervals across light and dark themes, including a
reversal during selection. Each gallery and album target kept its center and showed one glyph
matching its destination. In the filter tray at 150% text size, the English actions fit one row
with Segoe UI. The wider test font moved the clear action above the cancel and apply pair.
The English, Chinese and Japanese checks retained the selected dates and applied the filter.
The settings menu accepted a choice after reopening. Escape dismissed it without saving a change.

The unified screen, duplicate page and group transition have 2,104, 400 and 277 production
lines. The gallery header, selection actions and workbench have 593, 462 and 335. The affected
loading, motion, workspace transition, duplicate review and settings suites have 59, 232, 293,
547 and 1,331 dedicated test lines. These owners have no inline tests.

## Opening large originals

On Windows x64 with Flutter 3.50.3, each Profile process opened one decoded card from the
same ten-file fixture. Frame numbers paired the thumbnail transform and original opacity with
Flutter raster timings. The table gives the range of the slowest frame in each run while the
thumbnail was moving (flight value below 1). Four processes per image ran before the change
and five after it.

| Source | Before | After |
| --- | ---: | ---: |
| 7680 × 4320 | 75.6–77.2 ms | 13.5–16.3 ms |
| 4000 × 3000 | 24.5–29.2 ms | 10.1–14.8 ms |

Reading still starts on entry. For a matching thumbnail and an original of at least 3840 × 2160
pixels by area, the decoder can wait for 99% travel after releasing the file, capped at 200 ms.
On these samples, original pixels began appearing at 460–473 ms before and 465–471 ms after,
at the same resolution. Individual raster frames still took up to 77.7 ms once the thumbnail
stopped moving. Six returns 26–172 ms into entry completed without errors. Pointer input at
41 ms finished the transition immediately and the original was visible at 247 ms.

A separate 10,000-file mixed-size fixture reused image content. A Release import took 20.76 s,
with 1.90 s for the first thousand discoveries and 1.86 s for the last thousand. Six new
processes showed gallery pixels in 0.80–1.19 s, with the OS cache left intact. After warm-up,
140 switches across six navigation paths took at most 345 ms. The Profile repeat took at most
337 ms. Across 3,216 scroll frames, equal-height and square layouts respectively took 3.81/1.09 and
2.98/1.17 ms at P95 (build/raster). Neither layout had a scroll frame above 50 ms.
In the full fixture the 8K original began to appear at 477 ms (Release) and 495 ms (Profile).

From 41 distinct high-resolution JPEGs, 12 first-time filmstrip selections retained pixels
in every sampled frame (292 Profile and 298 Release). Original display took 128–176 ms and
127–187 ms respectively. Each input reported the known metadata warning and remained viewable.
Input hashes matched before and after the runs.

The source provider and viewer image have 176 and 324 production lines and no inline tests.
The 704-line read-lifetime suite checks file release, cancellation before decode, interrupted
motion and the upper bound on a stalled transition.

### Windows x64 repeat on 2026-12-26

Two fresh catalogs at `59c38b05` imported the same 10,000 mixed-size files in 21.27 and
21.81 s in Release. The first thousand took 1.97 and 2.03 s, the last 1.85 and 1.90 s.
Twelve new processes showed gallery pixels in 0.82–1.66 s with the OS cache intact. Across
280 warm switches the slowest path at P95 was Albums to Library at 337 ms. The longest
switch took 346 ms. Scroll times below show P95 build and raster durations in that order.

| Run | Scroll frames | Equal-height layout | Square layout | Frames over 50 ms |
| --- | ---: | ---: | ---: | ---: |
| Release, first run | 1,953 | 9.54 / 2.06 ms | 15.25 / 1.76 ms | 6 |
| Profile | 3,149 | 5.71 / 1.64 ms | 5.13 / 1.53 ms | 0 |
| Release, same binary | 3,109 | 4.05 / 1.39 ms | 3.99 / 1.38 ms | 0 |

All six long scroll frames were in rasterization. The second Release run had one 78 ms
build frame during navigation. Across six fresh Profile openings, raster time during the
thumbnail flight peaked at 16.57 ms. The 8K original still took up to 76.4 ms to rasterize
after motion ended. Twelve first-time filmstrip selections from 41 distinct JPEGs kept
pixels visible in all 339 Release and 340 Profile samples. All fixture hashes matched.

## Album navigation during analysis changes

Rebuilding saved workspaces while an album read was pending left the destination loading after
the read finished. Three controlled cases reproduced this with an unrelated index reset, an active
text filter and a cleared person. The workspace now accepts an unchanged query, reads a changed
scope once more and returns a cleared person to the People overview. Retry targets the updated
scope even when both reads fail.

On 2026-12-26 the Windows x64 Debug client held a completed Favorites read while a simulated
analysis setting changed. Favorites opened without a second read. Switching back to Library
before releasing the next read restored all 641 photos and re-enabled search. The test used
SQLite and isolated test images. Source hashes matched after shutdown.

The navigation and analysis projection owners have 388 and 72 production lines, no inline tests,
and 664 lines in the workspace suite.

## Library sessions and background work

Windows x64, Flutter 3.50.3, December 27–28, 2026. The comparisons used `b6ac5f55` and
`b8f4f545`. The [workbench](../architecture/0029-functional-workbench-navigation.md) retains four
browsing sessions and renders one bounded viewport. Tests reproduced lost navigation after
overlapping folder requests, an expired page during a date jump and a late error after switching
destinations. Only the current request can publish a page. Recovery retains committed changes.

### Browsing during updates

In Debug, a gallery of 641 photos stayed available during a 10,000-file import. Review opened six
times during the 51.7 s import. The page appeared in 45–65 ms and the queue in 297–424 ms. Eight
distant jumps and a restart retained 10,641 entries. The import set contained 72 distinct file
hashes. Paths, timestamps and file hashes matched before and after.

During quality scans, Review showed results in 353 ms in light mode and 501 ms in dark mode. The
first year in On this day stayed 14 logical pixels below the progress line. Holding and releasing
the album queries independently kept all three sidebar indicators at 18 × 18 logical pixels. The
centers aligned in both wide and 540 × 1,112 logical pixel windows. A collapsed section stayed
closed when a different album query finished.

### Navigation and rendering

The two Dart revisions used the same Windows host and Rust library with optimization level 2 and
debug assertions for isolated storage. The 10,000-file gallery had cached previews. Across five
Release launches each, time from process start to a decoded tile had a median of 858 ms
(818–1,240 ms) on the reference and 839 ms (818–927 ms) on the candidate.

Each path had 20 warm samples. The last column measures the first Flutter frame. The other
timings require the selected page and settled data, including a photo tile in Gallery and Review.

| Release path | Reference P95 (ms) | Candidate P95 (ms) | Candidate first frame P95 (ms) |
| --- | ---: | ---: | ---: |
| Open a folder | 136 | 133 | 22 |
| All photos | 125 | 122 | 16 |
| Albums | 238 | 242 | 18 |
| Gallery from Albums | 417 | 400 | 14 |
| Duplicates | 21 | 21 | 19 |
| Quality | 71 | 73 | 18 |
| Review | 412 | 404 | 17 |
| Settings | 26 | 26 | 21 |
| Gallery from Settings | 271 | 265 | 16 |

Profile P95 times in milliseconds, with build and raster measured separately.

| Interaction | Reference build / raster | Candidate build / raster | Builds over 16.67 ms, reference / candidate |
| --- | ---: | ---: | ---: |
| Navigation | 2.352 / 0.884 | 2.395 / 0.904 | 20 of 2,227 / 20 of 2,204 |
| Scrolling after five jumps | 1.535 / 1.025 | 1.512 / 1.093 | 0 of 1,458 / 0 of 1,381 |

No measured raster frame exceeded 16.67 ms.

### Windows accessibility

Passive updates previously replaced the timeline slider even within one query. Its identity now
follows the query, layout and scroll controller. The first interactive photo and staggered menu
items also enter traversal when they accept input, including the first frame at zero opacity. The
outgoing result and closing menu leave traversal when input stops.

Grouping every icon button with its tooltip hid the preferred-copy label and changed the
accessible name of an expandable folder. Only buttons named by their tooltip now request that
grouping. The preferred-copy action exposed the correct name after each of three changes.
All 11 Windows checkpoints passed, including an actionable source row while image slots
awaited data.

Two independent Windows readers sampled four Profile launches per revision. After the tooltip
change the candidate kept the same slider node during all 12 steady Gallery and Review intervals.
The reference replaced it during all 12. Of the reads that began after publication and ended
before the next switch, 42 of 42 found the slider on the candidate and 18 of 44 on the reference.

During 192 rapid switches one reader saw a partial tree once. A simultaneous read reached the
input and buttons. A separate run sampled every Flutter frame across 112 more switches. All
2,245 frames exposed a text field and at least 16 tap actions. Both Windows readers found
buttons and the input in all 202 reads contained within that run.

One run at `1c055ae8` exposed only the window containers despite 101 Flutter nodes. In separate
checks, a native UI Automation client attached when the window appeared or when the gallery was
ready. It found buttons and an input in all 249 candidate and 256 reference reads.

Both revisions had a limitation. A native client holding the object obtained before Flutter's
first frame kept seeing an empty container. A .NET reader starting at the Flutter child handle
also missed controls after startup. A second reader using the [activation protocol][activation]
could read controls in the same windows. These tests did not change the runner or SDK.

[activation]: ../architecture/0009-accepted-unified-gallery-ui-contract.md#validation-evidence

### Retained catalog

The Windows probes read a disposable schema 91 copy with 63,763 locations, redirected media paths
and no reads of original photos. The copy retained the album, 23 organization records and 364
history events. Digests of 62 tables holding user choices and history (130,780 rows),
relationship checks and original catalog hashes agreed.

Native timing probes measured catalog validation and the first page at a median of 7.10 s before
optimization (three processes) and 4.21 s after (five). Ordered page signatures agreed. In eight
further interleaved pairs with the same validator, the first Review read improved in every pair.
The median fell from 2.00 s to 1.66 s. Warm medians were 329 and 333 ms. Startup varied in that
experiment. Validation and the first page exceeded five seconds twice with the old query and
three times with the new one, reaching 8.71 s.

A separate Flutter-to-Rust check used a Release host and an isolated native build (optimization
level 3 with debug assertions). On the same catalog fixture, validation and the first 500 rows
with the initial layout took 3.84–3.90 s across five processes. Each process also read both
folder scopes, Favorites, an album, merged duplicates, Review and All photos. Nine distant seeks
preserved the requested position and query identity. The first Review read took 1.56–1.62 s. In
20 subsequent rounds, P95 times were 28 and 475 ms for the two folders, 410 ms for Favorites, 284
ms for merged duplicates, 378 ms for Review and 391 ms for All photos.

### Review scope

The workbench page went from 2,443 to 606 lines and the viewport controller from 1,211 to 386.
`LibraryBrowseWorkspaces` has 369 lines, `LibraryBrowseSession` 154, `LibraryOrganizationMode`
401 and `LibraryQueryPipeline` 297. The totals cover each changed handwritten file in full and
exclude generated code.

| Language | Production lines | Inline test lines | Separate test lines |
| --- | ---: | ---: | ---: |
| Dart | 24,171 | 0 | 21,013 |
| Rust | 2,337 | 117 | 1,411 |
| PowerShell | 0 | 0 | 576 |

[Recovery checks](r10-resource-recovery.md#library-session-recovery) cover committed changes,
user decisions and file integrity.
