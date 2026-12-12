pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.reusable
import qs.components.content.base
import qs.components.methods

// An editor's settings box inside the page, beside the selection (an
// `anchorRect` in the parent's pixels): one InspectorCard with a header (title,
// close), its tabs (`tabModel`) under that while it has some, and the body under
// them, flipped to the anchor's other side and kept
// inside the parent when it would pass an edge, as tall as its body up to
// `maxHeight` (then the body scrolls). A plain Item filling its parent, never a
// window: it takes no input outside its box and no focus itself (the host gives
// it focus), and asks to close (`closeRequested`) on Escape, its close button
// and, a popdown, a click outside;
// the page owns whether it is shown and builds the sheet only while it is
// (a StreamedLoader with `wanted`), so nothing hangs about hidden.
// A `popdown`: the box under the anchor (Utils.spotUnder, as PageSheet) and a
// left click outside it closes it (`closeRequested`), and is taken.
// A `docked` sheet is laid in its place, not over the page: the box fills the
// sheet (not solid, no shadow, no Close, no `takesInput`: nothing lies under it
// to shield) and Escape passes on.
// It is always shown, so nothing opens, closes or focuses it and it needs no
// host. Docking suits a short, wide canvas (the bar board) whose popup hid only
// empty page; pages and menus fill their canvas, so they keep popups.
// Children go in the body, under the header.
Item {
  id: root

  // -- Public API --
  property bool shown: true
  // A popdown (see above)
  property bool popdown: false
  // Laid in its place, not over the page (see above)
  property bool docked: false
  property string title: ""
  property string icon: ""
  // The body's scroll position is kept under this key
  property string scrollKey: ""
  property var tabModel: []
  property int tabIndex: 0
  // Tab indices with unsaved edits (a dot after their label)
  property var tabMarked: []
  // A rect in the parent's pixels to sit beside; empty, it sits at the top left
  property rect anchorRect: Qt.rect(0, 0, 0, 0)
  property real maxWidth: Widget.textPx(340)
  property real maxHeight: root.height - Widget.spacing * 2
  // The body's visible height, for an empty state placed in it (TitledCard's)
  readonly property real bodyHeight: box.scroll?.availableHeight ?? 0
  default property alias content: box.content

  signal closeRequested
  signal tabClicked(int index)

  // -- Implementation --
  readonly property var _under: Utils.spotUnder(root.anchorRect, Qt.size(box.width, box.height), Qt.size(root.width, root.height), Widget.spacing)
  readonly property real _floatX: {
    if (root.popdown)
      return root._under.x;
    const right = root.anchorRect.x + root.anchorRect.width + Widget.spacing;
    const left = root.anchorRect.x - Widget.spacing - box.width;
    const x = right + box.width > root.width - Widget.spacing ? left : right;
    return Math.max(Widget.spacing, Math.min(root.width - Widget.spacing - box.width, x));
  }

  anchors.fill: parent

  Keys.onEscapePressed: event => {
    if (root.docked)
      event.accepted = false;
    else
      root.closeRequested();
  }

  // A popdown: a click outside the box closes it and reaches nothing else
  Pressable {
    tabStop: false
    tinted: false
    visible: root.popdown && box.visible
    onClicked: root.closeRequested()
  }

  InspectorCard {
    id: box

    visible: root.shown
    solid: !root.docked
    takesInput: !root.docked
    shadowed: !root.docked
    outlined: true
    radius: root.docked ? Style.radius : Style.radiusOuter
    scrollKey: root.scrollKey
    width: root.docked ? root.width : Math.min(root.maxWidth, root.width - Widget.spacing * 2)
    height: root.docked ? root.height : Math.min(root.maxHeight, box.fullHeight)
    x: root.docked ? 0 : root._floatX
    y: root.docked ? 0 : root.popdown ? root._under.y : Math.max(Widget.spacing, Math.min(root.height - Widget.spacing - box.height, root.anchorRect.y))

    header: [
      RowLayout {
        id: headerRow
        Layout.fillWidth: true
        spacing: Style.space1

        CardHeader {
          id: header
          title: root.title
          icon: root.icon
          showActions: false
        }

        SquareIconButton {
          iconText: "close"
          visible: !root.docked
          tooltipText: I18n.tr("Close")
          onClicked: root.closeRequested()
        }
      },
      StyledTabBar {
        objectName: "sheetTabs"
        visible: root.tabModel.length > 0
        Layout.fillWidth: true
        Layout.topMargin: Widget.spacing
        scrollable: true
        tabs: root.tabModel
        marked: root.tabMarked
        currentIndex: root.tabIndex
        onTabClicked: index => root.tabClicked(index)
      }
    ]
  }
}
