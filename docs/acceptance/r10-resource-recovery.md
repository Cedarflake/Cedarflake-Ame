# R10 resource and recovery qualification

This record owns measurements and provenance for R10-02. The
[roadmap](../roadmap.md#r10--beta-readiness) owns its disposition.

## Scope and measurement setup — 2026-11-15

The baseline is `b943677c4884b9ad94a668b3eefbbfcf3917030c`, with the documentation-only
R10b activation at `3ec4708a`. The retained catalog contains 63,170 active locations across
`local-primary` and the existing demonstration root. Its semantic store initially contains
46,392 compatible feature records, and its classification cache contains 69,166 records.

Local verification uses the installed SDK, a Release Flutter entry and an optimized native library
with debug assertions enabled. A receipt binds the source commit, native hash, storage override and
measurement entry. The existing production native library is retained and restored by hash after
the owned client exits. SQLite online backups place the catalog, installation settings and derived
feature databases inside one leased acceptance scratch directory. Model files are reused read-only;
models are not downloaded, and source-media mutation is outside this workload.

The mixed session uses the existing gallery, folder, smart-album, favorite, album, organization and
duplicate workspaces, both gallery layouts, distant forward/reverse movement, viewer opening and
closing, cached semantic queries and occasional new descriptions. Two minutes of index warmup
precede the 60-minute interaction period. Client working set, private commit and handles are sampled
separately from owned analysis processes. Device-wide GPU allocation is recorded as shared-device
evidence. Application samples include retained details, compact geometry, decoded-image cache and
live-image counts, foreground read activity, indexing state and synchronization state.

Raw measurements and the scoped entry/launcher remain under ignored `build/performance/r10b-*`.
The resource sampler runs every ten seconds and records observed occupancy, not unsampled peaks.
The host guard stops the owned workload if available physical memory falls below 512 MiB.

## Preflight and source scope

The initial preflight used already-cached search descriptions and was closed normally before the
formal sustained-use measurement. Its source comparison covered 63,070 catalogued `local-primary`
locations and 16 bounded content-hash samples; none changed. The decoder cache approached its
existing 100 MiB ceiling. The formal workload adds uncached descriptions so native model loading is
also observed.

The old `cloud-primary` mapping was unavailable. The current location supplied for this stage resolves
to its image directory; the private mapping has been updated without changing the configured user
catalog. Cloud acceptance uses that scope and preserves placeholder availability.

## Current-root scanning and combined reads

The canonical read-only scan entrypoint ran against both mapped roots in one leased, initially empty
catalog. Native temporary storage was redirected into that lease: the host default temporary path
failed before scanning with `catalog_database_error`. No product code or source checks changed.

| Root and pass | Visited / accepted | Elapsed | Peak working set | Source hash samples |
| --- | --- | --- | --- | --- |
| `local-primary`, cold | 68,690 / 63,072 | 236.61 s | 84.88 MiB | 59 |
| `local-primary`, warm | 68,690 / 63,072 | 230.69 s | 77.50 MiB | 59 |
| `cloud-primary`, cold | 25 / 24 | 2.34 s | 56.04 MiB | 1 |
| `cloud-primary`, warm | 25 / 24 | 1.03 s | 55.98 MiB | 1 |

All source-hash samples remained unchanged. The first local pass recorded 138 camera-metadata,
170 capture-time, 86 metadata-parse and 678 unsupported-format issues without aborting the scan;
the repeated pass retained only the 678 unsupported-format issues. The first cloud pass deferred
24 changed source revisions; the repeated pass completed with no issues. The production catalog
loader then read 63,096 active locations across exactly two roots in 124 pages, preserving gallery
date order. This full-scan measurement is distinct from change-driven catch-up.

## Compact manifest measurements

The existing `tool/benchmark_gallery_layout_manifest.dart` ran serially with the installed Dart SDK.
It constructs 4,096-item chunks using synthetic location identities and geometry.

| Items | Existing storage | Build time | Primitive bytes | Bytes per item |
| --- | --- | --- | --- | --- |
| 79,013 | Flat | 48 ms | 5,925,999 | 75.00 |
| 250,000 | Flat | 85 ms | 18,750,024 | 75.00 |
| 1,000,000 | Hierarchical | 253 ms | 73,006,860 | 73.01 |

These are manifest construction measurements, not per-frame layout or media-memory measurements.
RSS differences across sequential cases include garbage collection, so they are not attributed to
retained manifest storage. The million-item case uses the existing hierarchical representation;
this measurement introduces no new layout or scroll authority.

## Preview storage and source safety

The canonical Release preview workload selected 512 locally readable locations from `local-primary`
and used a separate online catalog backup with a 64 MiB preview budget. All 72 compatible warm
requests reused their artifact across the 128/256/512 buckets. Cold P95 was 517/472/503 ms;
warm P95 was 472/461/486 ms. The first 128-pixel request was a 3,607 ms outlier.

Pressure population reached 57,229,504 bytes across 333 locations. Explicit reclamation took
194 ms and reduced usage to 53,668,191 bytes, below its 53,687,091-byte target. Regeneration took
133 ms; its immediate warm repeat took 134 ms and caused no boundary churn. No automatic
reclamation was observed during population. The workload finished in 172.94 seconds with
430.71 MiB peak working set, below its 1 GiB process limit. All 512 source-entry checks and
16 content-hash samples were unchanged; no preview request failed.

## Native interruption and recovery

Eight current native cases passed in disposable Windows Sandbox: interrupted move/copy receipt
recovery, original-content verification after a lost receipt, album/year movement and membership,
report-only retry, exclusive file locks, unavailable roots, interrupted deep-scan continuation, and
handoff of temporarily locked media from authoritative scanning to incremental synchronization.
The native test executable SHA-256 was
`3307c80cff79b6310c55bb3200abc6d031216d89ccaa17ebefb3930cae011801`.
Each case selected exactly one test and reported zero failures and zero ignored cases.

The lost-receipt fixture originally assumed that rewriting bytes while restoring modification time
must change Windows ChangeTime. This Sandbox retained the same ChangeTime. The fixture now checks
the required behavior independently of that timestamp: unchanged content can be rebound; changed
or unproven content remains uncertain, cannot be published, and cannot be replayed. Identity,
length, modification-time, persisted state and final-byte assertions remain. Production recovery
still hashes the destination against its durable original-content proof. The affected dedicated
fixture contains 196 lines; the unchanged production recovery owner contains 198 lines.

Inputs were mapped read-only and copied to guest-local storage. Networking and clipboard redirection
were disabled. A separate evidence-only output mapping was added after all fixture processes exited
and their executable was removed. The owned Sandbox then stopped and leased scratch storage retired.

## Compatible index reuse and process interruption

The isolated catalog's 63,172 active locations contained 46,331 distinct compatible indexed
contents, 1,595 distinct contents beyond the existing image-input dimension limit, and two
locations without a current published fingerprint. The audit found no unexplained missing
compatible feature. The feature store contained 46,392 records, one compatible 768-dimensional
model identity and 166,268,928 accounted bytes; its storage budget was not reached.

The Release client was interrupted at two actual pending searches. Terminating its owned text
worker returned `classification_worker_exited` in 779 ms; an explicit retry completed in 3,366 ms
using 46,331 indexed contents. Terminating the client during a separate worker initialization
left no owned analysis process. A new client reopened the same isolated catalog and feature store,
reached usable gallery content in 4,624 ms, and completed all 20 search requests without an error.
The first three scope reads took 1,397–1,833 ms; the complete series had median 758 ms and
P95 1,712 ms. Final client working set was 299 MiB, retained details were 500 and live images were
five. No reindex was required. All 63,070 mapped source entries and 16 sampled content hashes
remained unchanged, and the production native library was restored after the owned processes exited.

## Capacity admission coverage

At `262c8d06`, [Quality / CI](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/43629299659)'s
Remaining lane passed both capacity-policy cases and both
application-scheduler cases. They exercise CPU/GPU eligibility, unavailable capacity, physical and
commit headroom, immediate pressure downgrade, the continuous 30-second recovery requirement,
foreground work alongside image work, cancellation, and confirmed retirement before serial
replacement. This uses the existing controlled capacity boundary; no workstation-wide memory
exhaustion or threshold change was introduced. The same run's Catalog lane failed its existing
ten-second migration timing assertion at 10.118 seconds; the schema-proof follow-up below records
its repair and subsequent passing full run.

## Schema proof cost

Current catalogs usually retain the exact admitted DDL text. `schema_object_sql_matches` now
accepts byte-identical definitions before performing its existing SQL canonicalization; differing
definitions still use the same quoted-token-preserving comparison. All structure and authority-row
proofs remain, with no persisted proof cache or altered migration order.

The same local Debug migration fixture measured 6.009 seconds before and 4.983 seconds after,
with exactly one full validation in each run. One hundred validated reopens took 991/994 ms total,
with maximum single reopen 11.55/11.76 ms. The original ten-second validation and one-second
individual-reopen assertions passed unchanged. All six schema-shape cases passed, covering
missing objects, literal values, quoted tokens, foreign keys, column order and plain-index shape.
At `763f8e6b`, the complete [Quality / CI run](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/43641282085)
passed, including the previously failing Catalog lane. This run predates the live-move repair.

## Sustained-use results

The completed session ran 118 mixed-operation cycles over 60.4 minutes after the two-minute
warmup. All 94 cached descriptions and 24 new descriptions succeeded, with no Flutter or analysis
error. Cached-description P95 was 1,646 ms; new-description P95 was 5,542 ms and maximum was
5,847 ms. These requests followed workspace switches and include result publication/layout.

| Resource | Median | P95 | Observed maximum |
| --- | --- | --- | --- |
| Client working set | 560.72 MiB | 598.15 MiB | 619.14 MiB |
| Client private commit | 736.54 MiB | 799.56 MiB | 832.14 MiB |
| Sampled worker working set | 378.33 MiB | 378.87 MiB | 628.48 MiB |
| Sampled worker private commit | 367.08 MiB | 420.98 MiB | 1,007.70 MiB |
| Client dedicated GPU memory | 192.86 MiB | 199.65 MiB | 212.96 MiB |
| Client handles | 976 | 1,045 | 1,089 |

After the initial warmup, successive ten-minute private-memory medians were approximately
713, 744, 738, 755 and 758 MiB. The decoded-image cache stayed below its 100 MiB limit;
retained detail counts stayed within 160–500. Preview files reached 13,991,606 bytes and
compact geometry remained 3,604,944 bytes. Twenty-five owned worker process identities were
observed; they retired between searches rather than accumulating. Device-wide GPU usage peaked
at 1,685 MiB, including other applications. Minimum host physical/commit headroom was
4,676/5,194 MiB. These samples show a bounded working range for this workload.

Clearing a pending search took 13 ms and left no semantic result attached. Normal window close
left no owned analysis worker. The same isolated catalog restarted successfully and reused all
46,333 compatible indexed contents; 20 search requests had median 767 ms, P95 1,256 ms and
maximum 1,349 ms. This restart's usable-gallery time was 8,965 ms while synchronization resumed,
above R10-01's five-second fresh-process target; the earlier interruption restart was 4,624 ms.
The slower restart remains a timing observation to locate, not a changed startup target.

At `1d54c6fd`, the optimized acceptance DLL
`1dc87e8518c17b6bb74c1bca63169859ccafe2427c75a493b039d5b8727afa26`
ran five fresh processes against one new retained-catalog copy. Process-to-decoded-gallery times
were 5,657 / 4,891 / 4,620 / 4,582 / 4,559 ms. The first launch generated previews and consumed
14 journal observations with two catalog mutations; those observations do not isolate the reason
for its 657 ms target overrun. This series did not reproduce the earlier 8,965 ms restart, but the
first result still exceeds five seconds. All five clients closed normally, all 63,070 source
entries and 16 sampled hashes matched, and the production DLL was restored by hash.

A second new scratch copy, without recompiling, measured 5,448 / 4,730 / 4,578 / 4,562 / 4,640 ms.
Both series began without copied preview files; each first launch generated previews and reconciled
the two pending locations. The eight subsequent fresh processes reused those previews and all
reached decoded gallery content within five seconds. The 5.45–5.66-second empty-preview-store
launches remain distinct measurements; neither compilation nor preview generation alone has been
established as the cause of the difference. This comparison changes no startup target. The second
series also preserved all source-state/hash samples and restored the production native library.

The two initially unindexed locations obtained compatible features, leaving 1,595 distinct
contents beyond the existing input-dimension limit and no unexplained eligible gap. The store
accounted for 166,276,096 bytes and did not reach its budget. A read-only checkpoint taken about
18 minutes into the process matched all 17 durable decision/history tables after shutdown and
restart, including 24 album bindings, 20 exact-duplicate decisions and 33 file-operation items.
This checkpoint covers the remainder of the session and restart. All 63,070 source-entry checks
and 16 sampled content hashes matched the pre-run state. The production native DLL was restored
by hash and the leased catalog/cache copy was retired.

## Startup and retained-root recovery

At `1d54c6fd`, retained-root R2c-M preparation measured 3,181 ms opening the isolated catalog and
352 ms reading the two root-scoped pages and initial manifests, for 3,533 ms combined.
The original one-second combined assertion reported five passing cases and one timing failure
after inventory and source-safety checks. On 2026-11-15, the accepted R10 alignment replaced that
combined limit with five seconds for startup including initial reads and one second for those
cached reads after catalog validation. The revised entrypoint records both windows and catalog
opening separately; the historical failed measurement remains unchanged.

At the same `1d54c6fd` revision, Release executable
`b14b0084ce3926942c1c5627547cd18c9043a5579d30c1e7fb97c0712550dd48`
completed both retained-root inventories below their unchanged 45-second limits:

| Root | Entries | Candidates / unchanged | Total | Source pages | Repository work |
| --- | --- | --- | --- | --- | --- |
| `local-primary` | 68,690 | 2 / 68,688 | 17,870 ms | 11,039 ms | 6,831 ms |
| `cloud-primary` | 25 | 0 / 25 | 93 ms | 6 ms | 87 ms |

Neither inventory was cancelled or backpressured. The separately enclosed repeated pass preserved
all directory-entry metadata, placeholder state and scan rows. Peak Job Object memory was
119,713,792 bytes, below its 2 GiB limit. Small reports were exported before the leased catalog was
retired, including after the retained timing assertion failed. The controlled Release phase passed
25 live changes with P50/P95 351/356 ms, 577 image observations coalesced into 96 rows, 26 ms maximum
foreground poll, 3,553 ms independent-process recovery and 2 ms shutdown. No full-scan row was added.

The revised entrypoint at `2da11054` used Release executable
`5122f19e8910f28de87dd76ec9b3a8a4e6b4b905ea2d0f790be4e852cdbdf9ba`.
Its first run exceeded the local inventory limit at 62,896 ms. A subsequent run completed
`local-primary` in 40,548 ms and `cloud-primary` in 136 ms, with the same entry/candidate counts
as above, no cancellation or backpressure, and unchanged source metadata, placeholders and scan
rows after the repeated pass. Peak Job Object memory was 118,214,656 bytes. Its controlled phase
passed 25 live changes at P95 437 ms, 578 image observations coalesced into 96 rows, 39 ms maximum
poll, 5,896 ms recovery and 4 ms shutdown.

That second run failed the five-second startup assertion at 8,821 ms, including 7,873 ms opening
the catalog. The four individual page/manifest reads totalled 945 ms; the final cached-window
assertion and success report were not reached. The complete entrypoint reported five passes and
one failure. Both retained-catalog seeds had 1,036,095,488 bytes, matching the earlier preparation.

A separate temporary timing build based on `2da11054`, native SHA-256
`a296b773c765e21315e22e09b2dd34eec40ea55025902fb5b0fefc7ac1cb3379`,
measured 7,767 ms for full schema/row validation: 24 ms for structure, another 2,217 ms for the
journal/relationship proof, 2,623 ms for classification and 2,903 ms for remaining checks.
Classification included 187,012 historical predictions, with 2,614 ms reading and validating
them and 1,435 ms inside per-prediction validation. This empty-preview scratch launch reached
usable content in 15,162 ms. All 63,070 source entries and 16 sampled hashes remained unchanged.
The temporary timing edits were removed and the production native library was restored by hash.

The workstation retained a running game throughout these repeats; the second run began at 18%
sampled total CPU load. Separate read-only query samples predominantly ran on efficiency cores.
These failures remain recorded separately from the quiet-host comparison below; no startup,
cached-read or recovery limit changed.

The quiet-host recheck at `8aa1fd5f` began at 9% sampled total CPU load with no game or Ame client
running. Native inputs were unchanged from `2da11054`; the recorded clean-source receipt and
SHA-256 above verified reuse of the same Release test executable. The canonical R2c-M
`-ValidationOnly` admission checked the roots, cloud acknowledgement, physical separation and
fresh storage. The six native selectors then ran under the same Job Object ownership, ten-minute
deadline and 2 GiB bound, without invoking Cargo or rebuilding. All six passed.

| Measurement | Result | Existing limit |
| --- | --- | --- |
| Catalog opening and initial gallery reads | 3,634 ms, including 3,273 ms opening | 5,000 ms |
| Cached root pages and initial manifests | 360 ms | 1,000 ms |
| `local-primary` metadata inventory | 19,844 ms: 12,948 ms source pages, 6,896 ms repository work | 45,000 ms |
| `cloud-primary` metadata inventory | 98 ms: 6 ms source pages, 92 ms repository work | 45,000 ms |
| Peak Job Object memory | 99,938,304 bytes | 2,147,483,648 bytes |

The initial reads returned 524 details and 4,120 manifest items from 63,094 root-scoped items.
Local inventory retained 68,690 entries, two candidates and 68,688 unchanged entries; cloud
inventory retained 25 entries, 24 candidates and one unchanged entry. Both completed without
cancellation or backpressure. The isolated seed catalog contained 1,036,103,680 bytes; queue growth
was two rows. The separately enclosed repeated pass preserved directory-entry metadata, placeholder
attributes and scan rows. Controlled recovery retained 25 live changes at P95 354 ms, 578 image
observations coalesced into 96 rows, a 24 ms maximum poll, 3,564 ms independent-process recovery and
1 ms shutdown. Owned processes exited and leased scratch storage was removed. The production DLL
retained SHA-256 `5b41a66008e2610e076cd68a5821bef6f711bac9ce5d411be9ecdceebc83d04f`.

## Retained diagnostic observations

The first formal mixed session stopped after approximately 24 minutes: cycle 26's uncached text
query reached the worker initialization deadline and returned `classification_worker_timeout`.
The client exited normally and left no owned analysis worker. All 63,070 mapped source locations
and 16 bounded content hashes matched the pre-run state. Three isolated starts of the same text
worker completed in 1.76–2.51 seconds; the mixed-session cause was not isolated.
The subsequent complete session above did not reproduce it; the cause of the isolated timeout
has not been attributed to a repaired defect.

The current R2c-R entrypoint stopped before its first production-coordinator fixture because native
child-directory creation under its guarded KnownFolder root returned Windows error 5. The same
owned directory admitted .NET and command-interpreter creation. Releasing its root handle, changing
normal/extended path spelling and removing the process-local compatibility layer did not resolve
the failure. Existing safeguards remain unchanged.

The same 19 selectors from the canonical R2c-R matrix were then run with the current native
executable inside disposable Sandbox storage. Seventeen passed, including 100 unchanged startups,
million-record bounded parsing, closed-process catch-up, concurrent lane scheduling, shutdown,
blocked I/O cancellation, root replacement, same-volume root isolation and placeholder handling.
Closed-process create/modify/rename/move/replace/delete had P50/P95/maximum 557/583/583 ms,
six durable source ranges, zero inventory runs, zero source enumeration and unchanged scan rows.
The initial live-change and overflow failures are followed up below. This native matrix execution
does not establish a successful run of the host's guarded R2c-R wrapper.

## Live move continuity and overflow follow-up

Windows reported an across-directory move as separate removal and creation observations. When
removal published first, the later creation no longer had the original asset identity. The live
removal owner now resolves that exact Windows identity inside the pinned root and publishes the
relocated file through the existing guarded delta. The inverse ordering also removes the old
location when the destination is already current. Genuine deletion and movement outside the root
retain ordinary removal; no source is moved by this lookup.

Sandbox native executable `9fa9ed2a442745239a47bd5cc6347348540d6d2812a0dcbff6deeb96749d3b5f`
passed both notification-order regressions, real deletion, native containment and unsupported-
identity cases. The shared lookup extraction also retained all four directory-recovery cases in
the preceding build. Actual create/modify/rename/move/replace/delete observations retained their
expected identity and source state, with median 776 ms and maximum/P95 983 ms.

The subsequent Release executable
`65e4b1a7d6a5a0c58a719ba7e09a07548c5c2971813dc3fde514c51b73bb3aca`
passed the complete live/event-storm case. Six live changes had median 494 ms and P95/maximum
634 ms. The 96-path storm coalesced 708 observations into 97 rows, including the new parent
directory's subtree intent, and became visible in 8,807 ms. Each storm image was opened once;
the preceding six operations used nine content opens across their independently admitted
notifications. The fixture now measures those workloads separately instead of assuming three
content opens for six different operations. Its live reads remain bounded by admitted work;
storm reads retain the exact one-open-per-image assertion. There were 111 affected-path entry
reads against the existing 192 limit, zero root enumeration, zero inventory/P2 work and no new
scan rows. All affected and unrelated source snapshots remained unchanged.

The overflow fixture now uses a genuine LiveOnly baseline and 8,192 interleaved writes across
256 paths, exceeding the 4,096-observation ingress bound. A fixed empty connected-journal fixture
had incorrectly claimed coverage; the former 768 writes also did not reliably overflow. Recovery
ran once while all 25 foreground changes completed under the same active authority, with median
301 ms, P95 322 ms and maximum 332 ms. Convergence took 9.998 seconds. All source snapshots and scan
rows remained unchanged. Exact inventory counts include the five retained baseline files, one
foreground file and two directories; independent metadata rechecks are counted separately from
inventory-owned candidates. Existing one-second P0, 4,095-entry read-page and 3,072-queue-row bounds
remain unchanged.

The affected incremental facade has 1,353 non-test lines and its existing dedicated test owner
has 3,860 lines; the new relocation owner has 86 production lines and 62 dedicated test lines.
The local-files facade retains 2,547 lines before its 3,376-line inline test module, including
existing test instrumentation. Production changes are module declarations; the inline test registry
also admits their exact private Windows-only declarations. Native identity lookup
has 69 lines; file containment has 75 production lines plus test-module wiring and 51 dedicated
test lines. Directory recovery now has 123 production lines plus test-module wiring. No broad
facade decomposition or schema migration is part of this repair.

## Replacement continuity fixture

R2c-M now establishes its root and identity through production scanning. Its LiveOnly process
interruption retains a typed uncovered watcher gap before exiting, so the next process has the
recovery authority required by ADR 0024. Native gap admission and journal-backed catch-up remain
covered by the R2c-R results above. The former fixture expected ordinary startup to authorize
inventory without retained gap evidence, a behavior superseded by that contract.

Storm coalescing counts the 96 affected image paths, excluding independently completed parent-
directory notifications. Diagnosis found two completed subtree records for the parent and exactly
one record per image. Final-state checks now require the last written dimensions, including the
offline modification; latency and queue bounds remain unchanged.

Sandbox executable `6d1b8957e54acc863f65ed9850099970489aa0d703f3c6b35ac2e4b91202902c`
passed this focused Debug run: 25 live changes at P95 886 ms, 603 image observations coalesced into
96 rows, independent-process restart convergence in 4,359 ms, shutdown in 11 ms and unchanged
full-scan rows. The dedicated fixture now has 1,311 test lines and no production code. The Release
retained-root measurements and passing revised timing windows are recorded above.

## Source-loading verification

At `1d54c6fd`, [Quality / CI](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/43653112176)
passed Static, Flutter, Scan, Accessibility, Windows production build and all Rust partitions except
Remaining. That partition passed 1,255 cases and failed two source-loading checks: the private
Windows identity and relocation modules were absent from the exact module registry.

The registry now admits both declarations without changing the validator. Its dedicated 479-line
test owner covers the current declarations and rejects missing, duplicated, public, differently
conditioned, alternate-path, generated and inline replacements. All seven module-topology cases and
the owning-function enumeration check passed locally; no source enumeration was admitted.
At `c06396d4`, the complete [Quality / CI run](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/43657241957)
passed, including Remaining. The subsequent `4be864ba` change updated documentation only.
At `2da11054`, the complete [Quality / CI run](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/43687989878)
also passed, including all Rust partitions, Flutter tests, Static,
Accessibility and the Windows production build. The separate real-root recheck above used that
revision's unchanged native inputs; subsequent changes update documentation only.

## R10b closeout — 2026-11-15

R10-02 delivered the 60-minute resource workload, compatible-index restart reuse, preview-budget
reclamation, interruption/recovery coverage, both retained-root inventories and the three compact-
manifest scales. The bounded native recheck above closes the revised startup/cached-read comparison.
Production changes preserve identity across unpaired move notifications and avoid redundant schema
SQL canonicalization; recovery fixtures now exercise retained gap authority and native source-loading
boundaries. Applicable full CI passed at `2da11054`.

The host's guarded R2c-R wrapper still encounters Windows error 5; the same native matrix was
completed in disposable Sandbox. Empty-preview-store starts measured 5.45–5.66 seconds, some
mixed-workload search requests exceeded one second, and one earlier worker initialization timed
out without recurrence in the completed session. Those observations retain their measurements and
scope above. Performance thresholds and accepted UI behavior remain unchanged.

## R10b integration — 2026-11-16

[PR 66](https://github.com/Cedarflake/Cedarflake-Ame/pull/66) was squash-merged as
`121786ebabfa96a5a7297f8cd2e9b153ea0b3428`. Review covered all 24 changed files at
`cc4f866e84e3c4d30cc4e2b3e86df706ec776a96`, their admission/publication call chains and the retained
native evidence, with no new blocking finding. The review checked notification ordering, actual
deletion, root containment, file-state revalidation, schema comparisons and recovery assertions.
The native inputs remain unchanged from the validated `2da11054` revision.

The PR's [Quality / CI run](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/43798952656)
passed all four Rust partitions, Flutter tests, Static, Windows Scan, Windows Accessibility,
the production build and the aggregate Windows Gate. Release and synthetic workload jobs were
not selected by this run. The closeout observations above retain their original scope.

All 24 reviewed paths matched the merged tree before the local and remote
`codex/r10b-resource-recovery` branches were deleted. The independent security documentation from
`c1f84b70` remains in `main`. The roadmap owns the next slice; this integration starts no later stage.

## Completed fallback history after inventory retirement, 2026-11-27

A retained isolated catalog failed startup after a registered folder was removed. Its completed
fallback and retired recovery authority remained valid, but the root cascade had removed the derived
inventory run. Startup validation now accepts that terminal receipt after root removal or normal
bounded inventory cleanup. A retained run still requires completed enumeration and absence checks;
an unretired authority remains invalid for a completed control. No schema or data migration is added.

The rebuilt Windows Release client reopened the same catalog without repairing its rows or resetting
data, retaining 104 locations, 90 distinct images and two manual albums. Native library SHA-256 was
`3cab5401e7c644f247112f96607118d4589b9c3a84b21838a0a5ea12d5f51eff`.
Source collections were mounted read-only in Windows Sandbox. The production validator contains
90 lines and no inline test cases; its new dedicated lifecycle fixture contains 205 lines.

All seven focused `first_import_fallback` tests passed, covering root removal, terminal cleanup and
rejection of unretired authority or incomplete retained inventory. Local compilation with the default
test debug symbols exhausted memory; the focused run disables debug symbols for the Ame crate only,
retaining all features and assertions. Hosted integration is included in the Beta 2 qualification below.

## Interrupted folder relocation, 2026-11-29

Beta 1 could retain an unfinished journal baseline after replacing its source namespace. Reopening
that catalog failed the baseline contract. The repair shares transactional inventory retirement
between explicit reassociation and background relocation, and admits only the matching retired-
generation residue during startup. Current validation still gates commit; albums, decisions,
published locations and operation history are retained. Retired authority remains readable after
its execution baseline is released and cannot authorize new work.

Six focused relocation cases passed for repeated relocation, same-path reassociation, reopen,
atomic rollback and rejection of unrelated damaged state. A production retained-source case also
passed: an active authority without its baseline is rejected, while retired authority releases its
source exactly once. The affected Sandbox catalog reopened with 104 locations, 90 distinct images
and both manual albums; the Quiet Places album retained 25 images.

Closing capture now replaces the single checkpoint slot only after proving the previous generation
has retired; historical journal evidence remains intact. Three focused cases passed for repeated
generations, reopen, rejection of unretired owners and rollback after a late closing failure.

The same catalog exposed a failed journal-to-inventory handoff: an existing baseline retained its
consistency-audit control origin, and the live-gap transfer rejected it even with no pending claims.
Fallback admission now promotes that exact control atomically while retaining its inventory and
lease. Empty gap transfers return without claiming authority; actual pending gaps still require
independent recovery authority. Four new cases passed for leased completion across reopen,
rollback, unrelated origin rejection and refusal to consume a pending gap as baseline evidence.
The existing journal-trim transfer and interrupted-inventory fresh-pass cases also passed, including
discovery of an image added while the application was closed. These checks total 16 focused cases.

The production Release client reopened the original affected Sandbox profile, completed both roots,
and displayed both as synchronized. Normal exit and a second launch retained that state with no
notification error. The catalog still contains 104 locations, 90 distinct images and both albums;
the Quiet Places album remains browsable with 25 images. All rows in the 42 organization tables
match the pre-repair copy, including 33 organization records and four history entries. SQLite's
quick check returned `ok`; there are no active recovery authorities or pending/retry queue entries.
One root uses completed metadata fallback with its failed journal evidence retained; the other has
current journal continuity. Original source mounts remained read-only, and no catalog rows were
manually repaired or reset. The verified native library SHA-256 is
`2403073949c1406c02cdaabf9e0c992203b7ffc0ecf917b4ff2251f74b4fcc02`.

Affected production owners contain 2,576 lines in `metadata_inventory`, 1,315 in `change_queue`,
462 in `baseline_lifecycle`, 301 in `root_location_recovery`, and 248 in `scan_admission`.
The extracted/new authority, retirement, legacy-residue, checkpoint, baseline-control and gap-transfer
owners contain 260, 200, 116, 103, 53 and 112 lines respectively. They add no inline test cases.
Dedicated relocation, legacy, checkpoint, retained-source and fallback test owners contain
298, 143, 249, 182 and 372 lines respectively.

Known blocked-folder causes use the existing notification surface in English, Simplified Chinese
and Japanese. The 23 focused behavior cases and the complete
[CI run for `bac4260f`](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46220391530) passed.
The native recovery changes passed the complete
[CI run for `6c3c93f1`](https://github.com/Cedarflake/Cedarflake-Ame/actions/runs/46227005024),
including all four Rust groups, Flutter tests, Windows scan, accessibility, static checks and the
production Windows build. Beta 2's tagged source `3ad8601e` adds only documentation formatting to
that application revision; package qualification is recorded in the
[Windows release record](unsigned-windows-release.md).

## Organization archive resource admission — 2026-12-06

The archive staging change is based on `32361aa7a770c4002fb5e7737a4195edee32b9a1`.
Its capacity policy is owned by
[ADR 0031](../architecture/0031-portable-organization-archives.md#restoration-admission).
Export, input handling, record framing and version compatibility match that baseline; no cumulative
archive-size or record-count limit was added. Page counts use SQLite-compatible unsigned 32-bit
reads with wider arithmetic, without changing dependencies or the persistent schema.

The staging-only baseline `2adc59e5068180ec2fde06327984eb43f4f1779e` passed all 76 selected native
archive cases with zero ignored cases in 108.22 seconds. They cover
streamed export, legacy conversion, corruption, inspection, restoration, atomic rollback, cancellation,
unchanged input and catalog state, and removal of staging files. The initial 75-case run passed 74:
the window-growth fixture only reached its initial page ceiling and failed the assertion requiring
growth beyond it. Increasing the fixture payload preserved that assertion. The final run includes
the additional no-growth completion case and the retained-headroom policy.

The new capacity cases exercise these outcomes with real SQLite files and simulated available space:

| Boundary | Observed result |
| --- | --- |
| Small valid archive with 8 MiB available | Inspection completes and staging is removed on retirement. |
| Capacity falls to zero, then returns | Inspection stops without changing input or live catalog; the same archive succeeds after capacity is restored. |
| Initial 2 MiB budget followed by more free space | One hundred 32 KiB evidence records commit beyond the initial page ceiling. |
| Buffered pages on an 8 MiB simulated volume | Fifteen 400 KiB records commit; twenty are rejected. Repeated refreshes preserve 1 MiB of headroom; the page ceiling and physical file stay within 7 MiB. |
| No capacity for additional pages | Validation and commit finish at the admitted page ceiling while preserving the 256 KiB operation reserve. |
| Rolling window and bulk validation | Streaming advances beyond the initial window; a bulk update can exceed the streaming ceiling within actual capacity. |
| Capacity probe failure | A distinct unavailable-space error is returned. |

All seven archive-section widget tests passed, including both capacity errors, absence of restore
confirmation after failure, and successful reinspection through the existing Retry action.
Localization verification passed for 1,068 messages across Simplified Chinese, English and Japanese.
The repository format check, Dart analysis and all-targets/all-features Rust Clippy check passed
without changes or diagnostics; Clippy denied warnings.

Native tests ran serially with all features and a leased scratch directory for temporary files.
The root test crate used the command-scoped `profile.test.package.rust_lib_cedarflake_ame.debug=0`
override; debug assertions remained enabled. These results cover synthetic fixtures and component
interactions, not a multi-gigabyte backup, packaged application interaction or a complete hosted run.
No production catalog or original media was used, and no physical volume was filled for testing.

Affected production files contain 219 lines in staging, 213 in storage budgeting, 242 in
classification validation, 136 in general validation and 59 in archive message mapping, with no
inline test cases. Dedicated staging, storage-budget and widget test files contain 709, 301 and
329 lines respectively.

### SQLite temporary-file admission

The operation-owned VFS extends the baseline policy to sorter files, materialized results, temporary
tables, restore WAL and shared-memory growth. Anonymous files use a private directory beside the
catalog. Existing native locking, synchronization, catalog identity proof and transaction admission
remain in place; ordinary catalog connections and export retain their earlier storage behavior.
There is no schema, dependency or backup-format change.

The combined implementation passed 83 archive cases in 104.46 seconds and 19 retained-connection
cases in 23.90 seconds, with zero failures or ignored cases. After narrowing the archive connection
wrapper to shared SQL access and borrowed transactions, all nine restore-write cases passed again
in 18.71 seconds. The retained-connection cases preserve identity replacement
rejection, write admission, transaction/statement checks and opening diagnostic order after extracting
the shared session-opening owner.
The final absolute-volume-path correction passed all six storage cases again in 0.88 seconds.

| Boundary | Observed result |
| --- | --- |
| Real external sort of 4,096 records with 4 KiB payloads | SQLite writes a disk sorter exceeding 1 MiB in the private directory. The input remains byte-identical; closing the final connection removes the directory and named VFS without changing the default VFS. |
| Same sort with 4 MiB of simulated free capacity | Growth stops with the insufficient-space error while retaining at least 512 KiB. Freeing capacity permits the same database to complete the sort. |
| Two temporary tables competing for 3 MiB | The first table fits and the second is rejected against their shared capacity. All temporary files retire; a failed capacity probe retains its distinct error. |
| Cancellation after observed sorter spill | SQLite interrupts the query, the private directory is removed and the input remains byte-identical. |
| Preallocation and direct file extension | Advisory size/chunk hints allocate nothing. An admitted 512 KiB extension is exact; further growth at zero capacity fails while overwrite and truncation still succeed. |
| Native write reports a full disk after admission | The failure retains the insufficient-space error even when the previous capacity probe succeeded or the write only overwrites existing bytes. |
| Space disappears during restoration | The write transaction rolls back revisions, decisions and restore receipts. The input is unchanged, staging retires and retry restores successfully. |

The initial volume-model fixture used directory-entry lengths, which Windows cached while sorter
files were still open. It understated occupied space and violated the reserve assertion. Measuring
through fresh file handles fixes that fixture without weakening its reserve. The restore failure
fixture checkpoints and truncates its reusable WAL before injection so the tested commit must
allocate new space; cached write allowances are refreshed at connection admission and before commit.

All seven existing archive-section widget cases passed with the regenerated messages, covering
capacity failure, blocked restoration and successful reinspection through Retry. Localization
validation covered 1,068 messages in Simplified Chinese, English and Japanese; the source-localization
check, Dart analysis and repository format check passed with no diagnostics or formatting changes.
The final all-targets/all-features Clippy check passed with warnings denied.

These checks use actual SQLite files with simulated capacity, not a filled physical volume. They do
not establish multi-gigabyte backup throughput or packaged-application acceptance. The focused native
commands retain all features, serial execution, debug assertions and the root-crate-only debug-symbol
override described above. Temporary fixtures use the repository's leased scratch owner.

The catalog facade contains 2,888 lines including existing test instrumentation; the extracted
session-opening owner contains 69. Temporary-storage composition, volume allocation, budget, native
file callbacks and VFS registration contain 122, 40, 123, 350 and 150 lines respectively. Staging,
page budgeting, association and restore writing contain 245, 217, 88 and 104 lines. These production
owners have no inline test cases. Dedicated spill, restoration and staging fixtures contain 356,
362 and 709 lines; the reused connection fixtures contain 267, 351 and 132 lines.

## Model retirement after search — 2026-12-15

In the Windows x64 Debug client, two uncached descriptions reused one text process. With three
isolated files and CPU inference, the process retained 365–368 MiB of private memory after the
second search. At `1a825af2` it survived both two-second release checks. Ending idle reuse on
system interruption gave the following times from signal dispatch to observed worker exit.

| Signal | Before | After |
| --- | ---: | ---: |
| Suspend sent to the test window | 16,165 ms | 166 ms |
| Flutter memory-pressure callback | 14,899 ms | 26 ms |

The client resumed between cases and searched all three indexed locations again. No worker
remained on close and source bytes were unchanged. The focused scheduler regression preserves an
active search across both signals and releases its encoder when that search finishes. All 30
selected scheduling, dispatch, residency, runtime and capacity checks passed.

## Sustained browsing during indexing — 2026-12-15

The Windows x64 Debug client scanned 641 isolated files with 77 distinct contents. All 41
JPEGs with malformed EXIF offsets reported the expected metadata warning and remained searchable.
Automatic reads of published results interrupted the analysis that produced them. Each comparison
below isolates one refresh path over about 70 seconds without input, after the initial page loaded.
The counts are transitions into foreground reads.

| Workspace | Before | After |
| --- | ---: | ---: |
| Gallery | 24 | 0 |
| Albums with smart categories | 23 | 0 |
| Gallery after visiting duplicates | 39 | 0 |

After returning from duplicates, the gallery still received 64 revisions in the second run.
Initial queries and scrolling to missing rows retained priority. In the same mixed workload,
the first switch from GPU to CPU took 283 s before the duplicate-list change and 116 s after it
to return search coverage for all 641 files. Ten-second samples saw 14 and 2 distinct worker
processes respectively during those intervals. These times include building CPU-specific features.

One run stopped on an unexpected `semantic_cancelled` during reference search in cycle 33.
A replay recording session boundaries completed 229 cycles in 60.1 minutes. Its three automatic
category changes occurred between searches. All 153 descriptions and 76 references covered
their eligible locations (641 and 640 respectively). The run included 45 deliberate cancellations,
184 viewed locations and six device changes. CPU coverage took 111 s on first use and 1.03 s on
reuse. SHA-256 matched for all 641 inputs.

Across 357 active samples the client used a median 714 MiB private commit and 197 MiB dedicated
GPU memory, with 941 handles. Private commit medians rose from 663 to 741 MiB across the first
and last ten minutes. The decoded cache stayed below 100 MiB, previews reached 17.1 MiB and at
most two workers were observed at once. No workers remained after 70 seconds idle. Closing the
client left no live decoded images.

The viewport controller, snapshot reader, classification settings and review window contain
1,211, 82, 67 and 246 production lines with no inline tests. Dedicated snapshot, navigation,
review window and seek suites contain 406, 111, 233 and 163 lines respectively.

### Search during automatic category changes

Continuous reference searches reproduced the interruption when the category dispatcher returned
a maintenance plan. Stopping the old worker cancelled an admitted search. Draining it preserved
the reply, but a new request could still arrive before the desktop received the plan.

| Same 641-file workload | Automatic handoffs | Requests | Failed |
| --- | ---: | ---: | ---: |
| Original shutdown | 3 | 174 | 3 cancelled |
| Drain only | 3 | 175 | 1 unavailable |
| Drain and wait for the replacement session | 3 | 187 | 0 |

In the last pass a search started 85 ms before the desktop received a plan. Another started
during the handoff, 146 ms before the replacement opened. Every request covered the 640 eligible
locations after excluding the reference. The 641 input hashes matched. Focused tests also covered
late failures, explicit cancellation, shutdown, supersession and GPU fallback.

The final one-hour run completed 248 cycles, 166 text searches, 82 reference searches, 49
intentional cancellations and six device changes. Every search covered its eligible scope.
Full coverage on first CPU use took 56 seconds. The five switches reusing indexes took 0.94–1.00 s.
All 641 input hashes matched again.

Across 357 samples, median client private commit was 721 MiB, dedicated GPU memory 198 MiB and
handle count 946. Private commit medians for the last two ten-minute windows were 745 and
743 MiB. Previews stabilized at 16.6 MiB and the decoded cache stayed below 100 MiB. No worker
remained during the 70-second idle check and the client released all live decoded images on close.

The native queue, worker, scheduling and connection contain 255, 115, 94 and 275 production
lines. Desktop session lifetime, lifecycle and search recovery contain 166, 78 and 62 lines.
These owners have no inline tests. Runtime and lifecycle suites contain 148 and 977 lines.

## Resuming analysis after resource interruptions

Suspending four active indexes in the Windows x64 client retired both OCR and People workers.
After resume, text, people, location and quality each completed all 44 files. Previously, memory
pressure or a sleep/wake cycle then put all four finished indexes back into waiting. With the
same inputs, neither event restarted any of them. A catalog change during suspension still
scheduled a pass on wake. A failed task stayed available for explicit retry.

On the 641-file mixed workload, 227 cycles ran in 60 minutes. The final Flutter handle check
failed after shutdown. Enabling platform semantics mid-test reproduced the same check failure
with an empty widget. A replay enabled the Windows accessibility bridge before measurement and
returned to its original handle count. It completed 195 cycles in 51 minutes of activity,
excluding a nine-minute interruption while minimized. The final two ten-minute medians were
710 and 713 MiB private commit, 201 MiB dedicated GPU memory and 950 and 947 handles.
Preview storage settled at 17.4 MiB. Both runs kept the decoded cache within 100 MiB, covered
every eligible location in all 422 searches, released all model workers within 70 seconds idle
and preserved all input hashes.

On 2026-12-26 the Windows x64 Debug client at `59c38b05` completed 230 cycles in one
uninterrupted hour with 641 files (77 distinct contents). All 154 text searches covered 641
files and all 76 image searches covered 640 after excluding the reference. The run included
46 cancellations and six switches between CPU, a specific GPU and automatic GPU selection.
The first CPU pass took 104.8 s. The other five switches reused features in 955–1,053 ms.

The final two ten-minute medians were 720 and 725 MiB of private memory, 201 MiB of dedicated
GPU memory and 944 and 941 handles. Previews occupied 17.3 MiB. The decoded cache stayed within
100 MiB. At most two model workers ran together and none remained during the 70-second idle
period. Shutdown released all live images and restored the initial Flutter handle count.
All input hashes matched.

## Gallery deletion and folder recovery — 2026-12-15

A live folder change exhausted all eight attempts during competing catalog writes, blocking
another folder inventory in a retained catalog. A deletion in a large folder invalidated
unchanged copies and delayed the next deletion in merged view. In one read transaction, the
indexed folder lookup and the query from `6858fcf7` returned the same 23 rows. The lookup took
2.7 ms, down from 596 ms.

The Windows Sandbox run used an x64 debug build with isolated storage. In merged view, the
client imported 281 generated files, recycled two and permanently deleted six. All 273 remaining
files retained their SHA-256 hashes and source generations. Selecting one merged card opened a
whole-group confirmation for 45 files. Cancelling kept all 273 files and their catalog
versions. The watcher detected a new file, a replacement, a same-size rewrite with the original
modification time and a restore. No retry or blocked state appeared during the run.

Focused recovery checks covered publication contention, restart without a new notification,
preview completion during metadata repair and source failures. A stored folder access failure
remained visible after restart. A newer file version invalidated its previous preview.

The incremental facade, lease deferral and location preparation contain 1,266, 122 and 157
lines with no inline tests. The main incremental suite has 3,636 lines. Dedicated path-set,
metadata recheck and restart suites have 458, 197 and 263 lines.

## Windows shutdown with queued callbacks — 2026-12-16

A Profile crash dump placed an invalid callback invocation in the main thread's
`cnativeapi` task queue. With the original loop, a second HWND received work queued during
main-window destruction. The native fixture reproduced this with both a posted close and a
cross-thread send. Both cases now stop dispatch at destruction. Work queued before a posted
close still runs. The startup case and both real Debug engine retirement cases passed.

An offline Windows Sandbox ran the x64 Profile client as a standard user with an empty library.
The original Beta 6 runner (`08748db7`) and the corrected runner each ran the same 12 cases.

| Close request | Original access violations | Corrected access violations |
| --- | ---: | ---: |
| Direct `WM_CLOSE` at first visibility | 3 of 4 | 0 of 4 |
| Direct `WM_CLOSE` after startup | 1 of 1 | 0 of 1 |
| Direct `WM_CLOSE` after maximize and restore | 3 of 3 | 0 of 3 |
| Caption button or system close, before or after resizing | 0 of 4 | 0 of 4 |

Another 24 launches exercised synchronous close, minimize and restore, repeated system close,
early system close and close during resize. All 36 corrected processes exited with code 0.
Time from the close request to process exit ranged from 138 to 367 ms.

## File safety and catalog recovery — 2026-12-16

At `72529427`, 36 existing checks and nine temporary fault cases passed in offline x64
Windows Sandbox sessions. The native library tests used disposable files on the guest system
volume and a separate 96 MiB NTFS virtual disk. Six guest-only cases covered frozen deletion
scope, changed keeper rejection, numbered collisions, album moves across volumes, report-only
retry and recovery after a lost receipt. The cases checked actual contents and persisted state.

| Interruption | Observed outcome |
| --- | --- |
| Detach and reattach the source volume | The catalog retained the unavailable folder. Another folder accepted a new file during the outage. The reconnected folder accepted a new file and retained asset identity, album and favorite. |
| Cancel a 46 MiB copy after 1 MiB | The source bytes matched and no partial destination remained. |
| Exhaust the destination volume | Copy and move failed without removing the source or replacing the occupied target. A new move after space recovery published the numbered copy. |
| Exhaust catalog, preview or model storage | The favorite write rolled back. The previous preview survived. A local model transfer fixture resumed at byte 65,536. All three writes succeeded after freeing space. |
| Exit after recording a cross-volume copy | Reopening retained both files. Replacing the destination prevented source removal on explicit continuation. |
| Exit during a favorite commit or after 130 scan discoveries | The previous decisions and snapshot remained readable. Retrying the write and rescanning published the intended favorite state and all 161 locations. |

The interruption cases used child-process exits. Database integrity and foreign-key checks
passed after recovery. The virtual disk returned Windows error 112 on actual allocation failure.
The model transfer used a fixed local byte stream without downloading a model.

### Recovery queue saturation

The same 29 recovery checks passed in separate sandbox sessions before and after consolidating
page publication. These included lease replacement, transaction rollback, concurrent changes and
the volume disconnect above. The strengthened consistency-gap case held the only recovery slot
across two additions and a removal. Comparison paused after one committed candidate and absence
paused after two. Both pauses retained the missing file's catalog entry and left the absence cursor
unset. Draining the queue completed all three changes exactly once.

The inventory coordinator, queue adapter and ports contain 1,111, 1,216 and 1,112 production lines
respectively, plus 169, 81 and 106 lines of test-only support. The page publisher has 126 production
lines. These files contain no inline test cases. The dedicated inventory suite and revision-race
fixture contain 3,912 and 381 lines.

## Rapid Windows renames and catalog recovery — 2026-12-22

A delayed rename could remove the photo before the next notification arrived. A failed
inspection under a stale filename could also reject every update in the same transaction.
The Windows x64 checks used disposable NTFS files and SQLite catalogs.

| Scenario | Result |
| --- | --- |
| Two real rename notifications, with publication delayed until the second move | The first commit found the final Unicode name. Reopening after each notification preserved the asset ID and file contents. |
| Reused names, case changes and a target reported as a possible directory | The original retained its identity. After content verification, only the original had the saved favorite and album. |
| Incomplete file and stale filename casing | The known photo remained visible without its obsolete preview. Both hard links showed the same failure and recovered together. A healthy photo in the batch also published. |
| Case-only rename of an incomplete file reported as a subtree | Both spellings of `été.png` resolved to `ÉTÉ.png`. The catalog initially rejected duplicate failure records. Matching the resolved name and file ID published one record and kept the original asset. Distinct hard-link names remained separate. |
| 86 renames with both names reused | A single batch initially exceeded the 256-mutation limit. Splitting the work preserved all 258 locations with the expected identities and dimensions. |
| Exit before SQLite commit and a full 96 MiB NTFS volume in offline Windows Sandbox | Each fault preserved the committed catalog and pending change. Recovery produced one revision and one completion. Database integrity, foreign keys and both sentinel files passed verification. |

At `85738af2`, 352 focused native checks passed with none skipped. The test executable had SHA-256
`9103d449aff96ae3260247bfb80734a349ba3d631b9765bb674e5e3f5b519439`.
After the Unicode case fix, all 63 selected rename, recovery and revalidation checks passed.
The test executable had SHA-256
`0507fec21c3331036f980f0d7ebffd8648025c76c89569bfe9785c3c834051af`.

The incremental coordinator and SQLite delta adapter contain 1,265 and 1,990 production lines,
respectively, with 2 and 58 lines of test support and no inline test cases. Their main test
files contain 3,636 and 1,915 lines. The separate relocation suite contains 375 lines.

## Storage, file activation and sustained use — 2026-12-27

The [December 27–31 maintenance checks](../plans/nightly-maintenance.md#rotation) ran together
on disposable files and catalogs. The Windows x64 client at `c1d6dae8` used Flutter Debug and
an optimized native library with debug assertions. Tests supplied the target folder and clipboard.

| Boundary | Result |
| --- | --- |
| Dependencies | All 798 Dart modules passed, including checks for direct clipboard and channel access. Rust retained 103 named bindings under 29 owners. Both migration inventories had zero active exceptions. |
| Storage | An inconclusive catalog probe blocked cleanup. Removal stayed within the held preview directory. Late cancellation could not overwrite a newer result. |
| Recovery | Ten checks passed across two NTFS volumes in offline Windows Sandbox. Both sentinels survived. Separate SQLite checks covered interrupted writes, offline roots, low space and retry. |
| Copy | Mixed separators in a parent path had caused publication to fail after copying. Two mixed-path runs and a native-path control each copied 730,965 bytes exactly. Revalidation still rejected different parents and filename case changes. |
| Windows activation | After 20 cancelled deletions at five intervals, two launches forwarded their files to the same viewer. Injected late errors neither displaced a newer open nor reached a closed stream. |

The client completed 247 cycles in 60.1 minutes with 641 files (77 distinct contents), 49
cancellations and six device changes. The first CPU pass took 64.2 s. Subsequent switches
restored coverage in 934–962 ms. Search times run from submission until results are available.

| Input | Queries | Indexed per query | Median | 95th percentile |
| --- | ---: | ---: | ---: | ---: |
| Changing description | 83 | 641 | 1,520 ms | 1,587 ms |
| Repeated description | 82 | 641 | 31 ms | 37 ms |
| Reference image | 82 | 640, excluding the reference | 464 ms | 496 ms |

In the last two ten-minute windows, median private memory was 735.9 and 738.4 MiB, dedicated
GPU memory was 201.2 and 202.9 MiB, and handle counts were 928.5 and 924. Previews peaked at
16.4 MiB. The decoded cache stayed within 100 MiB. After 70 seconds idle, no model workers
remained. The client exited with no live images, the original Flutter semantics handle count
and all 641 source hashes intact. An earlier test waited for an unused activation stream at
teardown. The completed run created the stream only for external opens.

One earlier client exited with `0xc0000005` in `nvwgf2umx.dll` after declining deletion.
A replay of that binary and later checks did not reproduce the fault. The host denied SQLite file
creation in its default temporary directory. Client runs used isolated temporary directories.
The same probe wrote 2,000,000 bytes in the guest's default location.

The SQLite catalog and delta modules have 2,495 and 1,933 production lines, 379 and 53 lines of
test support and no inline cases. Their test entry files have 27 and 1,915 lines. Preview cleanup
has 589 production lines, seven lines of test support, 459 inline test lines and a 332-line
source-admission suite. The 540-line settings section and its 122- and 156-line controllers
have no inline tests. The settings page suite has 1,360 lines. File review and its dialog have
83 and 420 production lines. Application, selection and dialog suites have 273, 480 and 612 lines.

## Synchronization recovery — 2026-12-29

At `106a6a97`, switching from a busy database to a locked database after 30 seconds of failed
polls kept the last synchronized status. The controller now measures one wait across consecutive
transient failures. With a controlled clock, the last revision stayed visible at 29 seconds,
the root reported the lock at 30 seconds, and a successful poll cleared the error and published
the next revision. A subsequent brief lock stayed silent.

At `f5dfa336`, a folder that came back online at the same catalog revision stayed disabled in
the open update dialog. Retrying a queued update after relocation started a scan at the new path.
With controlled synchronization events in the Flutter client, the dialog now follows disconnects
and reconnects without replacing the gallery state. An older snapshot cannot enable a folder.
Relocation clears only the affected selection. A failed update offers dismissal while offline
and retry when the original folder returns. The recorded scanner never started at the relocated
path. A separate publication between polls preserved the settled label for an unchanged folder
and discarded it on relocation. A late retry after scan shutdown did not reclaim the folder or
start another read. All 124 checks in the 15 affected suites passed on Windows with Flutter 3.50.3.

The source availability owner and update controller have 130 and 588 production lines respectively,
with no inline tests. The synchronization feedback, update dialog, controller and refresh suites
have 986, 397, 920 and 494 lines respectively.

## Library session recovery

[Navigation measurements](r10-responsiveness.md#library-sessions-and-background-work) cover the
same revisions. The Windows x64 Debug client ran for 60.2 minutes after indexing. It completed
234 browse and search cycles, 46 cancellations and six device changes over 641 photos with 77
distinct contents. All 156 description queries covered 641 photos. All 78 image searches covered
640, excluding the reference. The first switch to CPU reached full coverage in 63.2 s. Five
later switches between automatic selection, a specific GPU and CPU took 938–956 ms.

The candidate entered Review 79 times. P95 was 50 ms for the page and 310 ms for results.
The reference entered Review 63 times with P95 of 110 and 489 ms. The reference window was
minimized for part of its run, so cycle counts do not establish a throughput improvement.

In the last two ten-minute intervals median private memory was 736 and 737 MiB and median handle
counts were 924 and 927. The decoded cache stayed below 100 MiB. After 70 seconds idle, no
model workers remained. Shutdown released all live images and returned to the initial semantics
handle count. Reopening restored all 641 entries. With reduced motion and disabled animations
tested separately, the first timeline step moved 198 logical pixels immediately. The reverse
step returned to the original offset without ongoing scrolling.

On isolated copies, four declined deletions left the files intact, one approved copy matched
its source and two shell activations replaced the current viewer image. Hover exposed the
truncated folder path. Cancelling a two-folder update started no scan. Leaving during removal
of a secondary source kept Albums active. When Gallery and Review pointed to different folders,
removing the Gallery folder initially discarded the suspended Review queue. In the corrected
Windows x64 client, Review retained the other folder, deferred queue and admission boundary.
Returning to Gallery opened All photos. A selected photo survived a visit to Favorites. After
cancellation, preview and Quality round trips kept the queue without restoring the selection.

Switching workspaces during album removal previously saved the removed album again. With the
replacement read held, the Windows client opened the existing Review queue and returned to the
empty Albums landing page. Releasing the read left that page intact. A later visit restored
Favorites. The first implementation still published a retry notice on interruption. Routing the
removal through the committed refresh left no such entry in Ame's notification history on Windows.
Injected failures retained retry for ordinary albums and rules until a successful refresh.
Removing an unrelated album kept the failed query available.

An earlier harness timed out waiting for process cleanup. With the process handle
retained, both launches returned zero and signaled exit within the same deadline. Reopening
restored 641 entries. All 641 source hashes matched.

Quality initially missed the first committed batch on failure. A retry that failed before the
first count also removed the retry action. An isolated Windows x64 run injected both failures at
the worker boundary. The first underexposed photo remained available for preview, and Enter on
the named Retry button resumed the native check. All 641 files completed, including 50 matches.
The selected category count matched the wall in 209 samples across 21 publications. In 161
samples the worker already had a different count. Clearing Quality and reopening kept all 641
source files and their hashes intact.

A shared foreign-key audit initially masked two existing catch-up errors. Normal open, pre-repair
and pre-commit checks now preserve the specific lineage failure. Tests also rejected a missing
parent for each deferred classification link, an orphan in an extension table and a broken
payload combined with an orphan.
