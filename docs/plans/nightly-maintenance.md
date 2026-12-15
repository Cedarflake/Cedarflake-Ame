# Nightly maintenance

Check the [roadmap](../roadmap.md#nightly-maintenance), recent changes, crash reports and the
latest CI results before choosing one focus for the night. Prioritize data loss, corruption and
reproducible crashes over the scheduled topic.

## Rotation

Use 04:00 Beijing time (`Asia/Shanghai`) as the daily cutoff for the rotation and nightly
summaries. Work before 04:00 belongs to the previous night. For example, Wednesday at 03:59
counts toward Tuesday, and Wednesday's rotation starts at 04:00.

Begin with concurrent queries, background refresh and cancellation. Follow with sustained use,
then catalog consistency. Use the weekly rotation below for subsequent sessions.

| Session | Focus | What to verify |
| --- | --- | --- |
| Monday | File safety | Confirmed scope, cross-volume moves, conflicts and recovery receipts |
| Tuesday | Catalog and recovery | External changes, offline folders, low disk space and interrupted writes |
| Wednesday | Async lifetimes | Rapid navigation, late results, shared reads, cancellation and disposal |
| Thursday | Sustained use | Memory, GPU memory, handles, cache growth and worker retirement |
| Friday | Responsiveness | Cold startup, scan throughput, warm navigation, first previews and frame timing |
| Saturday | Discovery quality | Classification stability, text recall and image ranking on held-out examples |
| Sunday | Maintainability | Overlapping responsibilities, unused code, dependencies and regression value |
| Before release | Distribution | Installation, upgrade, data compatibility, uninstall and package identity |

## Verification

Reproduce each issue, fix its cause and verify the original sequence and adjacent workflows.
Reuse [existing checks](../acceptance/quality/gate-selection.md) and follow the
[verification workflow](../acceptance/quality/verification-workflow.md). Keep temporary experiments
out of Git and retain regression tests that protect distinct behavior. Record meaningful results
in the relevant [acceptance document](../acceptance/README.md).
