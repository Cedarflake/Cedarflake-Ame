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
two V3.10.0 conversion files on ModelScope by name, length and SHA-256. Only an explicit
installation request can fetch them (21,450,882 bytes total). Download staging, range validation,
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
confidence values. Text on tilted or extremely dense pages can be missed or misread.

Schema 88 adds an opt-in setting, immutable observations and a local FTS5 index. Commit a result
only against a matching active scan, asset, location and source generation. Revalidate successful
reads under a short source guard after inference. Skipped sources are retryable. A new pipeline
uses a different identity. Old results cannot satisfy a new query. Pausing retains progress.
Clearing joins any active writer and deletes results and search postings for that kind together.

The [shared filter](0033-structured-gallery-filters.md) includes the normalized literal and the
highest visible observation ID at submission. New results cannot widen a reviewed selection.
Reapplying the search takes a new snapshot. Short strings use literal verification alone. Longer
ones use trigram candidates and the same literal check, before representative selection.

## Validation and replacement

Exercise migration rollback, multilingual substrings, source replacement, stale search results,
queued cancellation, manual priority, selection bounds and copying in the Windows viewer. Check
memory and interruption on large collections before release. A replacement reader needs new
pins, license review, geometry and recognition fixtures and a separate pipeline identity. Model
or worker retirement leaves gallery decisions intact. Downgrade uses the migration backup.
