# iPhone Duo Adaptation Design

## Goal

Make Taisetsu feel native on iPhone Duo: one continuous experience as the device opens, closes, folds, and rotates, with bars that work on the vertical axis and layouts that stay clear of the fold. The adaptation must keep the existing iPhone and iPad experiences intact and must not add Duo-only features or rely on device-type checks.

## Sources

- Preparing your app for iPhone Duo (developer.apple.com/documentation/technologyoverviews/preparing-your-app-for-iphone-duo)
- Human Interface Guidelines: Designing for iPhone Duo (September 9, 2026)
- Tech Talks 111462 "Raise the bar with iPhone Duo" and 111463 "Strike a pose with adaptive layouts on iPhone Duo"

## Platform facts that drive the design

- Outer display (5.4", device closed) is compact width and wider/shorter than other iPhones. The system moves navigation bar, toolbar, and tab bar into one vertical region on the side.
- Inner display (7.6") is regular width. In landscape — the natural open pose — bars stay vertical on the side; in portrait they are horizontal.
- Opening and closing the device moves the app between displays, so the scene changes size class from compact to regular and back. HIG: "Keep functionality and the state of elements the same between displays."
- When partially folded, a division reserved region splits the inner display. System containers (split views, lists, alerts, sheets, menus) adapt automatically; custom layouts must not put important content across the fold. Grids should prefer an even number of columns.
- In vertical bars, items render as symbols. Text-only items stay horizontal, and every item needs a title for the overflow menu. Back/Close go on top, then prominent actions such as Done/Save.
- Sheets on the outer display get vertical bars by default. Keyboard accessory bars stay attached to the keyboard.
- Layout must come from size classes and container geometry, never `userInterfaceIdiom` or interface orientation.
- Building with Xcode 26 or earlier keeps the app out from under the status bar and camera. The Duo-specific APIs (`ArrangementView`, `ReservedRegion`, `axisBehavior`, `toolbarVerticalBehavior`, `toolbarVerticalEdge`, `toolbarVerticalCompressionBehavior`) require the iOS 27.1 SDK in Xcode 27.1. `visibilityPriority`, `ToolbarOverflowMenu`, `topBarPinnedTrailing`, and `presentationPlacement` are in the iOS 27.0 SDK already installed here.

## Audit of the current app

| Area | Current behavior | Problem on iPhone Duo |
| --- | --- | --- |
| Root navigation | `AppRootView` switches between a `TabView` (compact) and a sidebar `NavigationSplitView` (regular) in an `if` | Every open/close swaps the whole view tree: Home's navigation path, the open editor sheet and its focus, the filter sheet, and scroll position are all lost. The sidebar uses a whole column for three destinations and would take half the screen when the split balances around the fold. |
| Home | Single `NavigationStack`; on regular width ≥ 920 pt a fixed 360 pt hero sits beside the sections | The inner display never reaches 920 pt of content, so it shows a stretched single column whose hero card crosses the fold. Detail is a push, so the larger display does not show an additional level of hierarchy. |
| Calendar | Grid and month events side by side only at ≥ 920 pt; events panel is a fixed 300 pt | On the inner display the seven-column grid always spans the full width and crosses the fold. |
| Toolbars | Detail "Edit", editor "Cancel"/"Save", filter "Done", reminder "Cancel"/"Done" are text-only | Text-only items cannot move to the vertical bar, so they stay in a leftover horizontal bar beside vertical ones. |
| Toolbar priority | "Add Important Day" and "Filter" have default priority | In the compressed outer display the most frequent action (Add) can overflow before less frequent ones. |
| Editor sheet | `if regular { … .presentationSizing(.page) } else { … .presentationSizing(.automatic) }` | Two view identities: opening the device while editing rebuilds the form, dropping focus and scroll position. |
| Fixed widths | Hero 360/620 pt, calendar panel 300 pt | HIG: avoid fixed widths and display-specific dependencies. |

## Selected direction

### 1. One root container for every size class

Replace the `if` in `AppRootView` with a single `TabView` using `.tabViewStyle(.sidebarAdaptable)`.

- Compact width (iPhone, Duo outer display) shows the same three tabs. On Duo the system places them vertically on the side.
- Regular width keeps an app-level sidebar where there is room for it: the default adaptable placement is `.sidebar` when the content area is at least 1,100 pt wide (iPad in landscape), and the tab bar otherwise (Duo inner display, iPad in portrait, large iPhones in landscape). The decision uses available width, not device type. At 1,000 pt a 13-inch iPad in portrait opened with the app sidebar and Home's list column stacked as two floating sidebars over the detail; with the tab bar it shows list beside detail.
- Because the container never changes, each feature's view state survives every open, close, and rotation.

### 2. Home becomes list–detail

Home uses a `NavigationSplitView` with a selection-driven `List`, matching the Mail pattern the HIG calls out:

- Sidebar column: the existing dashboard (hero card, then Pinned, Upcoming, Ongoing, Past) rendered as a plain `List` with the hero as a clear, separator-free row. Search, filter, add, context menu, pull to refresh, and ordering are unchanged.
- Detail column: `AnniversaryDetailView` for the selected day. A selection stays shown even when search or filters hide its row, so an open detail never turns into a different record; it is cleared only when the record is deleted. With no selection on regular width the detail shows the hero, which is outlined in the list; editing it makes it the selection. With no selection on compact width the list stays in front (`preferredCompactColumn`). An empty search or filter result shows the system search placeholder.
- Compact width collapses to a single stack and behaves like today (tap pushes detail, Back returns).
- On Duo, closing the device with a day selected keeps that day's detail in front; opening it shows list and detail side by side. When folded, the system balances both columns around the fold.
- Deleting the selected day, from the editor or the context menu, clears the selection (replacing today's `navigationPath.removeAll()`); deleting another day leaves it alone.
- The fixed-width hero/sections two-column composition is removed; the list column replaces it on every regular-width device.

### 3. Calendar splits at the fold

- When the content area is regular width, wider than it is tall, and at least 640 pt wide, the month grid and the month's events sit side by side in two equal-width columns. Equal columns put the boundary near the fold when the device is open in landscape so the seven-column grid does not straddle it; because vertical bars offset the content area, the boundary is exact only once the composition moves to `ArrangementView`.
- Otherwise (outer display, portrait) the grid stays above the events, as today.
- The fixed 300 pt events panel is replaced by the equal-width column. `CalendarMonthSnapshot` stays the single render-time projection.
- With the iOS 27.1 SDK this composition moves to `ArrangementView` with `.split`, which also handles the portrait "propped on a table" fold (grid on top half, events on bottom half) and asymmetric vertical bars.

### 4. Bars that work on the vertical axis

- Every toolbar item that is not inherently text gets a title and a symbol: Edit (`pencil`), Cancel (`xmark`), Save/Done (`checkmark`). Titles stay localized with the existing keys; no new copy.
- Placements stay semantic: Cancel uses `.cancellationAction` (top of the vertical bar), Save/Done use `.confirmationAction` (right after it), and Detail's Edit uses `.primaryAction`.
- On iOS 27, "Add Important Day" gets `.visibilityPriority(.high)` so it is the last item to overflow. Filter keeps the default priority and shows a filled symbol while a category or tag filter is active, so its state is visible in the bar.
- The editor's keyboard Done stays in `.keyboard` placement, which the system keeps attached to the keyboard.
- No custom bars are introduced; all items go through `toolbar` on a navigation container.

### 5. Stable editor presentation

The editor uses one view tree with a custom `PresentationSizing` that defers to `.page` on regular width and `.automatic` on compact width, so a size-class change resizes the sheet instead of rebuilding it.

### 6. Deferred to the iOS 27.1 SDK (Xcode 27.1)

These need APIs that are not in the installed iOS 27.0 SDK and land in a follow-up once Xcode 27.1 is available:

- Calendar composition on `ArrangementView` (`.split`).
- `toolbarVerticalBehavior(.disabled)` on the single-action Filter sheet, so the outer display does not give up width to a bar holding one Done button.
- Verifying that no custom element sits under the inner-camera occlusion or the fold, using `reservedRegions(kind:)` only where the system does not already adapt.
- QA on the iPhone Duo simulator in every pose (closed, open portrait/landscape, partially folded book and tabletop), plus App Store screenshots for the Duo sizes.

## Out of scope

- Camera features (the app has none).
- Widgets and the watch app: no Duo-specific widget families are documented.
- New user-facing copy or locales. Supported locales remain English, Simplified Chinese, Traditional Chinese, Norwegian Bokmål, and German.

## Acceptance

1. Rotating a regular-in-landscape iPhone (the closest available proxy for opening a Duo) while the editor sheet is open keeps the sheet, the draft, and the selected day.
2. Compact width shows three tabs; Home pushes detail and Back returns to the list, as today. Collapsing from regular width with no selection shows the list.
3. Regular width shows Home as list beside detail; the detail defaults to the hero day and follows selection.
4. iPad in landscape still opens with the app-level sidebar; iPad in portrait opens with the tab bar and Home's list beside detail.
5. Calendar shows grid and events in two equal columns on wide landscape content and stacked otherwise.
6. Every toolbar item outside the keyboard bar has a symbol and a title.
7. Build, unit, localization, format, and coverage gates pass; UI tests for tabs, editor, deletion, and sync settings pass on iPhone; the iPad navigation test passes on iPad.
