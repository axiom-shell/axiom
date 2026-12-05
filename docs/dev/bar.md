# Bar

## Purpose
Bars are config entries, enriched into `ScreenEdgeManager.bars` and drawn one `BarWindow` each. The drawing kit is `qml/components/surfaces/bar/look/`; the pure helpers (layout, ends, look, shapes, runs) are `qml/components/methods/bar/`, each with a purpose comment.

## Model
### Bars from config
- `qml/shell/Bar.qml` renders one `BarWindow` per entry in `ScreenEdgeManager.bars`, so multi-monitor and multi-panel bars come from config data.
- The entries are the running bars after `BarEngine.model`; the bar editor (`BarManager`) only previews its draft into them. Enrichment adds what a reader can't read: the compositor's `gapsOut` and `islandGaps`, each bar's place among the bars stacked on its edge (`BarEnds.withEnds`) and what the bars leave on each screen edge (`edgeOn`, `barReservedOn`, `frameLine`).
- A bar whose screen mode isn't `primary` is expanded by `BarsConfig.expandBars` into one entry per screen id (`<id>@<screen>`, even on one screen, so a hotplug leaves the other bars' windows alone); a `primary` bar keeps its plain id. Any other bar's monitor resolves to a connected screen.
- What's inside scales with the bar's thickness from how it is set at 26 px (`BarsConfig.referenceThickness`): `fontSize` is `Appearance.baseFontSize × thickness/26 × textScale/100` (`BarEnrich.fontSize`) and `innerPadding`/`innerGap` are the bar's settings × thickness/26.

### Layout
- The main-axis layout is pure (`methods/bar/BarSections`, a section's widgets in `BarSizes`): the three sections are placed along the bar, the ends hugging the ends and the center staying centered (with `lockCenter`, dead center, each side fitting its own half). When the bar overflows, widgets hide lowest priority first, ties right, then left, the center last. Elastic widgets are squeezed within a section.
- A spacer takes free room. With `lockCenter` off and a spacer anywhere, nothing is centered: spacers share the free room equally and the sections pack end to end. With `lockCenter` on, sections are laid out with every spacer at its `minGap` first, so a spacer never moves the center.
- Spacers in a locked center push its outer groups out to the sides (`BarSizes.centerSplit`): with two or more, what lies between the first and last stays centered; with one, the group with more widgets does (the first on a tie, so it never flips as widgets change width).
- A spacer lies in the gap between the widgets beside it and is never hidden for want of room. A widget a spacer pushes against the next section joins it, so backgrounds, runs and marks carry on across.

### Ends, pills and islands
- Each bar gets `ends` (`BarEnds.withEnds`): each end says what it meets, as a `kind` (the kinds and an end's fields: `BarEnds.qml`'s header).
- Two pill bars merge at a corner: the bar that makes way (on the screen's longer edge) is `pillBar`, and it asks the other for a straight end (`CornerMerge`'s `endReach`) so the result is one stroke and one concave corner, as solid bars make.
- A group is a run of widgets between a section's ends and its spacers; neighbouring groups at most `mergeGap` apart join. That is one rule for pills and islands. One pill per joined group; pills too close for the fillets between them draw as one.
- A surface joining from the perpendicular edge publishes an end pill with an `endReach` (a `PillStretch` registered with `BarContainer.setPublisher`; the bar reads it by binding, nothing is pushed): the end pill stretches there, or a stub up to `drawnInputs.connectorGap` long is added, never past the reach asked.
- Floating bars (`floating: true`, `surface` `bar` or `pills`) are islands laid out like tiled windows: across, held their float gap from the border's stroke; along, ending where windows start (`BarEnds.windowInset`). Automatic float gap is the compositor's `gaps_out` on the bar's edge, so islands line up with windows.
- `BarContainer.pillRects` holds the islands shaped as pills, so the popout code reads them as pills; every drawn rect is `{start, end}` along the bar. A pill bar stacked inside another pill bar draws its pills closed on the outer side (`BarStacks.innerPillsCloseOutside`). Nothing joins a floating bar: its edge is a wall to the surfaces beside it.

### Stacking and corners
- A solid bar sits on the Top layer at the screen edge; the border's strip is arranged after it and overlaps its inner part, so the strip's stroke is the bar's inner edge.
- Any other background with the border on sits inside the border (`insideBorder`) with a `-borderWidth` margin, so its outer edge lies on the border's stroke; `RoundedBorders.cornerMargin` pulls the corner pieces back out to the border's corners. A fullscreen window covers it, so it never hides.
- Any number of bars share an edge; the compositor lays each out in what the ones before it left. The order, outer first, is by kind (`BarStacks.stacksOn`): the kind decides, never the list, so a floating bar is always inside a full one. `placeStack` adds each bar's place to its entry and `EdgeBands.stackEdgeOf` (placement's scene) what the edge is left with.
- Only a bar facing the windows (nothing reserving inside it) reserves `gaps_out` short of a transparent edge; any bar with a reserving bar inside reserves its whole extent, so the next bar never overlaps it.
- A bar's own popouts grow out of the innermost run of reserving solid and pill bars inside it (`BarStacks.joinedFrom`, `attachId`); the run stops at a transparent or floating bar. While a bar outside a popout is covered by it, its islands, sections and accent line under the footprint fade out (`BarStacks.coveredSpans`), since the popout's fill is drawn in the backing window under every bar.
- Hyprland gives a shared corner to the bar it arranges first, which depends on its `LayerStack` order, never on which mapped first (the order is `docs/dev/generated/layers.md`). A transparent bar always makes way; between bars of one kind the bar on the screen's longer edge makes way (the `-long` namespace), so the shorter bar gets the corner. The record's `layerNamespace` names the window (a changed one remakes it: `.claude/rules/bar.md` › Layer order).
- A transparent bar reserves `gaps_out` less, so windows start at the bar's invisible inner edge and the widgets' gap to the windows matches their gap to the screen edge.

