pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.reusable

// A row of jumps to the parts of a page (a home's sections, a detail's
// cards): one outlined text button per item, a click asks for the jump and the
// host makes it.
RowLayout {
  id: root

  // -- Public API --
  // [{ id, label }], in the order shown
  property var items: []

  // A button was clicked: the id of its item
  signal jumpRequested(string id)

  spacing: Widget.spacing

  Repeater {
    model: root.items

    StyledTextButton {
      required property var modelData

      kind: "outlined"
      implicitHeight: Widget.height
      text: modelData.label
      onClicked: root.jumpRequested(modelData.id)
    }
  }
}
