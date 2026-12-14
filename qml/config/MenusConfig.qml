pragma Singleton
import QtQuick
import qs.services.core
import qs.components.methods
import qs.components.methods.menu

// Menus: menus of overlay modules, on a screen edge, in a strip beside the
// windows or in a window of their own. While the menu editor has unsaved
// edits, the running menus show those (ConfigManager.live). Named with a
// Config suffix so the shell entry can be `Menus`.
QtObject {
  id: root

  // Menus.items: [Menu], each { id, name, enabled, screen, edge,
  // placement, …, layout: { grid, sizing, moduleBorders, modules }, open,
  // close }
  readonly property var menus: ConfigManager.live.Menus.items
  readonly property var enabledMenus: root.menus.filter(menu => menu.enabled && menu.id)
  // A menu's own fields in groups (`x-group`), for the menu editor
  readonly property var fieldGroups: SchemaLayout.objectGroups(ConfigManager.configSchema.definitions.Menu, ["layout.modules"])

  // A menu with no edge of its own (`placement` free): opened as a bar
  // widget's popout it slides out of that widget's bar edge (the edge
  // host, surfaces/menu/DetachedEdgeMenu), else it opens in a window of
  // its own (surfaces/menu/FreeMenu) at its `freeAnchor` (or a Button's
  // widget), or beside another menu from a Submenu module there
  // (content/Submenu/MenuSubmenu)
  function isFree(menu) {
    return menu?.placement === "free";
  }

  function menuById(id) {
    return root.menus.find(menu => menu.id === id) ?? null;
  }

  // Each placement's label (the schema's `x-enumLabels`: English, shown
  // through I18n.tr), for the menu pickers
  readonly property var placementLabels: ConfigManager.configSchema.definitions.Menu.properties.placement["x-enumLabels"]

  // The menu a bar widget opens as its popout (its `popout.menu`, with
  // `popout.enabled` on), else "": it opens its own popout, if any. A menu
  // that's gone or disabled leaves it its own. Widgets without the fields
  // (Separator, the tray) have none; a Button has no popout of its own.
  // A free menu slides out at the widget, any other opens where it is
  // placed (MenuHosts)
  function popoutMenuOf(properties) {
    const id = properties?.popout?.enabled ? (properties.popout.menu ?? "") : "";
    return id !== "" && root.enabledMenus.some(menu => menu.id === id) ? id : "";
  }

  // The ids of the menus a bar widget entry opens, as configured (gone or
  // disabled alike): its menu popout, then a Button's click menu
  function menusOpenedBy(widget) {
    const props = widget?.properties;
    const ids = [props?.popout?.enabled ? (props.popout.menu ?? "") : ""];
    if (widget?.type === "Button" && props?.action === "menu")
      ids.push(props.menu ?? "");
    return ids.filter((id, i) => id !== "" && ids.indexOf(id) === i);
  }

  // A bar widget with a popout of its own opens it: on, and no menu
  // opened in its place
  function opensOwnPopout(properties) {
    return !!properties?.popout?.enabled && root.popoutMenuOf(properties) === "";
  }

  // The first enabled menu holding a module of `type`, else null
  function menuWithModule(type) {
    return root.enabledMenus.find(menu => menu.layout.modules.some(module => module.type === type)) ?? null;
  }

  // The menu's screen: the one its ScreenTarget names, else the primary
  // monitor
  function screenFor(menu) {
    return General.screensFor(menu.screen)[0] ?? null;
  }

  // The menu's edge as a ScreenEdge
  function edgeOf(menu) {
    return ScreenEdge.fromConfig(menu.edge);
  }

  // A free menu's `freeAnchor` `{ at, x, y }` with its point's `x`, `y` as
  // fractions of the screen (0-1: the config's %, read once)
  function freeAnchorOf(menu) {
    return {
      "at": menu.freeAnchor.at,
      "x": menu.freeAnchor.x / 100,
      "y": menu.freeAnchor.y / 100
    };
  }

  // Whether an edge menu can pop out (`popOutButton`, an `edge` menu's
  // alone: never a strip, and a free menu is out already): its button
  // lifts it into the free host, at its box (MenuManager.popOut)
  function canPopOut(menu) {
    return menu?.placement === "edge" && !!menu.popOutButton;
  }

  // Whether a menu is drawn as tiles (`background: none` on an edge or
  // free menu, MenuTiles.tiled): no box of its own, its cards each a tile
  // with its own shadow and blur
  function tiledOf(menu) {
    return MenuTiles.tiled(menu);
  }

  // Whether a menu is held off its edge: an edge menu's `detached`, or
  // tiled (MenuTiles.detached). Every read of a menu's detached state goes
  // through here
  function detachedOf(menu) {
    return MenuTiles.detached(menu);
  }

  // The menu's box colours. Auto ('') is the theme's surface and the
  // frame's outline (D-56)
  function colorsOf(menu) {
    return {
      "fill": menu.backgroundColor ? Style.resolve(menu.backgroundColor) : Style.surfacePage,
      "stroke": menu.borderColor ? Style.resolve(menu.borderColor) : Style.frameStroke
    };
  }

  // An integrated menu's frame's inset from its strip's edges (0 without
  // one): the screen margin reaches its stroke's inner edge, as the screen
  // border's does, so the two strokes line up
  function frameInsetOf(menu) {
    return menu.frame ? Math.max(0, Appearance.screenMargin - Appearance.borderWidth) : 0;
  }

  // From an integrated menu's strip's edges to its padding: the frame and
  // its stroke
  function outerPadOf(menu) {
    return root.frameInsetOf(menu) + (menu.frame ? Appearance.borderWidth : 0);
  }

  // An integrated menu's strip's depth across its edge on `screen`, from
  // config alone: its modules' grid at its card size, the padding and frame
  // on both sides and the inner stroke, ceiled once. It is what the strip
  // reserves, where its loaded body's own size would follow a growing module
  function stripDepthOf(menu, screen) {
    const layout = root.layoutOf(menu, screen);
    const vertical = menu.edge === "left" || menu.edge === "right";
    return Math.ceil(root.gridLengthOf(menu, !vertical, layout.unit, layout.gap) + (root.outerPadOf(menu) + PopoutsConfig.padding) * 2 + root.innerStroke);
  }

  // An integrated strip's own inner stroke: with the screen border off
  // (with it on, the border's strip inside it draws it)
  readonly property int innerStroke: Appearance.screenBorder ? 0 : Appearance.borderWidth

  // A menu's grid on `screen` (a submenu's is on the screen of the menu it
  // opens from; none: the menu's own): { unit, zoom, gap, fit }.
  //   unit  its card size (px): the card size on its screen (OverlayConfig.
  //         cardUnitOn, the Card size setting's, not the overlay's) at its
  //         own Card size (layout.sizing), a double grid's (fineGrid) units
  //         split in two each way
  //   zoom  what its modules are drawn at: its Content size, so it scales
  //         their text and controls with its cards, while the screen only
  //         changes how big the cards are
  //   gap   the px between its cards, drawn at the zoom as the overlay's
  //         pages are
  //   fit   the factor, at most 1, both were shrunk by so its modules'
  //         depth across its edge (a submenu's width) fits its screen less
  //         its padding (GridPlacement.fitFactor), as a screen layout's
  //         cards shrink to fit its screen. Along its edge it scrolls or is
  //         fitted instead (MenuBody)
  function layoutOf(menu, screen) {
    screen = screen ?? root.screenFor(menu);
    const factors = Sizing.factors(menu.layout.sizing);
    const card = OverlayConfig.cardUnitFor(screen) * factors.card;
    const fine = menu.layout.grid.fine;
    let fit = 1;
    if (screen) {
      const wide = root.isFree(menu) || menu.edge === "left" || menu.edge === "right";
      const bounds = GridPlacement.bounds(menu.layout.modules);
      fit = GridPlacement.fitFactor(wide ? bounds.cols : bounds.rows, card, GridPlacement.zoomOf(factors.content), fine, (wide ? screen.width : screen.height) - PopoutsConfig.padding * 2);
    }
    const zoom = GridPlacement.zoomOf(factors.content * fit);
    const gap = GridPlacement.gapOf(zoom);
    return {
      "unit": GridPlacement.gridUnitOf(card * fit, fine, gap),
      "zoom": zoom,
      "gap": gap,
      "fit": fit
    };
  }

  // The menu's modules' grid along its edge, unstretched, at card size
  // `unit`, `gap` px between cards
  function gridLengthOf(menu, vertical, unit, gap) {
    const sizes = GridPlacement.trackSizes(GridPlacement.bounds(menu.layout.modules), unit, null, gap);
    return vertical ? sizes.height : sizes.width;
  }
}
