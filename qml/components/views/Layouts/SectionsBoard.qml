pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.ui
import qs.components.methods
import qs.components.methods.bar
import qs.components.reusable
import qs.components.views.base

// Bar editor: the selected bar's three sections, each a lane of draggable
// widget chips that wrap (SectionLane), one row under another whatever
// the bar's edge, in the well of a WorkArea, embedded and headerless: the
// detail's header holds its help (`help`), undo and redo and the drop order
// badges' switch (`showDropOrder`; Save and Discard are the detail's); a
// chip's click or its menu's Edit asks for its settings
// (`settingsRequested`), and `chipRect` says where its chip is; under it, as
// its status line, how the running bar fits on each screen it's on, the
// widgets it has no room for as buttons selecting them, with Raise priority /
// Set max length for a selected one (all BarFitStatus's). While a chip is
// carried, a TrashTarget shows over them, above the first section. A chip's
// right click opens its menu; while the board has focus (a chip clicked) it
// takes Delete, Ctrl+D, Alt+arrows, Escape and Ctrl+Z / Ctrl+Shift+Z / Ctrl+Y.
FocusScope {
  id: root

  required property var dragLayer
  // The help, for the detail's header
  readonly property alias help: area.help

  property string _pendingZone: ""
  // Each chip shows its place in the order a crowded bar drops widgets in
  property bool showDropOrder: false

  // A chip's settings asked for (its click, its menu's Edit)
  signal settingsRequested(string zone, int index)

  // Chip `index` of section `zone`, as a rect in the board. Every coordinate
  // is a tracked property (not mapToItem), so what sits beside it follows the
  // chip as it lands, wraps or the rows above the lanes grow
  function chipRect(zone, index) {
    const lane = laneRepeater.count > 0 ? laneRepeater.itemAt(root.dragLayer.zones.findIndex(z => z.key === zone)) as SectionLane : null;
    if (!lane)
      return Qt.rect(0, 0, 0, 0);
    const r = lane.chipRect(index);
    let x = 0;
    let y = 0;
    for (let item = lane as Item; item && item !== root; item = item.parent) {
      x += item.x;
      y += item.y;
    }
    return Qt.rect(x + r.x, y + r.y, r.width, r.height);
  }

  // Per section (BarsConfig.sectionNames), each widget's drop order
  // (BarEngine.dropOrder): a widget hidden in config or a spacer never
  // drops
  readonly property var dropOrders: {
    if (!root.showDropOrder)
      return ({});
    const widgets = BarManager.selectedBar()?.widgets ?? {};
    const names = BarsConfig.sectionNames;
    const orders = BarEngine.dropOrder({
      "sections": names.map(zone => (widgets[zone] ?? []).map(w => w.visible === false || w.type === "Spacer" ? null : BarManager.priorityOf(w)))
    }).orders;
    return names.reduce((out, zone, s) => {
      out[zone] = orders[s];
      return out;
    }, {});
  }

  // The work area's chrome and the lanes in its well
  implicitHeight: area.implicitHeight + lanes.implicitHeight + Widget.padding * 2

  // The bar editor's keys, while the board has focus
  Keys.onPressed: event => {
    const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
    const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
    const alt = (event.modifiers & Qt.AltModifier) !== 0;
    const sel = BarManager.selectedWidget;
    const has = BarManager.selectedWidgetConfig() !== null;
    if (ctrl && ((event.key === Qt.Key_Z && shift) || event.key === Qt.Key_Y))
      BarManager.history.redo();
    else if (ctrl && event.key === Qt.Key_Z)
      BarManager.history.undo();
    else if (has && ctrl && event.key === Qt.Key_D)
      BarManager.duplicateWidget(sel.zone, sel.index);
    else if (has && !ctrl && event.key === Qt.Key_Delete)
      BarManager.removeWidget(sel.zone, sel.index);
    else if (has && alt && (event.key === Qt.Key_Left || event.key === Qt.Key_Up))
      BarManager.stepWidget(-1);
    else if (has && alt && (event.key === Qt.Key_Right || event.key === Qt.Key_Down))
      BarManager.stepWidget(1);
    else if (has && event.key === Qt.Key_Escape)
      BarManager.clearSelection();
    else
      return;
    event.accepted = true;
  }

  TypePickerPopup {
    id: addPopup
    types: LibraryOrder.sorted(BarsConfig.libraryWidgetTypes, type => I18n.tr(type.label))
    parent: root
    placeholderText: I18n.tr("Search widgets")
    onTypeSelected: type => BarManager.addWidget(root._pendingZone, type)
  }

  // A chip's menu: for the selected widget (a right click selects it)
  StyledContextMenu {
    id: chipMenu
    parent: root
    onTriggered: id => root._menuAction(id)
  }

  function _openMenu(zone, index, chip, x, y) {
    BarManager.selectWidget(zone, index);
    root.forceActiveFocus();
    const widget = BarManager.selectedWidgetConfig();
    const length = BarManager.selectedBar()?.widgets?.[zone]?.length ?? 0;
    const others = (BarManager.localConfig ?? []).map((bar, i) => ({
          "id": "copy:" + i,
          "text": BarManager.barLabel(i)
        })).filter((item, i) => i !== BarManager.selectedBarIndex);
    chipMenu.items = [
      {
        "id": "edit",
        "text": I18n.tr("Edit"),
        "icon": "edit"
      },
      {
        "id": "visible",
        "text": widget?.visible === false ? I18n.tr("Show on the bar") : I18n.tr("Hide on the bar"),
        "icon": widget?.visible === false ? "visibility" : "visibility_off"
      },
      {
        "id": "duplicate",
        "text": I18n.tr("Duplicate"),
        "icon": "content_copy",
        "shortcut": I18n.tr("Ctrl+D")
      },
      {
        "id": "remove",
        "text": I18n.tr("Remove"),
        "icon": "delete",
        "shortcut": I18n.tr("Del")
      },
      {
        "separator": true
      }
    ].concat(root.dragLayer.zones.map(z => ({
          "id": "zone:" + z.key,
          "text": I18n.tr("Move to {0}", z.label),
          "icon": "arrow_forward",
          "enabled": z.key !== zone
        }))).concat([
      {
        "id": "start",
        "text": I18n.tr("Move to the start"),
        "icon": "first_page",
        "enabled": index > 0
      },
      {
        "id": "end",
        "text": I18n.tr("Move to the end"),
        "icon": "last_page",
        "enabled": index < length - 1
      },
      {
        "separator": true
      },
      {
        "id": "spacerBefore",
        "text": I18n.tr("Add a spacer before"),
        "icon": "space_bar"
      },
      {
        "id": "spacerAfter",
        "text": I18n.tr("Add a spacer after"),
        "icon": "space_bar"
      },
      {
        "id": "copy",
        "text": I18n.tr("Copy to bar"),
        "icon": "move_group",
        "enabled": others.length > 0,
        "submenu": others
      }
    ]);
    chipMenu.openAt(chip, x, y);
  }

  function _menuAction(id) {
    const sel = BarManager.selectedWidget;
    const widget = BarManager.selectedWidgetConfig();
    if (!widget)
      return;
    if (id === "visible")
      BarManager.setWidgetVisible(sel.zone, sel.index, widget.visible === false);
    else if (id === "duplicate")
      BarManager.duplicateWidget(sel.zone, sel.index);
    else if (id === "remove")
      BarManager.removeWidget(sel.zone, sel.index);
    else if (id.startsWith("zone:"))
      BarManager.moveWidgetTo(id.slice(5), true);
    else if (id === "start" || id === "end")
      BarManager.moveWidgetTo(sel.zone, id === "end");
    else if (id === "spacerBefore" || id === "spacerAfter")
      BarManager.addWidget(sel.zone, "Spacer", sel.index + (id === "spacerAfter" ? 1 : 0));
    else if (id.startsWith("copy:"))
      BarManager.copyWidgetToBar(Number(id.slice(5)));
    else if (id === "edit")
      root.settingsRequested(sel.zone, sel.index);
  }

  WorkArea {
    id: area
    anchors.fill: parent
    embedded: true
    showActions: false
    // Its first sentence is the status line's hint while nothing is selected
    help: I18n.tr("Drag widgets to arrange them, across sections too. Click one to edit it, right-click it for more: the bar outlines it. Keys: Delete, Ctrl+D, Alt+arrows to move it, Escape, Ctrl+Z to undo. Changes show on the bar as you make them; Save keeps them.")
    hintWhenIdle: I18n.tr("Drag widgets to arrange them, across sections too.")
    idle: BarManager.selectedWidgetConfig() === null
    // A fixed room, so the lanes never move: the hint line as laid out (whole pixels), then one row of fit buttons; a further row is cut here and shown whole in the widget column
    statusLines: 2
    statusRoom: Math.ceil(captionMetrics.lineSpacing) + Widget.spacing / 2 + Widget.height

    FontMetrics {
      id: captionMetrics
      font.family: Appearance.fontFamily
      font.pixelSize: Style.typeCaption
    }

    // How the bar fits, the board's status line
    status: BarFitStatus {
      id: fitStatus
      Layout.fillWidth: true
      dragLayer: root.dragLayer
      returnKeys: () => root.forceActiveFocus()
    }

    // The sections, one row under another, in the well
    ColumnLayout {
      id: lanes
      anchors.fill: parent
      anchors.margins: Widget.padding
      spacing: Widget.spacing

      Repeater {
        id: laneRepeater
        model: root.dragLayer.zones

        delegate: SectionLane {
          id: lane
          required property var modelData

          Layout.fillWidth: true
          dragLayer: root.dragLayer
          reports: fitStatus.reports
          zone: lane.modelData.key
          title: lane.modelData.label
          dropOrders: root.dropOrders[lane.modelData.key] ?? []
          fit: fitStatus.turnedOff ? null : fitStatus.narrowest?.sections?.[lane.modelData.key] ?? null
          fitScreen: fitStatus.narrowest?.screen ?? ""
          onAddRequested: anchor => {
            root._pendingZone = lane.modelData.key;
            addPopup.openAt(anchor);
          }
          onChipClicked: index => {
            root.forceActiveFocus();
            root.settingsRequested(lane.modelData.key, index);
          }
          onMenuRequested: (index, chip, x, y) => root._openMenu(lane.modelData.key, index, chip, x, y)
        }
      }

      Item {
        Layout.fillHeight: true
      }
    }
  }

  // Over the header and the fit line (not needed mid-drag), centred
  // between the board's title and the first section (placed as a drag
  // starts, when the layout has settled)
  TrashTarget {
    id: trash
    x: (parent.width - width) / 2
    y: trash.active ? Math.max(0, (lanes.mapToItem(root, 0, 0).y - height) / 2) : 0
    dragLayer: root.dragLayer
    active: root.dragLayer.dragging?.kind === "move"
  }
}
