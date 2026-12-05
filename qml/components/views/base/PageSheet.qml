pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.config
import qs.components.reusable
import qs.components.content.base

// A box over a dimmed page, for a form or a list that belongs to the page
// (Keybinds' presets): a modal ModalCard with a header (`title`) and
// a close button, centred on its parent and capped by it (`sheetWidth` and
// `sheetHeight` are what it asks for). It opens while `shown` and asks to
// close (`closeRequested`) on Escape, a press outside it and its close
// button; the page owns whether it is shown, and builds the sheet only while
// it is (a StreamedLoader with `wanted`), so nothing hangs about hidden.
// Children go in the body, under the header.
Popup {
  id: root

  // -- Public API --
  property bool shown: true
  property string title: ""
  // The size it asks for; the parent's size caps it
  property real sheetWidth: root.implicitWidth
  property real sheetHeight: root.implicitHeight
  default property alias content: body.data

  // Escape, a press outside and the close button
  signal closeRequested

  // -- Implementation --
  width: Math.min(root.sheetWidth, root.parent?.width ?? root.sheetWidth)
  height: Math.min(root.sheetHeight, root.parent?.height ?? root.sheetHeight)
  x: ((root.parent?.width ?? root.width) - root.width) / 2
  y: ((root.parent?.height ?? root.height) - root.height) / 2
  modal: true
  focus: true
  padding: Widget.padding
  closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

  onShownChanged: {
    if (root.shown)
      root.open();
    else
      root.close();
  }
  Component.onCompleted: {
    if (root.shown)
      root.open();
  }
  // Closed by the user (not by `shown` going off): ask the page to drop it
  onClosed: {
    if (root.shown)
      root.closeRequested();
  }

  background: ModalCard {
    shown: true
    solid: true
  }

  Overlay.modal: ModalScrim {
    shown: true
  }

  contentItem: ColumnLayout {
    id: body
    spacing: Widget.spacing * 1.5

    RowLayout {
      Layout.fillWidth: true

      CardHeader {
        title: root.title
        showActions: false
      }

      SquareIconButton {
        iconText: "close"
        tooltipText: I18n.tr("Close")
        onClicked: root.close()
      }
    }
  }
}
