pragma ComponentBehavior: Bound

import QtQuick

import qs.config
import qs.components.methods.bar

// A bar's accent line (its look's accentLine: { side, color, fade, width })
// along its inner or outer edge, in from its outer edge inside whatever
// stroke is there (BarShapes.accentInset): along a plain bar, or along each
// pill or island. Fills its bar's container (`bar`, a BarContainer), whose
// accent spans and give-way it reads.
Item {
  id: root

  required property BarContainer bar
  readonly property var barConfig: root.bar.barConfig
  // The look's line, or null for none
  readonly property var accentLine: root.barConfig.look.accentLine
  readonly property real inset: BarShapes.accentInset(root.barConfig, Appearance.borderWidth)
  readonly property bool pills: root.bar.pills
  readonly property bool island: root.bar.island

  // A line along the bar (`bar`), from its color fading into another
  // along it, `inset` in from its outer edge. Inline components can't see
  // this file's ids, hence `bar`, `accent` and `inset`. Where an outer
  // bar's popout lies over it (givingWay) it gives way, as the islands
  // and sections do: on a pill bar not, its pills merging with the popout.
  component AccentLine: Rectangle {
    id: line
    required property BarContainer bar
    required property var accent
    required property real inset
    // Its place among the bar's lines: 0 the plain one, else its pill's or island's
    required property int lineIndex
    opacity: line.bar.givingWay.lines.includes(line.lineIndex) ? 0 : 1
    Behavior on opacity {
      NumberAnimation {
        duration: Appearance.animFast
        easing.type: Appearance.easing
      }
    }
    // Along the bar: the bar's span for the line (none until it has one)
    readonly property var span: line.bar.accentSpans[line.lineIndex] ?? {
      "start": 0,
      "end": 0
    }
    readonly property real start: line.span.start
    readonly property real length: line.span.end - line.span.start

    readonly property bool vertical: line.bar.vertical
    readonly property real thickness: line.accent?.width ?? 0
    readonly property bool far: line.bar.barConfig.right || line.bar.barConfig.bottom
    readonly property real across: line.far ? (line.vertical ? line.bar.width : line.bar.height) - line.inset - line.thickness : line.inset
    readonly property color startColor: line.accent ? line.bar.barConfig.palette.accentLine.startColor : "transparent"

    x: line.vertical ? line.across : line.start
    y: line.vertical ? line.start : line.across
    width: line.vertical ? line.thickness : line.length
    height: line.vertical ? line.length : line.thickness
    gradient: Gradient {
      orientation: line.vertical ? Gradient.Vertical : Gradient.Horizontal
      GradientStop {
        position: 0
        color: line.startColor
      }
      GradientStop {
        position: 1
        color: line.accent ? line.bar.barConfig.palette.accentLine.endColor : "transparent"
      }
    }
  }

  // Along a plain bar: its whole length, or clear of the border's sides
  // inside the border and of a bar it makes way for
  AccentLine {
    visible: root.accentLine !== null && !root.pills && !root.island
    lineIndex: 0
    bar: root.bar
    accent: root.accentLine
    inset: root.inset
  }

  // Along each pill, clear of its rounded corners on the inner side
  Repeater {
    model: root.accentLine !== null && (root.pills || root.island) ? root.bar.pillRects.length : 0

    AccentLine {
      required property int index

      lineIndex: index
      bar: root.bar
      accent: root.accentLine
      inset: root.inset
    }
  }
}
