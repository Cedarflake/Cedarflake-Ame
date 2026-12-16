# ADR 0036: Durable classification dispatch and publication authority

Status: accepted implementation decision

Date: 2026-10-30

## Context

The original R5 lifecycle required explicit pause across restart, incremental work before global duplicate
analysis finishes, shared analysis of identical content, and rejection of late results after stop
or configuration changes. Worker residency under ADR 0034 owns processes and memory; it cannot
establish durable scheduling intent or authorize catalog publication. ADR 0035 owns human decisions
and immutable prediction evidence, independently of these execution records.

## Decision

### Desktop automatic startup amendment — 2026-11-02

The desktop exposes automation switches in Settings and leaves run commands internal. The native
states and commands below remain compatibility and publication-fencing contracts. Before opening a
runtime, `LibraryAutomaticClassification` loads the saved setup through the configuration port.
An installed paused setup resumes the same run; an installed disabled/stopped setup activates retained
categories (or the admitted initial scheme when absent) through the existing guarded transaction and
a fresh operation identity. Automatic setup opens without a configuration write. Missing installation
returns inactive and leaves download authority with explicit setup.
Missing-model setup is reachable from the smart-album empty row and the corresponding Settings
switches. Consent shows the download size. The dialog observes the same installation task as
background feedback, including cancellation and retry. Usable local models skip this prompt.

This application owner runs inside the existing joined session-opening lifetime, before native
runtime ownership. It does not call the facade that waits for that same opening. Configuration errors
propagate without opening a worker; closing during activation joins it and retires any returned session
before running. Startup does not reset compatible failure budgets, revive a stopped run identity,
change legacy decisions or weaken source/configuration guards. The earlier persisted-manual-pause
desktop policy is superseded; low-level commands retain their original transactional semantics.

### Durable execution and compatibility

Schema 66 adds separate dispatch state, stopped-run identities, and bounded-query work records to
the catalog. These are execution state, excluded from portable decision archives. A typed repository
owns short transactions for admission, claims, checkpoints and result publication. No transaction
is held during source reads, decoding, model initialization or inference.

Dispatch intent distinguishes disabled, automatic, manually paused and stopped. A process session
has its own identity; each control transition advances a durable epoch. A claim binds that epoch,
session, run, content configuration, selected physical source and a monotonic lease identity.
Publication rechecks all of them in the same transaction as the immutable prediction and checkpoint.
Foreground yielding does not change manual intent. Startup replaces abandoned claims, retaining the
manual pause; repeated interrupted attempts exhaust the same bounded failure budget as worker errors.
The application retires an old process before admitting its replacement under ADR 0034.

Schema 67 stores the complete analysis setup alongside its immutable run. Category descriptions
remain in the versioned rule tables; calibrated thresholds are stored as exact floating-point bits
with their calibration identity and bounded policy payload. Reconstruction validates the model,
both rule sets, category identities and profile revision before creating a matcher. A setup row with
no profile explicitly selects uncalibrated analysis; a missing legacy row never implies that choice.
Run creation, setup storage and dispatch activation commit together under separate catalog and
dispatch revision guards. Repeating an already committed activation preserves subsequent pause,
disable or stop intent. Continuing a paused run remains a separate command.

The configuration application boundary reads category and dispatch state in one snapshot. A guarded,
idempotent settings command saves definitions and any replacement setup in one transaction. Saving
definitions while disabled or stopped preserves that mode; explicit enablement is a separate action.
Semantic changes in an enabled or paused configuration replace its run while retaining the selected
mode. Display-only edits preserve the run, feature compatibility and dispatch cursor. A failure while
creating the replacement rolls back the definition edit as well. Replaying a settings operation
returns the current snapshot without undoing a later pause, stop or configuration change.

The desktop enables the retained scheme or application-owned initial definitions; it has no manual
definition editor or save-only action. The transactional definition rules remain the boundary for
managed maintenance and legacy compatibility, including preserved manual protection.

Activation also captures the catalog's source-generation high-water mark. Committed sources at or
below that mark enter the backlog lane; later new or changed generations enter the new-content lane.
The mark survives pause and restart and resets when a new run starts. Existing schema-66 queues
retain their priorities; migration captures the current catalog mark without starting analysis or
reconstructing unknown calibration. These execution records remain outside portable human archives.
Independent arrival and backlog cursors admit at most 64 sources per turn. While backlog remains,
up to 32 places go to arrivals and the remaining places go to backlog. A new source therefore does
not wait for the complete old catalog walk before entering its priority lane.

