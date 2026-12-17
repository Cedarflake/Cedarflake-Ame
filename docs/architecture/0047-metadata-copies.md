# ADR 0047 — Export edits to photo metadata

Status: Accepted

Date: 2026-12-16

## Context and decision

A batch may include an original, its variants and a file on a different volume. In-place
rewrites would change their identities, damage the basis for duplicate review and require an
undo store. Use the [file operation journal](0042-windows-file-operations.md) to export new
files. A sidecar or a catalog override would leave the original EXIF visible to recipients.

A direct copy with an explicit typed edit is the only permitted write. Select the exact
locations, review the count and destination, and request new copies. A recorded edit cannot
be applied to a move, delete or rename. Older copies have no edit. Never retry a transform
failure as an ordinary copy. Journal entries contain the field changes selected by the user.
Keep results in local history. Never generate an adjacent export report with source paths,
even on collisions, partial failure or cancellation. No source metadata goes to a service.

## Implementation

Read from the held, locally available source. Process one JPEG or static PNG at a time,
up to 64 MiB, with bounded metadata, fields and container parts. Refuse ambiguous compound
images. Do not re-encode pixels. Keep the current orientation and color rendering information.
Editing rewrites primary EXIF fields and drops thumbnails and maker notes that may contain
stale offsets. Change only the original capture timestamp. For shifts, use the first valid
EXIF time in [reader order](0006-exif-capture-time-adapter.md), retaining its subsecond and
offset evidence. An absolute value supplies a new wall clock to the second, without an
inferred timezone. Privacy export removes descriptive metadata including location, date,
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

Validate the edit and its encoded fields before publishing. Flush and rename a private
temporary handle without replacing anything. Check output identity and size. A durable
receipt supports publication retry without executing the edit again. Treat interrupted
operations without sufficient evidence as uncertain.

## Validation and replacement

Exercise calendar boundaries, missing evidence, orientation, metadata removal, malformed
input and preserved image data. Check conflicts, cancellation, catalog publication and
unchanged source bytes on disposable Windows files. Stop an affected format if the pinned
writer or container handling fails these invariants. Retain the journal decoder and history
when replacing the writer or removing the entry point.
