# ADR 0031: Stream portable organization archives from a committed snapshot

Status: Accepted for validation.

Date: 2026-10-24.

## Context

R4 requires portable recovery of durable decisions independently of source media and rebuildable
previews. Export must remain coherent while catalog publication and user commands continue. A
catalog revision or local admission ordinal has meaning only within its original catalog; neither
is a portable identity or authority to overwrite a newer decision.

## Decision

Use an Ame-owned UTF-8 JSON Lines format, identified by `ame-organization-archive` and an integer
format version. The current format is version 9, with a header, ordered records and a completion
footer. Versions 1 through 9 remain readable under the conversions below. Record kinds,
field order and scalar types are explicit adapter contracts, independent of SQLite schema discovery.
The header records an opaque archive identifier, creation time and source schema version for
provenance. The footer contains record counts and a BLAKE3 digest of all preceding bytes, including
line endings. This detects incomplete or accidentally altered files; it is not authentication.

Read and write one record at a time with a 1 MiB encoded-line limit. Reject unsupported versions,
unknown kinds, incompatible fields, oversized lines, trailing data, missing completion and digest
or count mismatches. Format validation does not authorize restoration: relational integrity,
association evidence, revision reconciliation and atomic application remain separate restore checks.
Never accept SQL, scripts or serialized engine objects from an archive.

