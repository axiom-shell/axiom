# Popouts

## Purpose
Every surface that grows out of a screen edge or a bar: bar popouts, edge popouts (OSDs, edge menus, the launcher), docks, submenus and menus.
This doc holds what spans them: how each end meets what is there, where a box goes along its edge, when a surface is held off its edge, how a popout's window is built, and the one blurred backing window under the chrome.

## Model

### One rule set
- Bar popouts, edge popouts (OSDs, edge menus, the attached launcher), docks and submenus all ask `methods/placement/SurfaceEnds` what each end meets. An intersection that fillets for one does for all.
- Each end of a surface draws its own fillet radius (`SurfaceEnds.wallFillet` → `EdgePlacement.startFillet`/`endFillet` → `AttachedSurface`).
- What an end does against what it meets on the perpendicular edge is one `EndOutcomes` cell (`PlacementEngine.solve`'s `ends`, from the scene's bands' `face`; a bar's own ends are `BarEnds`' kinds, a separate set). `EdgePlacement` reads it through `SurfaceContext.sides`. Unless another surface's reserving dock band lies on that edge: then the end is free, a corner's room past the band. At a bare edge (no border and no bar there) surfaces run straight off it, with no fillets and no `-borderWidth` margin.
- Surfaces arranged after every bar (edge popouts, docks, edge menus, the OSD) meet the innermost bar in place. A bar's own popouts grow out of their bar wherever it lies, or past the connected bars inside it.
- What each host kind keeps:
  - Bar popout: one window per bar spanning its edge, the anchor, and switching in place.
  - Edge popout: its position, its detached gap and its fullscreen hold. Over a fullscreen window it passes `EdgePlacement.bare`, so it is placed from the screen's edges.
  - Dock: its magnification and hide slide.
  - Openings go out through `StrokeOpening`: to the border's strip in every mode, or, with the border off, to a solid bar's own inner stroke.
  - Submenu: placed by its own `EdgePlacement` (a child of its parent's answer: the side, its place, how it meets its parent's bar side), inside the parent's `SubmenuHost`. That host is the same for both parent kinds and is the submenu's `slot`.

### Placement along an edge
- `EdgeAttach.place` decides where a box goes along its edge. An end joins a joinable perpendicular stroke when the box would be pushed back from it or come within a connector gap of it; every surface does this unless it is detached.
- The mode is `plain`; out of a `pill` or an `island`, which follow the same rules (a pill bar's pills are met the way islands are); `merged`, grown from the outer edge of a pill bar showing no pills; or `between`. A box centred between a pill bar's pills or a floating bar's islands grows from the bar's outer edge, over the bar, when it keeps more than `mergeGap` and two fillets' room from every pill. Closer, it grows out of the nearest pill.
- A bar popout, edge popout or dock meets a perpendicular pill bar through a `PillStretch` on that bar's container, published by `EdgePlacement` from the join contact and `result.ends`. The join is one of two, by whether one of the bar's pills shows past the wall's outer edge and reaches within a fillet, a corner and `mergeGap` of it:
  - a filleted join
  - straight join otherwise: the end runs into a pill or stub that goes only as far as the wall and squares there.
- The wall is where the surface's far wall rests (its box's `attachAt`), never where it is drawn: the decision resizes the surface and its window a frame apart and the surface slides in, so a measured wall moved and flipped the decision back.
- A dock reports what it reserves, as an integrated edge menu does, to the one zone registry (`ScreenEdgeManager.setZone(owner, zone)` / `dropZone(owner)`, the owner the window itself; `dockZoneOn`, per screen edge). What it would otherwise push in reaches past it instead: on the dock's own edge a box sits on the dock's attach line and claims decide which shows; at a perpendicular edge the engine keeps a box clear of another surface's band (`ownZoneExcluded`), the box's window keeps off the zones the compositor arranges first (`placement.window`; a dock's window only its own edge's docks). The border's corner pieces pull back out past it (`RoundedBorders.cornerMargin`).

### Held off an edge and detached
- Edge menus, docks, OSDs, the launcher and the window switcher with `detached` set are held off their edge as islands, all placed and drawn one way. Edge popouts are also detached over a fullscreen window. A new surface held off an edge gets `EdgePlacement` `detached`/`distance` and uses these rules rather than distances of its own.
- The island keeps its automatic gap in from the frame line on both perpendicular edges. On its own edge the gap plus `distance` (0 to 50%) of the free screen across: 0 lines it up with the window border, 50 centres it.
- The frame line is the inner side of the border's stroke, a solid bar's inner stroke, a floating bar's islands, a pill bar's far side or a transparent bar's inner edge, plus integrated menus' zones.
- The automatic gap lines up with the windows. With a floating bar on the edge, across it is that bar's float gap, so the surface lines up with its islands.
- Every detached box slides in from off the screen, on the Overlay layer over the bars and border, unless its animation is Fade: then it fades in place. Its window edge is the screen edge, so the box starts wholly past it. Whether it slides is decided only while it is closed, so an open popout keeps its window when its edge's bar changes. Bar popouts' detached boxes, the dock and detached toasts slide the same way.
- On a transparent bar, bar popouts are detached too (so are a floating bar's with no island to grow from): plain rounded boxes on the bar's own edge.
  - They never join an end. Along the bar they reach no further than the windows do; across they sit in line with the windows, as if the bar reserved its space.
  - Transparent bars are laid inside every other kind on their edge, so the box opens past them all (past another transparent bar inside it too), never covering a bar. Edge popouts on such an edge are detached past the whole stack as well.
  - The window takes input on the box alone (`boxArea`): its surface reaches back over the bar, and the rest of it would take the pointer from the widget that opened it, which would close and reopen over and over.

### Hosts and windows
- Every popout is a layer `PanelWindow`. A bar popout's window ignores what others reserve and spans the screen along its bar's edge from the screen's edge, so where its box goes follows from where the bar is alone. It is on the Overlay layer (`axiom-popout`, over the bar) and takes the keyboard (OnDemand) itself when its content asks. Edge popouts sit inside what is reserved.
- `PopoutAnchor` finds its host through its window's `popoutHost`: either a bar's popouts or a popout's submenu.
- Growing while open keeps the controls still: a bar popout grows away from them. Away from a horizontal bar (up from a bottom bar). Along a vertical bar the box opens centred on its anchor, then its start stays and it grows down; where the most it can grow to wouldn't fit below, its end stays and it grows up. Content reads the way as `Panel.growth`, and with `Panel.flips` its column shows in reverse while it grows up, so the controls are last, by the bar.
- Laid out small, drawn zoomed: the content Loader keeps its layout size and is scaled by the zoom from its top left, while the box and the window use the drawn size. A popout too big for its screen is shrunk by `fit` (0.1 to 1), the factor at which the most the content declares, drawn at its zoom, fits the screen's room less the box's chrome. `fit` reads neither the box, its length nor the zoom, so there is no binding loop. `popoutRoom` is that room in the content's px.
- A bar popout opened from a widget under the open box, or within a connector gap of it along the bar, doesn't close first: the old content is grabbed as a still, held while the new content loads under it, and the box then glides to the new size. A widget farther away closes the popout and reopens it.

### Registry
- A claim registers once its popout `wants` to show and has a footprint: the rects it covers, in screen px, with fillets and backfill included, offset by where its window is. An edge popout waits until its window has an origin (`LayerOrigin.settled`; Decisions says why).
- A menu opened on hover ranks bar when it is a widget's popout (its `PopoutAnchor`, a `Button`'s `popout.menu` too), so a neighbour's popout replaces it. Opened by a click, a keybind or its edge it ranks `menu`. An engaged `EdgePopout` (opening, asked for again, hovered) ranks as its kind; once let go it drops back to `pinned`.
- A toast stack holds a resident claim (kind `toast`) ranked under every popout (`PopoutGeometry.rankOf`: -1), but over a dock (`rankAgainst`): the dock gives way to the toasts, since seeing the notification comes first. The stack's place, slots and slide edge are the engine's (`solve` with `content.rows`); its claim is its box's own footprint at rest, and none while no toast stays.

### Submenus
- Every popout host owns one `SubPopout`, one level deep. A `PopoutAnchor` in the host's content opens content in it beside the parent's box, level with what opened it; an anchor inside the submenu replaces it in place.
- It closes with the parent, and keeps the parent open while it is open (`PopoutWrapperBase.childOpen`).
- A submenu longer than the parent's side stretches the parent's box past its end. The stretch grows out first and the submenu slides out only once it has; closing mirrors it.
- It is a child request of its parent's answer, placed by `SubmenuPlace` (the parent's box at rest, without its submenu's stretch): on the side by room, left where the parent's box lies past 0.55 of the screen's room across and right otherwise, or the other side when its box runs past the room on the preferred one and fits on the other; along the parent's side like a bar popout along a pill; at the bar side it joins the stroke the parent grows from. The arrow beside an item with a submenu points the way it opened, room included. Its claim is where it comes to rest, not the glide there.
- The engine places a submenu of a submenu (`SubmenuPlace`): it continues its parent's side, switching only where its box has no room there, and reads its parent as a side-edge parent. No host opens one yet.

### The backing window
- While a surface is backed, one window per screen behind the chrome draws the shapes, so a surface blurring alone never frosts its neighbours' fills and joined surfaces match.
- A higher fill hides the lower stroke, so joined shapes need no cut, and their strokes meet without a seam at any scale. At a join's fillet tips the lower shape's copy leaves its stroke out where its source leaves it open (`HoledCopy`).
- Every exposed surface casts `BarStyle`'s shadow, spreading evenly, so it never slides onto a stroke the surface joins.
- A surface casts what it grows out of casts (`SurfaceContext.shadow`): its bar's look out of a bar, `BarStyle`'s out of the border, off a bare edge or detached, its parent's for a submenu.
- The shadows are grouped by look and each group casts one shadow cut by every shape, so it runs unbroken round joined surfaces and none falls on a surface joined to the one casting it. They stay under the blur threshold, so they aren't blurred.
- Over a fullscreen window the backing window rises to the Overlay layer so what shows there still blurs. Its fullscreen reads are the layer pass's (`LayerManager.hasFullscreen`), so a surface's handover to it and its move happen in one turn.
- Where the blur has no threshold (SwayFX frosts every pixel that isn't clear), the backing windows draw only the fills and a window beside each, in a namespace nothing blurs, casts the shadows.

### Menus
- A menu is hosted by its placement: `edge` (`DetachedEdgeMenu`, an `EdgePopout` over the windows), `strip` (`IntegratedEdgeMenu`, a strip along the whole edge whose zone is arranged before everything else's) or `free` (`FreeMenu`, a box on no edge in a full-screen window). `MenuHosting.hosts` names which are loaded.
- A free menu opened as a widget's popout is the edge host's: it slides out of that widget's bar edge, and closes with its widget and on reload.
- `BarWidgetHost` holds the one menu anchor, so the widgets' own anchors stand down (`opensOwnPopout`); a menu that is gone or disabled leaves the widget its own popout.
- A dragged free menu's session spot is kept in `$XDG_RUNTIME_DIR` through `StateManager`, never written to config.
- A popped-out edge menu is lifted into the free host and held as pinned. Closed = docked: the next open is on its edge, and nothing is kept across a reload.
- A menu's card size is the screen's overlay cards', so an overlay page's own sizing doesn't reach it; it is fitted and zoomed as on the overlay.
- Over the overlay an edge menu takes no focus grab of its own, which would clear the overlay's and close it; its windows are the overlay's grab partners.

## Invariants
- The content does not move to make its box fit. It sits at its anchor or its `position` and moves only to stay on the screen or on its island; a box that must reach a joined stroke, an island's end or a pill stroke it would just miss grows around it. Hosts place it at `contentOffset`, never centred or stretched.
- A wall end stands on the windows line; its fillet shrinks to the room left before the frame's corner, never below two border widths or the radius, if smaller (then it runs that much under the bar). Corners and every other fillet are whole, except a pill's fillets and far corners, which scale together to fit its depth (`BarLayout.fitRadii`).
- A `PillStretch` sets the pace of a pill stretch and publishes it to its bar (`BarContainer.setPublisher`); the bar draws what it reads, as read. The bar animates none of it, so a surface and the pill it stands on can't drift apart.
- Decisions (whether an end fillets, which pill it lands on) are made from where things rest, never from what's drawn. What moves with the surface:
  - Context across the slide grows first, then the surface slides; closing mirrors it.
  - Context along the slide follows the drawn far wall, never past where it rests, and nothing waits for it.
- A bar popout, or an edge menu opened from a widget, stays on its widget's pill (a floating bar's island): it is placed where the widget rests, whether it opened mid-glide or the widget moves while it is open, and drawn moved by the pill's own glide (`anchorShift`), the pill's stretch following it as drawn, with no glide of its own for it. A box joined at the screen's corner keeps that end in place while its far end and content glide with the widget; one pushed back from a limit keeps its place while the pill glides under it; and one that starts or stops doing either as its widget moves eases to its new place. On a bar without pills an open popout keeps the place it opened at.
- Over a fullscreen window an `EdgePopout` is detached and placed as if the screen's edges were bare. Its window stays on the Overlay layer, so its layer never changes.
- An open popout never moves, except one on a pill or island, which glides with it (one that starts or stops keeping its ends as its widget moves eases there, `StepCarry`), and an `EdgePopout`, the toast stack or a free menu whose screen gains or loses a fullscreen window or whose auto-hiding bars go out of place or back: it jumps, unanimated, to where it would open now, its window kept mapped (`JumpLatch`).
- A bar popout's content never maps small and grows a frame later: it maps once its payload is applied and its positioners are laid out. Row, Column and Grid lay out on polish, which an unmapped window never runs, and on a bottom or right bar the popup would also have to move, which the compositor didn't always follow.
- A popout never stays open over a higher one, whether it opens or its footprint changes while it shows (a resize, a switch in place, its window's real place arriving):
  - A claim closes only what its footprint overlaps; lower and equal ranks close, the newer wins, a higher rank refuses it. A popout's own submenu and parent never collide with it.
  - Residents (docks, pinned menus, a menu previewing from its editor) give way instead of closing, and return once nothing above them covers them. One coming back never evicts another of its rank, so two never take turns.
  - A host shows only once granted, so the pill it stands on draws back only after its box has slid away. The evicted start closing in the frame the new one starts opening.
- An open menu never moves to another screen. Asked for again while open it stays, and the screen is forgotten once it closes. One on its `screen` setting follows that setting when it changes; a drag stays clamped to its screen.
- An opening in a stroke spans only what's drawn over it: the box while it slides, and its fillets once it's out (until then they're behind the edge it slides from, where an opening would show as a dark gap at each corner).
- Every opening is published on whole pixels (`ChromeEngine.opening`: ceil start, floor end), so the thresholded mask cuts no pixel the wall covers less than half, and one is re-sent once per pixel, not every frame.
- A detached box sliding in over the bars is split in space, never in time: no frame has both fills or neither (the mechanism is `AttachedSurface.ownFillRect` and `BlurShape.fillClip`).
- A surface on a higher layer over another one (the attached launcher, an Overlay-layer edge popout over a dock) no longer hides one below it with its fill: the fills all live in the backing window, so what is in between shows through.

## Decisions
- A popout opened by hover that takes the keyboard (Todo, Calculator, Stopwatch), another surface's grab starting or a polkit prompt closing must leave an outside-click popout open, so it closes on its `FocusGrab`'s `dismissed`, a real click only, never its `cleared`. A click on a bar closes it too; on sway and niri the bar reports it on release, after the click's own action, so the launcher's button closes the launcher rather than closing and reopening it.
- The window never follows its content, a bar popout's included: a resize is a compositor round trip, and the outline visibly lagged behind it.
  - Along the bar it spans the whole bar. Across it keeps the most room the box has needed since it opened, or the room the content declares up front (the Calendar declares it for its editor).
  - The box animates to its new size and place; the content sits at its target size, hung from the box's start and bar side, and clipped to the box.
- An edge popout's claim waits for its window's origin because the estimate before it was far off (an edge menu's was ~1700 px out) and a claim made from it missed what it covered.
- An overlay opening closes the `bar` and `menu` claims on its screen, pinned or yielded ones too: they'd be latched under it. Their submenus close with them.
- A free menu has its own full-screen window on the Overlay layer (as edge popouts' are) that never resizes, its input mask the box alone (tiled, the gaps between its cards too) and only once the claim is granted. It follows the toasts' detached window and avoids the growth glitch of a layer window resizing while shown. Its `LayerSlot` is held and mapped from the start, drawing and taking nothing while closed, so opening it never maps it after the popouts on that layer (the −10 group).
- A free menu with its outside-click grab on holds the keyboard from the moment it opens, so the windows behind can't be typed in. Delaying the grab until the pointer first comes in was rejected: the menu takes the keyboard at once, or the setting is off (then, like a pinned one, it is `OnDemand` with no grab and the windows behind stay usable).
- One backing window under the chrome: a surface blurring on its own blurs what is drawn under it, other surfaces' fills included, up to blur size x 2^passes past its edge, so joined surfaces never matched. The chrome registers its shapes with `BlurManager` instead, and that window is the only one the compositor blurs, in one pass.
  - The overlay, the floating launcher and switcher and the other free-standing surfaces still blur themselves; notification toasts are backed.
  - The one exception is the integrated edge menu's framed box, which keeps its fill and stroke in the menu window in every mode.
- On SwayFX, which blurs every pixel that isn't clear (no `supports.blurThreshold`), shadows cast in a blurred window mean it would frost the whole halo, so they are cast from a window beside each backing window, in a namespace nothing blurs.

## Engines and patterns
Placement is an engine: `PlacementEngine` in `methods/placement/` (`SurfaceEnds`, `SurfaceBox`, `SurfaceContext`, `SurfaceSticky`, `SurfaceRest`, `SurfaceRects`, `EdgeAttach`, `SurfaceDrawn`, `EndOutcomes`, `FreeMenuPlace`, `SubmenuPlace`, `ToastMotion`, `EdgeBands`), its rows `tests/placement/Rows.js` and its golden `PlacementMatrix` in its `scripts/engines.json` entry. Its known gaps are in the facade's purpose comment (`qml/components/methods/placement/PlacementEngine.qml`). `solve` answers one surface at rest (an edge popout, edge menu, free menu, OSD, launcher or toast bare over a fullscreen window): the bar it follows, its ends, its `room`, and with `content` its box, outline, reach, window, footprint, a toast's slots and each one's footprint, a bar popout's growth, the edge it slides from and how far; `SurfaceRest`'s purpose comment holds the request and the result. Hosts read them through `EdgePlacement` only, never the engine's internals. The purpose comments of `SurfaceEnds`, `SurfaceBox`, `SurfaceContext` and `SurfaceSticky` state its rules. The menu's hosting rules are `methods/menu/MenuHosting`.

Chrome is an engine too: `ChromeEngine` in `methods/chrome/` (`SurfaceOutline`, `FrameOutline`, `PaintOrder`, `BackingRule`), its rows `tests/chrome/Rows.js` in its `scripts/engines.json` entry. Its extras and known gaps are in the facade's purpose comment (`qml/components/methods/chrome/ChromeEngine.qml`).

## Testing
Checks for fullscreen and layer changes: [testing.md](testing.md) › Popout and layering checks.
Today's placement is recorded in `tst_PlacementMatrix` (`tests/placement/PlacementMatrix.js`), re-recorded only through `fixtures.py golden PlacementMatrix --allow <file>`: its `ends` and `window` groups are `SurfaceContext.sides` over the frame inputs the test gathers as the hosts did before `EdgePlacement` sent `solve` one request, its `room`, `box`, `footprint` and `slideEdge` what `solve` answers for a 300 by 200 box at each anchor. `tst_PlacementInvariants` sweeps `solve` over every fixture, surface, edge and anchor (windows cover their boxes, a room is one whatever the content, a mirrored scene mirrors) and times it against `SweepBudget`; the one known miss, an end-anchored side box beside another program's bar, is named in it.
