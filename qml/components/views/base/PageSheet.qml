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
// `sheetHeight` are what it asks for); with an `anchorRect` it sits under
// that rect instead, kept inside the parent. It opens while `shown` and asks to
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
  // A rect in the parent's pixels to sit under (left edges aligned, or right
  // edges where it would run past the parent's right); empty, the default,
  // centres the sheet
  property rect anchorRect: Qt.rect(0, 0, 0, 0)
  default property alias content: body.data

  // Escape, a press outside and the close button
  signal closeRequested

  // -- Implementation --
  readonly property bool _anchored: root.anchorRect.width > 0 || root.anchorRect.height > 0
  readonly property real _parentWidth: root.parent?.width ?? root.sheetWidth
  readonly property real _parentHeight: root.parent?.height ?? root.sheetHeight
  width: Math.min(root.sheetWidth, root._anchored ? root._parentWidth - Widget.spacing * 2 : root._parentWidth)
  height: Math.min(root.sheetHeight, root._anchored ? root._parentHeight - Widget.spacing * 2 : root._parentHeight)
  x: root._anchored ? Math.max(Widget.spacing, Math.min(root._parentWidth - Widget.spacing - root.width, root.anchorRect.x + root.width > root._parentWidth ? root.anchorRect.x + root.anchorRect.width - root.width : root.anchorRect.x)) : (root._parentWidth - root.width) / 2
  y: root._anchored ? Math.max(Widget.spacing, Math.min(root._parentHeight - Widget.spacing - root.height, root.anchorRect.y + root.anchorRect.height + Widget.spacing)) : (root._parentHeight - root.height) / 2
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
