pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.components.reusable

// One key (or modifier) of a keybind, drawn as a small keycap.
// A sunken keycap; a folded direction set's keys (H J K L) go spaced in one
// cap.
Surface {
  id: root
  tone: "sunken"
  outlined: true

  property string text
  // Lower, for the reference's compact density
  property bool compact: false

  implicitHeight: Math.round(Widget.height * (root.compact ? 0.62 : 0.75))
  implicitWidth: Math.max(implicitHeight, content.implicitWidth + Widget.padding)
  radius: Style.radiusInner

  StyledLabel {
    id: content
    anchors.centerIn: parent
    text: root.text
    role: root.compact ? "micro" : "caption"
    tone: "text"
  }
}
