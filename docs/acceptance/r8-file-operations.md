# R8 filesystem verification

Status: active filesystem operation verification procedure.

The [roadmap](../roadmap.md) owns delivery status. The
[merged product scope](../product/organization-workflows.md#r8---file-organization-and-recovery)
owns authorization and file-operation behavior. Windows Sandbox is the local isolation
route; hosted Windows checks provide repeatable integration coverage.

## Source changes after confirmation — 2026-12-28

With the Beta 11 executor (`0867cc1c`), changing the second of three authorized photos before
dispatch left the last two items pending after reopening the catalog. Both a single location
update and a rescan reproduced the interruption.

After the fix, the recording adapter received only the first and third recycle requests.
The reopened SQLite journal showed two published items, one source-change failure and no
unfinished work. A journal write failure or an unknown native outcome still stopped the batch.
All four fixture files, including an unselected sibling, matched their pre-dispatch bytes.
The adapter simulated recycling without calling the Windows Recycle Bin.

## Cross-volume recovery — 2026-12-21

On `465dbd1b`, stopping after the copy receipt and moving the source externally caused a second
inspection to record a completed move. The journal had never admitted source removal.

With the journal check in place, the Windows Sandbox worker ran against two distinct volumes.
Three inspections across reopened catalogs kept the move unresolved both before removal and
after a cancelled removal. The original at its new path and the copy retained their bytes.
Losing the final receipt after removal still allowed recovery. Explicit continuation completed
an unchanged move and preserved both files when the copy changed without changing size.
Unrelated files on both volumes retained their hashes.

## R13 - Metadata copies

The JPEG and static PNG fixtures cover EXIF correction across a leap day, offset and
subsecond handling, removal of embedded previews, GPS and descriptive fields, preserved
orientation and pixel equality. The compact EXIF fixture recovers a complete capture date
from a child directory missing its terminator. A truncated date, bad field pointer or
ambiguous container prevents publication.

In Windows Sandbox, cancelling before execution produced no output. A conflict left the
occupied file untouched and published an edited copy with a new identity and corrected
camera and capture time. Removing its metadata produced the original PNG bytes. Neither
operation wrote a source-path report. A separate organization run retained report-only retry.

In the x64 desktop client, a PNG and two JPEGs, including a compact EXIF directory, each
produced one edited copy and one privacy copy. Importing the destination recovered the
2024 leap-day timestamp and a Chinese camera model on the edited set. The privacy set
contained neither. File and single-photo context menus opened separate dialogs. The operation
journal distinguished three edits from three privacy copies. All sources matched their initial bytes.

### Editing the original

On a disposable NTFS volume in Windows Sandbox, editing a PNG changed its capture time and
camera details without changing the file ID or adding an image. Privacy cleanup restored
the fixture's original bytes. A cancelled request, an old selection, a conflicting open handle
and a second hard link prevented writing. Dropping an uncommitted transaction after a partial
write and truncation restored the full file. An interrupted edit without a receipt required
inspection. The virtualized system volume rejected transaction access.

The catalog regression publishes the edit before and after a watcher observation. In both
orders, reopening preserved the favorite and moved the old duplicate preference to the
remaining matching file. Repeating privacy cleanup on the same PNG kept the modification
time, Windows file revision and catalog generation intact. The matching catalog test also
preserved the duplicate preference and catalog revision.

In the isolated x64 client, the File menu opened the edit and privacy dialogs for a JPEG
and a PNG. Both started in copy mode. The test supplied a folder and verified two edited
copies against the untouched sources. Choosing the original hid the folder and published both
edits without a second dialog. The resulting files matched the edited copies byte for byte.
After privacy cleanup both matched their original hashes. Holding the files open caused two
failures without changes. Retry from history reopened in copy mode and cancellation added no
operation. The source and output directories each contained two files.

## R11 - Templates

A Windows Sandbox run on four disposable PNGs exercised four-level filing, including dates and
non-ASCII names, and sequence-based rename in place. A second request loaded the fourth
destination and preserved its letter and number across the preview boundary.
Traversal and an unreviewed pattern were rejected. Sampling created no files. Both operations
published four results, preserving the contents and sizes of the four files. A collision and an
unrelated sibling retained their original bytes.

The migration regression exercises a rejected upgrade, retry and reopening with retained export
history and skips. The selection checks cover ascending and descending gallery order and a source
change on a later preview page. The widget check jumps to the tail of a simulated 70,137-file
selection, delays that window during a template edit and then narrows the dialog. It verifies
bounded reads, confirmation timing, the retained scroll offset and late-result rejection.

The x64 Windows client previewed two photos and a separate 163-file selection. The latter put
template controls beside the scrolling preview. The last result changed from a hyphen to a space
before `fg` without resetting the list. Folder levels and manual input shared the same preview.
The form rejected traversal and closing the dialog preserved every source name.

With 163 disposable photos in Windows Sandbox, changing between composed and manual input
kept the template title fixed. The field centers were 48 logical pixels below the action
row center and both hints started at 72 pixels, including at 1100 × 700. Scrolling to
the last field in the menu left the preview in place. A folder pattern saved in Copy
reopened from Move and stayed out of Rename. Removing it retired the stored entry while
keeping the current draft editable. Closing the dialogs left the original selection intact.

In the x64 Sandbox client, three photos were copied into year and month folders, renamed
in place using letter and number fields, then moved into dated subfolders. The journal
recorded all nine changes. All six destination files matched the original hashes.
Cancelling permanent deletion left a separate three-file selection intact. The next
confirmation defaulted to the Recycle Bin. After restoration through Windows and a
restart, Ame showed all three photos and their deletion records without a manual import.
The restored files retained their names and bytes.

## Disposable data and execution boundaries

Stage client binaries and sample copies from the established `build/test` corpus in a leased
`Invoke-AmeAcceptanceScratch` directory, then pass them into Windows Sandbox through a read-only
mapped input folder. Copy them into guest-local writable storage before testing. Keep source
fixtures, targets, catalog, and journal in separate guest-owned subdirectories. Follow the existing
[storage and cleanup procedure](quality/execution-safety.md#execution-scope-and-storage); preserve
the reusable corpus and original catalogs. Never give the test process real-library roots or a
production profile. No real photographs or catalogs enter hosted CI.

Use a scoped [`.wsb` configuration](https://learn.microsoft.com/en-us/windows/security/application-security/application-isolation/windows-sandbox/windows-sandbox-configure-using-wsb-file)
with networking and clipboard redirection disabled. Do not expose host source folders or writable
host mappings to mutation fixtures. Capture compact evidence before closing the sandbox; recovery
checks restart Ame within the same sandbox so its test files and history survive the app restart.
Verify the native capabilities required by the affected operation before connecting its UI actions.

Scratch storage supplies ownership and cleanup, not operating-system isolation. The production
operation boundary must validate resolved roots, file identity and target state, and reject path
escape or unapproved reparse traversal. First exercise boundary attacks and process termination in
Windows Sandbox or a disposable hosted Windows job, using synthetic files and fixture-only sentinel
targets. Local client verification follows those checks. Never point a deliberately hostile fixture
at user data.

Record relative paths, file sizes and content hashes before and after a run. Include untouched
sibling files outside the operation's allowed source and target roots but inside owned test storage.
Assert the exact permitted changes and retain compact journal/catalog evidence; success messages
alone do not establish integrity. Join owned processes before cleanup. Link fixtures must remove
their owned links without traversal before returning to scratch cleanup, which rejects reparse points.

## Required outcomes

Use the real Windows operation adapter and persisted catalog/journal for execution checks. The
[file-operation decision](../architecture/0042-windows-file-operations.md) owns API admission.
Fault injection supplies a reproducible interruption or error; assertions inspect persisted results
after recovery. Test Ame's parameters, authority, result mapping and recovery rather than duplicating
the system's internal copying algorithm.

| Scenario | Required observation |
| --- | --- |
| Preflight, rejected or stale authorization | Source and target paths and bytes stay unchanged; a changed selection cannot execute an earlier request |
| Copy, same-volume move or rename | Only authorized paths change; content is preserved; copy keeps its source; catalog identity and durable album/favorite decisions remain correct |
| Numbered collision naming | Existing files stay unchanged; occupied suffixes and racing destination creation lead to another available name, never overwrite; actual names reach the catalog and TXT report |
| Locked file, unavailable root, invalid name, Chinese or long path | Supported paths work; rejected items retain their sources and existing targets; partial results identify the affected items |
| Root replacement, path escape, reparse point or changed target | Execution stops before an unauthorized write; out-of-scope sentinel files stay unchanged |
| Cross-volume move | A complete verified target is published before authorized source removal; a failed or interrupted copy retains the source |
| Cancellation, database failure, process termination | Restart reconciles disk, journal and catalog without unapproved loss, repeating a completed mutation, or reporting unfinished work as complete |
| Delete confirmation and supported system restoration | Each new confirmation defaults to recycling; cancel/close leaves files intact; an explicitly checked and confirmed permanent deletion is recorded without a restore action; unrelated files and Recycle Bin contents stay untouched |
| Non-recyclable item and Windows fallback prompt | Declining or cancelling preserves the file; affirmative native confirmation permits only the confirmed deletion; absent confirmation cannot authorize permanent fallback |
| Merged-card deletion and explicit preferred-member deletion | A merged ordinary-gallery card deletes its confirmed frozen group; a group-member or single-file action deletes only its bound file. Remaining duplicates receive a persisted preference; empty groups disappear. Failed/cancelled files keep their preference, and late callbacks cannot delete a replacement |
| Multiple album destinations and TXT result report | Ambiguous items are skipped without changing files or memberships; other items proceed; final feedback and one uniquely named report contain actual exceptional outcomes; clean runs create no report and report-write failure does not replay mutations |
| Native completion and progress callbacks | Overall success with aborted or failed items is not reported as full success; actual renamed destinations reach the catalog; estimates and stopping states remain accurate |
| Cloud-only or changed source | No implicit hydration; stale or unavailable evidence cannot authorize mutation |

Inject failures at Ame-owned boundaries: durable intent, native submission, receipt of an item
result, and catalog reconciliation. In native integration, also interrupt real transfer and exercise
disk-full, collision, lock and cancellation behavior. Do not fabricate callbacks for undocumented
Windows internal stages. A missing completion callback must leave a recoverable uncertain outcome.
Check both sides of a durable transition only where recovery differs; avoid equivalent combinations.
Recovery preserves the original authorization scope and rechecks files before further mutation.

## Windows integration and workload selection

Small integrity and recovery fixtures run for changes affecting file operations. Desktop checks
cover choosing an action, its target, conflict resolution, progress, cancellation and recovery with
sample copies. For custom naming, compare the inline examples with the eventual destinations
and verify that closing the dialog has no effect on files. Existing unrelated UI changes do not acquire a
new full filesystem suite. Follow the [test-design standard](../development/testing.md) and
[existing CI selection](quality/gate-selection.md).

Sandbox and hosted Windows integration verify actual file locks, volume identity, supported recycle
behavior and native publication semantics. Cross-volume acceptance requires two genuinely distinct volumes
in that disposable environment; two directories or an injected cross-volume error do not prove it.
Prepare a bounded disposable volume fixture there when implementing this workflow, with cleanup
scoped to its created resources. Do not repartition or configure the workstation for these checks.

Permission and disk-full errors can be injected for focused recovery tests; native guarantees still
need their applicable Windows integration evidence. Include an oversized or otherwise non-recyclable
fixture and exercise both answers to the native permanent-deletion prompt, without a Yes-to-All
shortcut. A completion callback alone does not prove prior authorization. Test restoration only for
successfully recycled items through the admitted system route and restart Ame to verify its
independent history, without relying on Explorer's undo stack. A missing runner capability
needs a scoped equivalent Windows check or remains an explicit gap for that action. Small fixtures
establish correctness; large batches and sustained resource checks belong to affected performance
acceptance or release qualification.

The native probe supplies disposable operation and volume fixtures. Verify durable execution,
interruption recovery and the connected desktop workflow through their affected owners.