Archive generation, streaming read-back verification and versions 1 through 9 retain their original
paths without a cumulative byte or record quota. Inspection and restore apply the catalog-volume
capacity policy under [restoration admission](#restoration-admission) to their private staging database
and SQLite temporary files.

Version 3 appends the chosen sort to review scopes and the generic ordering boundary to bookmarks.
Versions 1 and 2 remain readable and expand to library-admission descending with their saved
admission boundary. Admission remapping changes that boundary only for admission sorting; dates
and natural-name keys retain their meaning. Current associated anchors refresh under the saved sort.

Version 4 appends the bounded metadata-filter payload to the saved review scope under
[ADR 0033](0033-structured-gallery-filters.md). Versions 1 through 3 expand to empty metadata
conditions. Staging validates its versioned field shape and domain bounds before restoration;
the restored bookmark and conditions publish in the same transaction.

Version 5 appends the classification families owned by
[ADR 0035](0035-classification-decision-authority.md): category definitions and semantic history,
human choices, review fields, operation provenance, and an independent classification bookmark.
A separate classification context carries its revision ceiling and selected rules. Versions 1–4
retain their original record kinds and footer counts; they restore without classification records.
Models, predictions, feature caches and active classification sessions remain outside this archive.
Staging validates typed category descriptions, rule hashes, choice provenance, paired undo targets,
bookmark scope and all classification revision ceilings before restoration.

Export includes album definitions and retirements, lineage decisions, group mappings, bindings,
source ownership, conflicts, operation/undo provenance, the committed bookmark and its scope,
publication-order admissions and R3 representative/ignore decisions. Catalog-local source generations,
admission ordinals and location identifiers are namespaced hints within this archive. Include their
stored association evidence for subsequent reconciliation; they cannot identify a target-catalog row
by themselves. Active review sessions and their save authority are not restored. Source files,
previews, models and unrelated derived catalog records are excluded.

Version 8 adds album icon records with validated Ame identifiers. Versions 1–7 retain their original
record kinds and footer counts and use the default icon for restored albums. Icon restoration follows
album-definition ownership: imported new albums receive their saved icons; an existing local album's
icon is preserved. Icon changes carry no undo records.

Version 9 appends the typed gallery group filter to each saved review scope. Versions 1–8 expand
to unrestricted grouping during staging. Validate the enum before restoration and publish it with
the restored bookmark in the same transaction; an existing local bookmark retains its own scope.

Take a committed SQLite online snapshot in owned derived storage using bounded page steps, then
release the live catalog copy before streaming records. Export reads no source media. The temporary
snapshot can be larger than the resulting archive; expose copy progress, support cancellation and
retain a bounded copy deadline. This cost occurs only for an explicit export, never on startup.
Write into an exclusively owned temporary file beside the selected destination, flush and validate
it, then publish without replacing an existing file. Cancellation and failures retire owned scratch
files and leave current decisions and existing destination files intact.
One application archive operation owns admission at a time; failure or cancellation releases it.
The destination must be outside configured source roots, catalog/settings directories and preview
storage, including their resolved aliases.

The application owns destination admission and use-case sequencing. A narrow repository port owns
the export request and progress; the SQLite adapter owns snapshot extraction, while its archive
codec owns framing and format validation. Only typed progress and a scalar receipt cross the bridge.

### Desktop command lifetime

Each export, inspection or restore uses a single-use opaque task with independent atomic cancellation.
Cancelling requests retirement while retaining the application admission lease until the worker
actually exits. A later task cannot inherit an earlier cancellation. The bridge keeps the event
stream open for its terminal result; committed restoration wins a simultaneous cancellation request.
Application progress checkpoints combine the task token with stream liveness. A disconnected client
cannot leave a worker with unbounded publication authority.

The persistent Flutter archive controller owns this lifetime across Settings navigation. Requests
retain their operation identifier through uncertain retries. An inspected backup can be restored
only from the same still-current confirmation state; changed input/catalog evidence requires a new
inspection and confirmation. Missing or mismatched terminal results remain failures, never success.
Disposal cancels the task; an unsuccessful stream also requests cancellation before releasing its
handle. Completed restoration invalidates album projections and uses the shared organization
publication owner to refresh browsing.

The Dart archive and cleanup task contracts live in library application ports. Their Rust adapters
retain opaque bridge handles and event/error conversion, selected by the organization bootstrap
binding module. Settings consumes the named controller/state contracts; no task ownership moves
into presentation or bootstrap. Provider identity and the existing terminal-before-disposal
sequence remain unchanged when these modules are relocated.

Settings composes the existing SettingsSection/SettingsRow, Material buttons, shared notification
owner and scrollable AlertDialog. The installed Flutter 3.44.9 AlertDialog supports scrollable
content with actions outside that scroll region; a custom dialog or separate notification component
is unnecessary. The already locked file_selector 1.1.0 supplies native save/open dialogs for
`.ame-backup` files. Confirmation exposes inspected counts, unmatched records and preserved choices
before restore. The existing compact desktop layout remains applicable; no new package is added.
Reference APIs: [AlertDialog](https://api.flutter.dev/flutter/material/AlertDialog-class.html) and
[getSaveLocation](https://pub.dev/documentation/file_selector/latest/file_selector/getSaveLocation.html).

### Restoration admission

Inspection streams decoded records into a separate, exclusively owned SQLite staging file. Fixed
tables enforce scalar, uniqueness and relationship contracts; archive text is bound as data,
never executed as SQL. Version 1 is converted only after its original bytes and footer are verified.
The staging connection uses a bounded page cache and disk temporary storage. One private transaction
inserts and validates the streamed records before making the staging file available to inspection;
this avoids committing each record separately. Failure or cancellation discards the entire file.
Only this disposable, private database disables its journal and synchronous flushes. Live catalog
transactions are not held while reading or validating the backup, and no inspected records are
published to the current catalog.

On Windows, staging measures free space on the catalog volume and deducts allocated database pages
that remain buffered in SQLite rather than already occupying the staging file. It leaves one eighth
of that remaining capacity, capped at 64 MiB, as headroom. That headroom can increase when capacity
grows but does not decrease during the same operation, so staging cannot consume its own reserve.
During streaming, `max_page_count` admits at most the next 32 MiB of database growth within this
capacity. Before each record, staging checks page growth and remaining admitted pages; it refreshes
capacity after 4 MiB of growth or when at most 4 MiB remains under the ceiling. This also refreshes
small initial budgets before they are exhausted
and allows subsequent growth when free space increases. There is no fixed minimum free-space reserve;
validation and commit can finish at the admitted page ceiling without requiring additional growth.

Before legacy conversion and relational validation, staging refreshes the page ceiling against
current capacity without the 32 MiB streaming window: a legacy conversion can grow many rows in one
statement. Capacity queries and SQLite page-limit failures stop staging before live-catalog mutation;
failure or cancellation discards the staging file, and freeing space permits another attempt using
the same backup. The page ceiling is not an exclusive reservation against concurrent volume writers.
SQLite's separate temporary tables, materializations and sort files use an operation-owned VFS
shim during inspection, association and restoration. Anonymous/delete-on-close files are placed in
an exclusively owned directory on the catalog volume. The shim checks aggregate file growth against
current volume capacity before forwarding writes or extension, retaining the operation's headroom.
Capacity is rechecked when the shared allowance of at most 4 MiB is exhausted, when opening another
connection, and before commit. A larger individual extension requires a fresh capacity check for its
complete size. Windows growth accounting rounds to the catalog volume's allocation unit and retains
at least one allocation unit of headroom. The volume query receives an absolute directory path;
[`GetVolumePathNameW`](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-getvolumepathnamew)
follows junctions but maps unqualified relative paths to the boot volume. Main database and WAL
growth on these connections uses the same check, so buffered pages cannot consume space already
used by temporary files. Ordinary catalog
connections keep their existing VFS and storage policy.

The shim delegates native reads, writes, locking, synchronization and WAL shared-memory behavior to
the existing SQLite platform VFS. It disables optional preallocation and memory-mapped reads on its
connections; advisory allocation cannot bypass growth admission. SQL remains disk-backed with its
existing bounded caches. A single operation owns the named registration, directory, error state and
connection lifetimes; no process-wide temporary-directory setting or default VFS changes.

#### VFS safety boundary

The adapter's `unsafe` code covers the synchronous Windows volume-allocation query and SQLite's
[VFS callbacks](https://sqlite.org/c3ref/vfs.html) and
[file-method callbacks](https://sqlite.org/c3ref/io_methods.html). SQLite allocates the wrapper header;
the underlying native file uses SQLite's allocator and is closed before being freed. A generated
temporary filename uses SQLite's filename allocator and remains alive until native close. Every
connection and open file retains the registration, which is unregistered only after its final owner
retires. Raw callback pointers never cross the adapter. Rust callback failures cannot unwind through
C, and archive connections disable SQLite auxiliary sorter threads; these operation-local owners
cannot be sent or shared between Rust threads. Their wrappers expose shared SQL access and borrowed
admitted transactions, never mutable access that could move the underlying connection out. Native
WAL locking, writer admission, catalog identity proof and transactional rollback retain their
existing owners.

Page pragmas alone do not cover sorter files. Moving spills entirely into memory would replace disk
pressure with unbounded memory pressure. SQLite's
[example quota shim](https://sqlite.org/src/doc/trunk/src/test_quota.c) only covers named main/WAL files,
and the existing indirect in-memory VFS helper does not provide native file delegation; neither covers
this boundary unchanged. The narrow shim uses the already pinned `rusqlite` FFI and adds no dependency.
Rollback removes the shim and restores the earlier main-database-only protection; no schema migration
or backup-format change is involved. Verification must force real disk sorting, temporary-table
growth, shared allowance exhaustion, cancellation, failed restoration rollback and successful retry.

Completion requires both framing/digest verification and relational validation: referenced records,
direct canonical groups, paired undo targets, retirement constraints, conflict state, bookmark scope
and revision ceilings must agree. Deliberately retained undo targets may reference a removed lineage;
they remain evidence for rejecting partial undo, not corruption to discard. Counts describe canonical
groups and active albums, not provenance aliases or retired definitions.

On Windows, hold the input read-only without write/delete sharing for the complete read, open with
no-recall intent, and reject offline/recall attributes before reading bytes. A resident reparse file
remains admissible. Stream cancellation retires staging; parsing and relationship checks provide
checkpoints. Inspection returns the archive identifier and verified checksum with bounded scalar
counts. Applying a backup uses the reconciliation/transaction boundary below;
inspection does not grant foreign location identifiers, revisions or session identifiers live authority.

### Association preview

After archive validation, compare stored bindings with one read-only snapshot of the current catalog.
An indexed, disk-backed temporary projection captures active published locations in windows of 256;
neither original files nor retained display-only fingerprints are read. Report matched and unmatched
canonical groups separately from uniquely identified preferred physical copies. Include the observed
catalog and organization revisions with the counts. The projection and read transaction expire at
the end of inspection; these numbers are explanatory, not write authority.

A compatible published `blake3-256-full-v1` fingerprint and byte length can identify content across
volumes and rebuilt catalogs. The existing Windows metadata-reuse boundary also accepts the same
volume-qualified native file identity, canonical ChangeTime token and byte length. Contradictory
compatible content evidence, including a completed fingerprint not yet published to the gallery,
disqualifies that metadata match. Missing or unsupported native evidence cannot be replaced by equal
paths, local asset identifiers or source-generation numbers.

Content equality alone does not identify an R3 preferred physical copy. Require its archived version
evidence to agree with the choice's content key and to identify exactly one current native file
location. Multiple hardlink locations in either the archive or current catalog remain unresolved;
one surviving hardlink does not establish which older alias was preferred. Version 2 appends a
positive native-copy count to each version-evidence row. It records the physical ambiguity when
that evidence was captured and survives later exports alongside new current evidence. Historical
and current evidence rows must not be counted together as simultaneous physical copies. Version 1
imports derive the count from their original native-identity rows in staging. Aggregate
repeated native versions before matching so many aliases or hardlinks do not multiply lookup work.
Cancellation checkpoints retire the entire private projection. Concurrent catalog writes can proceed
while all counts retain the same inspected snapshot. Application revalidates the archive
checksum and recomputes associations within its publication transaction.

### Atomic application and retained intent

A restore request identifies the inspected archive and checksum, observed catalog and organization
revisions, and a new operation identifier. Validate and stage the input before acquiring the existing
interactive writer admission. Reopen through the validated catalog session, attach only the owned
staging database, and recheck the request inside one immediate transaction. An identical operation
identifier returns its committed receipt without repeating writes, including after later decisions
or loss of the input file. A changed payload under that identifier is rejected.

Allocate a checked local revision interval for imported history; foreign revisions never become
current revisions directly. Keep the first verified archive identity/checksum immutable and retain
operation receipts. A later explicit application may recover records deliberately cleaned after an
earlier restore. Restored history keeps its original receipt authority, so restoring missing records
does not reauthorize an old undo against the newly restored values. Existing local album definitions,
retirements and decisions remain authoritative. Per-field restored markers distinguish imported
intent from subsequent local actions when independently retained lineages later merge.

Reserve distinct local source generations and fixed-length, namespaced asset/location identifiers
for archive evidence. Map source roots only through a unique compatible native-root identity;
unmatched ownership remains retained. Paths and foreign identifiers never authorize association.
Replay current catalog publication against this evidence within the restore transaction, retaining
unmatched groups and pending R3 choices for later compatible publication. A preferred physical copy
requires both original and current uniqueness; content equality alone can recover a group-level
ignore choice, but cannot choose its physical representative. A current R3 choice wins over an
imported one.

Retain archived queue order in a separate admission namespace, ahead of which current/new independent
work remains ordered. Link current versions to earlier positions only through compatible native or
published content evidence, using the same conflict guard as decision recovery. Keep a current
bookmark and active review session; import a bookmark only when none exists. After association,
refresh a present bookmark's ordering boundary from its logical group so restored ordering does
not redirect continuation to a different part of the queue. Keep its scope and handled-state marker.
Re-export retained
versions, admissions, root ownership and unresolved choices. Explicit source removal or cleanup
retires its applicable retained authority; automatic reimport cannot recreate it. Explicit backup
application remains a separate user action.

Receipt, history, field decisions, evidence, queue order and bookmark changes commit together.
Classification recovery allocates its own checked revision interval in that transaction. Existing
local category labels, rule selection and handled fields remain authoritative. Imported operations
retain a restoration marker and cannot authorize a fresh undo. The classification bookmark recovers
only when absent; source/location/admission hints are remapped through the same association evidence,
and an available group refreshes its ordering boundary. Active classification callbacks are retired.
Cancellation checkpoints before commit and any failed statement roll back the whole write. The
admitted connection owns temporary tables and its staging attachment and closes before the staging
file is retired, including on Windows. Archive input and original media remain read-only. No source
scan or new content hashing occurs in this operation.

### Manual unresolved-record cleanup

Cleanup has a separate typed application port and transaction owner. Its single-use task exposes
independent atomic cancellation and structured inspection/application events through the generated
bridge. Settings composes the existing settings row and choice control with a standard scrollable
AlertDialog in the organization-records section. The pinned Flutter 3.44.9 supports this dialog;
the shared settings choice supplies the existing desktop menu and focus behavior. The settings surface
needs no additional package or custom confirmation component. Schema 55's maintained association
lookup belongs to the [organization decision](0030-durable-organization-decisions.md); portable
records and their existing archive format remain unchanged.

Inspection reconciles association timestamps against current catalog evidence and stages eligible
canonical group identifiers and unresolved R3 choices in connection-owned temporary tables. Keyset
windows of 256 bound application memory and provide cancellation points. Configured roots without
a published catalog do not establish absence. Pending R3 choices also remain protected while their
owning configured source is inactive. Association publication owns restoration: an active R3 choice
is excluded, while an unresolved preferred-copy choice may be cleaned even when equal content exists.
Content equality alone cannot resolve physical-copy ambiguity.

The inspection returns scalar counts, age bounds, catalog/organization revisions and a typed-field
BLAKE3 digest of the selected decisions. Application admits an operation identifier and payload digest
through the existing receipt owner, rechecks both revisions, restages eligibility and compares the
selection digest within one immediate transaction. A changed selection requires renewed confirmation;
an identical committed request returns its receipt even after later catalog changes. No transaction
or worker admission is held while the user considers the confirmation.

Retirement removes every selected group's provenance aliases, their bindings, conflicts and bookmark
references together. It removes selected unresolved R3 choices and retires unused generation/admission
authority without touching evidence still owned by a retained record, published location or pending
choice. Album definitions and opaque operation history remain; history cannot reauthorize a deleted
lineage. Classification choices, deferred review and continuation are included in the affected-group
count and inspection digest. Their lineage-bound records retire with the selected groups, while
opaque targets keep an old classification undo from becoming valid after cleanup.
Reimport cannot recover a cleaned decision, while explicit backup application can restore it.
Cancellation before commit or a failed statement rolls back the complete selection and receipt.
After commit, presentation refreshes shared organization state and reports the confirmed result.
No original media, preview, source enumeration or hydration participates in inspection or cleanup.

## Dependencies and alternatives

Use serde 1.0.229 and serde_json 1.0.154 (MIT OR Apache-2.0), behind the archive adapter. Their typed
serialization avoids an application JSON parser and provides bounded per-record decoding. Retain
the already locked tempfile 3.27.0 (MIT OR Apache-2.0) as a production dependency for exclusive
scratch ownership and no-clobber publication. SQLite backup and BLAKE3 are existing dependencies.
Official provenance: [serde](https://crates.io/crates/serde/1.0.229),
[serde_json](https://crates.io/crates/serde_json/1.0.154), and
[tempfile](https://docs.rs/tempfile/3.27.0/tempfile/struct.NamedTempFile.html).

A whole-catalog backup preserves unrelated derived data and binds portable recovery to internal
schema. A single JSON array requires either whole-library buffering or a more involved streaming
parser. Copying live tables independently can mix different committed decisions. These alternatives
do not meet the selected boundary as directly.

## Validation and replacement

Cover populated and empty exports, Unicode, stored R3 and R4 evidence, concurrent live writes,
bounded records, cancellation, malformed/truncated files and preservation of an existing destination.
Verify the actual settings workflow before claiming user-facing export delivery. Integrated R4
verification measures temporary storage, elapsed time and memory at retained-library scale.

A later format uses another explicit version and converter; never reinterpret version 1 fields.
Replacing serialization or snapshot engines preserves the port and archived decisions. Restoration
must stage and validate before atomic publication, preserve unmatched intent and newer local choices,
and keep explicit backup application separate from automatic reindex/reassociation authority.
