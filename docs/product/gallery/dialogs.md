# Dialog templates

Status: binding presentation requirements under the [gallery UI contract](../gallery-ui.md).

## Shared structure

Use Material `AlertDialog` through `AmeDialog` for task confirmations, short forms and details.
The shared owner keeps the content width, scrolling, title and action placement consistent;
Material owns shape, colors, focus, keyboard dismissal and button feedback. Keep desktop window
constraints and enlarged text usable. Do not make unrelated controls visually match by overriding
their corner radii. Use labels, alignment and grouping to establish the relationship instead.

| Template | Content order | Actions |
| --- | --- | --- |
| Confirmation | Affected object with its existing icon/name, consequence, optional choice | Cancel, explicit action |
| Short form | Required fields in reading order; auxiliary choices stay beside their object | Cancel, save/apply |
| Result or location | Human-readable result, labeled time/counts, compact location with a connected open action | Close; recovery only when supported |
| Error details | What happened, affected object when useful, separate labeled diagnostic code | Close; connected retry when valid |

`AmeDialogBody`, `AmeDialogField`, `AmeDialogItem`, `AmeDialogLocation` and `AmeDialogDiagnostic` compose these
templates. Keep operation policy and lifetime in existing application owners. Do not add a universal
dialog controller or copy framework input/navigation behavior. Existing bottom trays and the
framework date picker retain their own interaction owners; they are not converted into alerts.

## Content and controls

- Content starts at the title's leading edge. `AmeDialogBody` keeps 16-pixel gaps between sections;
  field labels keep their 8-pixel gap. Do not reserve fixed row heights for short object lists.
- Operational failures use `AmeDialogError`: a leading error icon and left-aligned explanation in
  the theme's error color. Diagnostic codes and supporting fields retain normal text colors.
  Invalid field values use framework input errors; unrelated save failures belong below the form.
- Tray read failures occupy the content area with a separate retry action. Do not put the error
  sentence in a header button or show an empty-result message when the read failed. Retain usable
  rows on a refresh failure, with the retry explanation below those rows.
- Show counts when they explain batch scope or a consequence. Single-file rename has no redundant
  count. Put a batch count in the title and align destination and structure controls beside their
  labels when space permits. In a wide window put template controls on the left and the scrollable
  preview on the right, with a stable header and actions outside the list. At smaller widths or
  enlarged text sizes, place the preview below the fields. Preserve the visible position while
  editing. The composer has presets, draggable fields, keyboard move actions and an editable
  separator at each join. Copy and Move add a subfolder choice to each join. Manual input edits
  the same pattern. Align the field, hint and preview across both input modes. Put the preset
  menu beside the pattern title and the field and editing actions one row below.
  Keep each drop-down bounded and independently scrollable. Save a named pattern from the
  lower end of the editor in two columns or beside the editing actions when stacked.
  In two columns the editor determines the preview height, with independent scrolling for
  longer lists. Align the collision hint with the preview column in the action row when space allows.
- Preparation uses a centered, icon-only loading indicator in the content area. A failed read shows
  its explanation there instead of leaving unavailable form controls and consequences underneath.
- Size short confirmations and error states to their content. Keep related controls compact; do not
  reserve a tall empty loading panel or add blank rows for unavailable information.
- Give time and location values labels. Show a folder or filename in the normal layout, retain the
  complete location in a tooltip or explicit details, and provide an implemented open-location action.
  Never turn a pathname into decorative button text or an unexplained paragraph.
- Destination selection is a labeled object row with a choose/change action; organization rules
  and cleanup ranges use labeled text-menu choices. Preserve common menu motion. Date-type and
  unit choices within a form retain the field styling of their adjacent inputs.
- The permanent-deletion choice has no row-wide hover or press fill. Retain checkbox state, its own click feedback,
  keyboard focus and accessible labeling; every new confirmation starts unchecked.
- New albums place an icon-selection button beside the name input. Expand icon choices on demand.
  Keep the button square and outside the input border, aligned with its content rather than error
  text. Album deletion shows the actual album icon and name above the consequence.
- Optional form sections use `AmeDisclosure` for shared size and opacity motion, including album
  icon choices and file-organization explanations. Section spacing expands with its content so the
  dialog surface and actions move together. Closing sections immediately leave input, focus and
  semantics; reduced motion completes the change immediately. Material retains dialog placement,
  scrolling and route transitions.
- Diagnostic codes retain their original source text, such as `os error 32`, and complete hexadecimal
  values. Separate them from the explanation without reducing a typed code to an unexplained number.
- Restoration presents the backup identity, creation date and relevant nonzero contents as labeled
  rows. Keep conflicts and the effects on current decisions explicit without repeating paragraphs.
- Separate the date and weekday deliberately in the date picker's landscape header. Preserve
  framework calendar navigation, text entry, range validation and accessible full-date labels.

Feature-specific wording and authorization stay with the owning workflow. This template grants no
file mutation, restoration, cleanup or global theme change. The [feedback contract](feedback.md)
continues to own notifications and bottom feedback.
