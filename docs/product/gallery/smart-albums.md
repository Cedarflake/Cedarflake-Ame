# Smart-album workflow

Status: binding scoped requirements under [gallery-ui](../gallery-ui.md).

Read this file when the task touches its listed workflow or owners. The parent document retains
shared principles; the roadmap owns current delivery order and acceptance status.

## Smart album workflow

R5 uses the existing desktop shell, Material components, photo wall, viewer, and feedback templates.
The visible section name is `智能相册`. Keep the primary `图库`, `相册`, `去重` order and place the
section below manual albums in Albums' secondary sidebar. Use the same compact section-heading
alignment as manual albums, with an edit action before the trailing expand/collapse arrow. The heading is plain text with
no click target, hover treatment or navigation action; only the arrow expands or collapses the list.
Category rows open the corresponding derived results.
The built-in `other` purpose has no smart-album row or viewer label. Its stored evidence remains
available internally and its images remain in Library; concrete supported categories stay visible.
Category rows show configured categories with current results, using one coherent bounded
presence snapshot with the gallery's membership rules. An empty category remains configured but has
no sidebar row; an already-open category retains its title and browsing scope. First use relies on
the existing setup and empty-state surfaces without requiring a category definition. Settings includes separate smart-album and content-search switches under Features,
and manages saved analysis results under Data. Missing-model setup uses a download icon with the `下载模型` tooltip
in the smart-album empty row. Keep the adjacent empty-state text on one line; the confirmation states
the size and shows transfer progress, cancellation and the option to download in the background.
Restored categories without a local model retain the same download action below their rows.
Installed models remove that action and add no status explanation. The sidebar heading's trailing
actions are edit and collapse. Smart albums reuse the ordinary gallery More menu, with no settings,
pause, continue, stop or disable-analysis actions.
Model/runtime directory selection stays outside normal setup. Existing definitions remain preserved
and retain their authority independently of the application's curated topic catalog.

The edit action opens the shared album-style bottom tray. It lists the complete bundled directory
and all configured terms, including empty categories, with their names, a one-line description and
Built-in or Custom origin. Mutually exclusive All, Built-in and Custom chips filter this directory.
The internal `other` purpose remains hidden. Clicking a row opens a separate dialog with a name and
one to eight feature descriptions. An icon button beside the name expands the same icon selector
used by manual albums. The saved icon appears in the directory and sidebar; the existing category
icon remains the default. Icon changes are appearance metadata, independent of matching definitions,
and do not restart analysis.
The tray places Add term beside its title and uses normal outside-click or Escape dismissal,
without a separate Close button, selection checkboxes or second Apply action. Saving
returns to the same list position and updates the affected row. Cancelling preserves the stored term.
The list and its wheel-motion wrapper share the same `AmeScrollController`; the title and filters
remain outside the scrolling region. Returning from an editor preserves the selected filter.
Filters use compact native chips with proportionate checkmarks. Empty and populated filters retain
the same bounded content height, with the empty message centered inside that region.
The name is display-only and accepts any supported text. Recommend short English descriptions with
the shared help tooltip; do not require English or translate user descriptions automatically.

Built-in terms offer Restore defaults; user-created terms offer Delete with confirmation. Reset
restores the bundled definition while retaining manual protection. For an unconfigured term, reset
only restores the dialog draft; Save activates that term. Delete removes the term and its
derived membership without deleting images. Same-term conflicts are explained in the dialog while
retaining its draft; unrelated catalog updates do not cancel edits. Saving serializes only the
affected classification change, not ordinary browsing. Name-only edits retain the active analysis;
semantic changes reuse compatible features and preserve usable results during matching.

The tray's More menu offers Restore all built-in terms with confirmation. It restores names and
descriptions and default icons together, preserves every custom term and the configured category IDs, and does not
activate dormant definitions. The action covers modified configured built-ins across all filters;
it is disabled when none need restoration. A conflicting target rejects the complete batch while
unrelated changes remain preserved. Closing the confirmation reloads the current definitions.

