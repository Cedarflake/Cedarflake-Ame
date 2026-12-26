# Semantic retrieval quality

This record supports the query policy in [ADR 0040](../architecture/0040-durable-discovery-features.md).
It records target retrieval, not precision labels for every returned image. Private media, queries,
catalog extracts and temporary experiments remain outside Git.

## Reference frames

On 2026-12-02, 24 retained reference images were compared with a 368-image collection using four
views: full image, central 75% crop, white frame and black frame. The pinned SigLIP 2 model and
corrected native text runtime were unchanged; image-only measurements do not use text features.
The stored 368-vector collection has SHA-256
`b6f59e210c7c24eba8278b0ea1802cce309b56d39771244b6c7a78e372692213`.

| Comparison | Target ranked first | Target in first five | Changed result membership |
| --- | ---: | ---: | ---: |
| Whole-image ranking | 95/96 | 96/96 | Baseline |
| Strict-frame content reranking | 96/96 | 96/96 | 0/96 |

The changed case is a code/chat screenshot with a black frame: its original content moves from
third to first, ahead of two different code screenshots. The strict detector recognizes 31 of the
48 added frames and leaves the remaining 17 alone. All 24 full-image and 24 crop views remain
unchanged. These reused previews and vectors are regression diagnostics, not an independent
large-library accuracy estimate.

A separate current native-pixel comparison encoded the reference and its two known competitors
with the guarded runtime. The black-framed target scores 0.90932912, behind 0.91688353 and
0.91106325; auxiliary content scores 0.99991924 and restores first place. This native ranking
comparison is restricted to those three competitors. It performs no source-media or catalog writes.
The final product-pixel probe reproduces that ordering with six native encodes, retains identical
whole-image features for all three competitors, and leaves both the full and white-framed target
first. The unmodified night photograph and both transparent-frame controls produce no auxiliary
view. Focused adapter, source-lease, preparation, cancellation and retrieval checks pass 23 tests.

Unrestricted maximum-score admission was rejected because it added 283 candidate/query matches
across the diagnostic trials. The admitted policy uses the auxiliary view only after the original
whole-image threshold passes, leaving the selected set intact. The unchanged night-photo control
and transparent-frame controls receive no auxiliary view. One untouched black-canvas reaction image
also meets the strict geometry rule: pixels cannot establish whether that canvas was added later.
Keeping whole-image admission limits this ambiguity to ordering; semantic precision remains bounded
by the model and requires separately labeled examples.

## Text queries

