# Building an editor (tool) page

A tool page that edits a list of things (custom widgets, monitors) is built from the same pieces in `qml/components/views/base/`, so every one looks and behaves alike. At the end you have one of two shapes: a page of one or two panes (a list, and for the selected entry an inspector and, for a canvas page, a work area), or an entry page (a home of tiles that opens into a detail).

**Copy from:** the list-pane shape: `qml/components/views/Keybinds/`; the entry page: `qml/components/views/Layouts/` (`Layouts.qml` on `EntryPage` tabs, `CustomWidgetsHome.qml` and `CustomWidgetsDetail.qml`: a home of tiles opening into a detail with tabs and the empty states, `NewWidgetSheet.qml`; `views/Layouts/LayoutsEditorLayout.qml`: a canvas detail with its settings in the sheet, its canvas row merged into the detail's header); a canvas page: `qml/components/views/Monitors/` (a toolbar, an embedded `WorkArea` and a footer). For a `ToolBar` also read `Monitors` and `Keybinds`; for a `ListSection`, `CalendarPage`.
**Background:** [config](../dev/config.md) (the vocabulary this page follows), [shared UI pieces](../dev/generated/shared-ui-pieces.md) › `## qml/components/views/base/`, [overlay-view](overlay-view.md) (the page type itself, its schema and launcher command), [ui](../dev/ui.md)

## The shapes
Pick one: a list of rows beside the selection's inspector, or an entry page whose entries are tiles.

**List-pane shape.** `[ListPane] [WorkArea over Inspector | Inspector]`, every pane a `ToolPane` and the page `BaseView.pageWidth` wide (a pane from `sideWidth`, `editorWidth`, `inspectorWidth` or `listWidth`). The page's own Content size (`sizing: tool`, Layouts) zooms it whole, so tool pages at different sizes differ in width.

**Entry page.** A home of tiles replaces the always-built list pane; a tile opens into a full detail that grows out of it, and a form that belongs to the page opens in a sheet. Its pieces are in `qml/components/views/base/` unless noted:
- `EntryPage`: the page's frame, holding the home and the full detail and the flow between them (the home built only while no detail has settled over it; Back builds it again, then the detail shrinks into its tile). The page gives its `page` (an `EntryPageState`: `homeTab`, `lastTabs`), its `tabs` and its sheets as children, and reads the built `home` and `detail` (null while unbuilt). Its `tabs` are the one form for any page, a one-tab page included: `[{ id, label, options }]` for a group of leaves, a leaf `{ id, label, marked, page, homeComponent, detailComponent, homeLabel, detailLabel }` (each leaf its own `EntryPageState`; `marked` draws the unsaved dot) or `{ id, label, comingSoon: true }` (a `ComingSoon` note, no home); one tab shows no bar, more show the page's own `StyledTabBar` over the home's `leadSize`/`leadTop`/`leadRect` line, which rises with the home and holds still across a switch of tab; a leaf's full id is `<group id>/<option id>`; the page's `page.homeTab` is the tab shown (`selectHomeTab(id)` from outside).
- `EntryHome`: builds its own toolbar (search, sort, a primary add button, help, and Save and Discard while `dirty`; the `filterChips` and the count under it: the page gives `searchPlaceholder`, `filters`, `sortOptions`, `addText`, `helpTooltip` and hears `searchEdited`, `filterToggled`, `sortPicked`, `addRequested`, `helpRequested`, `save`, `reset`; `addRect` is where the add button is, for a sheet's `anchorRect`; `leadSize` reserves the line's start for the page's tab bar, `leadTop` is the room above the line for its taller half and `leadRect` is where it goes), one square `PreviewTile` (`qml/components/reusable/`) per entry (`ids`, `entryAt(id)`, null for an entry being removed; the page's `preview` Component made in each tile's box with its `entryId`; `openRequested(id, from)`, a right click's `menuItems`), an empty state while `count` is 0 (`emptyIcon`, `emptyText`, `emptyHint`, `emptyActionText`, `emptyTriggered`, as `ToolPane`'s), `sections` (`[{ id, title, open, reorderable, hideable, look, emptyText, actions }]`, a `ListSection` row each that folds, `sectionToggled`; `hideable`: an eye on a tile under the pointer, `hiddenToggled(id, hidden)`, the page's `hideTooltip`/`showTooltip`; `look` "card": short card tiles with the entry's `icon`, no preview; `emptyText` under an empty section's title, which keeps its row until a search narrows; with sections and no tab bar (`leadSize` 0) a `JumpStrip` of them leads the toolbar (a jump unfolds the section and scrolls it to the top) and the count shows only while a search or chip narrows; `actions` buttons at the row's right end, `sectionTriggered`), an entry's `section`, `origin` and `hidden` marks in its caption, its `tag` (a badge: on a preview tile's top-left corner, by a card's title), per-entry `menuItems`; `reorderable` (and its section's) lets a tile drag within its section: the drop is `moveRequested(id, toIndex)`, the page moves it.
- `EntryDetail`: an `ExpandFrame` (`qml/components/reusable/`) growing from the tile's rect to the page, holding a `ToolPane` titled with the entry's name (the one pane not titled by its kind), Back and a ▾ switcher to its `siblings` in the header; no line under the header; a canvas detail's own row merges into it (`count`, `help`, `titleExtras`, `headerTools`; its `WorkArea` `embedded`, untitled); Back and Escape ask the page to leave (`backRequested`).
- `PageSheet`: a modal box over a dimmed page for a form or list that belongs to the page; the page builds it only while shown (a `StreamedLoader` with `wanted`) and closes it on `closeRequested`.
- `InspectorSheet`: an in-page settings box placed beside the selection when it opens (not a modal), then left there until dragged by its header (kept inside its area; a new selection or key swaps its body in place): it flips side when it opens, caps its size and scrolls, shows one target at a time, and takes focus only when the user opens it. The page keeps the open target in `EntryPageState.inspector` and hosts the sheet through `InspectorHost` (`views/base/`: which key shows, close and give the keys back, focus, Escape, a stale key dropped), which builds it only while it shows. With `popdown: true` it is a popdown, hosted by `PopdownHost` (`views/base/`: open, close and give the keys back, closed when its context goes): opened under its button (`anchorRect`), then dragged as a sheet is, closed by Close, Escape or a click outside. With `docked: true` it is laid in its place, not over the page, unhosted: the box fills the sheet (not solid, no shadow, no Close), always shown in a `StreamedLoader`. Docking is for a short, wide canvas (the bar board) whose popup hid only empty page; pages and menus fill their canvas, so they keep popups.
- A canvas as an editor detail's toolbar row: the `WorkArea`'s own header (`CustomWidgets`' `ElementEditorLayout`), or, merged into the detail's header, `EntryDetail`'s (`views/Layouts/`; `titleExtras` within `titleExtrasRoom`, `headerTools`). `extras` (EntryDetail: `titleExtras`) sit beside the title, kept within `extrasRoom` (EntryDetail: `titleExtrasRoom`; its chips scroll sideways in their own space) so the title and tools keep their widths; `tools` (EntryDetail: `headerTools`) at the right end, always visible.
- `EntryPageState` (`qml/services/ui/`): the owner's `page`, holding which detail or sheet is open, the search and sort, in memory for the shell's session; a restart starts at home. The page's tiles, detail and sheets read it and never keep the open state themselves.
- Escape closes an open inspector sheet first, then the sheet, then the detail, then the home, then the overlay; a docked sheet's Escape hands the keys back to the work surface, before closing an open sheet.

## Which piece for which job
| You need | Use |
|---|---|
| A pane with a title, Save/Discard, tabs, a pinned list, a toolbar, a scrolling body, a footer | `ToolPane`: title = the kind of pane, never the selection's name; slots `pinned`, `tabModel`, `toolbar`, the body (its children), `footer` |
| Nothing yet / nothing selected / nothing found | `ToolPane.emptyKind` `"none"`, `"select"`, `"results"` with `emptyIcon` (the page's icon for `"none"`), `emptyText`, `emptyHint`, `emptyActionText` |
| Search, controls and a count over the list | `ToolBar` in `toolbar` |
| A titled group of rows (a collapsible built-in set) | `ListSection` |
| The list's rows | `ListEntryRow` + `RowAction`s, `AddEntryButton` under them; connect `removeRequested` to the remove its × runs |
| The selection's name and its actions | `InspectorHeader` in `pinned` (`canDuplicate`, `canRemove`, `closable`) |
| An inspector's groups in columns | `GroupColumns` around its `FieldGroup`s |
| A canvas with undo, tools, a status line and Save | `WorkArea` (`embedded` when it is the pane's only main content) |
| A tall work surface in a pane's body | its height from `pane.bodyHeight`, never `pageHeight - …` |
| A home of entries as tiles | `EntryHome`, which builds its own toolbar |
| An entry's full editor | `EntryDetail` |
| A form or list over the page | `PageSheet` |
| Settings beside the selection, or the entry's own settings | `InspectorSheet`, hosted by `InspectorHost`; docked in its place (`docked: true`), unhosted, in a `StreamedLoader` |
| A small form for the canvas's current layer | a popdown: `InspectorSheet` with `popdown: true`, hosted by `PopdownHost` |

## Steps
The steps are the list-pane shape's. For an entry page, build the home, detail and sheets from the pieces above, keep the open state in an `EntryPageState`, and let each stay unbuilt (a `StreamedLoader`) while it is not shown.

1. Follow [overlay-view](overlay-view.md) for the page itself.
2. Put the list in a left `ToolPane`'s `pinned`; connect each row's `removeRequested` to the remove its × runs (with its blocked rule) and, where the page can clear its selection, `escapePressed` to that with `escapeClears: true` (otherwise leave both, so Escape reaches the host and closes the overlay: a list that always has a selection, as the layouts editor's, leaves it; Escape-clears is opt-in per list, for one with an empty-selection state).
3. Put the selected entry's editor in the right `ToolPane`: an `InspectorHeader` in `pinned`, tabs in `tabModel`, the form in the body: a `KeyedLoader` keyed on the selection, so nothing is built hidden. With a selection it builds an `OptionsGroup` (a widget's or module's `properties`); with nothing selected, a library of `DragChip`s in a `TypeLibrary`.
4. Save and Discard belong in the header of the top-right pane (`dirty`, `onSave`, `onReset`).

## Watch out for
- A pane's own scrolling column of cards is a `CardScroll` (the gutter, the tint's room and the scroll bar's lane); never write bleed margins by hand.
- One left edge: nothing in `pinned`, the body or `footer` sets a side margin of its own.
- `ToolPane`'s own children go through its default slot; never add one to `headerExtras` or `bodyContent` by hand.
- Empty states differ by words and action, not only by icon: `"none"` (the page's icon, "No … yet", how to add), `"select"` ("Select a … to edit it") and `"results"` ("Nothing matches", Clear).
- With a `WorkArea` the inspector is hidden while nothing is selected, the status line carrying the selection's state (fit, issues); the instruction is the ⓘ help; pane geometry is in whole pixels.
- A hidden child of a hidden parent reads as hidden: decide a pinned or filter row's visibility from its own condition, not from `visibleChildren` of what it sits in.

## Check it
- `scripts/dev/verify.sh` (the layout harness in `tests-layout/` loads the pieces at every scale, density and font size).
- `scripts/dev/shot.sh page <Type>`, then read `scripts/log.sh`.
