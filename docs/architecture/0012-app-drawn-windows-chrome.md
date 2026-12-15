# ADR 0012: Draw the Windows title bar inside Ame

- Status: Accepted for validation
- Date: 2026-08-08
- Last amended: 2026-12-16

## Context

The default Flutter Windows runner exposes the system-painted blue title bar above Ame's Material 3
shell. It is visually disconnected from the application and prevents the topmost surface from using
the same theme, spacing, and interaction states as the rest of the product.

Replacing the title bar must not mean reimplementing Win32 resizing, window state, taskbar, focus,
or drag behavior. The native frame still owns those platform responsibilities, while Flutter owns
only the visible application chrome. A separate application-title row also duplicates the identity
and controls already present in the unified library global bar, consumes vertical gallery space, and
visually splits one window into two stacked headers.

## Decision drivers

- one visually continuous Ame surface without duplicate application labels;
- correct minimize, maximize, restore, close, drag, double-click, resize, shadow, and taskbar behavior;
- Material focus, hover, tooltip, keyboard, and semantics for app-drawn controls;
- no permanent Win32 fork in the generated Flutter runner;
- a narrow, replaceable platform adapter with widget tests that do not require a native plugin.

## Considered options

### Keep the native title bar

This retains the smallest dependency surface but cannot satisfy the accepted app-drawn presentation.

### Fork the Windows runner

Handling non-client calculations, hit testing, DPI, resize borders, snapping, and Windows version
differences directly in Ame would remove a Dart dependency but create a high-risk permanent Win32
maintenance surface.

### `window_manager`

The MIT-licensed `window_manager` 0.7.2 exposes a native maximize hit target for custom title bars.
Its `nativeapi` 0.6.3 backend supports hidden startup windows and deferred close requests. Flutter's
native asset hook builds and bundles `cnativeapi.dll` for the target architecture. The Windows
runner retains its Win32 host and separate Flutter UI thread.

## Accepted decision

Native full-screen changes remain behind `WindowManagerActions`, exposed through the Ame-owned
`AmeWindowFullscreen` controller. It serializes entry/exit and retires normal-placement read authority
across a transition. Full-screen move, resize and maximize events must not overwrite saved normal
bounds or maximized preference. Viewer close restores the window; full screen is transient state.

Use `window_manager` 0.7.2 behind `AmeWindowActions`.

- The Windows bootstrap selects `TitleBarStyle.hidden` and hides system caption buttons.
- The desktop window has a 1,100-by-700 logical-pixel minimum. The placement owner caps it by the
  selected monitor's work area and uses the same effective minimum for restored bounds and native
  resize constraints. Older small placements expand while the window is still hidden.
- The normal library window uses one 64-pixel global bar. Its application identity, search,
  draggable empty regions, and minimize, maximize or restore, and close controls share that surface.
  Import remains owned by the Library row in the sidebar and Settings is pinned to the sidebar
  bottom, so neither action competes with window chrome.
- The image viewer replaces that global bar with one 64-pixel image toolbar rather than opening a
  second window or stacking another title row. The absolute-path region is draggable, while Back,
  information, More, and the same three caption controls remain separate interactive targets.
- The Windows desktop shell does not wrap this surface in Flutter `SafeArea`. The native desktop
  frame already owns screen work-area constraints, while `SafeArea` can inset app-drawn caption
  controls from the client edge when the window is maximized. The caption group ends at the right
  client boundary while the close button and its circular state layer retain an 8-pixel visual inset.
- The global bar anchors identity, search, and caption controls independently in one full-width
  stack. A loose flex allocation must not own the centered search region because once the search bar
  reaches its maximum width, unused flex space would strand the caption controls before the right
  edge on wide or maximized windows.
  Caption controls stay flush with the top-right window edge rather than creating a second title row.
- The package `DragToMoveArea` owns drag and double-click maximize behavior inside non-interactive
  regions. Ame does not recreate those gestures or place a drag target over search and buttons.