### The style system
A bar's widget style is built in five layers; each layer reads the one before, and none re-derives what another decides. `BarEngine`'s purpose comment holds which part of each layer its `model` stage runs; the rest is drawing.
- **Look** (`methods/bar/BarLook`): the bar's style resolved once into `barConfig.look`: inheritance, every "as drawn" rule, the trait tables (`BarLookFlags`, `BarLookPaints`).
- **Paint** (`BarWidgetStyle`, `BarPalette`, `BarGradient`): which colour each part of a widget or cell takes, for a look and a state.
- **Shape** (`BarShapes` and its siblings): caps, segments, tabs, outline paths, hit tests, box rects.
- **Kit** (`surfaces/bar/look/`): the QML pieces that draw a box, line, split part and level from paint and shape, and `MarginClip`, the clip a widget's parts draw past their box in.
- **Placement** (`WidgetGroup`, `WidgetDecorations`, `BarWidgetHost`, `BarRuns`): where each background, mark and hit area sits.
- The flow: `BarEngine.model` resolves `barConfig.look` and its palette; a widget's `WidgetLook` (a cell's `CellLook`) turns what its look depends on into a `state` and asks paint for its `colors`; `WidgetDecorations` places a `WidgetBackground` under it, shaped by the shape helpers.
- Neighbouring widgets with backgrounds form runs (`BarSizes.runs`). Merged draws one background per run, the widgets' colours moving to their icons; a spacer given room splits runs.

### Paint
- Widgets don't draw their own backgrounds: a `BarWidget` reports `hasBackground` and `accentColor`, and one `WidgetLook` works out the rest, so gradient and Auto handling is written once. Palette colours are resolved once per bar (`barConfig.palette`).
- Text and icons on a fill the widget or run paints read on it: `Tone.readableOn` keeps the colour where its contrast is at least 4.5, else takes whichever of it, the theme's foreground and background, and black and white contrasts most.
- Content is nudged against its backdrop (`textBack`, `iconBack`, `Tone.nudged`): a colour already reading is kept, else mixed toward white or black by the least amount that reaches 4.5 for text or 3 for icons, graphics and badges. Only content is nudged, never fills, tints, strokes or lines; `widgetTextColor` skips the checks.
- A tint and a level fade the colour from its own opacity (`BarPalette.faded`), so a clear one stays clear; `Qt.alpha` on it would draw black.

