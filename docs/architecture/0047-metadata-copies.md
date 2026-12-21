# ADR 0047 — Save photo metadata to a copy or the original

Status: Accepted

Date: 2026-12-16

Amended: 2026-12-21

## Context and decision

Saving a new copy is the default each time a dialog opens. Editing a photo in its existing
folder without keeping a second file requires a separate, explicit choice per submission.
Both modes use the [file operation journal](0042-windows-file-operations.md). A sidecar or
catalog override would leave the original EXIF visible to other applications.

Allow a typed change only with a direct copy or an explicit update of the selected original.
An update has no destination argument. A missing directory never authorizes modification.
Record the selected fields and mode. Older copies retain their existing meaning. Keep results
in local history and never write an adjacent report containing source paths. A failed edit
cannot fall back to copying or overwriting. No source metadata goes to a service.

## Implementation

Read from the held, locally available source. Process one JPEG or static PNG at a time,
up to 64 MiB, with bounded metadata, fields and container parts. Refuse ambiguous compound
images. Do not re-encode pixels. Keep the current orientation and color rendering information.
Editing rewrites primary EXIF fields and drops thumbnails and maker notes that may contain
stale offsets. Change only the original capture timestamp. For shifts, use the first valid
EXIF time in [reader order](0006-exif-capture-time-adapter.md), retaining its subsecond and
offset evidence. An absolute value supplies a new wall clock to the second, without an
inferred timezone. Privacy cleanup removes descriptive metadata including location, date,
camera, author, comments, previews, XMP and IPTC. It does not redact pixels, filenames or
color profiles.

Use the existing BSD-2-Clause kamadak-exif 0.6.1 parser and its experimental writer behind
one adapter. Pin [img-parts 0.4.2](https://docs.rs/img-parts/0.4.2/img_parts/) for compressed
container parts and [time 0.3.55](https://docs.rs/time/0.3.55/time/) for checked wall-clock
arithmetic, both under MIT. The two pure Rust libraries support the existing Windows targets
without a separate installer or process. Keep all engine types and errors inside adapters.
ExifTool would cover more formats, with an extra shipped executable, process lifecycle and
distribution obligations. A homegrown TIFF parser would increase the untrusted input surface.

Some writers omit the zero after the child directory entries. The pinned parser can recover
fully parsed fields when the only reported defect is an unexpected child continuation. Never
follow that continuation. Reject any other parser issue and use strict parsing for output.
The ordinary catalog reader keeps its original validation rules.

Validate the edit and its encoded fields before publishing. For a copy, flush and rename a private
temporary handle without replacing anything. Check output identity and size. A durable
receipt supports publication retry without executing the edit again. Treat interrupted
operations without sufficient evidence as uncertain.

## Updating the selected original

Retain the Windows file ID, filename, permissions, unrelated streams and creation date.
A destructive truncate followed by a write can leave an unreadable photo. Replacing a path
with a temporary file changes the file ID. It also requires permitting a competing rename
between source verification and replacement. Neither is acceptable for the original.

Only this operation uses a per-file [NTFS transaction](https://learn.microsoft.com/windows/win32/api/winbase/nf-winbase-createfiletransactedw).
Microsoft [discourages new TxF dependencies](https://learn.microsoft.com/windows/win32/fileio/deprecation-of-txf).
Keep it isolated behind the Windows adapter. Unsupported volumes, access conflicts, and
multiple hard links fail closed. The user can still choose a copy. If Windows drops this
capability, disable original updates until another adapter proves equivalent safeguards.

The adapter may use unsafe calls through the pinned windows-sys bindings for CreateTransaction,
CreateFileTransactedW, GetFileInformationByHandleEx, CommitTransaction and RollbackTransaction.
Use owned handles and bounded, terminated paths. Open only an existing file under a pinned
parent, exclusively, without recall or following a reparse point. Verify identity, revision
and a single link before writing. Flush and close the staged data before committing. Errors
and cancellation before commit roll back. After commit, verify the actual file and persist
its receipt. A missing or mismatched receipt cannot authorize replay.

If the encoded bytes already match, leave the file untouched and complete only the journal
entry. Preserve the catalog revision, thumbnail and duplicate preference.

Publish the selected location with current evidence. Retain album and favorite decisions
without carrying the old digest to the revised file. Reevaluate the preferred duplicate
against remaining matching files. Retry catalog publication separately from writing.

## Validation and replacement

Exercise calendar boundaries, missing evidence, orientation, metadata removal, malformed
input and preserved image data. Check conflicts, cancellation, catalog publication, copy
isolation and interrupted updates on disposable Windows files. Stop an affected format if the
pinned writer or container handling fails these invariants. Retain the journal decoder and
history when replacing the writer or removing the entry point.
