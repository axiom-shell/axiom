pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.config
import qs.components.methods

// One tab of a StyledTabBar: its label (a StyledTabLabel, with an UnsavedDot
// after it while `marked`, inside the label's width so the underline covers
// both), a hover layer and the keyboard focus ring, the bar drawing the current tab's
// pill and underline, which slide between its tabs
TabButton {
  id: root

  // -- Configurable Appearance --
  property color activeColor: Style.inkHighest.accent
  property color inactiveColor: Style.toneOn(root._scope, "muted")

  // Unsaved edits under this tab
  property bool marked: false

  // -- Implementation --
  readonly property var _outer: InkHost.find(root.parent)
  readonly property var _scope: root._outer ? root._outer.inkScope : null

  Layout.fillWidth: true
  Layout.fillHeight: true

  contentItem: StyledTabLabel {
    text: root.text
    textColor: root.checked ? root.activeColor : root.inactiveColor
    marked: root.marked
    dotTone: root.checked ? "highest" : ""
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
