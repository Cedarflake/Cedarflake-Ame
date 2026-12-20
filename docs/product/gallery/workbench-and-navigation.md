# Workbench, shell and navigation

Status: binding scoped requirements under [gallery-ui](../gallery-ui.md).

Read this file when the task touches its listed workflow or owners. The parent document retains
shared principles; the roadmap owns current delivery order and acceptance status.

## Workbench blueprint

The workbench has three regions in Library and Albums: a narrow function rail, a contextual sidebar,
and the photo wall. Library shows sources; Albums shows Favorites and the album list. The rail
remains visible while the secondary sidebar can collapse. The normal desktop window has a
1,100-by-700 logical-pixel minimum, capped by the selected monitor's available work area. Restoring
an older smaller window expands it to that minimum before showing it. The hamburger in the global
bar above the function rail controls the secondary sidebar, with `收起侧栏` and `展开侧栏` tooltips.
It applies to Library, Albums and the wide Organize layout; Settings has no secondary sidebar.
Animate the sidebar boundary and photo content's left edge together over a short
transition. The gallery title and count follow that same left edge independently of the toolbar.
Empty, loading and no-result content, the bottom organization dock and the Albums landing content
follow the visible content area's center throughout the same transition. Their shared containers
own this placement so later content does not require another sidebar animation.
Published empty and no-result content remains visible during refreshes, with the same query heading
until the next result publishes. Refresh feedback uses the delayed top loading line; the centered
loading indicator is reserved for waiting without a published result.
Primary navigation selects and shows its destination immediately. Query restoration follows in
that destination, retaining matching content when available. The departing result finishes a short
noninteractive fade before its single mounted gallery adopts the latest destination. A different
pending collection then shows its target heading and delayed loading feedback. Failure stays at
the selected destination with the existing retry action. Later clicks
take precedence over older navigation completions.
The Albums landing is selected immediately, including while navigation admission is pending.
Temporary query restoration suspends search input without changing its available appearance.
Published counts, photos and the timeline leave and enter together using the shared effects motion.
The Albums landing, On this day, People, Places and Quality destinations use the same full-page
fade-through, including memory-year, person, place and quality-issue changes. Their outgoing content
stays visible until its exit finishes, and empty states participate in the same transition.
The outgoing result is released after its exit, even if the new query is still pending; only the
latest publication enters. A background refresh of the same visible result does not replay this
transition. Reduced motion and a hidden workspace release the departing presentation immediately.
Smoothly move and resize visible photos when sidebar or window dimensions change,
including maximize/restore, while retaining the current browsing anchor.
Keep the gallery's right edge, toolbar and time rail anchored to the window. Ordinary actions remain
beside the title instead of moving below it at a fixed width. The gallery lays out once at its destination
width, keeping its state and preview ownership. Respect
reduced motion and reverse an interrupted toggle from the current boundary. Remember the
preference, selected source and folder expansion when switching workspaces. Primary-sidebar switches
to Albums, Organize or Settings clear ordinary selection and return the photo wall to the top.
Returning to the same gallery after changing its display language in Settings preserves selection,
search scope and browsing position.
Open organization mode from Organize to resume its queue, scope, position and selection.
Library and Albums keep their ordinary browsing contexts. Reuse the same theme, global chrome,
photo wall and viewer.

