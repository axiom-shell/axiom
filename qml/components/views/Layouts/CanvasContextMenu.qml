pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services.compositor
import qs.services.ui
import qs.components.methods
import qs.components.reusable

// The layouts editor canvas's right-click menu on its background (not a
// tile): Add module, Paste and Select all at the unit `at`, then by what's
// edited (`target.moduleHost.kind`): a menu's Screen edge, Placement and
// Opens at, the desktop's Monitor; the entry's settings, Fit view and Real
// size. Menu fields go through the menu editor (OverlayManager.menus), so
// each is one edit; Add module acts on the grid at `at`, and Paste is a
// signal the host answers with its clipboard.
// Placement and Opens at labels are the schema's keys, shown through
// I18n.tr: I18n.tr("Edge") I18n.tr("Strip") I18n.tr("Free") I18n.tr("Center")
// I18n.tr("Cursor") I18n.tr("Placed") I18n.tr("Top") I18n.tr("Bottom") I18n.tr("Left")
// I18n.tr("Right"); titles I18n.tr("Placement")
// I18n.tr("Screen edge") I18n.tr("Opens at")
StyledContextMenu {
  id: root

  // The drag layer holding the grid (its `editor`), what's edited
  // (EditTarget), the GridCanvas (for the view) and the unit right-clicked
  // ({ x, y })
  required property var dragLayer
  required property var target
  required property var gridCanvas
  property var at: null
  // Whether the host's clipboard holds something
  property bool canPaste: false

  signal pasteRequested

  readonly property var editor: root.dragLayer.editor
  readonly property string kind: root.target.moduleHost.kind

  // A menu field's choices as rows `<field>:<value>`, checked at `current`
  function _choices(field, values, labels, current) {
    return values.map(value => ({
          "id": field + ":" + value,
          "text": I18n.tr(labels[value]),
          "checked": current === value
        }));
  }

  function _menuFieldItems() {
    const menu = root.target.menu;
    const items = [];
    if (menu.placement !== "free")
      items.push({
        "id": "edge",
        "icon": "border_style",
        "text": I18n.tr("Screen edge"),
        "submenu": root._choices("edge", Object.keys(MenusConfig.edgeLabels), MenusConfig.edgeLabels, menu.edge)
      });
    items.push({
      "id": "placement",
      "icon": "view_quilt",
      "text": I18n.tr("Placement"),
      "submenu": root._choices("placement", Object.keys(MenusConfig.placementLabels), MenusConfig.placementLabels, menu.placement)
    });
    if (root.target.free)
      items.push({
        "id": "anchor",
        "icon": "my_location",
        "text": I18n.tr("Opens at"),
        "submenu": root._choices("anchor", Object.keys(MenusConfig.freeAnchorLabels).filter(value => value !== "cursor" || CompositorManager.supports.cursorPos === true), MenusConfig.freeAnchorLabels, menu.freeAnchor?.at)
      });
    return items;
  }

  function _items() {
    const items = [];
    if (root.target.editable) {
      const rows = LibraryOrder.menuItems(LibraryOrder.sections(OverlayConfig.modulesFor(root.editor.host), OverlayConfig.libraryGroups, EditsManager.libraryLabelOf, EditsManager.libraryGrouped), "add:", EditsManager.libraryLabelOf, EditsManager.libraryHeadingOf);
      if (rows.length > 0)
        items.push({
          "id": "add",
          "icon": "add",
          "text": I18n.tr("Add module"),
          "submenu": rows
        });
    }
    items.push({
      "id": "paste",
      "icon": "content_paste",
      "text": I18n.tr("Paste"),
      "shortcut": I18n.tr("Ctrl+V"),
      "enabled": root.canPaste
    }, {
      "id": "selectAll",
      "icon": "select_all",
      "text": I18n.tr("Select all"),
      "shortcut": I18n.tr("Ctrl+A")
    });
    if (root.kind === "menu")
      items.push(...root._menuFieldItems());
    if (root.kind === "desktop")
      items.push({
        "id": "monitor",
        "icon": "monitor",
        "text": I18n.tr("Monitor"),
        "submenu": DesktopManager.targets.map(entry => ({
              "id": "monitor:" + entry.key,
              "text": entry.label,
              "checked": DesktopManager.selectedTarget === entry.key
            }))
      });
    if (root.target.settingsHint === "")
      items.push({
        "id": "settings",
        "icon": "settings",
        "text": root.target.settingsTitle
      });
    items.push({
      "separator": true
    }, {
      "id": "fit",
      "icon": "fit_screen",
      "text": I18n.tr("Fit view"),
      "shortcut": I18n.tr("Ctrl+0")
    }, {
      "id": "realSize",
      "icon": "fullscreen",
      "text": I18n.tr("Real size"),
      "shortcut": I18n.tr("Ctrl+1"),
      "enabled": !!root.gridCanvas.realGrid
    });
    return items;
  }

  items: root._items()

  onTriggered: id => {
    const editor = root.editor;
    if (id.startsWith("add:")) {
      const type = id.slice(4);
      const size = editor.defaultSize(type);
      editor.addModule(type, {
        "x": root.at.x - Math.floor((size[0] - 1) / 2),
        "y": root.at.y - Math.floor((size[1] - 1) / 2),
        "w": size[0],
        "h": size[1]
      });
    } else if (id === "paste") {
      root.pasteRequested();
    } else if (id === "selectAll") {
      editor.selectAll();
    } else if (id.startsWith("edge:")) {
      OverlayManager.menus.updateMenuField("edge", id.slice(5));
    } else if (id.startsWith("placement:")) {
      OverlayManager.menus.updateMenuField("placement", id.slice(10));
    } else if (id.startsWith("anchor:")) {
      OverlayManager.menus.updateMenuField("freeAnchor.at", id.slice(7));
    } else if (id.startsWith("monitor:")) {
      DesktopManager.selectTarget(id.slice(8));
    } else if (id === "settings") {
      OverlayManager.layoutsPage.openInspector("target");
    } else if (id === "fit") {
      root.gridCanvas.fitView();
    } else if (id === "realSize") {
      root.gridCanvas.showRealSize();
    }
  }
}
