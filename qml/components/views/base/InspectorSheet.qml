pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.reusable
import qs.components.content.base
import qs.components.methods

// An editor's settings box inside the page, beside the selection (an
// `anchorRect` in the parent's pixels): one InspectorCard with a header (title,
// pin, close) and the body under it, flipped to the anchor's other side and
// kept inside the parent when it would pass an edge, as tall as its body up to
// `maxHeight` (then the body scrolls). While `pinned` it is the parent's right
// column of `dockedWidth` instead, at full height (the host reserves that
// column). A plain Item filling its parent, never a window: it takes no input
// outside its box and no focus itself (the host gives it focus), and asks to
// close (`closeRequested`) on Escape, its close button and, a popdown, a click
// outside, while `closable`;
// the page owns whether it is shown and builds the sheet only while it is
// (a StreamedLoader with `wanted`), so nothing hangs about hidden.
// Not `pinnable`, it is a popdown: no pin, the box under the anchor
// (Utils.spotUnder, as PageSheet) and a left click outside it closes it
// (`closeRequested`) while `closable`, and is taken.
// Children go in the body, under the header.
Item {
  id: root

  // -- Public API --
  property bool shown: true
  property bool pinned: false
  // False for a popdown (see above)
  property bool pinnable: true
  property string title: ""
  property string icon: ""
  // The body's scroll position is kept under this key
  property string scrollKey: ""
  // The header shows Close; without it Escape passes on to the host
  property bool closable: true
  // A rect in the parent's pixels to sit beside; empty, it sits at the top left
  property rect anchorRect: Qt.rect(0, 0, 0, 0)
  property real maxWidth: Widget.textPx(340)
  property real maxHeight: root.height - Widget.spacing * 2
  // The width of the right column while pinned
  property real dockedWidth: root.maxWidth
  default property alias content: box.content

  signal pinRequested(bool pinned)
  signal closeRequested

  // -- Implementation --
  readonly property var _under: Utils.spotUnder(root.anchorRect, Qt.size(box.width, box.height), Qt.size(root.width, root.height), Widget.spacing)
  readonly property real _floatX: {
    if (!root.pinnable)
      return root._under.x;
    const right = root.anchorRect.x + root.anchorRect.width + Widget.spacing;
    const left = root.anchorRect.x - Widget.spacing - box.width;
    const x = right + box.width > root.width - Widget.spacing ? left : right;
    return Math.max(Widget.spacing, Math.min(root.width - Widget.spacing - box.width, x));
  }

  anchors.fill: parent

  Keys.onEscapePressed: event => {
    if (root.closable)
      root.closeRequested();
    else
      event.accepted = false;
  }

  // A popdown, while closable: a click outside the box closes it and reaches nothing else
  Pressable {
    tabStop: false
    tinted: false
    visible: !root.pinnable && root.closable && box.visible
    onClicked: root.closeRequested()
  }

  InspectorCard {
    id: box

    visible: root.shown
    takesInput: true
    shadowed: !root.pinned
    outlined: !root.pinned
    radius: root.pinned ? 0 : Style.radiusOuter
    scrollKey: root.scrollKey
    width: root.pinned ? root.dockedWidth : Math.min(root.maxWidth, root.width - Widget.spacing * 2)
    height: root.pinned ? root.height : Math.min(root.maxHeight, box.fullHeight)
    x: root.pinned ? root.width - root.dockedWidth : root._floatX
    y: root.pinned ? 0 : root.pinnable ? Math.max(Widget.spacing, Math.min(root.height - Widget.spacing - box.height, root.anchorRect.y)) : root._under.y

    header: RowLayout {
      id: headerRow
      Layout.fillWidth: true
      spacing: Widget.spacing

      CardHeader {
        title: root.title
        icon: root.icon
        showActions: false
      }

      SquareIconButton {
        visible: root.pinnable
        iconText: "push_pin"
        kind: root.pinned ? "primary" : "tonal"
        tooltipText: root.pinned ? I18n.tr("Unpin") : I18n.tr("Pin")
        onClicked: root.pinRequested(!root.pinned)
      }

      SquareIconButton {
        visible: root.closable
        iconText: "close"
        tooltipText: I18n.tr("Close")
        onClicked: root.closeRequested()
      }
    }
  }

  // The docked edge: the box's outline on its left side only, a sibling so it never lands in the body
  Rectangle {
    visible: root.pinned && box.visible
    x: box.x
    y: box.y
    width: Style.hairline
    height: box.height
    color: Style.borderSubtle
  }
}