Library's upper-right filter area has a `合并重复` toggle. When disabled, every location appears;
when enabled, one scoped representative of each confirmed exact group appears.
The heading always starts with the total image count for the current folder/search scope. Merged
mode appends its displayed count, for example `10000 张图片 · 去重后 72 张`; All images shows
`10000 张图片`. Both counts come from the same catalog revision and scope.
Ordinary and not-yet-analysed images remain visible. Remember the user's display choice. Each
confirmed duplicate card has a top-left stacked-image action while `合并重复` is enabled; unfolded
display has no duplicate card action. The card action shows no count, and the top-right selection checkbox
keeps its existing independent action. Both controls use compact 28-pixel rounded-square marks in
transparent 40-pixel click targets, with the existing Material Symbols icons and no outer filled disc.
Clicking the duplicate action
opens the existing member bottom sheet with separate filename and folder lines. Clicking a row opens
the existing image viewer; returning preserves the sheet and its selections. Only its leading folder
icon toggles selection through the shared flip-to-check component. The trailing
actions set the preferred copy and reveal the file in Explorer. Long filenames and paths wrap completely
inside the sheet's continuously scrolling list, with bounded incremental reads and no pagination
buttons. The sheet has a drag handle and no close button; Escape or a click outside dismisses it.
Closing it retains the gallery position and restores existing keyboard focus to the badge when
available, without creating focus after mouse activation. Omit a separate current-image label and
normal local availability; retain cloud-only, offline or unavailable states. Locations outside the current folder are explicitly inspectable without
widening the gallery selection scope.

The sheet uses consistent horizontal insets and the existing rounded selection-row shape, without
a divider beneath its header. `删除重复图片` or `删除相似图片` retains the existing preferred/automatic
keep rules; `删除所选` targets only checked physical files, including a checked preferred file.
Both enter the existing deletion confirmation with permanent deletion initially unchecked. Selection
survives member paging and clears when the sheet closes or a completed deletion changes its members.

The gallery filter offers `全部图片`, `仅显示重复` and `仅显示相似` as exclusive scope choices.
An active group filter displays merged group cards, disables the separate `合并重复` toggle, and keeps
the photo wall, layout choices and timeline. Clearing it restores the previous display preference.
Counts show groups. Folder, collection, search and metadata conditions restrict membership before
grouping; only groups with at least two qualifying contents/locations appear. Similar groups use the
standard degree. Filtered group trays and cleanup use those same scoped members.

During recovery, previously confirmed folded relationships may remain visible while their unchanged
physical observations are rechecked. The badge tooltip and sheet header show one group status:
`正在更新` during analysis, `已暂停` when paused, and `等待后台` while waiting to resume. Individual
locations retain their selection, preference and availability markers. The sheet's count and
rows come from one current display snapshot. Newly confirmed copies
join progressively, while changed identity/state or a different confirmed fingerprint removes only
the affected old relationship. Retained display never skips content verification or authorizes a
preferred-copy decision. Fresh items without prior evidence remain visible as ordinary images.

Card duplicate and selection marks are 24-pixel circles inside separate transparent 40-pixel
targets. Use the shared icon library for their marks, with no second visible background ring.
Cards reserve at least 128 logical pixels of width for the duplicate icon, selection target and
their padding. Counts no longer affect card width. Asynchronous badge arrival and hover do not
resize cards. Both loaded-window and query-wide geometry use the same floor; square mode
also respects it. The duplicate and selection targets have separate bounded space without clipping or
overlap.

The Organize workspace owns exact and similar group inspection and durable representative and
ignore choices. It reuses gallery previews and viewing. Exact groups establish byte
identity; similar groups contain distinct contents selected by the admitted perceptual comparison.
The gallery group filters reuse this evidence without replacing the workspace. No analysis or display choice
authorizes source mutation.

Group `重复图片`, `相似图片` and `已忽略` under `图片去重` in the contextual sidebar.
Below them, `整理工具` offers quality checks, organization mode and file history. Quality checks
open a separate Organize destination. The file history entry in this sidebar opens its own Organize
destination: keep the Organize rail and contextual sidebar selected, show file-operation records
and result reports in the content area, and use the shared workspace transition when entering or
leaving. Its title row holds the records/report selector and Open Recycle Bin. Empty states center
in the full content area. The gallery More menu and file-operation feedback open the bottom tray.
On both surfaces, scroll continuously through records or reports. Fetch older entries in bounded
batches near the end of the list and retain each list's position when switching between them.
Keep the sidebar selected while reviewing files by
possible blur, underexposure, overexposure or low resolution. Each count covers individual
files across the library. An image can match several issues. Reuse the gallery wall, selection,
file actions and preview. The gallery's own quality filter stays within its active scope.
Empty quality results center in the full content area independently of the title and category row.
Visiting the quality page retains the gallery filters and the organization queue.
Keep this sidebar while inspecting members or reviewing the queue. Use the shared hamburger
and visibility preference at every width. Put the
heading/count block on the left and group actions on the right. The sliders menu appears only in
the similar-group list and shows the current `严格 / 标准 / 宽松` label, initially `标准`, followed
by an arrow. Its text-button icon size matches the neighboring cleanup action. Changing degree
queries existing results. `已忽略` combines exact and similar
groups with kind labels; similar groups there use the broad degree so choices remain reachable.
Use `重复图片查找` for the exact list and the selected view name for the other headings. Reserve the
group-count line during loading; omit a separate scope, description or analysis-status block.
Returning from members or switching between the exact and similar lists keeps the destination's
loaded groups visible while revalidating. Changing the ignored scope or similarity degree retires
the previous scope; initial loading and failed-read retry retain their existing feedback.

