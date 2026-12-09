pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services.ui
import qs.components.methods
import qs.components.reusable

// One module on the layouts canvas: its icon and name (plus a hint for
// modules whose look depends on their properties). Click to edit it, drag
// it to move it (onto a module of its size: they swap; onto others: they
// make way), drag any edge or corner to resize it from that side. One
// that grows (`properties.grow`) shows how far, dashed, round it. With
// `showSettings`, the primary selection has a settings button in its
// top-right corner (above the tile's content, clear of the resize zones;
// above the tile on a small one, or one it doesn't fit inside).
// Positioned and sized by GridCanvas.
Rectangle {
  id: root

  required property var dragLayer
  required property int index
  // { type, properties, place }
  property var module: null
  // One grid unit plus its gap, and the gap, at the canvas's scale
  required property real step
  required property real gap

  readonly property GridEditor editor: root.dragLayer?.editor ?? null
  readonly property string type: root.module?.type ?? ""
  readonly property var place: root.module?.place ?? {
    "x": 0,
    "y": 0,
    "w": 1,
    "h": 1
  }
  readonly property bool selected: root.editor?.isSelected(root.index) ?? false
  // Part of a group selected together: dragging it moves them all
  readonly property bool grouped: root.editor?.group.includes(root.index) ?? false
  readonly property bool carried: root.dragLayer?.draggingKind === "module-move" && (root.dragLayer.dragging.index === root.index || (root.dragLayer.dragging.group ?? []).includes(root.index))
  // Whether the press was with Shift or Ctrl (a tap then toggles it in
  // the selection)
  property bool _toggling: false

  // From the schema: a color property that fills the tile, and one shown
  // on it (OverlayConfig.moduleInfo)
  readonly property var info: OverlayConfig.moduleInfo(root.type)
  readonly property var props: root.module?.properties ?? {}
  readonly property bool filled: (root.info?.canvasFill ?? "") !== ""
  readonly property color fill: root.filled ? Style.resolve(root.props[root.info.canvasFill]) : Style.surfaceRaised
  // Read on the fill: the user's colour picks it, once per fill
  readonly property color ink: root.filled ? Tone.bestOn(root.fill) : Style.text // style-exempt: the ink that reads on the user's colour
  readonly property string detail: {
    const value = root.info?.canvasDetail ? root.props[root.info.canvasDetail] : undefined;
    return Array.isArray(value) ? value.join(", ") : String(value ?? "");
  }

  // What it draws instead of its icon and label (GridCanvas.tileContent)
  property Component tileContent: null
  // A place's real px ({ width, height }) or null (GridCanvas.realSizeOf)
  property var realSizeOf: null

  // A right click on it, at (x, y) in the tile
  signal contextRequested(real x, real y)
  // Whether a right click on a tile of a selected group keeps the group (its
  // menu acts on it); off, the click selects the tile alone
  property bool contextKeepsGroup: false
  // Whether the primary selection shows a settings button; it asks for the
  // settings with `settingsRequested`
  property bool showSettings: false
  signal settingsRequested

  // The side being dragged to resize it ("n", "ne", … "nw"), else ""
  property string resizing: ""
  readonly property bool small: root.width < Appearance.fontSize * 7 || root.height < Appearance.fontSize * 4
  // The resize corners' size: the zones' and the settings button's inset
  readonly property real _cornerSize: Math.max(Widget.px(5), Math.min(Widget.px(16), root.width / 4, root.height / 4))

  z: root.selected || root.resizing !== "" ? 2 : 1
  // Set by GridCanvas, matching its lattice
  radius: Style.radius
  color: root.fill
  border.color: root.selected ? Style.accent : Style.borderStrong
  border.width: root.selected ? Style.focusWidth : Style.hairline
  opacity: root.carried ? Style.opacityDisabled : 1

  Glide on opacity {}

  // How far it may grow (`properties.grow`, see ModuleGrid): { up, down }
  // rows (GridCanvas.growthOf, GridPlacement.growthAround): the most it
  // can take alone, drawn as a dashed outline round its tallest, under it
  property var growth: ({
      "up": 0,
      "down": 0
    })
  DashedOutline {
    id: growOutline
    visible: root.growth.up + root.growth.down > 0 && !root.carried
    z: -1
    y: -root.growth.up * root.step
    width: root.width
    height: root.height + (root.growth.up + root.growth.down) * root.step
    ink: Style.accent
    radius: root.radius
    alpha: 0.7
  }

  Loader {
    id: content
    anchors.fill: parent
    active: root.tileContent !== null
    sourceComponent: root.tileContent
  }
  Binding {
    when: content.item !== null
    target: content.item
    property: "module"
    value: root.module
  }

  Column {
    visible: root.tileContent === null
    anchors.centerIn: parent
    width: parent.width - Widget.px(8)
    spacing: 2

    StyledIcon {
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      text: root.dragLayer?.moduleIcon(root.type) ?? ""
      textColor: root.filled ? root.ink : Style.textAccent
      size: root.small ? "md" : "lg"
    }

    StyledText {
      width: parent.width
      visible: !root.small
      horizontalAlignment: Text.AlignHCenter
      overflow: "line"
      text: root.dragLayer?.moduleLabel(root.type) ?? ""
      textColor: root.ink
      role: "label"
    }

    StyledText {
      width: parent.width
      visible: text !== "" && !root.small
      horizontalAlignment: Text.AlignHCenter
      overflow: "line"
      text: root.detail
      role: "micro"
      textColor: root.filled ? root.ink : Style.textMuted
    }
  }

  // A right click selects it (a tile of a selected group keeps the group,
  // where contextKeepsGroup) and asks the canvas's owner for its menu, at the
  // point in the tile
  TapHandler {
    acceptedButtons: Qt.RightButton
    onTapped: point => {
      if (!(root.contextKeepsGroup && root.editor.group.includes(root.index)))
        root.editor.select(root.index);
      root.contextRequested(point.position.x, point.position.y);
    }
  }

  DragArea {
    id: area
    anchors.fill: parent
    cursorShape: root.dragLayer?.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
    dragLayer: root.dragLayer
    payload: ({
        "kind": "module-move",
        "index": root.index,
        "group": root.grouped ? root.editor.group : [],
        "type": root.type,
        "icon": root.grouped ? "select_all" : root.dragLayer?.moduleIcon(root.type),
        "label": root.grouped ? root.dragLayer.countLabel(root.editor.group.length) : root.dragLayer?.moduleLabel(root.type)
      })
    onPressed: mouse => root._toggling = (mouse.modifiers & (Qt.ShiftModifier | Qt.ControlModifier)) !== 0
    onTapped: {
      if (root._toggling)
        root.editor.toggleSelected(root.index);
      else
        root.editor.select(root.index);
    }
  }

  // Its size while it's resized, and while it is the one selected and
  // nothing is carried (then only where its px are known): inside it at the
  // bottom, or under a small one
  Rectangle {
    visible: root.resizing !== "" || (root.editor?.selected === root.index && root.dragLayer?.dragging === null && sizeText.realSize !== null)
    z: 4
    x: (root.width - width) / 2
    y: root.small ? root.height + 4 : root.height - height - 6
    width: sizeText.implicitWidth + Widget.padding
    height: sizeText.implicitHeight + Widget.px(4)
    radius: height / 2
    color: Style.accent

    StyledLabel {
      id: sizeText
      anchors.centerIn: parent
      readonly property var place: root.dragLayer?.landingPlace ?? root.place
      readonly property var realSize: root.realSizeOf ? root.realSizeOf(sizeText.place) : null
      text: root.dragLayer?.sizeLabel(sizeText.place.w, sizeText.place.h, sizeText.realSize) ?? ""
      textColor: Style.inkAccent.text
      role: "micro"
    }
  }

  // Settings button on the primary selection, over the tile's content and
  // the resize zones' z, inset by the corner zone so it covers none; a small
  // tile, or one it doesn't fit clear of the zones, has it just above its
  // top-right corner where the canvas has room; kept inside the canvas at its left
  Loader {
    readonly property bool above: (root.small || height > root.height - 2 * root._cornerSize || width > root.width - 2 * root._cornerSize) && (root.parent?.y ?? 0) >= height + Widget.px(2)

    active: root.showSettings && root.editor?.selected === root.index && root.dragLayer?.dragging === null
    z: 5
    x: Math.max(-(root.parent?.x ?? 0), root.width - root._cornerSize - width)
    y: above ? -height - Widget.px(1) : root._cornerSize

    sourceComponent: StyledIconButton {
      kind: "tonal"
      iconText: "settings"
      tooltipText: I18n.tr("Settings")
      onClicked: root.settingsRequested()
    }
  }

  // Resize zones along each edge and in each corner, thinner on a small
  // tile so its middle is still there to move it by. Dragging one moves
  // that side (or both, at a corner) by whole units; the others stay
  Repeater {
    model: root.dragLayer?.dragging === null ? ["n", "ne", "e", "se", "s", "sw", "w", "nw"] : []

    MouseArea {
      id: zone
      required property string modelData
      readonly property bool north: zone.modelData.includes("n")
      readonly property bool south: zone.modelData.includes("s")
      readonly property bool east: zone.modelData.includes("e")
      readonly property bool west: zone.modelData.includes("w")
      readonly property bool corner: zone.modelData.length === 2
      readonly property real edge: Math.max(3, Math.min(8, root.width / 5, root.height / 5))
      // Where the drag started, in the drag layer, and the place then.
      // Not in the tile's parent: that moves as the top (or left) edge
      // does, so the pointer's offset from it drifts mid-drag
      property point start: Qt.point(0, 0)
      property var startPlace: null

      x: zone.west ? 0 : zone.east ? root.width - zone.width : root._cornerSize
      y: zone.north ? 0 : zone.south ? root.height - zone.height : root._cornerSize
      width: zone.corner ? root._cornerSize : zone.north || zone.south ? root.width - 2 * root._cornerSize : zone.edge
      height: zone.corner ? root._cornerSize : zone.east || zone.west ? root.height - 2 * root._cornerSize : zone.edge
      z: 3
      hoverEnabled: true
      preventStealing: true
      cursorShape: zone.corner ? (zone.modelData === "nw" || zone.modelData === "se" ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor) : zone.north || zone.south ? Qt.SizeVerCursor : Qt.SizeHorCursor

      onPressed: mouse => {
        root.editor.select(root.index);
        zone.start = zone.mapToItem(root.dragLayer, mouse.x, mouse.y);
        zone.startPlace = Object.assign({}, root.place);
        root.resizing = zone.modelData;
      }
      onPositionChanged: mouse => {
        if (!zone.pressed || !zone.startPlace)
          return;
        const p = zone.mapToItem(root.dragLayer, mouse.x, mouse.y);
        const place = GridPlacement.resizeFrom(zone.startPlace, zone.modelData, Math.round((p.x - zone.start.x) / root.step), Math.round((p.y - zone.start.y) / root.step));
        const current = root.dragLayer.resizePlan?.place ?? zone.startPlace;
        if (!GridPlacement.samePlace(place, current) || !root.dragLayer.resizePlan)
          root.dragLayer.resizePlan = root.editor.planResize(root.index, place);
      }
      onReleased: {
        const plan = root.dragLayer.resizePlan;
        // Kept shown until the resize lands
        root.dragLayer.keepShown(plan);
        zone.finish();
        root.editor.applyPlan(plan);
      }
      onCanceled: zone.finish()

      function finish() {
        root.dragLayer.resizePlan = null;
        root.resizing = "";
        zone.startPlace = null;
      }

      // The side it moves, shown under the pointer
      Rectangle {
        visible: zone.containsMouse || root.resizing === zone.modelData
        anchors.centerIn: parent
        width: zone.corner ? Math.min(parent.width, Widget.px(8)) : zone.north || zone.south ? Math.min(parent.width, Appearance.fontSize * 2) : Widget.px(3)
        height: zone.corner ? Math.min(parent.height, Widget.px(8)) : zone.east || zone.west ? Math.min(parent.height, Appearance.fontSize * 2) : Widget.px(3)
        radius: Math.min(width, height) / 2
        color: Style.accent
      }
    }
  }
}
