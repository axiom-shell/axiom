# Overlay

## Purpose
The overlay's pages and the module grid they are drawn on: content roots and the hosts that load them, growing and expanding modules, tool pages in windows of their own and the layouts editor.
Notes are shared documents behind modules; their own doc says how.

## Model

### Pages and views
- `Overlay.items` drives the overlay's pages, as `Bars` drives the bar. Views and modules are `oneOf`s discriminated by `type`, like `BarWidget`, and everything loads by naming convention, so there are no lookup tables.
- Page order (`OverlayPages.buildViewsModel`; `viewsModel[i].index` is the view's place in config): the user's own (Custom) pages in config order, the tool pages (view types with `x-tool`) in config order, then the pinned Layouts page. A view with `visible: false` stays in config and isn't shown.
- A link to another page goes through `ShellManager.followLink(type)`. `OverlayPages` keeps the page it left (linkOrigin, back chip: `ShellManager.linkOrigin`), and the navigator shows the chip with that page's icon before its arrows until the user navigates themselves (`step`, a tab), another switch comes from outside, or the overlay closes. The chip calls `ShellManager.followLinkBack()`. A link within the same page keeps the way back it already has; one followed from a page window sets `window:<type>`.
- While a page is kept, its panels keep where they were scrolled to in `EditsManager` (TitledCard.scrollKey, ScrollMemory in `reusable/`): each settings category, Themes, Keybinds, Layouts and its sheet (per sheet target), the Monitors body and its inspector, the Window rules tiles and the rule's popup. A Notes module keeps each note's place the same way, by its path.

### The grid
- A Custom view is a grid of modules, each with a `place` `{ x, y, w, h }`. With `grid.fine` ("Double grid") there are eight units to a card: `Custom.qml` lays the page out at `OverlayConfig.pageUnit` (`GridPlacement.fineUnit`), where two units and their gap span one card unit (rounded down, never over). `OverlayManager.fitOf` and the onboarding fit use it too. Toggling it rescales the places (`GridPlacement.scalePlace`), as for menus and screen layouts.
- A unit is `(card - 3 × spacing) / 4` (`GridPlacement.unitOf`; 110 px at the reference card of 500). The rest of `GridPlacement` is pure and tested by `tst_GridPlacement`: `span`, `bounds`, `canPlace`, `overlaps`, and the editor's guides and pushes.

### Sizing
- Two sizes everywhere: **Card size** (how big module cards are) and **Content size** (text and controls inside them). Look & Feel holds the global pair (`Interface.cardSize`, `Interface.contentSize`, read as `Widget.cardSize` and `Widget.contentSize`). A surface may scale them with its own `sizing`, each level a multiplier on the one above (a level left alone counts as 100%).

| Level | Card size | Content size | Linked | Definition |
|---|---|---|---|---|
| Global (`Interface`) | `cardSize` % | `contentSize` % | — | personal |
| Custom page | factor 50-100 | factor 50-100 | yes | `PageSizing` |
| Tool page | follows Content | factor 50-100, zooms the whole page | — | `ToolSizing` |
| Edge menu, desktop item, lock screen, login screen | factor 50-200 | factor 50-200 | yes | `Sizing` |
| Built-in bar popout (popout on, no menu) | follows Content | factor 50-200, zooms the whole popout | — | `ContentSizing` (`PopoutSizing`) |
| Custom widget popout | factor 50-200 | factor 50-200 | yes | `Sizing`, personal like the widget |
| Module (on any surface) | its grid's w × h | factor 50-200 | — | ModuleBase `contentSize` |

- The Layouts page isn't in config: it follows the global sizes alone. A page's factors top out at 100: the two-cards-high cap shrinks its cards, not the zoom.
- `Sizing.factors(sizing)` gives a surface's `{ card, content }`. With a `linked` (a Custom page, a menu) the card is `cardSize`'s factor and the content follows it while `linked`, else is `contentSize`'s. Without one (a tool page) the whole page zooms, card and content the one `contentSize` factor.
- A `null` size follows the level above. Turning a size's switch on stores 100, so nothing moves. Unlinking writes `contentSize` the cards' size in the same edit and linking again drops it (`Sizing.edited` / `editedIn`, called at each edit point: `OverlayManager.updateViewField` for a page, `BarManager.updateWidgetProperty` for a widget's popout).
- A module's own `contentSize` (beside `place`) multiplies onto its surface's zoom for that slot alone: `ModuleGrid` hands `OverlaySlot` `Sizing.moduleZoom(grid zoom, contentSize)`, the one place the factors meet. An expanded module draws at the surface's zoom times the opener's `contentSize` (`ModuleGrid.expand` puts it in the request; `ExpandedModule` applies `Sizing.moduleZoom`), whatever type it shows; its grow and shrink box is `ExpandFrame` (`reusable/`), which an entry page's full detail (`EntryDetail`) uses too.
- A tool page is one of two shapes (`docs/recipes/tool-page.md`): list panes beside an inspector, or the entry page, a home of tiles (`EntryHome`) that opens into a full detail (`EntryDetail`) or a sheet (`PageSheet`), the flow between them one `EntryPage` (`views/base/`); its `EntryPageState` is the page owner's `page`, in memory for the shell's session.
- Cards follow the screen; text and controls don't. A monitor's cards are its card size (`OverlayConfig.cardUnitOn`: two cards fill its short side less `GridPlacement.screenMargin` each side, times `Widget.cardSize`%). Content lays out at the card's real size, so text is the Content size's on every monitor and only a surface's Content size factor zooms it.
- Every overlay page, page window and the onboarder has an `OverlayGrid` of its own `sizing`, laid out by `OverlayConfig.layoutFor(screen, width, height, sizing)` (`GridPlacement.overlayLayout`): one object, so a page's card, zoom and cap never come from two bindings.
- Under each Size row an editor says what it comes to, from `Sizing.breakdown` and `moduleBreakdown` (numbers only; the fit and the cap are their own clauses), worded by `forms/SizingNote`. The fit comes from `OverlayManager.fitOf` (a Custom page), what `OverlayPages` reported with `reportFit` (a tool page; never `PageBox`), `MenusConfig.layoutOf` (a menu) and `ScreenLayoutEditor.fitScale` (a screen layout).

### Content roots and hosts
- Content under `qml/components/content/` is loaded by URL, hosts pass context: a host sets what the loaded file declares (`properties`, `slotRect`, `embedded`, `wrapper`) rather than the file reading its host.
- A `Panel` differs by host. In a bar popout it sizes to its content with the popout box (`wrapper` set, `hovered` read for dismissal). In a card the host passes `embedded: true`: it fills the slot with the card box, and its `compactContent` replaces the column when `compact`.
- `TitledCard` is for titled scrolling panels (ThemePicker, the settings page's content; `ToolPane` builds a tool page's pane on it). Its `footer` is a fixed row under the scrolling body, and its body a `CardScroll`, so a `FormRow` in it keeps its hover tint inside the clip.
- `OverlaySlot` (card) passes `properties`, `slotRect` and `embedded: true`, and is also used by edge menus, the lock screen, the greeter and the desktop. `BarPopouts` passes `wrapper` and, for a module, its `properties`.
- Content that grows in a popout reads which way as `growth` (always `down` in a card) and sets `flips` to show its column in reverse while it grows up. How a popout's window is sized around its content is in popouts.md.

### Growing and expanding
- A module gets more room than its `place` in two runtime ways: **growing** (taking extra rows while its content wants them, up to `properties.grow`) and **expanding** (a detail view over the whole grid). Neither changes the config. An integrated menu's zone follows a growing module, so windows move.
- `expand(type, properties, from)` on `Card` / `Panel` goes through `expander`, the hosting `ModuleGrid` (passed down by `OverlaySlot`; null on the lock screen and greeter, and for types the host's `x-hosts` don't take). Call `canExpand(type)` first, to offer it only where it works. The caller's `properties` are filled with the module's defaults (`OverlayConfig.moduleProperties`) and its keys win.
- `saveProperty(key, value)` saves one of the module's own options through `saver`, the `OverlaySlot`, which calls `OverlayManager.saveModuleProperty(host, moduleId, key, value)`. It writes nothing in a preview, for a module with no id, or while the layouts editor has unsaved edits, and returns false then.

### The layouts editor
- One page edits overlay pages, bars, edge menus, the desktop, the lock screen and the login screen. It isn't in config: `OverlayPages` adds it (`OverlayConfig.layoutsPage`) as a persistent page after the Repeater.
- The six drafts are one list, `OverlayManager.drafts` (each with `isDirty`, `problems`, `ensureLoaded()`, `saveChanges()`, `resetChanges()`), and everything takes them from it: `layoutsDirty`, `layoutsProblems` (the dirty ones' only, so a saved layout nobody touched never blocks the others), `loadLayouts()`, `saveLayouts()` / `resetLayouts()`. Save/Discard in the detail's header (and the home's) and `EditsManager`'s Save all / Discard all call those. A new draft is a new entry in `drafts`.
- The page is an entry page on `EntryPage` tabs: Layouts {Mine, Files} and Widgets {Mine, Files, Community}, the bar on the home's first line with the search beside it; a Files or Community leaf shows the bar and a ComingSoon. Widgets › Mine is the custom widgets (`CustomWidgetsHome`, `CustomWidgetsDetail`, `NewWidgetSheet`; their state `CustomWidgetsManager.page`, their draft `CustomWidgetsManager.editor`); there is no Custom widgets page type: `/widgets`, `axiom ipc overlay page CustomWidgets` and a link `Layouts:widgets:{id}` open it. Layouts › Mine's home is the layouts as tiles in five sections that fold (Overlay pages, Bars, Menus, Screens, Tool pages; `EditsManager.layoutSectionOpen`), an empty one saying so, a menu held on screen showing an "On screen" badge, each previewing its layout as a `LayoutSchematic`, pages and menus dragged to reorder within their section, a tile's menu to hide, duplicate or remove it and a + on the Overlay pages, Bars and Menus headers to add one. A tile opens the entry's detail (`LayoutsEditorLayout`): the canvas at full width, with the selected module's settings, the entry's own settings (`TargetSettings`) and the module library in the `InspectorSheet` over it, one at a time (hosted by `InspectorHost`: which key shows, close, focus, Escape). The canvas sits unboxed under the detail's header, which holds the count, ⓘ, undo/redo, the entry's settings, Show on screen and Add module; under the header one fixed caption line: the first thing blocking saving (`GridCanvas.issues`; the sheet's "Can't save yet" lists them all), else the fit line; an edge menu's arrows and Grid offset are in its settings, under Placement, and the Desktop picks its monitor from a Monitor popdown under a button after the name. A bar's detail is the bar editor: its board `BarBoardLayout` in place of the canvas, at its natural height, over two docked columns, the widget column (the selected widget's settings, its cards in two columns, each as wide as a one-column sheet's, `Style.twoColumnSheetTarget`; the fit problems and under them "Select a widget" while none is selected) and the library column, with the bar's settings in the sheet; its header holds ⓘ, undo/redo, the drop order and Bar settings (no Add widget: the library is docked, and a click on it adds right after the selected widget, else at the end of the last section); the board's caption is a fixed room of one row of fit buttons (`WorkArea.statusRoom`), and a further row is cut on the board and shown whole in the widget column while nothing is selected. An entry's id is `page:<view id>`, `menu:<menu id>`, `bar:<bar id>`, `desktop`, `lockscreen` or `greeter` (`OverlayManager.editEntryId`, the selection as an id; `editEntry(id)` its inverse). Where the page was (the tab shown, open entry, scroll, search) is `OverlayManager.layoutsPage`, kept for the shell's session. `openEditedDetail()` loads the drafts and opens the selection's detail, or closes it when the selection names nothing (the Menus command, a menu opened from the bar editor); the detail closes by itself when the selection turns to nothing (a discarded new page, the last menu removed, a lock or login screen no longer editable).
- Each target (`OverlayManager.editTarget`) is an `EditTarget` the detail binds its canvas, tools and sheets to. The lock screen's row shows only while `Lockscreen.mode` is `quickshell` and the login screen's only while `Greeter.enabled`; `editTarget` falls back to `"page"` when its row hides.
- The canvas edits through a `GridEditor`. A drop or resize onto modules pushes what it lands on along `pushDir` (`GridPlacement.push`, cascading): down on a page, along the edge for an edge menu, and refused when that leaves a bounded grid or when a drop or move, on an edge or strip menu, reaches past its own screen edge (the real menu always sits against it). A move exactly onto a same-size module swaps them.
- `OverlayManager.layout`, `OverlayManager.menus.layout` and each `ScreenLayoutEditor`'s layout (`LockManager.editor`, `GreeterManager.editor`, bounded by the layout's `columns` × `rows`) each own one `GridEditor`, pointing `modulesOf` at the selected page's, menu's or screen's modules.
- Right click on a module or group opens a `ModuleContextMenu` (Settings, Duplicate, Copy, Paste, Size, Move to, Replace with, Remove: each acts on the selection as its key does), on the background a `CanvasContextMenu` (Add module, Paste, Select all, a menu's Screen edge, Placement and Opens at, the desktop's Monitor, the entry's settings, Fit view, Real size). Copy puts the selection on `OverlayManager.copiedModules` with its grid's `sizeScale` (this session only); a paste rescales the copies (`GridPlacement.scaledPlaces`) and keeps only the types the host takes, by library key (`GridEditor.pastedCopies`, the one paste builder, also Move to's through `OverlayManager.addModulesTo`). The canvas's zoom corner reads the real scale with Fit and Real size. On a menu the Previews card shows the whole menu live (`MenuPreview`: its `MenuBody` at its natural length, without its buttons), the selection outlined. Its modules, and the selected-module card's on every other target, take no input: clicks, hover or the wheel (`ZoomFrame.takesInput`). The custom widgets editor's element menu is a `ModuleContextMenu` too (its Copy look and Copy to screen rows kept as the host's; Duplicate, Copy and Remove act on the selection) and its Ctrl+C / Ctrl+V use `CustomWidgetsEditor.copiedElements`, a clipboard of its own.
- The bar editor's New menu… (`OverlayManager.newMenuFor(zone, index, path)`) saves a new `popout` menu at once (`addSavedMenu` → `_commitNew`), the menu draft takes it as saved (`ConfigDraft.adopt`), and only then does it set the field in the bar draft and open the menu in Layouts. So the bar draft never points at an unsaved menu.

### Page windows
- A view type with `window: true` (`x-window`) can leave the overlay for a window of its own (`PageWindowManager`, `qml/shell/PageWindows.qml`, `hosts/window/PageWindow`).
- `opened(key)` (a view type or a Custom page's name) focuses the window and answers true when that page is out. `OverlayPanel.openPage` asks it first, so everything that opens a page by name (launcher commands, keybinds, `openSetting`, `axiom ipc overlay page`, a link) goes to the window instead. A navigator tab click doesn't, so it shows the card.
- A link followed from a window (`ShellManager.followLink` notes it as `linkFromWindow`) to a page that is itself out focuses that window; any other opens the overlay, and `OverlayPages` sets the way back to `window:<type>`, so the back chip names that page and `followLinkBack` closes the overlay and focuses the window.

## Invariants

### Content and sizes
- Branch on `embedded` for card-only parts and sizing (a header, a mode switch, filling the slot), never for a module's options: those reach both hosts in `properties`, so a branch there would give the popout and the card different settings.
- `minSize` is only how far a drop into a gap shrinks a module and `defaultSize` only the size it is added at. Neither limits a size: every size is allowed.
- A unit is 25 to 140 px depending on the screen or menu, and text doesn't scale with it. A module's room is therefore read in px, and the same grid size holds more text on a big screen than on a small one.
- An edge menu's units aren't square, so a choice that must match the slot's real proportions reads `innerWidth` / `innerHeight`; `shape` is derived from the cells and says nothing about a menu's drawn ones.

### Growing
- Growth is runtime only, so a grown size is never stored for a different screen or content.
- Growth is not on a bounded grid (the lock screen, the greeter): `ModuleGrid.growable` is false there.
- A module's `growHeight` doesn't depend on its own height once laid out, so growing settles instead of chasing its own result.
- Only height grows, never width: a page or top menu grows down, a bottom one up, and a side menu along its edge: `GridPlacement.grown` adds to a module's `h` and moves `y`, never `w`.
- Required modules are never removed or duplicated, and a grid missing one is a problem; `GridEditor.canRemove` is false for a module type whose schema marks it required.

### Pixels and zoom
- `GridPlacement.rectPx` has each edge rounded to a whole px, not the size, so neighbours keep their gap and a clip never lands on a fractional edge.
- `Sizing.factors` is what a host applies; it never multiplies by hand, because the global percentages are already inside the card (`OverlayConfig.cardUnitOn`) and the content (`Widget`, `Appearance`, `Style`), and a second multiply would count them twice.
- `PageBox` is the one piece that scales a page. The overlay's box is sized in drawn px beside it, so its border and radius stay crisp.

### Page windows and the canvas
- A page builds in one host at a time: out in a window and in the overlay at once it would be two views driving one editor, so while it is out its overlay page loads `PoppedOutCard`. Unsaved edits are drafts, so they survive either move.
- Edits never move modules on any canvas (pages, menus, the desktop, lock screen and login screen): a canvas fits a frame fixed to something that is not the modules (`GridCanvas.fitBox`: a page's size, a menu's screen, a screen layout's screen, each as the history began) and `GridEditor.viewShift` sums what `normalize` shifts, so the frame follows the grid; the user's own pan and zoom (`viewPan`, `viewZoom`) are outside the history, and clearing it resets all three.
- A menu's `offset` follows the shift too (`MenuEditor`), so what you drop is where it lands on its screen.
- A page's monitor rooms and a free menu's frame hold where the history began too, the frame at the Opens at it began with, so switching Opens at never moves the modules.
- A free menu's wallpaper holds as well, except when it opens where placed: then it is the screen where its cells (`freeAnchor.x` / `.y`, whole cells from centred on its lattice) open it, and an edit that moves the block writes the cells in its undo step (dirtying the draft; the fine toggle rescales them), so a block dropped where the menu can't open stays put and the wallpaper shows where it does.
- An "Opens here" outline shows where the real one opens (a free menu's without a label).
- Every menu but a tiled one draws its box: a free menu's round its modules, an edge or strip menu's the real one's (`GridPlacement.menuOnScreen`), along its whole edge when it takes it (Length Full, or a strip), moving with the modules and the dashed screen edge over the held wallpaper.
- On an edge menu the wallpaper, the bars (the band on its own edge too) and the other menus hold along its edge and follow the real menu across it (as a resize, pulling the modules in or a module added past the edge moves it), while the dashed screen edge and the tint past it follow the real menu both ways.
- The canvas gets the modules and `viewShift` in the same turn (the draft's re-assign), so a place change glides and a shift never does.
- A custom widget's layers (Base and every screen) shift together from the cover of all of them, so its elements grow in every direction; its 128 × 128 limit is a cap on that cover (`maxBounds`), not on where it sits.

## Decisions
- Pairs that look different by design stay separate files (`Weather` card / `WeatherForecast` popout, `ClockCalendar` / `Calendar`), not one file branching on its host.
- The drag canvas shows and applies `shownPlan`: the hover plan while it is valid, else the last valid one of this drag. A place with no room (pushes only go down, so a bounded grid runs out of rows) leaves the tiles still instead of gliding back and forth.
- A module's `grow` field is written in each module's own schema, because forms don't follow `$ref`.
- The Layouts page is not a config view, so no `Overlay.items` edit can reorder or delete it: it is always last; can't be removed, and `OverlayPages._onLayouts` keeps the user on it through the rebuild.
- Every tool page is one width (`BaseView.pageWidth`), so switching pages never changes the overlay box.
- Screen layouts (desktop, lock screen, greeter) start from `OverlayConfig.cardUnitOn`, not a page's fit, so they look the same whether an overlay is open or not. The menus' half is in [popouts](popouts.md) › Menus.
- Close on outside click is a real click on the overlay's own background only: its grab ending never closes it, because that is also keyboard focus leaving (a polkit prompt closing) or another surface's grab starting over it on Hyprland.
- Keep-warm: `close()` keeps the pages built for `keptFor` (10 s, a constant), so reopening within it keeps selection, undo, unsaved edits, scroll and search text. Closed pages stop polling within it; after it the page is rebuilt as on a first open.
- `OverlayPanel.reduced` (cheaper drawing over a fullscreen window) is decided as the overlay opens, via `ClosedLatch`, so a window going fullscreen while the overlay is open or kept changes nothing until it opens again.
- In a Settings window the Monitors and Window rules categories open like any other; Layouts doesn't because it previews the overlay at screen size.
- `showHeader` and `showSearch` are each ANDed with the room rule, so a card never shows more than it did and a popout honours them too.

## Engines and patterns
- `GridPlacement` and `Sizing` (`qml/components/methods/`) are pure, tested by `tst_GridPlacement` and `tst_Sizing`. A new module's copy-from files are [the overlay-module recipe's](../recipes/overlay-module.md).
- Notes are Markdown files edited in place by the Notes module: shared documents, a block editor, a file browser and search.

## Testing
- Test a page window in a nested shell (`scripts/dev/nested.sh niri`): `ipc pages window settings` pops out a page, `ipc overlay page Settings` then focuses the window, and `ipc overlay open` on the page that is out shows the card.
- Seeing a page live: [testing](testing.md) › Seeing a page or surface.