### Shared and per-bar style
- The Bar style block is one row on the settings page (`x-row: BarStyleBlock`) and, in the bar editor, a tab over the selected bar's look. Each section there is shared or the bar's own: a shared one collapses to its heading and a link to the settings card.
- An owned section where some keys are still null (`BarManager.ownsAllStyle` false) says "Some of these follow the shared style." beside a "Make all this bar's own" button: one undo step, keys already set keeping their values.

### Auto-hide
- `autoHide` is `never`, `always` or `whenCovered` (hidden only while a window covers its slot or a fullscreen window is on its screen).
- `BarRevealManager.shownOf(bar)` says whether a running bar is shown: never hidden, pinned, hovered, held, revealed for a moment, or (`whenCovered`) not covered. One earliest deadline one-shot Timer runs to the next moment's end or hover delay.
- Hidden, the bar's window mask is only a `ScreenEdge.triggerSize` strip at its outer edge; revealed, it is the bar where it rests, so the pointer holds it while it slides in.
- Holds (`hold(id, key, on)`) keep it out while its popouts, a menu opened from it or an action surface are up, and for one close delay after. Moments (`reveal(id, ms)`) come from a workspace change, a widget's news (`revealOnActivity`, ignored in the bar's first 2 s) and the IPC `reveal`.

### Bar editor and live reports
- While a BarEditor page is visible (`BarManager.watch(page)`), the running bars report `editorReport` to `BarManager.live` (`setLive`, `clearLive` on destruction), so a bar made while the editor is open reports too. The report holds the config `source`, `screen`, the widgets hidden for want of room, the selected widget's measure, and per section `{ used, room }`.
- The running bars outline the selected and the hovered widget (`BarWidgetHost.highlighted`, `hoverHighlighted`) and report the one under the pointer back, so its chip looks hovered.
- `BarManager.liveReports()` gives the selected bar's reports, one per screen: they feed the board's fit line and lane meters, the chips' crowded badge and the inspector's sizing text.
- A widget in the editor's board is live (`preview: true`): it opens no menu and takes no input. `BarContainer.widgetModel` keeps each widget's `configIndex`, since widgets hidden in config aren't on the bar; a widget drawn one box per item is several hosts with one `configIndex`, selected, hovered and reported as one.

### Workspaces
- The widget: the purpose comments of `Workspaces.qml`, `WorkspaceStrip`, `WorkspaceGridStrip` and `CellContents`; what a cell shows first is `WorkspaceCells.pick`'s, and the wheel scrolls a strip through `CompositorManager.stepStrip`.

## Invariants
### Ends and widgets at the edges
- End widgets line up with windows. At an end that isn't held, a solid or pill bar's first and last widgets sit the screen margin from the side edge (with the border off, the larger of margin and padding; `BarEnds.endInset`), a solid bar and pills alike. What isn't part of the frame, a floating bar's islands and a transparent bar's widgets, ends where windows start: the frame or the bars it makes way for, plus the compositor's `gaps_out` (with no backend, the screen margin; `BarEnds.windowInset`). A floating bar's own float gap counts only across it.
- Pills lie as solid bars do (`BarEnds.crossGeometry`, `tst_BarEnds`): switching a bar between solid and pills, with no other option changed, moves neither the windows nor the widgets, border on or off. With the defaults, windows start 35 px in and the widgets span 4..30 px in both.
- A solid bar is the widgets with their padding either side, at least the border strip's depth; a pill is that body and its far stroke. A pill bar lying on the border itself reaches back over the whole frame to the screen edge (`outerReach`), so it reserves the frame's room back and its widgets sit across from the screen edge as a solid bar's do; one stacked inside another bar keeps its `-borderWidth` reach onto the stroke there.
- Insets follow what widgets have to show, never the room they're given (which the insets help decide), so they can't feed back into the layout; shapes follow what's shown. A flared tab's fillet is the same: from config, never the gaps as drawn, so a spacer widening a gap changes nothing and the layout never makes room for a fillet (`BarEnds.tabEndRoom`).

