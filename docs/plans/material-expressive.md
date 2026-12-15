# Material 3 Expressive migration

Keep photos steady while making the effects of user input easier to follow. Preserve the
[workbench layout](../product/gallery/workbench-and-navigation.md), viewer image flight, timeline,
scroll anchors, shortcuts and existing actions. Use the current Flutter SDK and Windows host.

## Implementation order

1. Pin `material_ui` 1.14.0 and replace the temporary loading renderer with the public
   `LoadingIndicator`. Retire its separate port notice. Preserve the
   [loading rules](../product/gallery/feedback.md#loading-visibility-and-geometry) and existing
   linear, circular and determinate controls.
2. Extend [shared motion](../architecture/0001-flutter-rust-desktop-stack.md#state-motion) for
   small spatial responses. Keep alpha, clipping and layout bounded. Support reversal from the
   current position and velocity, reduced motion and hidden surfaces.
3. Apply feedback to favorites, check marks, primary navigation, disclosure icons and filters.
   Keep hit targets stationary. Transition between browsing and multi-select actions without
   retaining obsolete commands. Keep icon and label positions stable between enabled and
   disabled states. Evaluate Expressive button and type variants locally.
4. Coordinate sidebar and album changes with the existing workspace transitions. Smooth dialog
   and tray size changes. Connect exact and similar group cards to their member views in both
   directions, with a fallback when the original card is unavailable.

## Verification

- Exercise first use, rapid reversals and repeated navigation in a Windows client. Check focus,
  keyboard activation, dismissal during saves, light and dark themes, scaling and reduced motion.
  Check the new modal scrim against photos. Preserve the Windows tooltip and overlay behavior.
- Confirm that selecting a different item or receiving background data does not replay a user
  action. Check group return after scrolling, changes to the group list and an interrupted load.
  The latest destination owns input, semantics and results.
- Compare the same large-gallery interactions before and after in Profile mode. Inspect frame
  build and raster times, missed frame budgets and memory, including the first interaction.
  Check that the photo wall keeps bounded preview demand and a single scroll position.
- Keep visual probes temporary. Retain behavioral regressions for interruption, accessibility
  and lifecycle risks. Record measurements and limits in
  [responsiveness acceptance](../acceptance/r10-responsiveness.md#material-3-expressive-controls).