Member pages omit the degree menu; viewer and comparison pages omit workspace navigation. The member heading uses the initial
representative filename, with the complete filename available through its tooltip. `对比图片` and
`忽略此组` / `恢复此组` share the right action row. Selecting two members enables comparison; omit a
separate instruction/count toolbar. Wide layouts align actions with the heading; compact widths and
enlarged text wrap actions below it with right alignment. Primary-destination changes reset nested
navigation and temporary selection. Ordinary return from viewing or comparison preserves the group.

Groups use responsive multi-column cards with a bounded square representative image on the left
and filename, details and open action on the right. Keep the established card widths
and reduce vertical whitespace; the result grid reserves a separate end gutter for its scrollbar,
including member rows. Clicking the image selects the group while retaining its preview; a small circular check
and thin card outline indicate selection. Selection cannot replace or resize the preview. The
card details and open action enter the group. Ignored groups remain non-selectable. Do not fetch
all member images to decorate a group card. Members use full-width rows with their existing
whole-row hover/open interaction. Member rows retain filename, path,
availability and accessible preference/Explorer actions; similar members also expose exact-copy
locations. Keep actions inline when space permits and wrap them below at narrow widths.
Measure text and controls instead of assigning a fixed row height. Omit decorative folder icons,
a separate `首选副本` label and a redundant `查看图片` button. Group actions read `查看重复图片` or
`查看相似图片`. Location inspection reuses the member sheet described above, including selection,
preference, deletion confirmation and Explorer actions.

Both levels scroll continuously through bounded payload/cursor windows and viewport-bound previews.
Empty and failed results use the shared centered state component; read failures retain retry.
Initial/continuation reads use the two-pixel loading overlay. Saving choices retains rows and scroll
position; catalog/analysis publication revalidates the visible range without clearing retained cards.
The full-window viewer navigates across member batches. Comparison shows two independently guarded
original images, supports linked or independent zoom/pan and reset, and returns to the member view.
Its top bar contains back, title, window dragging and the standard minimize/maximize/close controls.
Reuse the viewer's bottom toolbar for zoom mode, percentage, slider, zoom buttons and full screen;
place linking and reset there too, with the same button geometry and spacing. Pointer interaction
or the left/right arrow keys select the active pane; omit a duplicate pane-selection control. Both panes
reuse normal viewing's smooth wheel/button zoom, double-click mode switch, bounds and drag inertia.
Keep the images side by side and the bottom controls in one row within the supported desktop window.

An exact preference selects the scoped merged-gallery representative with a deterministic fallback.
A similar group allows multiple selected images. Each member has a bookmark toggle with
`选择图片` / `取消选择`; the comparison checkboxes remain separate. The group cover is selected
automatically in the existing stable representative order from currently visible selected members,
falling back to the ordinary representative when none is eligible. Exact copies of
each content share one member row while their locations remain inspectable. Ignore/restore saves in
place; returning to the list reflects the decision. Groups below two distinct contents disappear
from the list without forcing navigation. A retained preference survives temporary unavailability.
Choices survive reopening, degree changes and compatible reanalysis. There is no finish/next-group workflow.