### Composition
- A section models its widgets by count, so a live option edit reaches a widget in place instead of rebuilding the section. The host loads its module once, on completion: a delegate's binding sets `widget` earlier, which must not load it. `ScreenEdgeManager.bars` keeps equal entries as the same object and a section's widgets pass through a string key, so a pass over equal content reaches no bar or widget (`docs/dev/qml-pitfalls.md` › Bindings and properties).
- With `lockCenter`, `layoutSections`, `overflowHidden` and the bar editor's `sectionRooms` read what's centered and each half's room from one place (`_lockedCenter`), so what's hidden and what the editor shows always match the layout. The widget hosts send their measures to `ScreenEdgeManager.setMeasure`, and the owner solves each bar from them (`barResults`).
- A section boundary joins from the config's shape and what each widget shows (`solve`'s joins, from the measures' `preferred`), never from where things land: a side with no spacer never joins however crowded it is, and widgets hidden for want of room still count. A join never moves the centered group.

### Auto-hide and motion
- Pinning changes only a bar's exclusive zone and where windows start (`BarStacks.reserves`); stack order, corners, frames and the connected run go by `reserveSpace` alone, so pinning moves windows, never where any bar lies.
- Hiding slides the `BarContainer` by geometry (`slide`), not a Translate, so its blur shapes and shadow follow it; the bar keeps its window and its slot, and nothing maps, unmaps or changes layer.
- What sits on a bar follows its reveal: `BarWindow.inPlace` (slid fully in), `present` (revealed, what a bar beside it merges into), `inView` (any of it in view). Once it has slid out of view its border openings close and the stroke is whole again; while it isn't in place, surfaces on its edge take it as absent and a bar beside it doesn't merge into it (`BarContainer.barMetAt`), so a dock there stands on the frame.
- Measured, never animated: the layout is measured from the modules' implicit sizes, so nothing re-lays out each frame of a glide. What's drawn glides to it: each `BarWidgetHost`'s geometry (off until `FirstPlaced`) and each section's `drawnPos`/`drawnLength`, which `BarPills.groupSpans` and the pills read. The module sits at its target size, centred in the drawn box and clipped while the two differ, so labels never re-elide mid-glide.
- Backgrounds and separator marks follow the hosts as drawn. A going widget keeps its last place and colours while its host fades or shrinks out; a host that stays drawn lets go once its size settles.

### Hit shapes and the gradient
- Widgets are hovered and clicked in the same shape they're drawn in, so slants and arrows have no dead gaps and no cut-off corners that answer for a neighbour. The host's `hitArea` masks by `BarShapes.contains` and tracks `hovered` itself, and `BarWidget`'s MouseArea reparents into it. Nothing under it is hovered, so a widget with several `PopoutAnchor`s (the tray's icons) gives each `hitArea.hovers(item)`. A widget's parts laid out as segments are hit in their boxes as drawn too (`BarCells.cellContains`).
- The bar's gradient is measured against the bar's full length (`BarContainer.length`), not its first to last widget, so its colors don't shift when widgets come and go. Places are the layout's (`Section.mainPos`), never the gliding ones, so nothing re-reads them each frame of a glide.

## Decisions
- Bars, the border, docks and edge menus are built only once `surfacesReady` (`CompositorManager`) is true. Hyprland reads a layer rule (`no_anim`, the blur rules) only as a surface maps, and in detached mode its config doesn't hold them, so a window mapped before the daemon's rules are in would play the compositor's animation.
- A pill's fillets and far corners both scale down by the same ratio until they meet (`BarLayout.fitRadii`, `drawnInputs.radii`): at a high radius a full fillet and a full far corner are deeper together than the pill, and cutting the corner down to what the fillet left made the pill's end nearly square around a capsule widget.
- A widget showing several items draws one box per item by being hosted once per item, with no drawing code of its own: split, level, state colour, Fill on hover, its place in a powerline chain or merged run and the gradient all work per box. The items come from config only (an id-array setting), never live values, and to the bar editor it stays one widget.
- The Bar style block draws no bar widgets of its own: an edit would rebuild every one on every tile. The bar editor's board already shows the bar's widgets live.
- The flat keys stay as saved (a `BarStyle`'s, shared and per bar), so there is no migration: per-key inheritance (`null` = the shared style's), the editor's per-section "This bar's own" switches and the `x-showIf` sibling conditions are built on them; the nested shape is the runtime look's.