The [lowercase correction](r5-calibration.md#lowercase-text-correction) owns the reproduced English
case-normalization defect and native comparison. On the retained 24 descriptions per language,
case normalization changes English target-first retrieval from 19 to 21, top-five from 23 to 22,
and mean reciprocal rank from 0.8573 to 0.9074. All 24 English targets remain admitted. Chinese
results remain 15 first, 20 in the first five and 23 admitted. The isolated top-five regression
remains part of this comparison; stronger aggregate ordering does not mean every query improves.
A generic photo-caption prefix was also compared
on 24 retained Chinese descriptions: target top-five retrieval fell from 20 to 16, so it was rejected.
No automatic caption prefix, scope-relative threshold, translation dictionary or lower global
admission threshold follows from these experiments. Chinese queries retain their existing encoding
and relevance threshold; the English normalization correction does not establish an improvement in
Chinese-language accuracy.

## Description recall on paintings

Two new Windows x64 catalogs each indexed 59 distinct paintings and 24 smaller JPEGs produced
by Ame's 256-pixel previewer. Each description targets one work based on its title. Results
can include other relevant paintings. The work list, targets, 24 descriptions per language
and three unrelated controls per language were fixed before inference (manifest SHA-256
`bc27039e03c687b6ec26208b8ea9d6457de6de09650c133720fe28752ea46cec`).

| Target in the original folder | First | First five | Admitted | First five before filtering |
| --- | ---: | ---: | ---: | ---: |
| English | 16 | 20 | 21 | 22 |
| Simplified Chinese | 8 | 9 | 9 | 20 |
| Japanese | 5 | 5 | 5 | 17 |

Independent score ordering from the stored image vectors and the current text worker reproduced
all 81 result lists at the 0.09 cutoff. This excluded 11 Chinese and 12 Japanese targets in the
raw first five. An unrelated Chinese query reached 0.072, above some relevant scores. All nine
unrelated controls returned empty lists. This small sample does not establish a safer global
cutoff. The 368-image regression set retained its 21 English and 15 Chinese
first-place targets. All 96 saved reference views kept the target first with the frame policy.

All 24 small references ranked their original first in the folder and across both roots.
Widening the scope preserved the relative order and membership of qualifying originals.
The two independent runs agreed on every ordered list. Reopening retained all 83 classifications
and the sampled six text and three reference results. Both folders retained their file hashes.

A second title check used the other 41 paintings plus 18 from the first set as distractors.
Its 24 new targets and 36 absent subjects per language were fixed before scoring (manifest
SHA-256 `58d636b9e2212e8dc5b9b429cc3705d937b3848ec506771baa8dc0cce09353ae`). The existing
threshold and a lower candidate had the following effects on this second set.

| Cutoff | English top five | Chinese top five | Japanese top five | Absent queries with hits |
| --- | ---: | ---: | ---: | ---: |
| 0.09 | 19/24 | 7/24 | 11/24 | 2/108 |
| 0.08 | 19/24 | 10/24 | 12/24 | 6/108 |

Both false-positive queries at 0.09 described a motorcycle painting. Lowering the
cutoff would admit four more unrelated queries. The search policy remains unchanged.

On 2026-12-26, fresh Windows x64 catalogs at `59c38b05` reproduced both sets of rankings.
With the [revised illustration category](r5-calibration.md#paintings-in-the-illustration-category),
78 of 83 labels differed from the earlier run. All 81 text queries and 24 reference images
returned the same ordered lists as before in both scopes. Reopening preserved all 83 labels
and the results of the nine repeated searches. The separate illustration album showed 98 of
100 paintings before and after reopening, including 40 of the 41 held-out works.

## Model delivery and defaults

The x64 offline Windows Sandbox ran the application with the verified OCR and People files in
the installation layout and an empty user profile. Both indexes started automatically. Five
inputs produced ten text lines and seven groups, with no downloads or skipped files. With
damaged attribution files, startup and explicit retry both rejected the packages without a
download. A new portable profile left both features off with no managed models.

The MSI and MSIX inventory contains seven model artifacts and six attribution files verified
by length and SHA-256. Portable checks reject the entire model payload directory. The Windows
checks used a Debug client with the optimized Rust development profile. They do not establish
ARM64 inference performance.

In a separate offline run, all eight feature switches were accessible under Features. Turning
off exact duplicate detection expanded the gallery and disabled merging. The Data section kept
analysis results, storage and organization records together. The portable client requested
confirmation for each missing model. A controlled byte stream exercised progress, background
transfer, reopening and cancellation without using the network. The recognition and grouping
checks used the local model files.

## Image text search

The Windows x64 client downloaded and verified both mobile OCR files and indexed three isolated
screenshots. A literal query for `Cedarflake` returned one image. The viewer highlighted its line,
selected that line by a rectangle and sent the three recognized lines to the recording clipboard
adapter. Escape returned to the image and then to the gallery. Turning off automatic recognition
keeps existing text. Clearing the results in Settings removes it.
One English sample confused lowercase L and uppercase I in *Album*.
These fixtures verify the workflow and do not measure recognition accuracy across a collection.

Native checks cover CTC repeats, disconnected noise, source replacement, screenshot priority,
literal multilingual search, the selection boundary during indexing, retry and migration rollback.
The desktop lifecycle checks cover disabling and removal, coalesced background reads, no unattended
downloads and rejection of late results for a different source generation.

In Windows Sandbox, a text search result, a library image with background recognition off
and a standalone image all supported selecting a single Chinese character, a range in either
direction, a line, multiple lines and the whole image. Both Ctrl+C and the toolbar action
copied the expected text to the guest clipboard. Opening the next standalone file reset the
selection and produced a new reading. A cancelled model prompt left the portable profile
unchanged. Manual reads added no files or index records and left automatic recognition off.

The interaction checks also cover complete graphemes in earlier records, delayed responses
after changing images and foreground reading while an index job is suspended.

## Rule albums

On Windows x64, the desktop client in an isolated Sandbox scanned three images. Saving a
filename search, clearing the search and opening the rule from Albums restored one matching
photo. Editing the search and updating the rule advanced its revision. Switching to the
gallery and back retained the new result. Renaming changed the heading. After removal all
three images remained, and navigation back to Albums did not restore the deleted rule.

The SQLite check replaced the contents of one source while a second source was present.
Reopening used the new members of the original root. Conflicting names, stale revisions and
mixed literal/description inputs were rejected. A failed schema 89 upgrade rolled back.
The search-session fixture reran a saved description with an extension filter against a new
result set and superseded a delayed rule read. It did not evaluate model accuracy.

## Photo quality

The x64 Windows Sandbox checked the four issue counters against each category’s photo wall
across six files. Each exposure issue and low resolution had one match. Blur had none.
Opening a result and returning kept the chosen category. The gallery's independent exposure
filter survived a round trip through Organize. The same sidebar and photo wall remained usable
at 1100 × 700 and with the sidebar collapsed.

A Windows desktop session in Sandbox checked low resolution and both exposure filters.
Each selected the intended image among five fixtures. Clearing filters restored the complete
selection. The same composition at 768 and 1,536 pixels formed one similar group and showed
a resolution reason on the larger image. Neither member became preferred. Text recognition
remained off. Turning off automatic checks preserved existing results. Clearing them
removed only quality observations.
A second run included a 6,000 × 4,000 camera JPEG. All six images completed. In the open
similar group, the reason disappeared after erasure and returned after reanalysis without
reopening the group. Returning from Settings after clearing results removed stale matches.

Native checks compared sharp and blurred versions of the same pattern, flat and transparent
inputs and a reduced 5,040 × 3,456 JPEG with its original dimensions retained. Incomplete
groups and ties produced no recommendation. Clearing results kept independent OCR records
and the manual choice. Measuring field accuracy requires a separately labeled collection.

## Photo locations

In a network-disabled x64 Windows Sandbox, the client started with location reading off.
Ten of twelve disposable JPEG copies contained synthetic GPS fixes. Two untagged files
stayed outside the map. The place list included a grid cell away from mapped cities.
Choosing Tokyo on the map and in the list returned the three expected files. The viewer
showed the recorded coordinates. A saved rule resolved to the selected area.

The checks covered zoom, pan, reset, compact and wide layouts, switching automatic
location updates off and on, and cancelling a clear action. Confirming erasure restored all twelve images, removed the fixes and left
text recognition and quality checks off. Fixtures cover invalid coordinates, stale generations
and observations added after a filter was applied. City labels are approximate under
[ADR 0048](../architecture/0048-offline-photo-locations.md).

Two additional offline libraries contained twelve tagged copies each, covering eight cities
across China and eight in Sichuan respectively. In Albums, the map fitted each distribution
automatically. The list and pins changed the photo wall, returning from the viewer kept the
selected place, and switching to Favorites cleared the area filter. The gallery filter reused
the existing location index. Checks included 1240 × 820, 1100 × 700 and 840 × 710 windows.

## People

A Windows x64 Debug client ran offline in a fresh Sandbox with CPU inference and the
[verified models](../architecture/0049-local-people-albums.md) already present. The inputs
were five [NASA photographs](https://www.nasa.gov/gallery/former-astronaut-eileen-collins/)
(S99-00858, KSC-04pd0520, s114e6751, sts093-322-017 and KSC-04pd1239),
[astronaut and camera](https://scikit-image.org/docs/stable/api/skimage.data.html) from
scikit-image and one Met Open Access landscape. Two files are versions of the same portrait.

In the on-demand configuration, opening People left grouping off. Enabling it checked all eight
files with no skips. The first group opened six files in the gallery, including portraits and
group photographs. Editing and removing a name worked. Turning grouping off and on
preserved names and groups.
Clearing from Settings removed names and results, closed the active person scope, kept the
eight library files available and left People off when reopened. These fixtures check the
workflow, not general recognition accuracy.

Native checks cover the pinned download boundary, landmark alignment, ambiguous matches,
two faces in one image, more than 256 references, frozen membership, restart, name conflicts,
stale sources, independent erasure and rollback when migrating from schema 89. No real library was
enrolled. The offline run did not exercise first-time download or ARM64 inference.
