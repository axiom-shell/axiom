pragma ComponentBehavior: Bound
import QtQuick
import qs.config

// A tab bar's label: its text centred and elided at its width, an UnsavedDot
// after it while `marked`, inside that width. A StyledTabBar's group label
// cells use it.
Item {
  id: root

  property string text: ""
  property string role: "label"
  property color textColor: Style.text
  // Unsaved edits under the label
  property bool marked: false
  // The fill the dot sits on (UnsavedDot's `tone`)
  property string dotTone: ""

  // The room the dot takes after the text
  readonly property real _dotRoom: root.marked ? Widget.px(8) + Style.space1 : 0

  implicitWidth: tabText.implicitWidth + root._dotRoom
  implicitHeight: tabText.implicitHeight

  StyledLabel {
    id: tabText
    anchors.verticalCenter: parent.verticalCenter
    // Centred with the dot, elided at the width
    x: Math.round((root.width - tabText.width - root._dotRoom) / 2)
    width: Math.max(0, Math.min(tabText.implicitWidth, root.width - root._dotRoom))
    text: root.text
    role: root.role
    overflow: "line"
    textColor: root.textColor

    ColorGlide on textColor {
      duration: Appearance.animNormal
    }
  }

  UnsavedDot {
    anchors.verticalCenter: parent.verticalCenter
    x: tabText.x + tabText.width + Style.space1
    shown: root.marked
    tone: root.dotTone
  }
}
