pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.components.methods

// A layout drawn as plain rects: the detail's canvas (GridCanvas) at a tile's
// size, for the Layouts home and the Settings home's pictures (PlacementSample,
// WorkspacesSample), centred with one cell of room round the modules (a screen:
// a cell round the screen). Modules are bare boxes, a menu's or a bar's screen
// is an outline with its edge as a strip in the accent (only with a screen
// box). Nothing is live and it takes no input (the tile takes the click).
Item {
  id: root

  // A layout's modules: { place: { x, y, w, h } } in grid units
  property var modules: []
  // The menu's or bar's screen edge: "", "left", "right", "top" or "bottom"
  property string edge: ""
  // The screen in grid units ({ x, y, w, h }), or null for none
  property var screenBox: null

  readonly property bool _hasScreen: root.screenBox !== null && root.screenBox !== undefined
  readonly property var _bounds: GridPlacement.bounds(root.modules)
  readonly property var _extent: GridPlacement.schematicExtent(root._bounds, root._hasScreen ? root.screenBox : null)
  readonly property var _fit: GridPlacement.canvasFit(root._extent, root.width, root.height, 0.6)
  readonly property var _screenRect: root._hasScreen ? GridPlacement.canvasScreenRect(root._fit, root.screenBox) : null

  enabled: false

  Repeater {
    model: root.modules

    Rectangle {
      id: tile

      required property var modelData
      readonly property var box: GridPlacement.canvasRect(root._fit, tile.modelData.place)

      objectName: "module"
      x: tile.box.x
      y: tile.box.y
      width: tile.box.width
      height: tile.box.height
      radius: Math.min(Style.radius, root._fit.unitSize / 4)
      color: Style.surfaceRaised
      border.color: Style.borderStrong
      border.width: Style.hairline
    }
  }

  Rectangle {
    objectName: "screen"
    visible: root._hasScreen
    x: root._screenRect?.x ?? 0
    y: root._screenRect?.y ?? 0
    width: root._screenRect?.width ?? 0
    height: root._screenRect?.height ?? 0
    color: "transparent"
    border.color: Style.borderSubtle
    border.width: Style.hairline
  }

  Rectangle {
    id: strip

    readonly property real thick: Math.max(3, root._fit.gap / 2)
    readonly property var bar: root._hasScreen ? GridPlacement.edgeBar(root._screenRect, root.edge, root._screenRect, strip.thick) : null

    objectName: "strip"
    visible: root._hasScreen && root.edge !== ""
    x: strip.bar?.x ?? 0
    y: strip.bar?.y ?? 0
    width: strip.bar?.width ?? 0
    height: strip.bar?.height ?? 0
    radius: strip.thick / 2
    color: Style.accentContainer
    border.color: Style.accent
    border.width: Style.hairline
  }
}