Schema 69 also records a root's published scan and generation in the same transaction as gallery
publication. Source generations can be allocated during staging and become visible after admission
has passed their number. One coalesced receipt per root retains that handoff across restart, without
inserting an entire scan into the work queue in the publication transaction. A root/scan/generation
index supports bounded distinct-source seeks; renaming a path cannot move its generation behind the
receipt's cursor. The dispatcher considers only ranges already passed by the ordinary cursors,
reserving at most half the new-content budget for these receipts and retaining the 64-source total.
Existing source work keeps its priority, failure state and checkpoint. New queue entries and receipt
advancement commit together. A newer published scan replaces the old receipt; stale namespaces are
discarded and root removal cascades its receipt. Run replacement resets admission over the currently
published catalog, so it clears the superseded receipts. Migration records existing published roots
without changing dispatch intent or reading media. Receipts and this derived index are excluded from
portable human decisions.

Stopping records the run identity permanently. Cache misses, process restart and ordinary automatic
dispatch cannot restart it. Explicit enablement supplies a new run; compatible committed evidence
and features remain reusable. A semantic rule change may replace an active run while preserving a
manual pause. Human classification, Favorites, album membership and review history are unaffected.

Source verification work is keyed by physical source generation and configuration. Confirmed content
work is keyed by fingerprint scheme, digest, length and configuration; multiple locations therefore
join one compatible task. Source admission uses bounded committed-catalog windows, without directory
enumeration. The existing guarded exact reader verifies sources without a same-size duplicate peer.
Each verified source can continue independently; the complete duplicate scan is not a prerequisite.
Current source membership and exact evidence are checked again before inference/publication.

Classification verification selects one leased catalog source even when no same-size peer exists;
the ordinary R3 duplicate scan retains its peer pruning. Existing compatible fingerprints can be
published through the shared bounded gallery/organization transaction without rereading bytes.
Otherwise the guarded reader holds source and namespace handles through a transaction that checks
the classification claim, records the exact fingerprint, publishes group membership and completes
the source task. Fingerprints retain the exact engine's immutable run provenance. Classification
verification has a distinct run identity and never emits the full duplicate scan's UI progress.
Cancellation before commit rolls back both group publication and the task checkpoint.

Content analysis loads its immutable run and exact selected source under a short transaction, then
releases the transaction before opening or decoding media. The application checks that its matcher
and encoder describe the same stored run. It reuses a compatible feature or decodes and encodes one
source under ADR 0034's held capability. Claim/source authority is checked before inference and again
before publishing the cached feature; source revalidation also precedes the final prediction commit.
Pause, stop, a replaced run/session, removed source or changed generation rejects the old completion.
Cancellation observed while inserting a prediction rolls back its task checkpoint as well.

Prediction identity binds the run, session, task, lease and epoch. A repeated completion cannot add
another prediction after its task has completed. A completed compatible feature may survive a failed
catalog transaction and be reused by the next admitted attempt; it carries no completion or human
decision authority. Physical reads, model work and feature-cache transactions never hold the catalog
transaction. Foreground scheduling and automatic retry remain the dispatcher owner's responsibility.

Native exact-source verification and content inference share one application-owned background slot.
Admission is FIFO at each file/content boundary, so a classification task can run between exact
duplicate reads while the global duplicate scan continues. At most eight callers may wait; waiters
observe cancellation every 25 ms and never acquire a source or database transaction while waiting.
The exact-reader capability retains admission through fingerprint publication and drops its held
source before releasing the slot. Content execution acquires admission before opening its catalog
session and retains it through source retirement. Cancellation does not release another task's slot
or change durable manual intent. Text-model initialization and each uncached description use the
same slot independently, allowing exact reads between descriptions. Image initialization remains
within its content task's admission, without acquiring the slot twice.

