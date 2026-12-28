# Nightly maintenance

Check the [current scope](../roadmap.md#current-execution-queue), recent changes, crash reports and
CI results before choosing one focus for the night. Prioritize data loss, corruption, crashes
and hangs over the scheduled topic.

## During stability observation

For the [stability review](../roadmap.md#stability-observation), distinguish daily use of a
published build from tests on a development revision. Identify the version and channel for each
incident and verify the affected workflow on a build containing the fix.

Use the rotation to investigate symptoms from everyday use. Watch for memory or handle growth
after work finishes, indexing that fails to resume after idle time, and lost selections or
failed previews during folder sync. Check file operations and recovery on isolated copies.
If no issue warrants a change, leave the implementation alone.

## Rotation

Use 04:00 Beijing time (`Asia/Shanghai`) as the daily cutoff for the rotation and nightly
summaries. Work before 04:00 belongs to the previous night. For example, Wednesday at 03:59
counts toward Tuesday, and Wednesday's rotation starts at 04:00.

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
