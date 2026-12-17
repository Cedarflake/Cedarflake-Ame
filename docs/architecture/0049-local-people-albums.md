# ADR 0049 — Optional local people albums

Status: Accepted for validation · 2026-12-17

## Context

Photos of a person can belong to different folders and manual albums. Whole-image similarity
cannot isolate individual faces in a group photo. The [workbench](../product/workbench.md)
requires local grouping with user controls, user-supplied names and the ability to erase data.
External identity services would disclose face data. A second native vision runtime would
add another packaging and failure boundary.

## Decision

Use the isolated CPU worker, verified model installer and cooperative scheduling from
[ADR 0046](0046-local-photo-observations.md). MSI and MSIX ship the two unmodified ONNX files
from the pinned OpenCV Zoo revision on GitHub. Only the portable edition downloads them
after an explicit start. Limit transport
to the declared HTTPS objects and verify size and SHA-256 before installation and use.
Install the Apache license and [attribution](../../rust/src/adapters/classification_runtime/vision/people-notice.txt)
with the files. Neither executable code nor training data is downloaded.

- [YuNet](https://github.com/opencv/opencv_zoo/tree/48b10fa505aeb51fbd127fc60a5c660040e823b7/models/face_detection_yunet)
  (MIT) detects faces and five landmarks on a padded 640 × 640 BGR input. Require confidence
  of at least 0.85 and a 20-pixel short edge. Suppress overlaps above 0.30 intersection over
  union. Process up to 16 faces per image.
- [SFace](https://github.com/opencv/opencv_zoo/tree/48b10fa505aeb51fbd127fc60a5c660040e823b7/models/face_recognition_sface)
  (Apache-2.0) maps the aligned 112 × 112 RGB crop to 128 components. Normalize before cosine
  comparison. No label, source path or library identifier goes to the worker. Face features
  stay inside the local native boundary.
- The first face in each group is a fixed reference. Compare up to 256 active references,
  narrowing larger sets with indexed bands of feature signs. Require a cosine score of at
  least 0.50 and a 0.04 lead over the next group. Never assign two faces in a single photo
  to the same group or merge two groups automatically. Ambiguous matches start new groups.
  These are conservative grouping heuristics, not calibrated identity probabilities.
- Schema 90 adds group identities, lookup bands and observation membership. Admission checks
  active scan, asset, location and source generation. Save membership and observation together.
  Viewing an album freezes membership at an observation cutoff. A name change uses a separate
  revision and cannot change membership. Names, groups and feature vectors stay out of rule
  albums, exported organization decisions, image metadata and diagnostics.
- Grouping starts enabled on MSI and MSIX and disabled on portable installations.
  Keep existing user choices. Turning grouping off keeps results. Confirmed erasure retires the worker and
  removes matching data and names together. It leaves photos, manual albums, other analyses
  and verified model files intact.

## Consequences and validation

Large changes in pose, partial occlusion, low resolution and different lighting can split
one person across groups or put different people together. Show the photos and let the user
supply or change the name. Do not infer an identity or use the groups for access control.

Check edition defaults and explicit user choices, model integrity, orientation and alignment, grouping, distinct faces in one
image, stale writes, names, cancellation, restart, erasure and migration rollback. A different
feature space or grouping algorithm requires a new pipeline and an explicit decision about
existing names. Never map a name to a new group by numeric position. Rollback of schema 90
uses the pre-upgrade catalog backup.
