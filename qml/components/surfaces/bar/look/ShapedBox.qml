pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

import qs.components.methods.bar

// A box in a bar's widget shape, filling its parent: its `outline` (what
// BarShapes.outline takes beyond its size: caps, seams, open ends, a tab's
// shape, and a radius, the bar's where it leaves one out: a free-standing
// cell's own) in its `paint`. One fill and stroke between two caps: a
// Rectangle when both ends are alike and rounded (or square) and nothing
// takes a slice of the bar's gradient, else a path (BarOutlines); a stroke
// taking a gradient slice is drawn through SliceMasked; a stroke other
// than solid over it (OutlineStroke). LookBox, SplitPart, LevelFill
// and ShapeOverlay draw in it.
Item {
  id: root

  // The bar's config: its `vertical` and `radius`
  required property var bar
  // { startCap, endCap, startSeam, endSeam, startOpen, endOpen, tab,
  // radius }: what it leaves out is flat, false, null, the bar's radius
  property var outline: ({})
  // { fill, stroke, strokeWidth, strokeStyle (solid, or OutlineStroke's),
  // fillSlice, strokeSlice (BarGradient.gradientSlice) }: what it leaves
  // out is clear, 0, solid, none
  property var paint: ({})

  readonly property bool vertical: bar.vertical
  readonly property real depth: vertical ? width : height
  readonly property real length: vertical ? height : width
  readonly property color _fill: paint.fill ?? "transparent"
  readonly property color _stroke: paint.stroke ?? "transparent"
  readonly property real _strokeWidth: paint.strokeWidth ?? 0
  readonly property string _strokeStyle: paint.strokeStyle ?? "solid"
  readonly property var _fillSlice: paint.fillSlice ?? null
  readonly property var _strokeSlice: paint.strokeSlice ?? null
  // What it draws (BarShapes.outline)
  readonly property var _outline: BarShapes.outline(Object.assign({}, root.outline, {
    "length": root.length,
    "depth": root.depth,
    "vertical": root.vertical,
    "radius": root.outline.radius ?? root.bar.radius
  }))
  // Its stroke is a path of its own, left open somewhere (a tab's outer
  // edge, an open end)
  readonly property bool _openStroke: _outline.tab !== null || _outline.startOpen || _outline.endOpen
  readonly property bool solid: _strokeStyle === "solid"
  // The fill's and a solid stroke's (one centred on the path)
  readonly property real _solidWidth: solid ? _strokeWidth : 0
  readonly property real rectRadius: {
    const o = root._outline;
    if (o.startCap !== o.endCap || o.startSeam || o.endSeam || root._openStroke || root._fillSlice !== null || root._strokeSlice !== null)
      return -1;
    switch (o.startCap) {
    case "round":
      return o.radius;
    case "capsule":
      return depth / 2;
    case "flat":
      return 0;
    default:
      return -1;
    }
  }

  anchors.fill: parent

  Rectangle {
    anchors.fill: parent
    visible: root.rectRadius >= 0
    radius: Math.max(0, root.rectRadius)
    color: root._fill
    border.color: root._stroke
    border.width: root._solidWidth
  }

  Loader {
    anchors.fill: parent
    active: root.visible && root.rectRadius < 0 && root.width > 0 && root.height > 0
    sourceComponent: Shape {
      preferredRendererType: Shape.CurveRenderer

      ShapePath {
        fillColor: root._fill
        fillGradient: root._fillSlice !== null ? fillPaint : null
        strokeColor: root._solidWidth > 0 && !root._openStroke && root._strokeSlice === null ? root._stroke : "transparent"
        strokeWidth: root._solidWidth
        joinStyle: ShapePath.MiterJoin

        // Inset by half the stroke, which is centred on the path
        PathSvg {
          path: BarOutlines.path(root._outline, root._solidWidth / 2, false)
        }
      }

      // A stroke left open: a tab's along its outer edge, and at an
      // open end
      ShapePath {
        fillColor: "transparent"
        strokeColor: root._solidWidth > 0 && root._openStroke && root._strokeSlice === null ? root._stroke : "transparent"
        strokeWidth: root._solidWidth
        joinStyle: ShapePath.MiterJoin

        PathSvg {
          path: root._openStroke ? BarOutlines.path(root._outline, root._solidWidth / 2, true) : ""
        }
      }

      // Along the bar, the slices of its gradient
      ShapeSlice {
        id: fillPaint
        slice: root._fillSlice
        vertical: root.vertical
        length: root.length
      }
    }
  }

  // A stroke taking a slice of the bar's gradient
  Loader {
    anchors.fill: parent
    active: root.visible && root.rectRadius < 0 && root._strokeSlice !== null && root._solidWidth > 0 && root.width > 0 && root.height > 0
    sourceComponent: SliceMasked {
      slice: root._strokeSlice
      vertical: root.vertical
      length: root.length

      Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
          fillColor: "transparent"
          strokeColor: root._solidWidth > 0 && !root._openStroke ? "white" : "transparent"
          strokeWidth: root._solidWidth
          joinStyle: ShapePath.MiterJoin

          PathSvg {
            path: BarOutlines.path(root._outline, root._solidWidth / 2, false)
          }
        }

        ShapePath {
          fillColor: "transparent"
          strokeColor: root._solidWidth > 0 && root._openStroke ? "white" : "transparent"
          strokeWidth: root._solidWidth
          joinStyle: ShapePath.MiterJoin

          PathSvg {
            path: root._openStroke ? BarOutlines.path(root._outline, root._solidWidth / 2, true) : ""
          }
        }
      }
    }
  }

  OutlineStroke {
    anchors.fill: parent
    visible: !root.solid && root._strokeWidth > 0 && root._stroke.a > 0
    stroke: root._strokeStyle
    outline: root._outline
    slice: root._strokeSlice
    color: root._stroke
    lineWidth: root._strokeWidth
  }
}
