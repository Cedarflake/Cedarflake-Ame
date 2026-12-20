# R5 purpose-aware screening calibration

Status: scoped calibration evidence; stage disposition belongs to the roadmap.

## Lowercase text correction

On 2026-12-02, the pinned SigLIP 2 tokenizer was found to omit the model's lowercase normalization.
The [upstream issue](https://github.com/huggingface/transformers/issues/49139) documents the same
failure. Native-worker comparison of 12 words in lowercase, title case and uppercase reproduced it:
`Lion`/`Hippo` cosine was 0.99744248, versus 0.89606696 for their lowercase forms. After correction,
all 36 inputs matched their case-equivalent embeddings exactly. In the retained 368-preview search
collection, `Cat` and `CAT` previously ranked a text reaction image first; both now return the same
cat image and four admitted results as `cat`. This fixes input consistency, without establishing
general search accuracy. Chinese query inputs and image encoding are unchanged.

The corrected x64 CPU profile retains the existing numerical screening cutoffs after a separate
comparison. Original calibration tensors give 162/188 agreement for both old and corrected text;
the historical 103-label holdout gives 82/103 and 83/103. These reused samples are regression evidence.
A separately fitted candidate reached 165/188 on calibration but was rejected: on the new sample
below it preserved agreement while increasing definite errors outside optional review from 17 to 19.

The new local-primary sample was frozen with 96 images and provisional visual labels before
inference. Preparation excluded prior exact content, recognized series and close visual hashes;
unknown semantic overlap can remain. Native decoding rejected one image at the existing pixel
limit, and collapsing two within-sample visual clusters left 92 groups, including 82 definite and
10 ambiguous labels. The unchanged Rust pixel owner prepared the actual native input. Both the old
profile and corrected text with the original cutoffs agree on 61/82 definite labels, request 16
optional checks, and leave 17 definite errors outside review. No broad-purpose accuracy improvement
is claimed. The new profile keeps screening available without reusing the old calibration identity.

The revalidation record SHA-256, stored as the new calibration revision, is
`45d234ec7dd94a64b6cf975705c9310c724e3c19af67b9e35c223508535ca00d`.
The pre-inference label SHA-256 is
`f55dc22cc546fd48a5f5d1cefb48e7db92ab6756fd4f66e688fb083bf11657ce`.
The native image-feature SHA-256 is
`81c32f63e8ec8dbcd41b4bf224cffcfe9af43e16c3a5bfa3d655c6802b983cb0`.
Private labels, media and diagnostic scripts remain outside Git. Source reads were guarded and
read-only; no source mutation or cloud-placeholder hydration occurred. Existing predictions and
human decisions remain stored; automatic display follows the existing run-replacement lifecycle
while cached image features are rematched with corrected text.

## Photograph and other-content descriptions

The next candidate separates the bundled photograph and other-content prompts into eight concrete
descriptions each. It retains their broad meanings, category IDs, model, maximum-cosine matching,
numerical screening cutoffs and refinement descriptions. The former prompts combined several
unrelated alternatives in each sentence. User-authored descriptions are outside this update.

Comparison uses the corrected native text worker and F64 cosine accumulation followed by F32
conversion, matching the Rust embedding owner. The ten-category comparison includes the four
currently configured managed topics; their predictions are mapped to broad purpose for evaluation.
It does not establish correctness of those finer distinctions.

| Provisional definite references | Ten-category baseline | Candidate | Six-category screening baseline | Candidate |
| --- | ---: | ---: | ---: | ---: |
| Reused calibration, 188 | 166 | 168 | 162 | 160 |
| Reused historical holdout, 103 | 88 | 90 | 83 | 85 |
| Earlier development sample, 82 | 69 | 72 | 61 | 64 |
| New frozen holdout, 56 | 43 | 44 | 42 | 44 |
| Total, 429 | 366 | 374 | 348 | 353 |

The six-category calibration subset regresses by two. Its definite errors outside optional review
increase from eight to nine, while the other three subsets change from 13/17/10 to 13/15/9.
Retaining these cutoffs does not establish a confidence guarantee. The independent ten-category gain
is one design asset formerly classified as a screenshot, with no new errors in that subset.

The candidate was frozen before drawing and labeling the new 64-image local-primary holdout.
All 64 passed native preparation; 56 have definite provisional visual references and eight remain
ambiguous. Prior exact content, recognized series and close visual hashes were excluded; unknown
semantic overlap can remain. The source pass read 68 files, totaling 79,488,810 bytes, without
mutation or placeholder hydration. Inference used the existing guarded native pixel preparation
and pinned model. No cutoff or description was fitted to this final holdout.

Candidate SHA-256: `24039a26891edd8a113ad964558514227bc1a0689c077b5999f9b45baad75e04`.
Frozen-label SHA-256: `848b49f98b77e0f125a12d437f66c7070c7104ad2024868baade241ed435293d`.
Frozen-manifest SHA-256: `31b7e800c45be195e063af18e4549b1001bdf25fd09f1afe06ccc19d63b21081`.
The full screening revalidation record, used as the new calibration revision, has SHA-256
`6768cf7dab794bcf50a0b306aed471a02b894d2d596a4c7532e9cca649b7b8ec`.
Private inputs and temporary experiments remain outside Git.

## Paintings in the illustration category

The starter descriptions emphasized anime and fantasy art. Of 59 distinct public-domain
European paintings from The Metropolitan Museum of Art, 54 were classified as photographs,
two as other and three as illustrations. The
[classification rubric](../product/r5-classification.md) includes standalone paintings.

The comparison retained the four original descriptions and added `a landscape painting`,
`a still life painting` and `a painted portrait`. Selection used those 59 works and the 188
original calibration labels. The three additions matched a four-description alternative. The
descriptions, model, review cutoffs and refinement rules were fixed before testing the remaining
41 paintings. Those 41 files had also served as performance fixtures. The split excludes equal
file content but can include similar subjects or artists.

| Correct broad purpose | Six before | Six after | Ten before | Ten after |
| --- | ---: | ---: | ---: | ---: |
| Selection paintings, 59 | 3 | 58 | 4 | 58 |
| Held-out paintings, 41 | 1 | 40 | 2 | 40 |
| Retained calibration, 188 | 160 | 160 | 168 | 168 |
| Retained checks, 103 + 82 + 56 | 193 | 193 | 206 | 206 |

The ten-category comparison maps four existing topic refinements to their parent purpose.
Broad labels for all 512 eligible retained examples stayed the same under both configurations.
Of these, 429 had definite references. Their six-category counts are below.

| Category | Reference | Predicted | Correct |
| --- | ---: | ---: | ---: |
| Illustration | 87 | 124 | 85 |
| Comic | 11 | 8 | 5 |
| Reaction | 130 | 110 | 98 |
| Screenshot | 89 | 96 | 83 |
| Photograph | 79 | 69 | 67 |
| Other | 33 | 22 | 15 |

The remaining 83 examples lacked a definite label. Six bounded refinements took agreement
from 351 to 353 of 429. Among definite labels, the routine band contained 46 errors
in 366 and the remaining bands contained 30 in 63. The original preparation rejected one
over-limit input. All 100 paintings received predictions without refinement. The two remaining
errors were in the routine band. These samples measure a specific artwork gap.

In the Windows x64 client, the previous default showed four paintings in the illustration
album. After updating only the native library, 89 labels changed from photograph and five
from other to illustration. All 100 items retained a displayed category at every sample,
including the initial four-item result after upgrade. The updated album contained 98 items
after 8.21 seconds of rematching observation and reopened with the same analysis run.
A clean catalog produced the same 100 labels on its first pass and after reopening. The two
photograph predictions matched across catalogs and restarts. The album opened from the sidebar
with a decoded tile in each case. All source and fixture hashes were unchanged.

Refresh tests cover names, icons, edited and custom descriptions, child membership, paused
analysis, human corrections and transaction rollback.

The SHA-256 of the paired evaluation record is
`e1b72b1592a8d00e16cff90c7021b1d42130b9c8ccfc7316d513854155f8ab36`. It identifies the new screening
calibration. The 100-image feature matrix has SHA-256
`b9f9020e985361f79fbe8119af4fec3d42ad37cf6ce2634c9200adf86a626316`.

## Label-switching stability

On 2026-12-01, a bounded read-only sample of 512 recent local-primary predictions was compared with
each content's previous different-run prediction. Images were not read or re-encoded. Of 179 changed
leaders with the old category still available, margins of `0.0025`, `0.005`, and `0.01` retained 19,
41, and 84 previous labels respectively. The `0.005` operating band retains the 41 close switches
while allowing the remaining 138 larger changes. Scores are compared within the new ranking.

This is a label-stability tradeoff on existing evidence, without independent correctness labels;
it does not establish improved accuracy or a calibrated confidence threshold. The selected band is
bound to the admitted SigLIP 2 embedding/text identity and applies only with unchanged source,
encoder and category meaning. Domain and SQLite regressions cover ties, alternating close leaders,
clear corrections, semantic changes, retirement, reopening and immutable prediction preservation.

The [requirements](../product/r5-classification.md) own the purpose-aware rubric and separated
evaluation. [ADR 0034](../architecture/0034-versioned-classification-contracts.md)
owns feature compatibility and the one-refinement application boundary.

## Frozen comparison

The initial candidate retains SigLIP 2 Base/16-224 FP16 image and INT8 text, the admitted native CPU
runtime, one thread and one image/description per batch. Existing image features and the 24 original
description features are reused for calibration. The refinement has four more specific descriptions
per category, including conversational reactions made from photographs, narrative comic context,
useful interface content and documentary photographs. It uses maximum description cosine and never
re-encodes a source image.

The original 240-image comparison is calibration data, including its prior model-selection context.
Collapsing four known visual clusters leaves 236 groups: 188 definite provisional labels and 48
ambiguous labels. The labels retain their original authoring authority. Historical folders are not
ground truth, and these visual judgments are not user-confirmed accuracy measurements.

A fresh local-primary sample contains 128 images, with labels sealed before encoding or matching.
Known exact content, recognizable post/page series and close 256-bit difference-hash matches against
calibration are excluded. Five additionally identified within-holdout visual clusters are represented
once, leaving 120 groups: 103 definite provisional labels and 17 ambiguous groups. Unknown visual
relationships can remain; this is a bounded initial-screening evaluation, not a guarantee that every
semantic relationship in the library is separated. Ambiguous groups remain in coverage and review
counts, outside the definite-label agreement denominator.

The rubric/descriptions hash is
`7941035af88af56ea62485f128d84d1c186655f0166988189294871e56d09338`.
The sealed holdout-label hash is
`8f7675e7aa605056e59647b54d3b8e942d2f01f27685c9744b00b7cbd24da3cf`.
Private paths, labels, contact sheets, tensors and per-item predictions remain in ignored local
storage. No sample media or model weights are committed.

## Candidate operating policy

Calibration chooses a first-pass separation cutoff that maximizes definite-label agreement, breaking
ties toward fewer refinements. Optional-review selection maximizes error-retrieval F0.5 on calibration,
favoring concentrated checks rather than a large review queue. This statistical objective does not
assign a measured human-time cost to an inspection or mistake. Both cutoffs are frozen before the
single held-out comparison:

- one refinement when initial separation is below `0.0024277272168546915`;
- optional checking when final separation is below `0.006240375805646181`.

The frozen operating-policy hash is
`8267d04a03c7d151a02cce4041e131bdb5a75c31b31b5d8df85deee4673d46eb`.

| Observation | Calibration, first pass | Calibration, one refinement | Holdout, first pass | Holdout, one refinement |
| --- | ---: | ---: | ---: | ---: |
| Definite-label agreement | 160/188 | 164/188 | 82/103 | 82/103 |
| Groups re-screened | 0 | 18/236 | 0 | 7/120 |
| Optional checks per 1,000 groups | 173.73 | 135.59 | 125.00 | 100.00 |
| Definite errors inside review | 18 | 13 | 6 | 5 |
| Definite errors outside review | 10 | 11 | 15 | 16 |

Applying the refined descriptions to every group performs worse: 149/188 calibration and 75/103
holdout agreement. The bounded policy preserves more useful first-pass results. It does not improve
holdout agreement, and its smaller review set leaves one additional definite error outside review.
These cutoffs are **not admitted as automatic defaults or a high-confidence guarantee**.

The held-out final result has the following category evidence. Precision uses definite predictions;
recall uses definite reference labels. Neither is a human-certified rate.

| Category | Correct / predicted | Correct / reference |
| --- | ---: | ---: |
| Illustration | 17/28 | 17/17 |
| Comic | 1/5 | 1/2 |
| Meme/reaction | 23/25 | 23/32 |
| Screenshot | 23/27 | 23/23 |
| Photograph | 14/14 | 14/16 |
| Other defined content | 4/4 | 4/13 |

Comic coverage is small, and documents/design content is often proposed as illustration or screenshot.
A wider separation alone does not resolve those purpose boundaries. A replacement operating policy
needs calibration-only fitting and a new untouched holdout; the evaluated holdout cannot be recycled
as an independent pass. Manual classification and its inspection/correction-time comparison were
withdrawn from R5 on 2026-11-01. The quality/coverage results and earlier lightweight-model comparison
remain retained; they establish no measured human-time savings.

## Source and execution evidence

Preparation uses only the configured local-primary root. Metadata traversal opens no media content;
selected reads reject cloud/reparse attributes, pin directory namespaces, hold read-only data handles
against writes/deletion and compare file identity before and after reading. Each source is bounded
to 64 MiB, decoded images to 40 million pixels and a preparation run to 1 GiB of source bytes.
Only first-frame, oriented RGB pixels and bounded full-frame review thumbnails are retained.

The first preparation exposed empty Windows directory-entry file identities and was rejected before
prediction comparison. Direct no-follow file metadata repaired the sampler; a guard rejects a zero
identity. The valid run inspected 68,688 metadata entries and 49,493 eligible groups, read 131 files
and 237,434,612 bytes, excluded two oversized decoded images and one possible visual overlap, and
retained 128 samples. Neither run writes source media or requests placeholder hydration. The rejected
sample is excluded from calibration and evaluation.

The supervised native executable admitted in the [runtime record](r5-runtime-admission.md) encodes
24 refinement descriptions and 128 prepared tensors. No original source is opened during inference;
both workers exit and are joined. Worker digest:
`2c63587eec11339617e7f050ca4c1584243e85831e2b2a9561487774aac2e2ea`.
Protocol, model artifacts, tensor preprocessing and text-batch identity retain that record's checks.

## Category-aware operating candidate

A second policy fits only the original 236 calibration groups. Each initial leading category gets
its own refinement cutoff, chosen by definite-label agreement and then fewer refinements. Review
cutoffs use the same error-retrieval objective within each final leading category. Fewer than ten
definite predictions leave that category's review band uncalibrated. This support floor is a fitting
guard, not an accuracy guarantee. The descriptions, native runtime and cached text features are
unchanged. The first 120-group holdout is excluded from this fit.

| Category | Refine below | Optional check below |
| --- | ---: | ---: |
| Illustration | 0.0009956361027434468 | 0.010479376651346684 |
| Comic | 0 | Uncalibrated |
| Meme/reaction | 0.0009016544208861887 | 0.005887806881219149 |
| Screenshot | 0 | 0.002599731320515275 |
| Photograph | 0 | 0 |
| Other defined content | 0 | Uncalibrated |

Exact ties still receive one refinement and remain boundary cases. An uncalibrated category keeps
its proposed result and enters optional checking; no human confirmation is inferred. On calibration,
agreement is 163/188 with six refinements and 43 optional checks. A deterministic five-fold comparison
that refits within each training partition gives 161/188, three refinements and 44 checks; the
unchanged first pass gives 160/188. This is internal calibration evidence.

The frozen policy hash is
`93ac9469ca56a67e15c445c2714626c7265aec5db78751db98cad1dbaac1b64d`.
A new 192-image sample is labeled before inference. Exact content, known post series and close
visual hashes from both earlier partitions are excluded during preparation. Visual inspection
additionally excludes ten known prior-family overlaps and eleven repeated within-sample members.
The sealed comparison therefore has 171 groups: 158 definite and 13 ambiguous. Label hash:
`a2e43ca7f8047d4bd2c98ae9eefb3dea3809c0ab3167b8177ee71a6300f43d11`.
The same provisional-authority and unknown-relationship limits apply.

| New held-out observation | First pass with the previous global check cutoff | Category-aware policy |
| --- | ---: | ---: |
| Definite-label agreement | 136/158 | 136/158 |
| Groups re-screened | 0 | 0 |
| Optional checks | 18/171 | 28/171 |
| Optional checks per 1,000 groups | 105.26 | 163.74 |
| Definite errors inside review | 9 | 10 |
| Definite errors outside review | 13 | 12 |

The additional ten checks cover one additional definite error. This cohort has no cases below the
new refinement cutoffs, so it establishes no fresh refinement gain. Final category agreement is
25/33 illustration predictions, 4/5 comic, 36/44 meme, 41/45 screenshot, 22/22 photograph and 8/9 other;
the corresponding definite reference counts are 27, 4, 46, 43, 28 and 10. Comic coverage remains small.
The unchecked subset contains 12 errors among 135 definite groups. It is a sampling band, not a
validated high-confidence accuracy claim.

Retain this category-aware profile as the initial-screening integration candidate for these exact
descriptions and encoder revisions. It preserves useful suggestions, limits automatic refinement,
and makes unsupported review bands explicit. Manual classification and correction-time comparisons
were withdrawn from R5 on 2026-11-01. Custom definitions keep suggestions usable
without borrowing an unrelated category's calibration. No further threshold tuning is performed
against either evaluated holdout.

Preparation reads 203 local-primary files and 282,921,670 bytes after metadata-only traversal. Seven
exact overlaps, three unrecognized images and one oversized decoded image are excluded. Source
writes and placeholder hydration requests remain zero. A palette-transparency conversion warning
is repaired through explicit RGBA-to-RGB conversion; a focused palette fixture confirms identical
RGB bytes with no warning. Retained tensors keep the same image-pipeline semantics.
One verified worker encodes all 192 prepared tensors and retires cleanly, without opening originals.
The production Rust matcher and category-aware screening owner reproduce all 192 frozen category,
review-band and refinement outcomes from the cached features. This parity check includes excluded
samples only for numerical correspondence; they remain excluded from the quality denominator.

## Native image-input comparison

The native RGB8/Triangle input from `7a4e257a` was compared against the retained category-aware
cohort with the same sealed labels, descriptions, numerical policy and pinned model graphs. No
threshold was fitted and no new untouched-holdout result is claimed. Source digests and Windows
identities matched all 192 fixed inputs. Native admission decoded 189; three exceeded the existing
16,777,216-pixel limit. Those three remain explicit analysis failures, reducing the 171 eligible
groups to 168 comparable groups with 155 definite references. Their absence is a coverage loss,
not a correct prediction.

| Paired observation on the same 168 groups | Retained Pillow input | Native input |
| --- | ---: | ---: |
| Definite-reference agreement | 133/155 | 133/155 |
| Optional checks | 28 | 28 |
| Automatic refinements | 0 | 1 |
| Definite errors inside optional checking | 10 | 10 |
| Definite errors outside optional checking | 12 | 12 |

Two suggestions change: one screenshot-to-meme change agrees with its provisional reference, while
one meme-to-illustration change loses agreement. Review flags are unchanged. Minimum paired feature
cosine is 0.98593109 and median cosine is 0.99993449. These observations support retaining the frozen
numerical cutoffs as an initial-screening integration candidate under the native pipeline revision;
they establish neither bit equivalence nor a new high-confidence accuracy claim. The reference-label
authority and small-category coverage limitations above continue to apply.

The largest pixel difference belongs to a partial-frame GIF. Its encoded rectangle occupies
`(63, 52)–(449, 455)` of a 512-by-512 logical canvas. Pillow retains palette-background RGB outside
that rectangle, while the native decoder initializes it to transparent zero. Giving both the same
canvas reduces their maximum channel difference to one 8-bit level; the suggestion remains unchanged.
A synthetic partial-frame GIF now covers this native behavior alongside the existing orientation,
alpha, first-frame, format, limit and cancellation fixtures. All six pixel tests pass in 0.20 seconds.

Preparation read 192 local-primary inputs and 252,462,778 bytes without source mutation or placeholder
hydration. Three bounded diagnostic rereads of the same GIF added 36,807 bytes. Only one temporary
encoded image existed at a time; it was retired before the next input. Prepared tensors and aggregate
comparison results remain outside source trees and Git. Preparation took 594.05 seconds in a Debug
helper that includes process startup and unbuffered tensor serialization; this is not a production
decode-throughput result. The existing admitted native worker encoded 189 tensors in 232.58 seconds
and exited cleanly. It receives prepared pixels and opens no original media.

The pixel-owner SHA-256 is
`5ec3f83e5d66f122d2304c98f268cc7275382243fc0c54555c75cf82c246170b`;
the numerical worker retains digest
`2c63587eec11339617e7f050ca4c1584243e85831e2b2a9561487774aac2e2ea`.
This comparison reuses the admitted model graphs through their old worker handshake; validation of
the rebuilt current caller/worker pair remains part of runtime integration. The native pipeline has
its own compatibility identity and cannot relabel prior cached image features.

## Application boundary

The screening application boundary exposes version-bound profiles, cached-feature first-pass/refinement
evidence and uncalibrated/low-separation/routine-sampling recommendations. Its original focused checks
cover no background enablement, human confirmation, catalog write or R4 organization change.
The subsequent [configuration integration](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/r5-incremental-analysis.md#classification-configuration-and-activation)
selects the frozen category-aware candidate only for its exact descriptions and native pipeline
revisions. That integration reuses the measurements above and does not add a new quality claim.
The domain profile owner is 184 lines and the application screening owner is 141 lines. Dedicated
tests occupy 360 lines for common screening and 145 for category profiles; neither production owner
embeds test bodies. The existing matching owner is
135 lines after adding its narrow internal taxonomy/model accessors.

All 39 focused domain/matching/screening tests pass, including 21 screening regressions, with
zero failed or ignored. Cases cover retained suggestions without calibration, one cached-feature
refinement, separated first-pass retention, ties, threshold equality, single-category schemes,
semantic/model changes, category retirement, obsolete features, display renames and profile identity.
The local monolithic `--all-features --lib classification` build exhausted compiler memory before
executing tests. A diagnostic harness uses ten hash-checked production/test source files, nine through
hard links and one exact copy, with the same direct Blake3/thiserror versions and normal module paths.
Its 39-test pass and warning-free Clippy check establish these focused boundaries; complete repository integration remains owned
by the exact-commit hosted gate. No production test or hosted requirement was removed.

The preceding `f8078187` hosted run passed every applicable job except Static. Clippy rejected an
unnecessary enclosing `Ok(...?)` in native session initialization; the expression now returns the
existing fallible session construction directly. This changes no inference configuration or error
mapping. The `1d79729f` hosted Static job passes this correction; that commit's remaining hosted jobs
and the subsequent category-aware change retain their own exact-commit gate.

## Integrated quality assessment — 2026-11-01

At `092b017c`, the bundled primary/refinement descriptions, per-category thresholds and calibration
identity match the sealed category-aware inputs. The managed cohort, nomination, admission and
purpose patterns also match the retained three-content naming profile. Label, description and
operating-policy hashes match the original seal. This assessment aggregates saved predictions;
it performs no inference, source read, label change or threshold fitting.

The native-input comparison retains 168 of 171 eligible groups (98.25% analysis coverage), with
three images rejected by the existing decoded-pixel limit. Of the admitted groups, 155 have definite
provisional references and 133 agree (85.81%); thirteen ambiguous groups remain in coverage. Its one
bounded refinement produces no net agreement gain. The original sealed comparison retains the
following category evidence; these are the original input pipeline's results, not new native-input
per-category measurements:

| Proposed category | Definite agreement | Definite reference coverage |
| --- | ---: | ---: |
| Illustration | 25/33 | 25/27 |
| Comic | 4/5 | 4/4 |
| Meme/reaction | 36/44 | 36/46 |
| Screenshot | 41/45 | 41/43 |
| Photograph | 22/22 | 22/28 |
| Other defined content | 8/9 | 8/10 |

The comic and other-content samples remain small. The native comparison still has 12 definite
errors outside its optional-check band: numerical separation has not established a high-confidence guarantee.
The removed optional-check UI has no bearing on these internal evaluation bands.

The [whole-scheme comparison](https://github.com/Cedarflake/Cedarflake-Ame/blob/e5874f1bed869075019a6626768d7aaf2c227dcb/docs/acceptance/r5-category-discovery.md#whole-scheme-candidate-comparison) supplies
an additional purpose-level assessment of the four selected category additions. Mapping each new
category back to its declared original purpose changes 16 of 236 calibration assignments; 72
assignments change category in total. Among 188 definite provisional references, agreement changes
from 160 to 165: seven gains and two losses, with 48 ambiguous groups excluded from that denominator.
The losses move one photograph and one comic into a reaction refinement. These saved outputs use
the original first-pass baseline, independently of the category-aware refinement comparison above.

This is a calibration-set assessment of broad purpose, not independent accuracy for the new topics
or evidence that every useful distinction will be discovered. The retained naming observations
support four recurring additions, while two-content distinctions remain deferred. Preserve the
current operating profile for initial screening and retain these coverage and semantic limits;
no new confidence label, manual correction workflow or model-selection round follows from this
assessment. The ignored `r5-integrated-quality/quality-summary.json` records input hashes and counts.
