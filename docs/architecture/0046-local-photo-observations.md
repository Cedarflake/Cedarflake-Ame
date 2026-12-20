# ADR 0046 — Local photo observations

Status: Accepted for validation
Date: 2026-12-16

## Context and choice

Searching a screenshot for a literal string requires recognized text and geometry. Image similarity
does not supply either. [Windows.Media.Ocr](https://learn.microsoft.com/uwp/api/windows.media.ocr)
requires desktop package identity. Selecting it would leave the portable and MSI editions without
the same engine. Use the existing isolated ONNX worker on CPU across the three editions. This
keeps recognition independent of the GPU selected for semantic encoding.

## Model delivery

The selected detection and recognition artifacts are the mobile Chinese PP-OCRv5 models converted
to ONNX by RapidOCR. They cover Chinese, Japanese and English. The recognizer contains its own
character table. The [model notice](https://github.com/RapidAI/RapidOCR/blob/main/python/MODEL_LICENSES.md)
identifies the upstream rights holders and Apache-2.0 terms. See the
[detector](https://huggingface.co/PaddlePaddle/PP-OCRv5_mobile_det) and
[recognizer](https://huggingface.co/PaddlePaddle/PP-OCRv5_mobile_rec).

The [versioned source](../../rust/src/adapters/classification_runtime/vision/source.rs) pins the
two V3.10.0 conversion files on ModelScope by name, length and SHA-256 (21,450,882 bytes total).
MSI and MSIX include them beside the other verified model packages. Read the installed files
in place and fail verification on a missing or damaged package without attempting a download.
In the portable ZIP, only an explicit installation request can fetch them.
Download staging, range validation,
directory guards, license placement and runtime verification reuse the
[managed installation policy](0034-versioned-classification-contracts.md#managed-model-installation).
Redirects must remain on HTTPS on the admitted host or its subdomains. An interrupted install
retains resumable bytes. Noninteractive startup cannot authorize a network repair.

## Execution and persistence

A background job obtains bounded pages, prioritizes screenshots and honors foreground read demand,
cancellation and available memory. The analyzer validates local identity, decodes with the existing
orientation-aware input adapter and sends RGB pixels of at most 1920 pixels per side to a
below-normal-priority worker. No original path is passed to the recognizer. The worker pins model
and runtime handles, validates the pipeline before the first request and bounds each response.
It detects up to 128 regions, decodes text with CTC and returns normalized line rectangles with
confidence values. Interior character boundaries use the midpoints between CTC label centers
on the detected reading axis, corrected for padding and normalized to 16 bits. These are
estimates. For evenly spaced full-width characters, the viewer uses the cell grid if every
cut is within a quarter of a cell of the corresponding boundary. Wider gaps keep their
measured positions. Text on tilted or extremely dense pages can be missed or misread.
Drop the optional boundaries when a page would exceed the worker response limit.
For lines without positions, including earlier observations, the viewer estimates advances
from the recognized text on first drag. It selects complete grapheme clusters. No library
reindex is needed for this display change.

The standalone viewer and a library preview without a usable index can request a single
recognition through the same guarded source reader. The request shares the decode queue
and memory limit with background jobs. Check the source again after recognition. Retire the
request when the viewer changes images or closes. This path does not publish an observation,
create a catalog entry or change any background preference.

Schema 88 stores explicit preferences, immutable observations and a local FTS5 index.
When a preference is absent, MSI and MSIX enable text recognition, People, Places and
photo quality. The portable edition starts with these four features off. Only text recognition
and People use packaged models. Places and photo quality use local readers, so their default
activation is independent of model availability. Never persist an edition default as a choice.
Read the same preference and default at startup, job admission and publication. Turning a
feature off or clearing its results takes precedence, including across upgrades and edition changes.
Commit a result
only against a matching active scan, asset, location and source generation. Revalidate successful
reads under a short source guard after inference. Skipped sources are retryable. A new pipeline
uses a different identity. Old results cannot satisfy a new query. Turning indexing off retains progress.
Clearing joins any active writer and deletes results and search postings for that kind together.

The [shared filter](0033-structured-gallery-filters.md) includes the normalized literal and the
highest visible observation ID at submission. New results cannot widen a reviewed selection.
Reapplying the search takes a new snapshot. Short strings use literal verification alone. Longer
ones use trigram candidates and the same literal check, before representative selection.

## Quality observations

An optional CPU analysis uses the orientation-aware decoder and the existing image library.
It requires no ONNX file or network access. Beyond the 16 Mi-pixel full-decode budget,
admit sequential grayscale and RGB JPEGs up to 64 megapixels and 16,384 pixels per side.
Use the existing scaled DCT decoder with at most 64 MiB of output, cross-check the original
display dimensions and use those for resolution. Larger progressive JPEGs and other large
containers remain skipped to bound memory. The detail estimate is based on the
[re-blurring principle](https://doi.org/10.1117/12.702790). A box filter changes edges more
on a sharp image than on a soft one. Compare horizontal and vertical intensity differences
against their differences after a nine-sample filter on a raster bounded to 768 pixels per
side. Low edge energy yields no focus judgment. A contrast loss below 36% suggests softness.
Clipping requires at least half of the visible samples at or below 20 or at or above 235
on an 8-bit luminance scale and a mean below 44 or above 211 respectively. The original
short edge below 480 pixels or fewer than 500,000 original pixels marks a small image.
Intentional high-key art, silhouettes and shallow focus can trigger these heuristics.

Persist measurements and searchable issue tags under a separate versioned pipeline. The
gallery binds a quality filter to a publication cursor, like an image text search. The
quality workspace uses the same cursor for its four overlapping counts. Collect their totals
during the existing progress scan, then count newly published observations incrementally. Reopening
a rule refreshes that boundary. A job leases one kind and shares the decode slot with other
jobs in arrival order, releasing it after each image. Clearing a kind cannot clear another.
The adapter can be replaced independently by changing the pipeline identity and checking
the fixtures for sharpness, exposure, scaling and transparent inputs.

## Validation and replacement

Exercise migration rollback, multilingual substrings, source replacement, stale search results,
queued cancellation, manual priority, selection bounds and copying in the Windows viewer. Check
memory and interruption on large collections before release. A replacement reader needs new
pins, license review, geometry and recognition fixtures and a separate pipeline identity. Model
or worker retirement leaves gallery decisions intact. Downgrade uses the migration backup.
