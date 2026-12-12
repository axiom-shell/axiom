pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services.ui
import qs.components.reusable

// One bar section on the bar editor's board: its title and buttons, then
// its widgets in bar order as chips that wrap (a Flow): a row across the
// board, never scrolling. Chips are dragged within it, to another lane, or dropped on
// it from the library; a line shows where the carried one would land.
// Hovering a chip outlines its widget on the running bars; a chip whose
// widget the pointer is over on a running bar looks hovered. Its header's
// meter shows how much of the section's room its widgets want on the
// narrowest screen.
Surface {
  id: root

  required property var dragLayer
  // The section's key in the bar's `widgets`
  required property string zone
  required property string title
  // The selected bar's running copies (BarManager.liveReports)
  required property var reports
  // Each widget's drop order (BarEngine.dropOrder), or [] for no badges
  property var dropOrders: []
  // How the section fits on the narrowest screen ({used, room}, the
  // running bar's report), or null for no meter; and that screen's name
  property var fit: null
  property string fitScreen: ""
  readonly property bool overfull: root.fit !== null && root.fit.used > root.fit.room

  readonly property var widgets: BarManager.selectedBar()?.widgets?.[root.zone] ?? []
  readonly property bool hovering: root.dragLayer.hoverZone === root.zone
  readonly property real chipHeight: Style.chipRowHeight
  // The lane's buttons and its meter: one height
  readonly property real toolSize: Widget.compactHeight
  // The widgets a running copy hides for want of room
  readonly property var crowded: [].concat(...root.reports.map(report => report.hidden[root.zone] ?? []))

  // Where the carried chip would land: before the chip at the drop index,
  // or after the last
  readonly property var landing: {
    const at = root.dragLayer.hoverIndex;
    const chip = at >= 0 && at < repeater.count ? repeater.itemAt(at) : null;
    const last = repeater.count > 0 ? repeater.itemAt(repeater.count - 1) : null;
    const half = flow.spacing / 2;
    if (chip)
      return Qt.rect(chip.x - half, chip.y, 0, chip.height);
    if (last)
      return Qt.rect(last.x + last.width + half, last.y, 0, last.height);
    return Qt.rect(0, 0, 0, root.chipHeight);
  }

  // `anchor`: the + button, so the picker opens beside it
  signal addRequested(Item anchor)
  // A chip's right click, at (x, y) in the chip
  signal menuRequested(int index, Item chip, real x, real y)
  // A chip was clicked (the board takes the keys then)
  signal chipClicked(int index)

  implicitWidth: Widget.padding * 2 + header.implicitWidth
  implicitHeight: Widget.padding * 2 + header.implicitHeight + Widget.spacing + Math.max(root.chipHeight, flow.implicitHeight)
  // A tile in the board's well: outlined at rest, the accent container
  // under a drop
  tone: root.hovering ? "accentContainer" : "surface"
  outlined: true
  border.color: root.hovering ? Style.accent : Style.borderStrong
  border.width: root.hovering ? Style.focusWidth : Style.hairline

  ColorGlide on color {}

  Component.onCompleted: root.dragLayer.registerTarget(root)
  Component.onDestruction: root.dragLayer.unregisterTarget(root)

  // Where a drop at `point` (in the drag layer) would insert: before the
  // first chip on a later row than the point, or on its row past it.
  // Both axes, since the chips wrap
  function indexAt(point) {
    const p = root.dragLayer.mapToItem(flow, point.x, point.y);
    for (let i = 0; i < repeater.count; i++) {
      const chip = repeater.itemAt(i);
      if (!chip)
        continue;
      const lineStart = chip.y;
      const lineEnd = lineStart + chip.height + flow.spacing;
      const middle = chip.x + chip.width / 2;
      if (p.y < lineStart || (p.y < lineEnd && p.x < middle))
        return i;
    }
    return repeater.count;
  }

  // Chip `index`'s rect in the lane (none: an empty rect), from tracked reads
  // as `landing`'s, so what sits beside it follows as it lands or wraps
  function chipRect(index) {
    const chip = index >= 0 && index < repeater.count ? repeater.itemAt(index) : null;
    return chip ? Qt.rect(flow.x + chip.x, flow.y + chip.y, chip.width, chip.height) : Qt.rect(0, 0, 0, 0);
  }

  RowLayout {
    id: header
    x: Widget.padding
    y: Widget.padding
    width: parent.width - Widget.padding * 2
    spacing: Widget.spacing / 2

    StyledLabel {
      text: root.title
      role: "label"
      overflow: "line"
      Layout.fillWidth: true
    }

    // How full the section is
    LevelMeter {
      id: meter
      visible: root.fit !== null && root.widgets.length > 0
      Layout.preferredWidth: Widget.px(40)
      Layout.preferredHeight: root.toolSize
      thickness: Widget.px(4)
      share: root.fit && root.fit.room > 0 ? root.fit.used / root.fit.room : 1
      fillTone: root.overfull ? "warning" : "accent"

      HoverHandler {
        id: meterHover
      }
      LazyLoader {
        active: meterHover.hovered
        StyledToolTip {
          target: meter
          text: root.overfull ? I18n.tr("Wants {0} px, has {1} px on {2}", root.fit?.used ?? 0, root.fit?.room ?? 0, root.fitScreen) : I18n.tr("{0} of {1} px used on {2}", root.fit?.used ?? 0, root.fit?.room ?? 0, root.fitScreen)
        }
      }
    }

    // Center only: pin it dead center so the other sections can't push it
    SquareIconButton {
      readonly property bool locked: BarManager.selectedBar()?.lockCenter ?? false

      visible: root.zone === "center"
      size: root.toolSize
      iconText: locked ? "lock" : "lock_open"
      kind: locked ? "primary" : "tonal"
      iconSize: Style.iconSm
      tooltipText: I18n.tr(locked ? "Center locked: it stays dead center, other sections make room" : "Lock the center section in place")
      onClicked: BarManager.updateBarField("lockCenter", !locked)
    }

    SquareIconButton {
      id: addButton
      size: root.toolSize
      iconText: "add"
      iconSize: Style.iconSm
      tooltipText: I18n.tr("Add a widget")
      onClicked: root.addRequested(addButton)
    }
  }

  Flow {
    id: flow
    x: Widget.padding
    y: header.y + header.implicitHeight + Widget.spacing
    // Its chips wrap at its width
    width: root.width - Widget.padding * 2
    height: implicitHeight
    flow: Flow.LeftToRight
    spacing: Widget.spacing

    // Keyed by count: edits to a widget update its chip in place
    Repeater {
      id: repeater
      model: root.widgets.length

      delegate: WidgetChip {
        id: chip
        required property int index
        readonly property var entry: root.widgets[index] ?? ({})

        dragLayer: root.dragLayer
        compact: true
        height: root.chipHeight
        type: root.dragLayer.libraryKey(chip.entry)
        // With its Auto colours picked, as the bar draws it
        widget: BarManager.previewConfig?.widgets?.[root.zone]?.[chip.index] ?? chip.entry
        previewConfig: BarManager.previewConfig
        hiddenWidget: chip.entry.visible === false
        crowded: root.crowded.includes(chip.index)
        dropOrder: root.dropOrders[chip.index] ?? 0
        selected: BarManager.selectedWidget.zone === root.zone && BarManager.selectedWidget.index === chip.index
        highlighted: BarManager.isBarHovered(root.zone, chip.index)
        faded: root.dragLayer.dragging?.kind === "move" && root.dragLayer.dragging.zone === root.zone && root.dragLayer.dragging.index === chip.index
        payload: ({
            "kind": "move",
            "zone": root.zone,
            "index": chip.index,
            "type": chip.type,
            "compact": true
          })
        onClicked: {
          BarManager.selectWidget(root.zone, chip.index);
          root.chipClicked(chip.index);
        }
        onMenuRequested: (x, y) => root.menuRequested(chip.index, chip, x, y)
        onHoveredChanged: {
          if (chip.hovered)
            BarManager.setHoveredWidget(root.zone, chip.index);
          else if (BarManager.hoveredWidget.zone === root.zone && BarManager.hoveredWidget.index === chip.index)
            BarManager.setHoveredWidget("", -1);
        }
      }
    }
  }

  StyledLabel {
    id: empty
    visible: repeater.count === 0 && !root.hovering
    x: flow.x
    y: flow.y
    width: flow.width
    height: root.chipHeight
    verticalAlignment: Text.AlignVCenter
    overflow: "line"
    text: I18n.tr("Drop widgets here")
    role: "caption"
    tone: "faint"
  }

  // Where the dragged widget would land
  DropMark {
    visible: root.hovering
    vertical: true
    x: flow.x + root.landing.x - width / 2
    y: flow.y + root.landing.y
    height: root.landing.height
  }
}