Analysis is automatic while Ame is running, after initial foreground browsing has priority.
New or changed catalog content queues bounded analysis; compatible completed fingerprints survive
restart and cancellation. Visible-preview reads, original-image reads and explicit foreground tasks
take priority. Automatic synchronization and cached browsing can overlap admitted analysis so a long
update does not leave new duplicates unfolded until every other task ends. Completed evidence reaches
the gallery in bounded batches through its existing publication owner. Cloud-only files wait for local availability. Analysis never
adds startup source enumeration or a second complete source copy. Retain structured analysis progress
at the application boundary. Discovery starts without visiting Organize; this workspace has no
manual refresh, start, pause or stop-search controls. Legacy pause settings do not block discovery,
and navigation does not cancel admitted analysis.

Badge updates may appear in place. Changes that fold/reorder photo cards are coalesced until
interaction is idle and preserve the current logical image anchor. An open viewer retains its current
image and navigation sequence. The scheduler and query publication owners, rather than a loading
message or animation, establish these guarantees.

## Global shell

```text
Ame | [在图库中搜索] | 通知 | 最小化 / 最大化 / 关闭
```

The sidebar's `添加文件夹` button is the entry point into the Ame-owned `AddLibraryRoot`
use case. It opens the folder picker and owns validation, progress, cancellation, and error state.
The global bar contains application identity, gallery search, one icon-only notification-history
control, and app-drawn window controls; library import and settings do not appear there. The
notification control is immediately before the caption controls. It uses the ordinary notification
icon when read and the notification-with-dot icon when unread, without a text label or count.

The application mark and regular-weight `Ame` label sit together to the right of the hamburger. The mark
uses the theme's primary color without an extra outline; its visible silhouette, text height and
optical spacing are balanced as one identity. The wordmark uses the neutral on-surface color.
This identity stays visible when the sidebar collapses or expands. The Windows application icon
retains its colored artwork.
Search starts at the configured expanded-sidebar boundary rather than the inset content heading.
Its position and width remain unchanged when the sidebar collapses or expands, including during
the transition. Resizing the sidebar adjusts that alignment and available search width. Window
resizing still constrains the search field, which retains its 720-pixel maximum width.

There is no permanent Task button or task-center navigation entry. While an import or library update
is active, a temporary bottom progress surface uses the concrete action name, reports progress and
offers cancellation. After completion, the same surface changes to an explicit completed result,
retains the final counts, removes cancellation, and remains until the user acknowledges it.

## Left sidebar

The global bar and contextual sidebar share one continuous chrome surface. The function rail and
main workspace use the distinct navigation and content roles, resolved for light and dark themes
by the shared workbench surface owner. The frame and content own their outer rounded corners;
the sidebar introduces no cutout below the global bar. Tonal surfaces separate the regions without
divider lines. Sidebar navigation rows share a 48-pixel minimum height and eight-pixel corners.
Their backgrounds have 16-pixel side insets. Navigation labels use body-large text and 24-pixel
icons in aligned columns.
Source names and body-small status lines remain centered as one block within the same row height;
enlarged text can grow the row. Trailing controls occupy only their actual width, leaving the
remaining space for names. Dragging preserves the row's shape.
Settings retains the same small outer inset on both sides of its content surface.
Use the system accent's tonal-spot palette. Selected navigation uses secondary-container colors
and their matching foreground; section-heading actions use standard icon buttons.
Workspace headings use regular weight; section labels and counts use the quieter on-surface-variant
color. Emphasize the current selection without accent-colored ordinary text.
Collapsing a sidebar retains that eight-pixel gap between the function rail and the content surface.
Primary-destination changes animate the content boundary and keep the right edge fixed; the image
wall retains its destination-width layout during the transition.

The Library sidebar contains only navigation and source scope:

- `图库`, followed by a separate `文件夹` heading with an `添加文件夹` plus action;
- imported folders in one aligned source list, without separating OneDrive and local folders into
  different navigation hierarchies;
- expandable folder trees when functional.

