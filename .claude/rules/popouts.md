---
paths:
  - "qml/components/hosts/popout/**"
  - "qml/components/methods/placement/**"
  - "qml/components/methods/chrome/**"
  - "tests/placement/**"
  - "tests/chrome/**"
  - "qml/components/hosts/chrome/**"
---

# Popout hosts (`qml/components/hosts/popout/`)

The pieces every popout is built from: bar popouts, edge popouts (OSDs, edge menus, launcher, dock), submenus. Docs: `docs/dev/popouts.md`.

- **Geometry has one source**: what each end meets, where the box goes, detachment and shadow come from `PlacementEngine`'s helpers in `methods/placement/` (`SurfaceEnds`, `SurfaceBox`, `SurfaceContext`, `EdgeAttach`, `SurfaceDrawn`), stroke openings from `ChromeEngine.opening`, gathered by `EdgePlacement`, drawn by `EdgeSurface` (`SubmenuHost` for submenus). While backed the backing window draws every stroke with its fill in `PaintOrder` and its copies cut the openings (`HoledCopy`); a host draws content only. A new end case is an `EndOutcomes` row, any other new case a `SurfaceEnds`, `SurfaceBox` or `SurfaceContext` (or `SurfaceRest`/`SurfaceRects`; a submenu's, `SubmenuPlace`) rule, each with a `tests/placement/Rows.js` row, never a rule in a host. A host keeps only its window and content.
- **Every popout holds a `PopoutClaim`** in `PopoutManager` with its footprint; never check other popouts yourself.
- **An open popout never moves**, except one on a pill or island, which glides with it (one that starts or stops keeping its ends as its widget moves eases there), and an `EdgePopout`, the toast stack or a free menu (`JumpLatch`) whose screen gains or loses a fullscreen window, or whose screen's auto-hiding bars go out of place or back: it jumps, unanimated, to where it would open now, its window kept mapped (`docs/dev/popouts.md` › Invariants).
- Shadows go through `OutsideShadow` (explicit padding), never a `MultiEffect` on the item's own layer.
- Layer order is `LayerStack.layers`; nothing draws over fullscreen or maps a Top window in response to it.
- Verify with `tests/placement/Rows.js` rows (`scripts/run_tests.sh PlacementEngine`) and one targeted screenshot, not a matrix of popouts.
- A host's box: the edge family's `Style.surfacePage` / `Style.frameStroke` / `Style.edgeFill`; never `fillPage`, `Qt.alpha` or an `Appearance` alpha (that's free-standing surfaces').
- Colours, text and icon sizes: `Style` roles and the style pieces (`docs/dev/ui.md`); never `Theme.`, a `fontSizeBy`, an opacity dim or `font.bold`. `check_style.py` fails a file that has them.