- Only the active toolbar registers its Material maximize or restore button with
  `MaximizeButtonArea`. Windows owns the [Snap Layouts menu](https://learn.microsoft.com/windows/apps/desktop/modernize/ui/apply-snap-layout-menu).
  Retained toolbars, covered routes and full screen must release the native target.
- Following Kazumi's preference for framework-owned controls, Ame uses Material `IconButton` for
  all three visible actions and does not reproduce custom Windows caption painting or copy Kazumi
  code. The pinned Flutter SDK does not yet expose a native `Symbols` class, so every caption glyph
  comes from `material_symbols_icons` 4.2960.0 (Apache-2.0), backed by Google's official Material
  Symbols fonts. The glyphs share one rounded style, weight, optical size, and fill. Their nominal
  sizes compensate for different intrinsic font bounds so their visible sizes remain balanced. The
  dependency is pinned so an upstream font refresh cannot silently change window chrome.
- `AmeWindowCaptionControls` and `AmeWindowDragRegion` are app-owned reusable chrome components. The
  unified library composes them without importing plugin types or native window commands.
- `AmeWindowFrame` remains only as the minimal fallback frame for bootstrap failures, where the
  feature-owned global bar is unavailable.
- The window bootstrap owns initial placement and reveal. `WindowManagerActions` owns subsequent
  window commands and native events. Presentation consumes an Ame-owned action contract and a
  `ValueListenable<bool>`.
- The application retains the native resize frame, window shadow, taskbar entry, keyboard focus, and
  platform window lifecycle. It does not call `setAsFrameless`.
- Ame cancels a deferrable system close and routes it through the same idempotent shutdown as the
  app-drawn close button. It detaches the listener before issuing the final native close.
  The window hides immediately. The shutdown coordinator cancels and drains admitted foreground
  library updates and their queued roots. The native window closes on completion or after at most
  six seconds. Placement debounce and new placement writes are frozen when closing begins.
  In-flight preference writes do not delay shutdown. Repeated close requests reuse the same operation.
- The main window owns the thread message loop. Direct `WM_CLOSE` can bypass close deferral.
  Once `WM_DESTROY` retires the engine, the loop must stop dispatching work to surviving plugin
  windows. Check the main handle before and after
  [GetMessage](https://learn.microsoft.com/windows/win32/api/winuser/nf-winuser-getmessagew)
  because a sent message can close the window during retrieval. Keep `PostQuitMessage` to wake a
  waiting loop. [Queued work can precede WM_QUIT](https://devblogs.microsoft.com/oldnewthing/20051104-33/?p=33453).
- Startup binds the runner window once and restores its normal bounds and maximized state
  while hidden. Shell file operations use this window's HWND. After either the normal app or
  bootstrap-failure shell is mounted, startup waits for Flutter's first rasterized frame and only
  then shows and focuses the window exactly once. If Flutter fails to report that frame within five
  seconds, the already mounted application or failure shell is shown as a bounded fail-visible
  fallback. The runner's first-frame callback preserves any placement already applied by Dart.
- The native HWND can receive messages before Flutter controller creation and after controller
  retirement. `WM_FONTCHANGE` therefore reloads fonts only while the current controller and engine
  exist. This check follows plugin dispatch; it must not retain an engine pointer across a callback
  that can change window lifetime. Default Win32 processing and normal initialized font refresh
  remain unchanged. This belongs in the native message owner, not a Dart startup delay or retry.
- Native scope exit explicitly retires the theme channel and controller in the `FlutterWindow`
  destructor body. Resetting the owning controller clears the dispatch-visible pointer before
  destroying its view; relying on member destruction instead leaves that pointer visible while
  child HWND destruction synchronously notifies the parent. The same retirement operation remains
  idempotent for explicit destruction and failed creation. The window, project, and engine leave
  scope before the successful COM initialization is balanced; failed COM initialization does not
  enter the window loop or call `CoUninitialize`.

## Validation gates

- widget tests prove that each visible caption control invokes the matching Ame action, the maximize
  or restore presentation follows adapter state, and the normal library has only one top bar;
- startup-order tests prove hidden placement, first-frame ordering, the bounded fail-visible
  fallback, and one show/focus sequence shared by both application shells;
- close-path tests prove immediate hide, one idempotent coordinator drain, native-close parity, the
  six-second destruction bound, and that placement debounce cannot hold the window open;
- an independent native fixture uses a hidden real HWND and the production message dispatcher to
  send font changes during creation and destruction without starting an engine. Separate ordinary,
  startup, and teardown processes must all exit normally and retire their HWND; dispatch and return
  counters prevent a swallowed native exception from satisfying the assertion. A second HWND must
  receive work queued before a posted close. Neither a posted close nor a synchronous cross-thread
  close may dispatch callbacks queued during destruction. This fixture excludes engine startup
  and initialization failures;
- two separate native processes use the prepared SDK's real Debug engine and an isolated,
  dependency-free no-op Dart kernel to exercise explicit destruction and natural scope exit through
  the production window owner. Both must prove engine start, child HWND destruction notification,
  completed retirement without an access violation, and COM release after window scope. Fresh exact
  JUnit evidence and owned process/Job retirement are required, with 30-second case and 75-second
  parent deadlines. Offline SDK/package preflight rejects missing inputs; application plugins and
  catalogs remain outside this fixture. These cases complement rather than replace the three
  engine-free cases and are mandatory in ordinary unsigned hosted verification;
- Flutter analysis and the existing gallery widget suite pass;
- a Windows Release build completes with the generated plugin registration;
- runtime inspection confirms there is no native blue title bar, the app-drawn drag region works,
  double-click toggles maximize, all three Material controls work, and resize borders and shadow remain;
- verify Snap Layouts in the library and viewer, including after switching between them,
  a full-screen round trip, and immediate restore after minimization;
- constrained-width inspection confirms the fused bar and gallery actions remain usable at the desktop minimum
  and caption controls never overlap search.

The decision becomes Accepted after runtime interaction and visual inspection pass. A compile-only
result is insufficient.

## Consequences and risks

- startup must initialize the plugin before showing the window to avoid a native-title-bar flash;
- package and Windows-runner upgrades require a caption, resize, DPI, and snap regression check;
- app-drawn controls must preserve focus visibility, tooltips, semantics, and Windows-familiar close
  hover feedback;
- the window chrome remains independent from gallery business state even though it is composed into
  the same visual surface as global library actions;
- bootstrap failures use a separate fallback row because no feature shell exists at that point.

## Replacement strategy

`AmeWindowActions` isolates presentation from the package API. A later Flutter or native window API
may replace `window_manager` without changing the gallery, catalog, or domain. If hidden-frame behavior
regresses, restore `TitleBarStyle.normal` while retaining the rest of the application shell.
