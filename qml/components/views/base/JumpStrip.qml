pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.methods
import qs.components.reusable

// A row of jumps to the parts of a page (a home's sections, a detail's
// cards): one outlined pill per item, a click asks for the jump and the
// host makes it. One line that scrolls sideways in its own space, the focused
// button kept in view: in its host's row it is the only part that shrinks.
Flickable {
  id: root

  // -- Public API --
  // [{ id, label }], in the order shown
  property var items: []

  // A button was clicked: the id of its item
  signal jumpRequested(string id)

  // The Tab stop is a button's inner Pressable: the button of the window's focused item (null outside the strip)
  readonly property Item _focusedButton: {
    for (let it = Window.activeFocusItem; it; it = it.parent) {
      if (it.parent === row)
        return it;
    }
    return null;
  }

  implicitWidth: row.implicitWidth
  implicitHeight: row.implicitHeight
  contentWidth: row.implicitWidth
  contentHeight: row.implicitHeight
  flickableDirection: Flickable.HorizontalFlick
  boundsBehavior: Flickable.StopAtBounds
  clip: true
  Layout.fillWidth: true
  Layout.minimumWidth: 0
  Layout.preferredWidth: root.contentWidth
  Layout.maximumWidth: root.contentWidth

  // Scrolls the strip so the focused button, with its focus ring, is whole in view
  function _reveal() {
    const button = root._focusedButton;
    if (!button)
      return;
    const x = button.mapToItem(root.contentItem, 0, 0).x;
    root.contentX = Utils.revealOffset(root.contentX, root.width, root.contentWidth, {
      "start": x - Style.focusWidth,
      "end": x + button.width + Style.focusWidth
    });
  }
  on_FocusedButtonChanged: Qt.callLater(root._reveal)
  onWidthChanged: Qt.callLater(root._reveal)
  onContentWidthChanged: Qt.callLater(root._reveal)

  RowLayout {
    id: row

    spacing: Widget.spacing

    Repeater {
      model: root.items

      StyledTextButton {
        required property var modelData

        kind: "outlined"
        implicitHeight: Widget.smallHeight
        borderRadius: height / 2
        text: modelData.label
        onClicked: root.jumpRequested(modelData.id)
      }
    }
  }
}
