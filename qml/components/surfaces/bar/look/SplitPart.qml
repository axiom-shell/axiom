pragma ComponentBehavior: Bound
import QtQuick

import qs.components.methods.bar
import qs.components.reusable

// Split's icon part over a widget's background (WidgetBackground), filling
// it, in the look's split (look.split's icon and cap): joined, the
// background's shape from its start to the divider (the split's cap)
// centred in the gap to the label (`at`); a badge, a shape behind what
// the icon part holds (`part`) with badgePad round it, at least as long
// as it's thick, a circle (a pill round a lead graphic) under capsule,
// else a square rounded by the widget radius scaled to its size. Parts
// after the first (`inner`) each start in the cap that follows a divider
// and end in their own: each joined inner part runs from its `from` to its
// own divider, starting in the cap that follows a divider
// (BarShapes.followingCap: an arrow's point notched), or is a badge of its
// own, and each takes its own gradient slice. Drawn in
// `color`, or its own slice of the bar's gradient (`sliceOf`).
Item {
  id: root

  required property var bar
  // Along it, the middle of the gap between the icon part and the label,
  // -1 when the widget doesn't split; what the icon part holds, in its
  // coordinates (BarWidgetHost.split)
  property real at: -1
  property rect part: Qt.rect(0, 0, 0, 0)
  // The parts after the first, each from its own start divider ({ from:
  // the middle of the gap before it, at, part }): System Stats' metrics in
  // one box
  property var inner: []
  // The background's start cap, and its tab's shape (BarTabs.tab) or null
  property string startCap: "round"
  property var tab: null
  property color color: "transparent"
  // Its slice of the bar's gradient along the background from `start` for
  // `length`, or null
  property var sliceOf: (start, length) => null

  readonly property var _split: bar.look.split

  anchors.fill: parent

  ColorGlide on color {}

  // Joined: the shape from its start to the divider
  ShapedBox {
    id: joined
    readonly property string _cap: root._split?.cap ?? "flat"
    readonly property real _length: root.at + BarShapes.capLength(_cap, root.bar.thickness) / 2

    visible: root._split?.icon === "joined" && root.at >= 0
    anchors.fill: undefined
    width: root.bar.vertical ? root.width : _length
    height: root.bar.vertical ? _length : root.height
    bar: root.bar
    outline: ({
        "startCap": root.startCap,
        "endCap": joined._cap,
        "tab": root.tab
      })
    paint: ({
        "fill": root.color,
        "fillSlice": root.sliceOf(0, joined._length)
      })
  }

  // A badge behind an icon part's content: `part` (in the background's
  // coordinates) and `sliceOf` as the root's
  component Badge: Rectangle {
    id: badge
    required property var bar
    required property rect part
    required property var sliceOf
    readonly property bool vertical: bar.vertical
    readonly property real thickness: bar.thickness
    readonly property real pad: bar.look.split?.badgePad ?? 0
    readonly property real partLength: vertical ? part.height : part.width
    readonly property real partDepth: vertical ? part.width : part.height
    readonly property real depth: Math.min(thickness, partDepth + pad * 2)
    readonly property real length: Math.max(partLength + pad * 2, depth)
    readonly property real alongMiddle: vertical ? part.y + partLength / 2 : part.x + partLength / 2
    readonly property real acrossMiddle: vertical ? part.x + partDepth / 2 : part.y + partDepth / 2
    // Within the background across (a tab's reaches past the bar's thickness)
    readonly property real acrossStart: Math.max(0, Math.min((vertical ? parent.width : parent.height) - depth, acrossMiddle - depth / 2))

    x: vertical ? acrossStart : alongMiddle - length / 2
    y: vertical ? alongMiddle - length / 2 : acrossStart
    width: vertical ? depth : length
    height: vertical ? length : depth
    radius: bar.look.shape.name === "capsule" ? depth / 2 : Math.min(depth / 2, bar.radius * depth / thickness)
    // Its slice of the bar's gradient
    gradient: badgeGradient.slice !== null ? badgeGradient : null

    RectSlice {
      id: badgeGradient
      slice: badge.sliceOf(badge.alongMiddle - badge.length / 2, badge.length)
      vertical: badge.vertical
    }
  }

  Badge {
    visible: root._split?.icon === "badge" && root.at >= 0
    bar: root.bar
    part: root.part
    sliceOf: root.sliceOf
    color: root.color
  }

  // The parts after the first: modelled by count, indexing the list (its
  // rects change on every layout)
  Repeater {
    model: root.inner.length

    Item {
      id: later
      required property int index
      readonly property var _part: root.inner[later.index] ?? null

      anchors.fill: parent

      ShapedBox {
        readonly property string _cap: root._split?.cap ?? "flat"
        readonly property real _capLength: BarShapes.capLength(_cap, root.bar.thickness)
        readonly property real _from: (later._part?.from ?? 0) - _capLength / 2
        readonly property real _length: (later._part?.at ?? 0) + _capLength / 2 - _from

        visible: root._split?.icon === "joined" && later._part !== null
        anchors.fill: undefined
        x: root.bar.vertical ? 0 : _from
        y: root.bar.vertical ? _from : 0
        width: root.bar.vertical ? root.width : _length
        height: root.bar.vertical ? _length : root.height
        bar: root.bar
        outline: ({
            "startCap": BarShapes.followingCap(_cap),
            "endCap": _cap,
            "tab": root.tab
          })
        paint: ({
            "fill": root.color,
            "fillSlice": root.sliceOf(_from, _length)
          })
      }

      Badge {
        visible: root._split?.icon === "badge" && later._part !== null
        bar: root.bar
        part: later._part?.part ?? Qt.rect(0, 0, 0, 0)
        sliceOf: root.sliceOf
        color: root.color
      }
    }
  }
}
