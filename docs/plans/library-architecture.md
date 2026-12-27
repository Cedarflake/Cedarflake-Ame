# Library architecture rebuild

The [roadmap](../roadmap.md#library-architecture) owns delivery status. Each step replaces an
existing path in the application. Exercise that path through its production callers before
moving on. The previous build remains the reference for unaffected behavior.

## Baseline and boundaries

Map the dependencies from the workbench to the catalog, media workers and file commands. Record
the ownership of queries, selection, visible position, background progress and committed changes.
Start with overlapping quality publication and review entry, paging during synchronization,
and import retry during a pending read. Keep the installed library, user decisions and media intact.

## Sequence

1. **Queries and publication.** Separate foreground intent, passive updates and committed changes.
   Establish one publication boundary for a coherent page, timeline, layout and counts. Keep the
   published window interactive while reading. Exercise cursor expiry, position changes, fresh user
   intent, late errors, disposal and failed import recovery.
2. **Sessions and navigation.** Give Gallery, Albums, Quality and Review explicit session ownership.
   Reuse one bounded renderer and attach only the visible session. Separate destination admission
   from controls acting on the current result. Check rapid reversals, selection, scope, retry,
   search and return from the viewer. Inspect loading and settled spacing in On this day.
3. **Analysis and change delivery.** Route synchronization, exact and similar analysis, smart albums,
   text, quality, places and people through typed scheduling inputs and scoped result notifications.
   Coalesce replaceable updates, let foreground work proceed and preserve terminal obligations.
   Verify that new observations cannot widen a selection or an approved file operation.
4. **Workbench and commands.** Move lifecycle and interaction rules out of page composition.
   Connect controls through the feature owners and retain the existing file plans, history,
   recovery and native worker boundaries. Check membership, file actions and failures on fixtures.
5. **Cutover.** Remove superseded scheduling and restoration paths. Review imports, bounded
   resources and ownership. Run the affected Windows workflows with isolated storage, including
   sustained navigation under load, shutdown and reopen. Compare retained state, source integrity
   and responsiveness with the baseline. Run hosted regression checks on the final source.

## Exit and rollback

Use [existing verification owners](../acceptance/quality/verification-workflow.md) and the
[desktop verification map](../acceptance/quality/ui-verification.md). Reproduce the original
failures and retain focused behavioral regressions. Require coherent current results after
contention, no stale replacement, no duplicated writes, and continued access to the last
published catalog during analysis. Investigate regressions before retiring a path.

Keep each slice reversible in Git. Preserve the catalog schema, native bridge, installed package
identity and persisted preferences so the reference build can read the same data. Keep test
profiles separate from the installed library. A rollback must never replay a file command.
