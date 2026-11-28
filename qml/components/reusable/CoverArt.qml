pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Widgets
import qs.config

// A track's cover, rounded, a new one fading in over the old once it has
// loaded; a note while `source` is empty (MediaManager.artSource). The
// Now Playing module's and the OSD's now playing card's.
// The cover is decoded at most 640 px across.
Item {
  id: root

  property string source
  property real radius: Style.radius

  ClippingRectangle {
    anchors.fill: parent
    radius: root.radius
    color: Style.surfaceHighest
    CrossFade {
      anchors.fill: parent
      value: root.source
      delegate: Image {
        required property var value
        readonly property bool ready: status !== Image.Loading
        source: value
        // a decode cap, past the largest a cover is drawn at
        sourceSize: Qt.size(640, 640)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: status === Image.Ready
      }
    }
    StyledIcon {
      anchors.centerIn: parent
      visible: root.source === ""
      text: "music_note"
      textSize: Math.max(Style.iconXs, Math.min(root.width, root.height) * 0.4) // fitted: the note fills part of the cover
      tone: "faint"
    }
  }
}
