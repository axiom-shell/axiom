pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.config
import qs.components.methods

// One tab of a StyledTabBar: its label (and, while `marked`, an UnsavedDot
// and, while `tag` is set, a neutral StatusChip after it, inside the label's
// width so the underline covers all), a hover
// layer and the keyboard focus ring, the bar drawing the current tab's
// pill and underline, which slide between its tabs
TabButton {
  id: root

  // -- Configurable Appearance --
  property color activeColor: Style.inkHighest.accent
  property color inactiveColor: Style.toneOn(root._scope, "muted")

  // Unsaved edits under this tab
  property bool marked: false
  // A short word in a chip after the label ("" none)
  property string tag: ""

  // -- Implementation --
  // The room the dot takes after the label
  readonly property real _dotRoom: root.marked ? Widget.px(8) + Style.space1 : 0
  // The room the tag's chip takes after those
  readonly property real _tagRoom: root.tag !== "" ? ((tagLoader.item as Item)?.implicitWidth ?? 0) + Style.space1 : 0
  readonly property var _outer: InkHost.find(root.parent)
  readonly property var _scope: root._outer ? root._outer.inkScope : null

  Layout.fillWidth: true
  Layout.fillHeight: true

  contentItem: Item {
    id: content
    implicitWidth: tabText.implicitWidth + root._dotRoom + root._tagRoom
    implicitHeight: tabText.implicitHeight

    StyledLabel {
      id: tabText
      anchors.verticalCenter: parent.verticalCenter
      // Centred with the dot and tag, elided at the tab's width
      x: Math.round((content.width - tabText.width - root._dotRoom - root._tagRoom) / 2)
      width: Math.min(tabText.implicitWidth, content.width - root._dotRoom - root._tagRoom)
      text: root.text
      role: "label"
      overflow: "line"
      textColor: root.checked ? root.activeColor : root.inactiveColor

      ColorGlide on textColor {
        duration: Appearance.animNormal
      }
    }

    UnsavedDot {
      anchors.verticalCenter: parent.verticalCenter
      x: tabText.x + tabText.width + Style.space1
      shown: root.marked
      tone: root.checked ? "highest" : ""
    }

    // Built only for a tab with a tag
    Loader {
      id: tagLoader
      anchors.verticalCenter: parent.verticalCenter
      x: tabText.x + tabText.width + root._dotRoom + Style.space1
      active: root.tag !== ""

      sourceComponent: StatusChip {
        text: root.tag
        tone: root.checked ? "accent" : "neutral"
      }
    }
  }

  background: Item {
    StateLayer {
      hovered: root.hovered
      pressed: root.pressed
    }

    FocusRing {
      shown: root.visualFocus
    }
  }
}
