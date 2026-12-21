# ADR 0042: Execute authorized file operations through Windows APIs

- Status: Accepted; durable application authorization is required before enabling actions
- Date: 2026-11-09

## Context

Physical organization needs native transfers, cancellation and Recycle Bin integration while Ame
retains authorization, durable history and catalog consistency. The
[organization requirements](../product/organization-workflows.md#r8---file-organization-and-recovery)
define supported actions, and the [roadmap](../roadmap.md) owns delivery order; this
decision does not enable mutation or replace the per-action confirmation.

## Decision

Use the already admitted `windows` and `windows-sys` bindings. Windows performs transfers and
deletion; Ame application policy resolves the physical item, destination and deletion mode,
records intent before submission, and reconciles actual per-item results. Native interfaces and
HRESULT values remain inside the adapter.

[ADR 0047](0047-metadata-copies.md) owns the separate authorization and native write boundary
for metadata changes to the selected original. Transfer operations never grant that authority.

Use `CopyFile2` with `COPY_FILE_FAIL_IF_EXISTS` for copies and `SetFileInformationByHandle` with
`FileRenameInfo` and `ReplaceIfExists = false` for same-volume moves and renames. Hold the exact
revalidated source handle and guarded source/destination directory namespaces. The source handle
denies concurrent content writes; a rename operates on that handle rather than reopening a path.
Keep that handle until the destination identity and revision have been captured for the receipt.
An occupied destination returns to Ame's numbered-name allocation without overwriting it. Shell's
automatic collision naming is localized and does not implement the required `(1)`, `(2)` policy.

Before authorizing a move, identify an unchanged destination by the verified parent-directory
identity and exact filename, not path spelling. Moving to the current directory is a recorded skip;
ordinary and extended Windows paths denote the same destination. Same-directory copies still use
numbered names, and an explicitly requested case-only rename remains a distinct operation.

A rename that changes only filename case may address its own existing directory entry. Native
inspection resolves the stored filename, then verifies the same file identity and revision under a
write/replacement guard, retaining the admitted parent path. Matching identity alone is insufficient: another
hard link remains an occupied destination. Interrupted rename recovery checks that the original
spelling retired and the exact destination spelling now identifies the original file. The native
replace flag remains false. Windows path resolution follows
[`std::fs::canonicalize`](https://doc.rust-lang.org/std/fs/fn.canonicalize.html); its extended-path
prefix is not copied into the catalog because only the resolved filename is used.
Discovery also resolves the current handle-backed filename before admitting a location and checks
that exact name again at publication. A delayed notification using the previous case spelling must
not create a second catalog location for the same directory entry.

Use `FileDispositionInfo` on the exact revalidated, DELETE-capable source handle for explicitly
authorized permanent deletion. Keep its parent namespace pinned and deny concurrent writes and
deletion through completion, reusing the removal owner used by cross-volume moves. Ame's unchecked-by-default
permanent-delete option and confirmation provide consent; this path needs no second Shell dialog.

Use `IFileOperation` for recycling on a dedicated, joined STA thread in the current user's session.
Admit only one native mutation at a time.
Convert the extended filesystem namespace into a Shell parsing name at this adapter boundary;
retain the original handle-backed identity and revision for pre-delete admission. The Shell parser
does not accept every filesystem namespace supported by file-handle APIs. An unresolvable name
fails without deletion or a permanent-delete fallback.

Bind each submitted item to the authorized source identity/state and target policy. Reject stale,
unavailable or escaping paths before submission and revalidate at the pre-operation callback.
Hold admitted directory namespaces through execution. Shell paths alone are not identity evidence.
No callback may retarget an operation to a replacement duplicate representative.

`LibraryFileStartControl` owns cancellation before a recovery task has a native handle.
The native adapter checks its read-only admission after asynchronous platform preparation and
immediately before submission. Once submitted, the existing task owner cancels and joins native
work; cancellation cannot hide failures while closing that handle.

For recycling, hold the revalidated source handle from admission through native completion with
`FILE_SHARE_READ | FILE_SHARE_DELETE`, without write sharing. This rejects an existing writer and
blocks new content-writing handles while allowing Windows to move the file to the Recycle Bin.
Retain the no-recall, no-reparse and opened-handle identity checks used by other file operations.

### Recycling identity boundary

`IFileOperation` resolves a Shell item by path rather than deleting through Ame's held file handle.
Delete sharing permits another process to rename the original and put a replacement at that path
after the final pre-delete check. Windows can then recycle the replacement. Denying delete sharing
also prevents normal recycling; parser file-ID hints do not bind execution to the original.

The accepted 2026-11-10 product decision retains Windows recycling and its original-location restore
behavior with this residual race. Changes detected before submission or in `PreDeleteItem` still
reject that item and remain visible in the results. The write guard narrows the exposure without
claiming identity-bound recycling. Do not introduce private staging or disable recycling to hide
this limit. Explicit permanent deletion retains its separate, exact-handle guarantee.

### Native outcomes and recovery

Use `IFileOperationProgressSink` for deletion admission, per-item results and pre-item cancellation.
An overall successful return does not complete an item without its result; also inspect
`GetAnyOperationsAborted`. Keep uncertain results for disk/catalog reconciliation rather than
replaying them. Shell progress is an estimate, not measured bytes. CopyFile2 reports byte progress;
its callback reads atomic cancellation and returns `COPYFILE2_PROGRESS_CANCEL`, allowing Windows
to remove its partial copy. Cancellation remains stopping until the native call and thread retire;
completed mutations are not undone by a late cancellation request.

Default deletion requests recycling and preserves native confirmation of permanent fallback.
Explicit permanent deletion carries separate action authorization. Do not set blanket
`FOF_NOCONFIRMATION` or answer native dialogs automatically in production. Attach necessary system
dialogs to the Ame window and suppress only the redundant transfer progress window.

Allocate numbered destination names without overwriting. Native conflict behavior, racing creation,
non-recyclable deletion prompts and per-item restoration require admission evidence. A supported
system Recycle Bin route may provide restoration; do not use global Explorer Undo or private
Recycle Bin metadata. Permanent deletion exposes no restore action.

For cross-volume moves, use native copy, durable receipt recording, bounded byte verification with
both identities held, and separately authorized source removal through `FileDispositionInfo` on
the exact source handle. Retain an owned clone of CopyFile2's destination handle, then preserve
the held source's creation and modification times through `File::set_times` after the native copy.
Flush data and timestamps before returning the copy receipt; the shared copy path applies this
timestamp contract to ordinary copies as well. The destination stays protected from concurrent
writes/deletion throughout verification and source
removal. Cancellation or verification failure retains the original. SQLite and filesystem mutation
are separate durable transitions, never one atomic transaction.

## Durable intent and outcome journal

Duplicate cleanup uses its own typed selection scope. Resolve explicit group keys or the active
kind/degree into disk-backed temporary membership and retention tables. Exclude ignored groups.
Use the review projection's automatic representative when no manual choice exists; protect all
copies of retained similar content and retained physical aliases. Confirmation freezes the deletion
set. Revalidate affected membership and keep
decisions, then inspect retained files before authorizing native operations. New discoveries cannot
enlarge the confirmed set. Use the existing deletion journal and executor, without another mutation
path or persistent schema. The product workflow owns the three entry points and keep semantics.

Ordinary merged-gallery deletion uses a distinct selection scope. Resolve its selected cards through
the current gallery query, then freeze the badge's compatible exact-duplicate members in the bounded,
disk-backed selection table. Include current members in other folders; reject groups with retained
unverified evidence. Confirmation receives the frozen group and file counts. That selection admits
only recycle or explicit permanent-delete commands. Explicit locations and other file actions retain
their existing scope. Repeated preparation and later preference changes cannot expand the snapshot.

Explicit file/card selections resolve their current catalog state before confirmation. A saved file
or unrelated catalog publication does not invalidate an unchanged selected asset/location identity.
Merged cards expand from that selected member even if another copy became the display representative.
Preparation freezes current generations and the displayed count; later changes still require native
and catalog revalidation and cannot enlarge the confirmed set. Query-wide selection retains its
revision guard so a background publication cannot silently broaden a select-all gesture.

Schema v79 keeps physical-operation authorization and append-only transition snapshots in the
existing catalog, separate from virtual-organization history and filesystem-notification work.
Authorization binds a batch ordinal to the exact asset, location, source/root generations, native
source proof, action and destination naming policy. Reusing that ordinal with different intent
fails. Native admission rechecks the catalog binding in the same transaction that records its start;
filesystem evidence is checked by the native adapter immediately before execution.

Each transition compares its expected version and atomically appends the next event and updates
the journal head. No catalog transaction spans native I/O. A cross-volume move records the completed
copy and its destination identity before a separate source-removal transition. An unknown result
remains unresolved; neither opening the journal nor enumerating unfinished work replays it.
Numbered destination names remain within the authorized directory, identity and base-name policy.

The application executor selects the first free numbered name, records it before native submission,
and retries an occupied name only after the native adapter reports no overwrite. Allocation is bounded
to 10,000 candidates per attempt. Copy receipts must commit before source-removal admission; a recording
failure stops the workflow. An interrupted operation cannot reenter ordinary execution. Recovery
inspects pinned parent directories and exact file evidence without mutation; a proven completed move
can regain its receipt. A retained copy requires an explicit continuation before source removal.
Without a durable same-volume move/rename receipt, matching identity, size and modification time
only identify a recovery candidate. Require an existing full-content fingerprint tied to the original
authorized generation, identity, revision and length, from analysis or durable organization evidence.
Hash the candidate through a write/deletion-denying handle, within the existing fingerprint read
budget and cancellation contract, and revalidate its captured revision before recording completion.
Missing, unsupported or conflicting evidence, or changed content, remains uncertain. Recovery never
attaches an old content fingerprint to a newly observed version on metadata alone. The runtime
serializes recovery with active work.
Inspection retires a request that never started as cancelled; retry requires a new selection and
confirmation rather than replaying its old authorization.

A joined application worker owns one bounded page of at most 128 durable item IDs and the validated
catalog connection. Its process-wide task permit excludes other execution/recovery workers until
retirement. Cancellation stops future items and records their cancellation; a completed native
mutation still receives catalog publication. Close cancels and joins the current call. A worker
failure retains its journal for inspection and cannot release authority to automatic replay.

History and unfinished-item reads use bounded keyset windows. Schema validation checks immutable
authority, ordered transitions and agreement with each journal head while retaining one item in
memory. Migration preserves existing albums, decisions and history. These records are durable data;
preview/cache cleanup and source-root removal do not delete them. Rollback cannot undo completed
native mutations or downgrade a catalog while discarding its operation records.

Schema v81 retains the export root identity, selected count, organization rule and skipped items
separately from executable item authorizations. Freeze rule destinations in a bounded, disk-backed
selection snapshot before preparing native requests. Category organization uses the gallery's
effective classification; album organization uses its durable membership and skips conflicting or
retired destinations. Dates use the gallery's capture/file-date fallback and `YYYY-MM` folders;
source organization uses the registered source folder's name. Missing metadata is a recorded skip.
The album/year rule combines the same album resolution with the saved gallery date's four-digit
calendar year. It resolves two separate directory components; it does not read the source again or
interpret a joined path as a directory name. The native adapter validates all components before
creation and retains admitted ancestor handles while traversing them, without silently rewriting names.

Schema v82 adds the `album_year` export rule. Its transactional table rebuild retains export IDs,
report state and skipped-item history, restores their constraints and immutable-history triggers,
and rolls back together on failure. Existing rules and executable item authorizations are unchanged.

Result-report status is independent of file checkpoints. Generate exceptional-item text from bounded
journal and skip pages, retaining the authorization time in UTC and actual output paths. A report-only
task uses the existing joined task lane and has no media-execution target. Regeneration allocates a
new report and leaves earlier reports intact; it neither repeats transfers nor modifies membership.

## Catalog publication and notification ordering

Publish a verified native receipt, its location changes, durable organization association and
replacement duplicate preference in one catalog transaction. A failed transaction retains the native
receipt for publication retry; it never repeats the file operation. Remove only the authorized source
identity/version. A newer file at the old path is outside that receipt's scope.

For a destination under a registered root, hold its native identity and source state against writes
and deletion through metadata inspection and catalog commit. Revalidate both the immediate parent
and the registered root namespace. Use existing metadata inspection and source-generation owners,
including the catalog's normalized relative paths. Destination selection does not register a root;
an outside destination retains its verified result and applicable durable organization binding.

Moves retain the original logical asset and organization decisions across the verified identity
change. Copies receive independent asset identity; an already published observation of the same
physical output is reused. Conflicting durable destination associations fail publication without
overwriting either decision. Analysis results remain versioned evidence rather than being rewritten
as operation history.

System notifications may publish before or after native completion is recorded. Reuse an observed
destination's compatible source generation. When a validated notification removes an authorized
deletion target first, save its replacement exact-duplicate preference in that same publication.
Schema v80 adds a partial index over pending deletion location/generation for this point correlation;
normal synchronization does not scan the operation history. Notification evidence alone does not
manufacture a native completion result or authorize another mutation.

Full-scan publication captures pending authorized deletions through the same partial index before
replacing its projection, then saves replacement preferences in that transaction. Its temporary
SQLite table retains only operation IDs and duplicate keys; records are streamed rather than held
as a whole-root collection. Rollback retires both the projection and preference changes together.

## Template destinations

Schema 87 adds a template rule to export history. Upgrade the two export tables in one
transaction, preserving IDs, reports and skipped items before restoring the immutability checks.
Keep this schema when rolling back the UI. Existing journal authorizations already store the
individual resolved names and verified parent directories required for recovery.

Compile each pattern into bounded components. Resolve inserted values as data, never as another
pattern or a path. Reuse the Windows name check on every component and the original extension.
Preview reads at most three frozen selection ordinals. Recompute the examples when freezing the
complete set on temporary disk storage, rejecting any mismatch before export or authorization.
Walk at most eight validated directories under the held root. Batch renames keep each source
parent and use the same tested handle-bound rename and conflict allocation as a single file.

## Metadata exports

A [metadata copy](0047-metadata-copies.md) journals the explicit edit alongside the copy
authorization. Its new payload uses a create-new temporary file and the report writer's
handle-bound, non-replacing publication and cleanup. Compare the completed size with the
encoder's output size. A move can never carry an edit or accept a transformed copy receipt.

## FFI and resource safety

Export organization creates only validated child directories beneath the identity-pinned export
root, using the native directory operation behind `std::fs::create_dir`. Existing entries must pass
the same no-reparse, locally available directory guard. The durable export authorization precedes
directory creation; cancelling may leave an empty authorized directory.

Result reports stream recorded exceptions through a bounded UTF-8 buffer into a create-new temporary
file in that guarded root. Flush and publish using the admitted non-replacing handle rename. Failure
disposes only the writer's own temporary handle through `FileDispositionInfo`; a published report is
never overwritten or deleted. Report retry cannot execute media requests. Its durable status is
separate from each file's outcome, so a report or status-write failure preserves completed transfers.

The adapter and its isolated admission probe may use `unsafe` for the named Windows operations:
CopyFile2 and its progress callback, FlushFileBuffers on completed copy streams,
SetFileInformationByHandle with FileRenameInfo or FileDispositionInfo, Shell/COM
apartment initialization/retirement, interface creation, operation configuration/submission,
callback registration, execution/result inspection, dialog-owner validation and Shell display-name
conversion. Use typed bindings; no handwritten vtables, global callback registry or cross-thread
raw interface pointers. Source opening and identity checks reuse ADR 0007/0024 guards.

Copy callback context and UTF-16 input arrays outlive the synchronous call; access only the union
member selected by the native message tag. Duplicate the borrowed stream-start handle into one
owned file handle, retain its identity, and close that clone after timestamp preservation and flush.
Compare its identity with the completed destination so a replacement file cannot become the receipt.
Callbacks retain no borrowed native pointers, use checked mutex access and atomic
progress/cancellation, and cannot unwind. Rename
buffers use pointer-aligned storage, checked byte lengths and space for the complete UTF-16 tail;
the replace flag remains zero. Keep the source handle live through the call. Native errors and
post-operation inspection decide whether a result is known or requires reconciliation.

Initialize COM on the owning thread, drop all interfaces and unadvise sinks before matching
`CoUninitialize`, and join the owner before shutdown. Null-terminated UTF-16 inputs stay live for
each synchronous call. Callback interface/string parameters are borrowed only during that callback;
copy required values into Ame-owned data. Release Shell-allocated strings with `CoTaskMemFree`.
Callbacks cannot unwind across FFI, retain dangling references or hold a catalog transaction during
native execution. HWNDs must identify the current live owner window and convey no mutation authority.
The isolated probe may display its bounded, generated receipt with `MessageBoxW`; its UTF-16
buffers outlive the dialog. This diagnostic does not provide product confirmation or execution.

## Alternatives and consequences

`std::fs` transfers and private trash would duplicate Windows behavior and recovery. Shell command
strings would lose typed callbacks and exact per-item results. A privileged service is unnecessary
for user-owned files and would broaden authority. The Windows adapter retains replaceability through
an Ame port. The COM callback macro requires a direct reference to the already resolved
`windows-core` version; its version and license do not change.

## Validation and replacement

Follow the [R8 verification procedure](../acceptance/r8-file-operations.md), starting with new
disposable files inside Windows Sandbox. Verify actual bytes and paths, cancellation, collisions,
native prompt responses and restoration before exposing the corresponding action. The acceptance
record owns results and capability limits; this ADR records no successful native execution.

Replace the native adapter behind the same authorization/result contract if a required capability
cannot be admitted. Keep unfinished actions unavailable and preserve recorded outcomes; rollback
never replays or reverses filesystem changes automatically.

## References

- [IFileOperation](https://learn.microsoft.com/en-us/windows/win32/api/shobjidl_core/nn-shobjidl_core-ifileoperation)
- [Operation flags](https://learn.microsoft.com/en-us/windows/win32/api/shobjidl_core/nf-shobjidl_core-ifileoperation-setoperationflags)
- [Progress sink](https://learn.microsoft.com/en-us/windows/win32/api/shobjidl_core/nn-shobjidl_core-ifileoperationprogresssink)
- [CopyFile2](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-copyfile2)
- [Copy cancellation](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nc-winbase-pcopyfile2_progress_routine)
- [Handle-bound rename](https://learn.microsoft.com/en-us/windows/win32/api/winbase/ns-winbase-file_rename_info)