The native dispatcher owns its repository session and one executor. It processes a bounded source
window and one claimed task per turn. Six indexed queue seeks provide the earliest retry deadline
without materializing task lists. An empty queue waits on a coalesced condition-variable signal;
the earlier of a retry deadline and the resident encoder's idle deadline supplies a timed wake.
Notification identity is captured before the turn, preventing a signal between the queue check and
wait from being lost. The domain failure policy schedules transient retries five seconds and then
thirty seconds from the observed failure, retaining the durable three-attempt budget. The failure
persistence owner applies that decision with lease revalidation, source observations and the catalog
status revision in one transaction. Exhausted work has no retry timer.

The initial admission requires three quiet seconds. Cached browsing resets this interval only
before admission or after the queue becomes idle. Actual foreground source reads, import, suspend
and memory pressure cancel the active turn and request model retirement. Readiness resumes after
quiet without modifying durable manual intent. Manual controls signal cancellation before the
short persistence transaction and signal its committed result afterward; only the persisted epoch
authorizes publication. Close retires the runtime while preserving the selected durable mode.

After the first usable catalog frame, the desktop applies the automatic-startup policy above and
opens an opaque application session. The raw native opening contract leaves disabled/stopped dispatch
inactive and restores an enabled or manually paused installation without starting an encoder.
These raw compatibility rules do not replace desktop legacy-mode recovery. The native session
initially inhibits admission until the desktop supplies its latest foreground state. Its blocking loop runs on a bridge background
executor; synchronous activity and cancellation calls only update the dispatch signal.

The desktop lifecycle owner retains the open/run future and joins it during shutdown. A close that
arrives during opening retires the returned session without running it. Close while running cancels
the native turn, waits for execution and availability recovery, and then releases the handle. No
session mutex is held over inference or recovery. Catalog changes wake admission; currently available
root generations feed serial, coalesced recovery. Removed or superseded roots lose pending recovery,
and native generation checks fence in-flight requests. Foreground original reads and import state
reuse the existing desktop owners. Paused/detached application lifecycle states inhibit admission;
ordinary focus loss or a minimized window does not. A memory-pressure event retires resources and holds admission for
one minute before trying the normal quiet interval; the integrated resource check owns that interval's
measurement. These signals never overwrite manual pause or revive a stopped run.

`classification_desktop/connection.rs` separates the process runtime from its desktop attachment.
A new attachment to the same catalog reuses the live runtime and durable session, advancing only
the attachment generation. The original bridge call retains execution; the current attachment
waits for its terminal result. Replacing a waiting attachment releases that wait, so repeated
reattachment retains at most one execution call and one current observer. Obsolete controls, close
and handle destruction cannot stop the current runtime. The bridge awaits these blocking calls
through its asynchronous executor, leaving ordinary bridge query workers available. Normal current-owner shutdown still joins
execution before releasing the handle; configuration and model replacement still require proven
runtime retirement. Inference and root recovery never hold the attachment mutex. This supports a
development hot restart without replacing models, work claims or durable analysis intent.

The Windows runner registers its HWND with `RegisterSuspendResumeNotification` and translates
`WM_POWERBROADCAST` into a versioned power snapshot over an internal Flutter method channel. The
adapter owns only registration, event identity and teardown; classification policy remains in the
existing application lifecycle. The desktop environment combines this snapshot with Flutter's
paused/detached state, so focus or visibility changes cannot clear a system suspension. Admission
waits for the initial snapshot; an older snapshot cannot overwrite a newer event. Registration or
protocol failure inhibits classification and reports through its existing lifecycle error owner.

