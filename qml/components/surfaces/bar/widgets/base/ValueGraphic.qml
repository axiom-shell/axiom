pragma ComponentBehavior: Bound
import QtQuick

import qs.config
import qs.components.methods
import qs.components.methods.bar
import qs.components.reusable
import qs.components.content.parts

// The graphic of a bar widget's display style (methods/bar/ValueGraphics):
// ring, fill, segments, sparkline, ticker or stacked, the length along the
// bar it wants in `length`. Placed by BarWidget in its lead slot, or
// by a widget drawing several values (SystemStats) once per value. Sizes
// from the bar's font, as a bar's pieces are. Other styles draw nothing.
Item {
  id: root

  property string style: "label"
  // 0-1, for ring, fill and segments
  property real ratio: 0
  // Oldest first, for the sparkline, between graphMin and graphMax
  property var history: []
  property real graphMin: 0
  property real graphMax: 1
  // The ticker's text, and stacked's two lines
  property string text: ""
  property string subtext: ""
  // The widget's textFormat
  property int textFormat: Text.AutoText
  // The value's widest (IconTextRow's minimumText): ticker and stacked
  // never take less room, so a changing one doesn't resize the widget
  property string minimumText: ""
  // What they're measured by: the longer of the value and its minimum,
  // digits as zeros
  // The text as it reads (styled text's tags left out), to measure
  readonly property string _plainText: root.textFormat === Text.PlainText ? root.text : root.text.replace(/<[^>]*>/g, "")
  readonly property string _measuredText: (root.minimumText.length > root._plainText.length ? root.minimumText : root._plainText).replace(/[0-9]/g, "0")
  property int segmentCount: 5
  // The graphic's length along the bar; 0 picks one
  property real preferredLength: 0
  property bool vertical: false
  property real thickness: 0
  // The room across inside the widget's box (ValueGraphics.boxRoom), which
  // stacked's two lines fit in; the whole thickness by default
  property real room: thickness
  property int fontSize: 0
  // What it draws in ({ line, track, area, caption, subcaption }, all
  // opaque: the widget's `paint.graphic`, from BarPalette)
  required property var paint
  // Across a bar, where the icon beside it has its middle (IconTextRow's
  // iconMiddle), in this item's coordinates; below 0, its own middle
  property real middle: -1

  // Whether this style draws anything here
  readonly property bool drawn: ["ring", "fill", "segments", "sparkline", "ticker", "stacked"].includes(root.style)
  // Ticker and stacked sit where a label would, after the icon
  readonly property bool afterIcon: ["ticker", "stacked"].includes(root.style)
  // How far across the bar it reaches (px), from config and its style,
  // never measured: the ring, the sparkline and stacked's two lines; 0 for
  // one no taller than a line (ValueGraphics.depth)
  readonly property real depth: ValueGraphics.depth({
    "style": root.style,
    "vertical": root.vertical,
    "thickness": root.thickness,
    "fontSize": root.fontSize,
    "room": root.room
  })
  readonly property real length: {
    switch (root.style) {
    case "ring":
      return root.thickness * ValueGraphics.ringScale;
    case "fill":
    case "segments":
    case "sparkline":
      return root.preferredLength > 0 ? root.preferredLength : root.fontSize * (root.vertical ? 2.5 : 4);
    case "ticker":
      // As long as its text, up to its room: it scrolls past that
      return Math.min((loader.item as Item)?.implicitWidth ?? 0, root.preferredLength > 0 ? root.preferredLength : root.fontSize * 12);
    case "stacked":
      return (loader.item as Item)?.implicitWidth ?? 0;
    }
    return 0;
  }

  // Only the shown one is built
  Loader {
    id: loader
    anchors.fill: parent
    sourceComponent: ({
        "ring": ring,
        "fill": fill,
        "segments": segments,
        "sparkline": sparkline,
        "ticker": ticker,
        "stacked": stacked
      })[root.style] ?? null
  }

  Component {
    id: ring
    Item {
      id: ringBox
      // On whole pixels, centred exactly on the icon's middle beside it (on
      // a whole or a half pixel, as the icon snapped): its side's parity
      // follows. Centred by anchors, it was drawn a pixel off the icon
      readonly property real center: root.middle >= 0 && !root.vertical ? root.middle : height / 2
      readonly property int side: {
        const side = Math.floor(Math.min(width, height));
        return (side % 2 === 0) === Number.isInteger(center) ? side : side - 1;
      }

      PercentageCircle {
        x: Math.round((ringBox.width - ringBox.side) / 2)
        y: Math.round(ringBox.center - ringBox.side / 2)
        width: ringBox.side
        height: ringBox.side
        percentage: root.ratio * 100
        thickness: Math.max(2, width * 0.16)
        trackColor: root.paint.track
        fillColor: root.paint.line
        iconText: ""
      }
    }
  }

  Component {
    id: fill
    LevelMeter {
      share: root.ratio
      vertical: root.vertical
      thickness: Math.max(3, root.fontSize * 0.35)
      trackColor: root.paint.track
      fillColor: root.paint.line
    }
  }

  Component {
    id: segments
    SegmentMeter {
      count: root.segmentCount
      share: root.ratio
      vertical: root.vertical
      across: root.fontSize * 0.7
      gap: Math.max(1, Math.round(root.fontSize * 0.15))
      cornerRadius: Math.max(1, Math.round(root.fontSize * 0.15))
      litColor: root.paint.line
      offColor: root.paint.track
    }
  }

  Component {
    id: sparkline
    Item {
      Sparkline {
        anchors.fill: parent
        anchors.topMargin: root.thickness * ValueGraphics.sparklineInset
        anchors.bottomMargin: root.thickness * ValueGraphics.sparklineInset
        values: root.history
        minValue: root.graphMin
        maxValue: root.graphMax
        lineColor: root.paint.line
        showBaseline: false
      }
    }
  }

  // Ticker: the text scrolling when it's longer than its room, turned
  // along a vertical bar as a label is
  Component {
    id: ticker
    Item {
      id: tickerBox
      // Its length along the bar
      implicitWidth: Math.ceil(Math.max(tickerText.implicitWidth, tickerMetrics.advanceWidth))
      clip: true

      TextMetrics {
        id: tickerMetrics
        font: tickerText.font
        text: root._measuredText
      }

      Item {
        id: strip
        anchors.centerIn: parent
        width: root.vertical ? tickerBox.height : tickerBox.width
        height: root.vertical ? tickerBox.width : tickerBox.height
        rotation: root.vertical ? -90 : 0

        Text {
          id: tickerText
          renderType: TextRender.typeFor(TextRender.zoomAt(parent), false, 0)
          // Centred across on its letters, as a label is
          readonly property TextBandPadding _band: TextBandPadding {
            label: tickerText
            text: root._plainText
          }
          anchors.verticalCenter: parent.verticalCenter
          anchors.verticalCenterOffset: -_band.offset
          topPadding: _band.top
          bottomPadding: _band.bottom
          text: root.text
          textFormat: root.textFormat
          color: root.paint.caption
          font.family: Appearance.fontFamily
          font.pixelSize: root.fontSize
          font.features: {
            "tnum": 1
          }
          readonly property real overflow: Math.max(0, implicitWidth - strip.width)
          // At rest, centred in its room (wider than the text when its
          // minimum measures wider), on a whole pixel
          readonly property real restX: overflow > 0 ? 0 : Math.round((strip.width - implicitWidth) / 2)
          x: restX

          // The pauses and the scroll's speed are behaviour, not motion.
          // Stopped (the text now fits), it's back at rest
          SequentialAnimation on x {
            running: tickerText.overflow > 0 && Appearance.animations
            loops: Animation.Infinite
            onRunningChanged: {
              if (!running)
                tickerText.x = Qt.binding(() => tickerText.restX);
            }
            PauseAnimation {
              duration: 1500 // the ticker rests at each end
            }
            NumberAnimation {
              from: 0
              to: -tickerText.overflow
              duration: tickerText.overflow * 30
            }
            PauseAnimation {
              duration: 1500 // the ticker rests at each end
            }
            NumberAnimation {
              from: -tickerText.overflow
              to: 0
              duration: Appearance.animSlow
              easing.type: Appearance.easing
            }
          }
        }
      }
    }
  }

  // Stacked: the value over its caption
  Component {
    id: stacked
    Item {
      implicitWidth: Math.ceil(Math.max(stack.implicitWidth, valueMetrics.advanceWidth))

      TextMetrics {
        id: valueMetrics
        font: value.font
        text: root._measuredText
      }

      Column {
        id: stack
        // Its two lines (about 1.4 of the font, each a line high) shrink
        // to fit inside the box's outline across a bar the text is large
        // for (a thin bar, a text scale past 100%)
        readonly property real fit: ValueGraphics.stackedFit(root.room, root.fontSize)
        anchors.centerIn: parent
        spacing: 0

        Text {
          id: value
          renderType: TextRender.typeFor(TextRender.zoomAt(parent), false, 0)
          anchors.horizontalCenter: parent.horizontalCenter
          text: root.text
          textFormat: root.textFormat
          color: root.paint.caption
          font.family: Appearance.fontFamily
          font.pixelSize: root.fontSize * ValueGraphics.stackedValueScale * stack.fit
          font.bold: true // style-exempt: bar look (D-24)
          font.features: {
            "tnum": 1
          }
        }
        Text {
          renderType: TextRender.typeFor(TextRender.zoomAt(parent), false, 0)
          anchors.horizontalCenter: parent.horizontalCenter
          visible: text !== ""
          text: root.subtext
          textFormat: root.textFormat
          color: root.paint.subcaption
          font.family: Appearance.fontFamily
          font.pixelSize: root.fontSize * ValueGraphics.stackedCaptionScale * stack.fit
        }
      }
    }
  }
}
