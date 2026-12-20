# Settings page

Status: binding scoped requirements under [gallery-ui](../gallery-ui.md).

Read this file when the task touches its listed workflow or owners. The parent document retains
shared principles; the roadmap owns current delivery order and acceptance status.

## Settings page

The Settings button pinned to the function rail opens one shallow settings canvas while the global bar and
sidebar remain visible. It is not a dialog, engineering dashboard, or hierarchy of abstract
configuration pages. A clear `设置` title, a centered readable column and plain section headings
organize full-width rows containing an icon, a user-facing title, one short explanation, and a
control on the right.

Sections use Material 3 Expressive's segmented-list composition: independent filled rows separated
by two logical pixels, without divider lines. Outside group corners use a 16-pixel radius and
corners between rows use four pixels; a single-row group uses 16 pixels at every corner. Retain the
existing `surfaceContainerLow` fill so rows remain distinct from Ame's content surface. Compose
the installed Material Card/ListTile primitives; their clipping and existing controls own hover,
focus, activation and semantics. Group geometry follows the
[official list defaults](https://developer.android.com/reference/kotlin/androidx/compose/material3/ListItemDefaults).

Row actions use Material filled tonal buttons. Fixed choices show the current value and a dropdown
arrow through the shared Ame menu; the default-album text button opens its existing album picker.
Use the standard button theme and preserve saving and keyboard states. Non-actionable statuses such
as `已有图库时不可更改` and `无需清理` are plain text without a button background. Keep catalog usage,
live-data size and reclaimable size on one line.

Initial settings are limited to behavior that is understandable and connected end to end:

```text
个性化
  应用语言                 跟随系统 / 简体中文 / English
  应用主题                 跟随系统 / 浅色 / 深色

浏览
  查看图片时的鼠标滚轮     放大或缩小 / 上一张或下一张
  打开图片时               自动（默认） / 适应窗口 / 实际大小
  缩略图加载速度           小 / 中 / 大

相册
  加入相册前询问           开 / 关
  默认加入的相册           未设置 / 用户创建的相册

功能
  分析设备                 自动选择（默认） / 可用显卡 / CPU
  重复图片                 开 / 关
  相似图片                 开 / 关
  智能相册                 开 / 关
  内容搜索                 开 / 关
  图片文字                 开 / 关
  人物相册                 开 / 关
  拍摄地点                 开 / 关
  画质检查                 开 / 关

数据
  管理分析结果             查看进度或清除结果
  清理缩略图               清理
  整理图库数据             清理
  图库数据位置             当前路径 | 更改
  缩略图位置               当前路径 | 更改
  缩略图最大占用空间       容量选项
  导出整理记录             导出
  恢复整理记录             选择文件
  清理未关联记录           清理

关于
  Ame 版本                 检查更新 / 查看更新 / 重启并更新
  更新设置                 当前渠道与自动更新偏好
  开源软件声明
  诊断信息                 导出
```

The diagnostic action opens the native save dialog for a ZIP. Export collection does not block
browsing. Slow work uses the existing delayed bottom feedback with cancellation; success offers
Open location. Collection failure offers Retry, while destination/write failure offers a new save
location. Native codes retain their namespace on a separate feedback detail line. Folder-opening failure
retries that action without recollecting. Startup failure offers the same export and a safe summary
copy. The [diagnostic contract](../../architecture/0044-local-diagnostic-export.md) owns contents,
privacy and resource bounds; no new task center or settings hierarchy is introduced.

The version action opens one compact update dialog with the new version, download size and release
notes. Download, stop and explicit restart operate on the same retained session; dismissing the
dialog leaves an active download running. Checking uses the shared delayed loading indicator.
Transfer progress appears only inside the update dialog and the existing notification entry is
updated in place. A completed download remains available until restart, channel change or exit.

`更新设置` opens a compact shared dialog over Settings, retaining its scroll position.
`自动更新` offers manual checks, automatic checks (default),
and automatic download; `更新渠道` offers stable and preview, initially matching the installed
version. Choices save when selected. Automatic checks start 500 ms after initialization following
the usable window's first display, or after saving update preferences. Subsequent automatic checks
run 12 hours after the previous check finishes. They do not open a dialog or restart the application.
Switching channels never installs an older version. Installer updates request Windows elevation
only after the explicit restart action.

The completed R2b preview lifecycle uses the following storage labels and descriptions. They
explain the consequence instead of exposing implementation terms:

- `图库数据位置`: `保存 Ame 的图库索引和设置，不会移动或复制原图片`;
- `缩略图位置`: `保存可重新生成的预览，不会保存第二份原图`;
- `缩略图最大占用空间`: `达到上限后自动清理较少使用的缩略图`;
- `清理缩略图`: `缩略图会在需要时重新生成，不会删除原图片`.

Automatic reclamation, foreground cleanup, and startup recovery are connected end to end, so this
target wording replaces the earlier admission-only fallback text. A future partial implementation
must not claim that reclamation occurred until the corresponding verified workflow is restored.

Changing a storage location must show whether restart or migration is required before confirmation.
Clearing thumbnails must name the rebuild cost and confirm that source files are untouched. Theme,
viewer, preview loading speed, album, and storage choices persist across restarts. Preview loading
speed defaults to `中`; changing it applies to subsequent queue starts without cancelling active
decodes. `加入相册前询问` initially defaults to on, and `默认加入的相册` initially displays `未设置`.
Favorites are not a possible default. A valid configured album can be preselected for unassigned
groups; existing assignments and conflicts remain visible. Turning the prompt off requires a valid
default. If that album is later deleted, reopen the picker on the next operation. These rows remain
absent until R4 connects the complete album workflow.

The R4 record controls use the [persistence and recovery contract](../r4-organization.md#persistence-removal-and-recovery).
Export and restore describe that they carry favorites, album decisions, and progress rather than
original images. Export, restore and cleanup progress, cancellation, retry and completion use the
shared bottom feedback area. Do not insert status rows, progress bars or additional actions beneath
the settings entries; these entries keep their position throughout the operation.
Inspection results belong in their confirmation dialog. A completed backup inspection remains
reachable through the existing restore row rather than a separate status/action row; cleanup
inspection progress and retry stay inside its dialog.
`清理未关联记录` shows the number and age of records whose images cannot be reliably
associated, explains which saved decisions will be removed, and requires confirmation of the
chosen cleanup. Matching again before confirmation preserves the recovered record. This is not
thumbnail cleanup or an automatic age-based purge. Keep the controls absent until their workflows
are functional; their inclusion here does not claim current availability.

Clearing previews removes only rebuildable artifact files and resets compatible preview-index
entries to pending. It retains catalog width and height, orientation evidence, capture metadata,
source configuration, user decisions, and operation history. Before and after cleanup, a fixed query
and viewport must produce the same row membership, item rectangles, total extent, and logical scroll
anchor; visible pixels then regenerate through normal demand priority.

ADR 0005 owns high/low-watermark eviction, verified cleanup, startup recovery, bounded variants, and
switch-and-regenerate preview relocation. R2b implements that lifecycle: a new root activates after
restart, the previous root becomes explicitly retired only after successful activation, and cleanup
removes only verified Ame-managed artifacts after confirmation. Ame never silently migrates or
deletes source files or unrelated files from either root.

Do not expose database schema, catalog revisions, adapter or engine names, raw worker counts, queue
depth, hash algorithms, cache keys, memory limits, analysis-run identifiers, or other engineering
vocabulary in ordinary settings. Diagnostics may later be exported from `关于`, but do not become a
permanent settings dashboard. Account, OneDrive-account, Clipchamp, video, and classification rows
from the reference application are not copied unless Ame later owns those capabilities.

Only functional settings appear in the production page. R2a fixtures may demonstrate this confirmed
page, but unavailable rows remain absent from the production shell until connected.

`分析设备` selects how Ame encodes images for smart albums, semantic indexing and image search.
Automatic selection tries eligible GPUs in order, then CPU. Selecting a GPU limits acceleration to
that device. If it becomes unavailable, Ame uses CPU and retains the preference. CPU is always
selectable. Text encoding runs on CPU.

The menu shows the saved choice and the description identifies the device selected for execution.
Switching retires the previous analysis process before starting its replacement. The row stays in
place and the menu is disabled while saving. Category definitions and user decisions are preserved.

Features shows the analysis device and one switch directly on each feature row.
Use the same feature names here and in Data. Supporting text describes what runs in the background. Turning
one off stops new work and keeps results across restarts. Data groups analysis results,
thumbnail cleanup, catalog space reclamation, storage locations, the thumbnail budget,
export and restore of organization records, and cleanup of unlinked records.
Manage analysis results opens a page inside the settings pane. Show
progress, stored results and retry or clear actions by feature. Back and Escape return to the same position in Settings. Only clearing needs
confirmation. It turns off the selected feature and retires its temporary filters. Saved
rules keep their conditions. Albums, search and filters provide initial setup and browsing.
Folder import and update tasks keep their separate pause action.

Duplicate detection, similarity, smart albums, content search, text recognition, People,
photo locations and photo quality each have an independent switch and results row.
Turning off duplicate detection shows individual files and disables merging in the ordinary
gallery. Turning it back on restores the saved display choice. Review queues and album
membership continue to use their own content identity. Content search indexes descriptions,
image queries and description rules in saved albums independently of automatic classification.

A first model download requires consent and shows the purpose and approximate size. The
same dialog reports verified progress, transferred bytes, cancellation and background
continuation. A background download can be reopened from its feature row. Reusing locally
available models needs no download. Clearing a result keeps the installed models.

MSI and Microsoft Store installations enable all eight features by default. The portable ZIP
starts with duplicate detection and similarity enabled. Places, photo quality, People and
text recognition start off. Smart albums and content search require the shared model.
Saved choices take precedence in every edition, including after upgrades and clearing results.
Introduce each feature on its own page. Explain a required download and its size only in the
confirmation dialog after checking for a usable model.

- Text recognition reports progress and skipped files. Clearing removes the local text index.
- People groups faces on the device. Clearing removes face features, groups and names, and
  closes any open person scope without changing source photos or other albums.
- Location indexing reads embedded coordinates locally.
- Possible blur, underexposure, overexposure and low resolution
  can be reviewed in Organize or combined with other gallery filters. A similar group can display
  a suggestion with a reason.
  The user chooses which photos to keep.