Albums is a separate primary destination between Library and Organize. Its secondary sidebar
contains Favorites, the available collections and the flat album list with creation and
management actions. It contains no source folders. Favorites navigation belongs only to Albums and does not
change album membership. Until a collection is selected, the content area invites selection or creation from
the sidebar. Each browsing destination retains its own query. Primary-sidebar switches reset ordinary
position and selection. Organization mode has its own return context under Organize.
The accepted narrow-window sidebar rule, tonal surfaces,
resizing and transition remain shared.
The Albums sidebar always starts with Favorites, On this day, People and Places. The sections below
them are manual albums, rule albums and smart albums, in that order. Keep empty sections visible.
Show a zero count and an empty row only when the first page confirms there are no entries.
The manual `相册` heading keeps its `新建相册` action and the existing creation rules.

The People album shows a horizontally scrollable row of avatars below the title and toolbar.
Each avatar shows the person's name and photo count. The heading shows search and filter
result counts. Open the first available person on first entry. Selecting an avatar changes
the photos below it. Each avatar has a pencil in its lower right corner. Editing a name keeps
the current photos in view. Leaving the name blank removes it.
Person groups cannot be saved as rule albums.

Places opens on an offline map beside a paged list of locations, cover photos and counts.
Only choosing a pin or row opens the full photo wall. Back, Escape or selecting Places again
returns to the same map position, zoom and list position. The gallery filter uses the same index
and keeps its own selection dialog.
Keep the selected area when refining the wall and drop it on leaving Places for another album.
A saved rule retains the area and reopens with current matches.
The brand mark is larger than its wordmark and its visible left edge aligns with the navigation
background. Account for the artwork's transparent padding when sizing the mark: its visible
silhouette is approximately 32 pixels beside the 22-pixel wordmark. Navigation icons and section
headings share an inset column. Keep 24 pixels above each folder or album section.
Rows within each section retain their compact spacing. The first primary-navigation icon
aligns vertically with the Library/Favorites row; the hamburger stays in the brand row. Organize uses
the same section heading and inset for `图片去重` and `整理工具`. The three
primary destinations have 12 additional pixels between adjacent entries; Settings remains anchored
at the bottom.
Section headings use medium weight. Album names match Favorites and folder navigation: regular
by default and semibold when selected, using the same body-large size across navigation types.
Manual, rule and smart albums have independent disclosure controls, with counts beside the labels.
The folder heading shows the imported-root count. Section disclosure and row menus share the same
trailing column; a source name and its status form one vertically centered text block.
Collapsing a section retains its active collection and selection; it does not change the gallery query.
The three album sections share the same size/fade timing, including empty and loading states.
Library and Albums share the same sidebar structure: the Library/Favorites destination comes first,
then a `文件夹`/`相册` section heading with one creation action. There is no separate large top
button. Folder import opens the existing system picker; album creation opens
the existing name/icon editor.
An empty manual-album list uses the same static icon-and-text row as an empty folder list, with
`还没有创建相册`. It appears only after loading confirms that the album total is zero, not for an
empty page of a larger collection or a loading/error state.
After an album edit, retain the published sidebar rows and count while reloading that page. Replace
them when the refreshed page arrives, without replaying the section disclosure or an initial loading
state. A first read, a different page and a failed read retain their own feedback.
Library sidebar multi-selection includes only imported top-level sources. Child-folder rows remain
browsing destinations, with no selection control, and are excluded from Select all and batch removal.
Albums and imported top-level folders support saved drag order. Upgrade preserves the existing order;
new entries append, and renames, refreshes and restarts retain the arrangement. Child-folder ordering
and physical paths are unchanged. Album pages follow the same saved order.
In sidebar multi-selection, an unselected row retains its original leading icon. A selected row uses
a filled circular check from the existing icon library. The heading stays one row high, with a
`已选择 (N)` label at the left and Select all, removal/deletion and disclosure at the right.
When the full label cannot fit, it shortens to `已选 (N)` while retaining the complete count.
Parenthesized counts retain the same body-small typography in normal and selection states.
The count retains its full selected-state accessibility label. Creation returns when selection is
cleared, keeping the batch actions reachable at the minimum sidebar width without moving list rows.
Select all is an 18-pixel neutral
outlined circle with no selected color fill; deletion uses a 20-pixel icon, with both
actions in 36-pixel targets. Normal navigation resumes after selection is cleared; dragging is
available outside multi-selection. Pointer selection does not leave a row focus highlight after
the pointer leaves; keyboard navigation retains visible focus. Primary-workspace switches clear
secondary-sidebar selection independently of the organization-mode photo-selection rules.
Escape clears sidebar selection. Album Select all applies to the current page and names that scope
when further pages exist; paging resumes after selection is cleared. A single confirmation lists
the selected entries. Batch management preserves completed removals if stopped or interrupted by a
failure, and retry processes only the remaining entries.