Opening the directory does not configure any absent terms. Saving an unconfigured built-in term
adds that term to matching and reuses compatible image features. The first save also initializes
the basic purpose definitions atomically; existing taxonomies do not regain other absent terms.
Name-only edits to already configured terms retain their analysis run. Model installation is not
required to edit definitions.
When expanded without categories, use the same static icon-and-text empty row as the Library's
folder list, with `还没有分类结果`. Hide it when collapsed or when category rows become available;
keep loading and failure separate. Do not substitute evaluation categories or add a setup paragraph
to this row.
Model preparation uses one task in the existing top-right notification history. Its bottom surface
can be hidden without cancelling the operation; subsequent progress updates keep it hidden. The
notification details remain live and retain the applicable cancellation or retry action. Downloading
shows a progress bar, percentage and transferred/total bytes; verification has its own phase label.
Completion updates the same history entry. The sidebar does not provide a second progress entrypoint.
Favorites remains independent above the manual albums. This adds no primary workspace, dashboard,
mobile layout, or competing gallery.

### Browsing and result state

Selecting a category immediately displays its known name and result count in the existing header.
Retain the title during asynchronous loading, using the same
ownership rule as manual album names. Keep Select, Sort, Filter, Layout, and More in their existing
upper-right positions. Filter uses the same four choices as Library; no pending/confirmed classification
filters, counts, or badges are shown.

Per-image analysis failures recover silently under the failure-specific lifecycle. Cards and
previews show no failure label, icon, tooltip, or notification; image context menus contain no
analysis command. Album conflicts retain their independent label. Ordinary suggestions and legacy
review states add no classification badge, confidence percentage, or repeated model information.
Installed analysis runs automatically. Legacy paused, stopped or disabled setup transitions to
automatic scheduling at desktop startup; missing models retain explicit download setup.
Runtime startup or execution failure uses the existing bottom and viewer-top error feedback;
successful recovery resolves that notification without producing per-image retry notices.

Suggestions are usable immediately. Machine-only disagreement uses the current analysis and bounded
automatic re-screening; remaining uncertainty retains the best usable suggestion. The ordinary Library
keeps images with missing/failed results and unresolved legacy conflicts reachable without a guessed
category. Smart albums have no separate all-results
entry. The heading remains noninteractive; category rows provide navigation.

Use existing loading, empty, unavailable, retry, and task-feedback surfaces for setup and analysis.
Short waits do not insert transient wording or shift controls. Background results preserve the
current image and viewport anchor; a complete replacement query publishes coherently.
Smart-album results always fold confirmed exact duplicates. Sort, Layout, the right scroll rail,
selection, and preview use the shared bounded gallery behavior. Date sorts retain year/month
annotations and name sort retains letter ranges. Organization-only `新加入优先` and R4 queue controls
remain in the organizing Library.

### Selection and single-image actions

Selection uses the existing Favorite, manual-album, cancellation, and applicable More actions.
There are no single-image, contextual, or batch confirmation/correction commands. Smart-album views
do not expose classification deferral, review continuation, or classification undo.

The viewer shows an available category as read-only text with its existing category icon beside
Favorite and Album. It has no category-selection menu, drop-down arrow, or manual analysis retry.
Retain the same image's category during a catalog-driven reload; replace or remove it when the
new result arrives, without carrying another image's label across navigation.
A failed category or organization-state read shares one `重新读取图片状态` action in the viewer;
Favorite retains its icon and is unavailable until its state can be read. Catalog publication retries
these reads automatically, and recovery removes the retry action. Stale reads cannot replace the
state of a newly opened image. Supported metadata stays in the viewer information
area without another permanent panel.

Manual-album actions reuse the bottom tray, its deselectable single destination, and state-aware
add/move/remove behavior. Smart albums and Favorites never become tray destinations. Classification
views omit R4 ignore/defer actions. Manual-album assignments update R4 progress independently of model
results. The organizing Library retains its mode, selection, and position when visiting Albums.

### Feedback and compatibility

Analysis errors reuse the [feedback templates](feedback.md#feedback-templates), including aligned
actions, the existing bottom host, and the preview top notice. No classification confirmation,
correction, or undo notices are created. R4's chronological `撤销操作` / `重做操作` controls remain
exclusive to organization mode.

Existing category decisions, review bookmarks, and operation history remain readable/restorable
under the compatibility contract, without controls to create new manual classification decisions
or resume those bookmarks. Opening a picture or menu creates no manual classification activity.

The accepted sketch retains section placement, the shared canvas, the top viewer area, and reuse of
the album tray. Manual classification actions were withdrawn on 2026-11-01. Sample media/counts and
substitute icons are not production assets or requirements; use the existing icon library and controls.
