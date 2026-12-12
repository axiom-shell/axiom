pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services.core
import qs.services.ui
import qs.components.methods
import qs.components.surfaces.wallpaper.design

// The layouts editor on a menu (OverlayManager.menus' selected menu):
// its modules against its screen, where the menu really sits on it, with
// the band along its edge and, on request, the other menus. The nudge
// fields step the menu's offset a cell at a time within
// GridPlacement.offsetRange; the grid stepper moves the lattice up to half a
// cell either way.
EditTarget {
  id: root

  readonly property var menu: OverlayManager.menus.selectedMenu()
  // A free menu has no edge: just its grid
  readonly property bool free: MenusConfig.isFree(root.menu)
  // A free menu that opens where placed (its cells, MenuEditor._keepCells)
  readonly property bool opensPlaced: root.free && root.menu?.freeAnchor?.at === "placed"
  // A free menu opened from a Submenu module: shown beside that menu (MenuEditor.canPreview)
  readonly property bool besideParent: root.free && OverlayManager.menus.submenuParentOf(root.menu?.id ?? "") !== null
  readonly property bool vertical: root.menu?.edge === "left" || root.menu?.edge === "right"
  readonly property var screen: root.menu ? MenusConfig.screenFor(root.menu) : null
  // Where the menu's modules sit on its screen (OverlayManager.menus.placementOf)
  readonly property var place: root.menu ? OverlayManager.menus.placementOf(root.menu) : null
  // Longer than its room on the edge: no cell on its lattice
  // (GridPlacement.menuCell), so it starts at the room's start and scrolls
  readonly property bool tooLong: root.place !== null && !GridPlacement.menuFillsEdge(root.menu) && root.place.cell === null
  // Whether it has a place on its lattice (not taking its whole edge or
  // longer than it), the offsets that keep it there, and its offset among
  // them (a config's can be past them, kept on the lattice)
  readonly property bool onLattice: root.place !== null && root.place.cell !== null
  readonly property var offsetRange: root.onLattice ? GridPlacement.offsetRange(root.place.lattice, root.place.units) : null
  readonly property int offset: root.onLattice ? GridPlacement.offsetFor(root.place.lattice, root.place.cell, root.place.units) : 0

  editor: OverlayManager.menus.layout
  sizing: root.menu?.layout.sizing ?? null
  // As MenuBody hosts its modules
  moduleHost: ({
      "kind": "menu",
      "id": root.menu?.id ?? "",
      "bare": !(root.menu?.layout.moduleBorders ?? false),
      "submenu": false
    })
  // Across its edge (MenusConfig.layoutOf)
  sizingFit: root.menu && root.screen ? ({
      "screen": root.screen.name,
      "scale": MenusConfig.layoutOf(root.menu, root.screen).fit,
      "capped": false,
      "card": null
    }) : null
  modules: root.menu ? root.menu.layout.modules : null
  icon: root.free ? "menu_open" : root.menu ? Utils.edgeArrow(root.menu.edge) : "side_navigation"
  emptyText: I18n.tr("No menus yet: add one with the + beside Menus.")
  edge: root.menu && !root.free ? root.menu.edge : ""
  // A menu's screen as it was when the history began (an edge menu's
  // offset then included; a free menu's at the Opens at it began with,
  // without integrated menus' zones), moved as edits shift the grid, so the
  // modules hold still as the menu grows or its Opens at changes
  fitBox: {
    const start = root.editor.startBounds;
    const screen = !root.menu ? null : root.free ? OverlayManager.menus.freeScreenBoxOf(root.menu, start, false, root.editor.startExtra?.anchor ?? null) : OverlayManager.menus.screenBoxOf(root.menu, start, root.editor.startExtra?.offset ?? null);
    return GridPlacement.shiftedBox(screen ?? GridPlacement.flooredBox(start), root.editor.viewShift);
  }
  // Where the grid really shows: its card, gap and content zoom on its screen
  realGrid: {
    if (!root.menu)
      return null;
    const layout = MenusConfig.layoutOf(root.menu, root.screen);
    return {
      "unit": layout.unit,
      "gap": layout.gap,
      "zoom": layout.zoom
    };
  }
  // A menu's own box, in units: an edge or strip menu's is the real one's on its
  // screen (GridPlacement.menuOnScreen), along its whole edge when it takes it;
  // a free menu's runs round its modules with the real one's padding; none while tiled
  box: {
    if (!root.menu || MenusConfig.tiledOf(root.menu))
      return null;
    const step = GridPlacement.stepOf(root.realGrid.unit, root.realGrid.gap);
    if (root.place && root.screenBox) {
      const real = GridPlacement.menuOnScreen(root.menu, root.place, root.realGrid.unit, root.realGrid.gap).rect;
      return {
        "x": root.screenBox.x + real.x / step,
        "y": root.screenBox.y + real.y / step,
        "w": real.width / step,
        "h": real.height / step
      };
    }
    const bounds = GridPlacement.bounds(root.menu.layout.modules);
    const pad = MenuManager.frameOf(root.menu).after / step;
    return {
      "x": -pad,
      "y": -pad,
      "w": bounds.cols + pad * 2,
      "h": bounds.rows + pad * 2
    };
  }
  boxColor: Style.surfacePage
  screenBox: root.editor.screenBox
  // A free menu's "Opens here": its box where the real one opens round its
  // modules as they are (integrated menus' zones counted), with no label,
  // put on the screen as drawn (backdropBox).
  // None for an edge menu: its dashed screen edge (screenBox) is where it opens
  outlines: {
    if (!root.free)
      return [];
    const bounds = GridPlacement.bounds(root.menu?.layout.modules);
    const live = root.menu ? OverlayManager.menus.freeScreenBoxOf(root.menu, bounds, true) : null;
    const inner = root.box ?? {
      "x": 0,
      "y": 0,
      "w": bounds.cols,
      "h": bounds.rows
    };
    const hidden = !live || !root.screen || root.besideParent || root.menu.freeAnchor?.at === "cursor";
    return [
      {
        "key": "opens",
        "label": "",
        // The menu's box as it sits on its live screen, put at the same spot on the held one
        "box": hidden ? null : GridPlacement.shiftedBox(inner, {
          "x": live.x - root.backdropBox.x,
          "y": live.y - root.backdropBox.y
        })
      }
    ];
  }
  // The wallpaper, the bars (its own edge's band too) and the other menus hold
  // where the history began (fitBox), free or edge, except a free menu that
  // opens where placed: its follow its cells (the screen where they open it
  // round its modules as they are); an edge menu's follow the
  // real menu across its edge (its live screenBox: GridPlacement.withAcross),
  // and its dashed screen edge and the tint past it (screenBox) follow it both ways
  backdropBox: !root.menu ? null : root.free ? (!root.screen ? null : root.opensPlaced ? OverlayManager.menus.freeScreenBoxOf(root.menu, GridPlacement.bounds(root.menu.layout.modules), false) : root.fitBox) : root.editor.screenBox ? GridPlacement.withAcross(root.fitBox, root.edge, root.editor.screenBox) : null
  backdrop: Component {
    ScreenBackground {
      anchors.fill: parent
      wallpaper: root.screen ? ThemeManager.wallpaperFor(root.screen.name) : ""
    }
  }
  screenSize: root.screen ? ({
      "width": root.screen.width,
      "height": root.screen.height
    }) : null
  // What the bars and border keep clear on its screen
  barInsets: ScreenEdgeManager.barInsetsOn(root.screen)
  reservedDepth: root.place ? GridPlacement.menuReservedDepth(root.place) : 0
  reservedLabel: root.place?.frame.reserves ? I18n.tr("Reserved while open") : I18n.tr("Bars and border")
  // The other enabled menus on its screen, in screen px
  ghosts: root.menu && OverlayManager.menus.showingOthers ? OverlayManager.menus.othersOn(OverlayManager.menus.selectedMenuIndex) : []
  fitText: {
    if (!root.menu)
      return "";
    if (root.free)
      return I18n.tr("No edge: it opens at its widget or anchor, or beside a menu from its Submenu module");
    if (GridPlacement.menuFillsEdge(root.menu))
      return I18n.tr("Takes its whole edge");
    if (root.tooLong)
      return I18n.tr("Longer than its edge: it scrolls");
    return root.place ? I18n.tr("{0} px along its edge", Math.round(root.place.length)) : "";
  }
  fitWarning: root.tooLong && !root.free
  nudgeText: {
    const range = root.offsetRange;
    if (!range)
      return "";
    const units = Math.abs(root.offset);
    if (root.offset === 0)
      return I18n.tr("Centred");
    if (root.offset === range.min)
      return root.vertical ? I18n.tr("At the top") : I18n.tr("At the left end");
    if (root.offset === range.max)
      return root.vertical ? I18n.tr("At the bottom") : I18n.tr("At the right end");
    if (root.vertical)
      return root.offset < 0 ? I18n.tr("{0} up from the centre", units) : I18n.tr("{0} down from the centre", units);
    return root.offset < 0 ? I18n.tr("{0} left of the centre", units) : I18n.tr("{0} right of the centre", units);
  }
  nudgeVertical: root.vertical
  canNudgeBack: root.onLattice && root.offset > root.offsetRange.min
  canNudgeForward: root.onLattice && root.offset < root.offsetRange.max
  canCentre: root.offset !== 0
  nudge: step => OverlayManager.menus.nudgeSelected(step)
  centre: () => OverlayManager.menus.centreSelected()
  gridOffset: root.menu ? root.menu.gridOffset : 0
  gridOffsetLimit: OverlayManager.menus.gridOffsetLimit(root.menu)
  setGridOffset: px => OverlayManager.menus.setGridOffset(px)
  // The lattice's cells along the edge, in units from the grid's origin
  latticeSpan: root.onLattice ? ({
      "from": root.place.lattice.first - root.place.cell,
      "to": root.place.lattice.last - root.place.cell
    }) : null
  editable: root.menu !== null
  canPreview: root.menu !== null
  previewHint: OverlayManager.menus.canPreview(root.menu) ? "" : I18n.tr("Enable the menu to show it.")
  settingsTitle: I18n.tr("Menu settings")
  previewTooltip: root.besideParent ? I18n.tr("Show on screen: holds it open beside the menu it opens from while you edit it, showing unsaved changes.") : root.free ? I18n.tr("Show on screen: holds it open where a keybind opens it while you edit it, showing unsaved changes.") : I18n.tr("Show on screen: holds the menu open on its screen while you edit it, showing unsaved changes.")
  previewing: !!root.menu && OverlayManager.menus.previewing !== "" && OverlayManager.menus.previewing === root.menu.id

  function togglePreviewing() {
    OverlayManager.menus.togglePreviewing();
  }
}