## Engines and patterns
`BarEngine` is the bar's engine (`docs/dev/engines.md`). Its stages: `model` makes every bar record, `solve` lays one bar out at rest and `drawn` lays it out as a frame draws it. Its owners are `ScreenEdgeManager` (the running bars: `model` per screen, `solve` per bar into `barResults`), `BarManager` (the editor's draft, the look samples and `previewLayoutOf`) and `WallpaperToneManager` (the palettes); the feeder is `ScreenEdgeManager.barEnv`; its extras are `dropOrder`, `fontSizeOf` and `islandGapsOf`. `WidgetGroup` reads its section from `barResults` (`solve`) and `BarContainer` reads `drawn`. Its why lives in the facade's purpose comment (`qml/components/methods/bar/BarEngine.qml`).

### Adding a widget style
1. The enum value: `widgetStyle`'s `enum` and `x-enumLabels` in `qml/config/schema/definitions/widgets/BarStyle.yaml`, and any settings of its own there, shown by sibling conditions on `widgetStyle`. `tst_BarLook` checks each style list in those conditions is one trait's styles, so add the style to the lists its traits put it in.
2. The style in both files' `axes.style` and in a row of every trait (`check_engines` › `tables` fails a cell left out). New settings of its own become look fields in `resolve` (as `outline` and `line` are), null on other styles.
3. A rule the traits can't state becomes a new trait: an `axes.trait` value with its rows (a flag in `BarLookFlags`, a paint record in `BarLookPaints`), read where it's needed.
4. Drawing code only if it draws something new: a piece in `qml/components/surfaces/bar/look/`, composed into `LookBox` or `WidgetBackground`, its shapes from the shape helpers and its colours from paint.
5. Widgets' colour fields follow by themselves: they ask `$bar.<trait>` (`BarLookContext.contextTraits`), so a boxed, underlined or label-filling style shows the right fields. A new question a widget needs is a new context trait.
6. Tests: `tst_BarLook` rows for its traits, a `tests/bar/Rows.js` row for its look's traits and rules, `tst_BarLookContext` rows for its context traits, `tst_BarWidgetStyle` rows for what it paints, the shape tests for any new shape (`tst_BarStyleMatrix`: › Testing).

## Known gaps
- A bar reserving no space is laid over what the reserving bars leave, so it ends the connected run (`BarStacks.joinedFrom`) and an outer bar's popout covers it, pills included: that layout is the user's to avoid (reserve its space).
- A pill bar inside another pill bar grows its pills out of that bar's inner side, where only the outer bar's pills have a stroke, so between them its pills' outer side is open. Inside a solid bar it lies on the border's stroke as ever.

## Testing
- `tst_BarWidgetStyle` is the colour invariant sweep (every look, grouping, hover, gradient, split, level, muted and the pulse mid-point, for widgets and cells, on a dark and a light theme). `tst_BarInvariants` times `BarEngine`'s stages over the fixture's chain bars and prints each stage's mean beside its budget ([engines](engines.md) › Reactivity and budgets); it fails only a mean over five times its budget, so a slow machine stays green: read the printed means. `tst_BarStyleMatrix` (`tests/bar/Matrix.js`) is the geometry characterization of looks, cell shapes and outlines: it passes unchanged unless an output is meant to change, `scripts/dev/fixtures.py golden BarStyleMatrix` re-records it and the diff is reviewed; the bar fixture is `tests/bar/Fixtures.js`, with the real `BarEnrich`. `tst_BarMatrix` (`tests/bar/BarMatrix.js`, `scripts/dev/fixtures.py golden BarMatrix`) is the layout golden: one group per layout function (placement and ends, sections, overflow, allocation, groups, pills, islands, end reaches, runs, tabs) over the bar sets of the fixture file.
- Seeing a bar live: [testing](testing.md) › Seeing a page or surface.