`收藏夹` scopes the gallery by favorite state independently of album membership. Albums do not nest,
and each current image group has at most one confirmed album assignment. A group can appear in
Favorites and its album at the same time. Activating either navigation entry scopes the unified
gallery without moving, copying, renaming, or deleting source files. The
[R4 requirements](../r4-organization.md#albums-favorites-and-duplicate-groups) own group normalization,
late folding, independent favorites, and assignment rules.

Selecting an album immediately displays its known name in the content heading. Asynchronous
metadata loading retains that name; a confirmed rename or removal updates it when the result arrives.

When R5 is functional, the same `相册` navigation area contains a distinct `智能相册` section below
manual albums. Its result groups derive from `EffectiveCategory`, independently of manual-album
membership. Smart albums have no create, rename, delete, drag-order, or membership-selection controls
and never appear as targets in the album tray. Compatible model results and retained legacy decisions
determine their category projection. The [smart-album workflow](smart-albums.md#smart-album-workflow) owns this interaction.

Every imported root is a folder from the user's perspective. Cloud-backed, offline, unavailable,
or removable-media properties may appear as a row status or badge, but they do not create separate
OneDrive and `此电脑` groups. Folder icons, labels, optional status text, and overflow actions use
shared column constraints so every source row aligns.

The `添加文件夹` plus is beside the `文件夹` heading, separate from the `图库` navigation row.
Its tooltip and accessible label identify the action; activating it opens the existing folder picker.
The compact icon-only sidebar retains its import icon and descriptive tooltip.

Selecting an exact registered source retains its normal update behavior. Selecting an unregistered
child already covered by a registered parent opens that parent's existing folder scope without
another source registration or scan. Coverage does not complete an unfinished parent import or
remove legacy registrations. A primary import or retained paused import still excludes another
primary import; selecting folders does not create an import queue.

Selecting a new parent of registered child folders imports the complete parent and then replaces
the covered registrations together with that publication. The existing child galleries remain
available until it succeeds; interruption or failure cannot remove them. The current child-folder
view follows its corresponding folder under the parent while preserving search, sorting and
descendant scope. An unresolved completion or failed display refresh retains its Retry action and
blocks a new import until the result is confirmed and displayed; Retry does not repeat the scan.

Clicking a source or child folder scopes the same gallery. Clicking its expansion control only
changes the tree. Show expansion controls only for folders with cataloged child folders. Root
windows load in bounded, serial catalog reads before expansion and refresh when the catalog changes;
empty roots keep their selection and overflow actions, and failed reads retain a retry action.
A source-row overflow action, secondary click, or keyboard context-menu request
opens the same Material menu containing:

- `更新图库`;
- `在资源管理器中打开`;
- `从 Ame 中移除`.

Removing a source unregisters it from Ame without deleting or modifying files on disk. Once R4 is
connected, its confirmation also explains the affected organization-record cleanup under the
[removal and recovery rules](../r4-organization.md#persistence-removal-and-recovery). Temporary source
unavailability does not trigger that cleanup, and groups still present in other sources retain
their valid records. Drawing this menu does not complete the source-removal use case.

Do not add Timeline, Categories, Search, Sort, Filter, Settings, Task Activity, or Duplicate Review
to the Library's source/folder sidebar. The primary function rail retains Albums, Organize, and
Settings under ADR 0029; R5 category collections belong to Albums' `智能相册` section.