Suspend signals cancellation and retirement without blocking the window procedure. An automatic
resume also fences an old turn when its preceding suspend notification was missed, then restores
the normal quiet interval and source revalidation. A subsequent user-interaction resume notification
does not repeat that transition. Manual intent remains unchanged. Registration and channel handlers
retire before the Flutter engine, and the desktop observer retires before classification shutdown.
Windows grants approximately two seconds for suspend handling and may freeze the application before
asynchronous retirement finishes; checkpoint and claim guards remain authoritative after wake.
Targeted HWND event verification covers the application path without claiming a physical sleep test.
The platform contracts are Microsoft's
[power broadcasts](https://learn.microsoft.com/en-us/windows/win32/power/wm-powerbroadcast),
[registration API](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-registersuspendresumenotification)
and [suspend deadline](https://learn.microsoft.com/en-us/windows/win32/power/pbt-apmsuspend).

Configuration and model-installation changes retire the owned desktop session before entering the
native configuration boundary. Native admission independently rejects changes while a runtime still
owns resources. Only one desktop configuration change may be outstanding. A late opening is closed
without running, shutdown joins a committed in-flight change, and a failed write reopens the prior
saved setup. After a successful write, opening the replacement settles before the settings controller
reloads its snapshot; session startup advances the dispatch revision, so the pre-start receipt is not
reused as the next command's authority. An initially disabled desktop can enable analysis through
this same lifecycle without restarting the application.

One native runtime may own model resources in an application process. A replacement cannot acquire
ownership until the old runtime has retired and dropped its executor. Unproven retirement retains
process admission until process restart. Model preparation remains demand-driven: source-only work,
manual pause and an empty queue do not start an encoder. The native setup must describe the exact
stored run, rules and optional screening profile; an unavailable profile cannot silently become an
uncalibrated replacement. Setup or unknown execution errors end the loop with queued work retained,
while unavailable, corrupt and transient per-source failures retain their distinct queue outcomes.
Session opening errors propagate to enablement. Saved settings remain readable, and the reactive
lifecycle error reaches the shared bottom and preview-top notification owners. Successful reopening
resolves a runtime error; a separate platform-environment fault remains visible. Neither a queued
task nor a saved automatic mode alone establishes successful startup.
File I/O failure during decoding is an unavailable-source outcome, separate from corrupt image data.

Requested scope, new content and backlog use a seven-slot weighted admission cycle: requested,
requested, new, requested, new, requested, backlog. Empty lanes are skipped. Ready work within a lane
uses arrival/retry time and stable work identity. This bounds starvation without assigning a worker
per lane. A source or worker transient failure permits at most three failed attempts; unavailable
sources wait for a relevant availability signal, and permanent or exhausted failures wait for a
new source/content version or model/rule compatibility. A compatible new run, ordinary catalog
refresh, pause/continue and restart preserve the budget. Cancellation/yield at a completed checkpoint
consumes no attempt. Desktop menus and preview actions expose no manual analysis retry.

The retained native compatibility command for single-image retry validates the observed dispatch
revision and current physical source in one catalog transaction. It requeues only that source's
failed verification and its compatible
shared-content task, clearing their failure budget and negative source observations. Requested work
keeps foreground admission and source revalidation; pause is preserved, and disabled/stopped dispatch
rejects retry. Successful or already queued work remains unchanged. The committed catalog revision
uses the existing desktop refresh and runtime wake path. No human classification, review bookmark,
manual album or Favorite field is written. This command is not a desktop recovery path; current
automatic recovery follows the failure policy above.

Schema 68 records an unavailable physical copy against its work identity, source generation and
root generation. Source selection skips those observations and can immediately try another current,
compatible copy without spending the transient-failure budget. A newly verified copy can wake the
same waiting content task. Successful completion clears its negative observations. Source removal
reconsiders affected waiting work in the removal transaction; the next claim checks the remaining
membership before selecting, waiting or retiring it.

Availability recovery accepts current source selections or a current root generation. Source batches
retain the 256-selection bound and address only the corresponding source and compatible content
tasks. Root recovery processes at most 64 observations per transaction under a fixed failure-identity
boundary. A later negative observation receives a new identity, so an earlier recovery page cannot
erase it. Recovery preserves manual pause, does nothing while disabled or stopped, and never retries
permanent failures or resets the failure budget. Native controls signal committed queue changes
without cancelling unrelated active inference. These observations remain derived execution data,
outside portable human archives. Migration requeues legacy waiting work once because schema 67 did
not retain the failed-copy identity; it preserves durable mode and opens no source files.

Managed category additions use the same atomic settings/run replacement transaction, with the
additional evidence and source guards defined in ADR 0034. They are admitted only while dispatch is
automatic; a concurrent pause, stop, or configuration change invalidates an uncommitted plan. A
committed retry preserves current dispatch. Runtime integration must retire the old session before
applying the plan, as it does for explicit reconfiguration.
`commit_category_maintenance` is the native submission boundary for prepared additions, equivalent
retirements and purpose-preserving merges. It holds the same process-wide retirement ownership as
explicit settings changes through the existing guarded transaction. An active or unretired runtime
rejects submission before opening a catalog; cancellation likewise prevents admission. The plan's
original source/configuration authority and immutable receipt remain owned by its existing repository
operation. Reopening uses a new runtime/session and its newly loaded setup and backlog admission.
The saved manual mode remains authoritative after reopening or replay; the boundary does not enable
classification, start an encoder or schedule a maintenance round on its own.

The maintenance dispatcher composes ordinary queue execution with a separate typed idle owner. Ready
source/content work and newly notified backlog admission run first. An idle turn reacquires the same
foreground/quiet admission, retains its cancellation lifetime and rechecks dispatch authority before
returning a prepared plan. Preparation runs outside catalog transactions. The executor retires before
a handoff is returned; the enclosing runtime must still be dropped before the existing submission
gate admits publication. A retirement failure grants no handoff. Waiting is recomputed after maintenance
so its duration cannot delay work whose retry deadline has elapsed.

Native discovery retains a bounded content cursor for one catalog-notification generation. A completed
pass waits for another relevant notification; changed publication defers the old pass without rebasing
its authority. The resource adapter loads the compiled curated topic catalog under ADR 0034;
production discovery requires no external dictionary payload. Each pass uses the retained candidate's purpose patterns and
limits. A renamed purpose retains its meaning; a changed or removed purpose loses automatic naming
authority. Optional user definitions are not assigned an invented purpose. Resource release preserves
the cursor and reusable feature cache while dropping the catalog view on suspension, completion
or handoff. The executor owns source execution, cached matchers and encoder residency; discovery owns
the pass and naming resources. The runtime facade composes those owners and process admission.

The first admitted idle step reconciles legacy generated identities against the current curated
catalog. It uses the existing retired-runtime handoff and guarded publication before sampling.
A matching catalog creates no run or encoder work. A committed change reopens through the ordinary
configuration lifecycle; saved human choices and protected definitions retain their existing authority.

After a complete discovery pass without an addition, the next admitted idle turn prepares category
reduction. Exact-equivalent retirement takes precedence over sparse original-purpose or broader-context
merges. Existing protection and complete-coverage rules remain authoritative; the scheduler supplies
no new category-count target or withdrawal threshold. Coverage reads at most 64 entries per page and
retains at most 64 members per category, including all members of an eligible sparse category. An
unchanged completed pass waits for a catalog notification. Cancellation retains the reduction phase
for a later admitted turn. All three plan variants use the same retirement and publication boundary.

The desktop run returns an opaque prepared-maintenance handle after dropping its native runtime.
The client joins source-availability recovery and closes the old session before committing that
handle, then opens a fresh session with current foreground and availability state. Explicit settings
changes and shutdown cancel pending maintenance and join an admitted commit; they cannot wait on
themselves or overlap a replacement session. A superseded or cancelled plan is discarded without
rebasing its observed authority. Retirement and persistence failures remain errors, and every exit
disposes the handle. Manual dispatch state still governs the replacement.

`LibraryClassificationSessionLifetime` owns opening, joined retirement, maintenance and explicit
configuration transitions. `LibraryClassificationEnvironment` owns foreground state, pressure
cooldown and coalesced root recovery across those transitions. The existing lifecycle facade exposes
their application operations and error notification without duplicating either state machine.

## Automatic work and user-requested cleanup

The desktop applies catalog-level classification and search-index preferences independently
of the session's dispatch mode. A settings change drains active sessions first, then the
next session snapshots its admission policy. Interactive requests still read existing
features. Explicit removal clears predictions, their derived display rows and queued work,
and resets admission cursors in one transaction. Categories, icons, user decisions, model
files, and other analysis results retain their own lifetimes.

## Validation and replacement

Migration checks preserve prior human records and prove atomic rollback. Repository tests exercise
duplicate admission, fairness, stale leases, stop/disable/pause, restart, source replacement, bounded
retries and atomic result/checkpoint publication. Model/foreground measurements remain in R5-04's
integrated verification; this decision assigns authority and does not claim those outcomes.

The scheduler may change its batching or execution strategy behind the work port. Changing durable
keys or lease semantics requires a forward migration. Queue/cache reclamation never deletes human
decisions or changes stopped-run intent. Older application versions use their preserved migration
snapshot for rollback rather than opening the newer schema.
