pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.reusable
import qs.components.content.base
import qs.components.methods

// An editor's settings box inside the page: one InspectorCard with a header
// (title, close), its tabs (`tabModel`) under that while it has some, and the
// body under them, as tall as its body up to `maxHeight` (then the body
// scrolls). Placed beside its `anchorRect` (flipped to the other side where the
// right lacks room; a popdown under it) once, when it is built (in a parent not
// yet sized, once it has a size), then left
// there: the anchor moving (a canvas pan or zoom, the chips scrolling) doesn't
// move it, a new body or tab inside it doesn't; dragged by its header row (not
// its tabs, not its body) it moves, kept inside the parent, and the parent
// shrinking or the box growing pushes it back in (the spot is kept, so it
// returns when there is room again); a docked sheet doesn't drag. A plain
// Item filling its parent, never a window: it takes no input outside its
// box and no focus itself (the host gives it focus), and asks to close
// (`closeRequested`) on Escape, its close button and, a popdown, a click
// outside;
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
  // A rect in the parent's pixels it opens beside; empty, it opens at the top left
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

  // The spot its anchor gives, read when it opens
  readonly property point _anchorSpot: root.popdown ? Qt.point(root._under.x, root._under.y) : Qt.point(root._floatX, root.anchorRect.y)
  // Where it was placed when it opened, then where it was dragged to
  property bool _placed: false
  property point _spot
  property bool _alive: true

  // Once, a tick after build, and not before the parent has a size (a spot read at 0 × 0 is clamped to the top left)
  function _place() {
    if (root._alive && !root._placed && root.width > 0 && root.height > 0) {
      root._spot = root._anchorSpot;
      root._placed = true;
    }
  }

  function _keptInside(spot) {
    return Qt.point(Math.max(Widget.spacing, Math.min(root.width - Widget.spacing - box.width, spot.x)), Math.max(Widget.spacing, Math.min(root.height - Widget.spacing - box.height, spot.y)));
  }

  // Where the box shows: its spot, kept inside
  readonly property point _keptSpot: root._keptInside(root._placed ? root._spot : root._anchorSpot)

  anchors.fill: parent

  Component.onCompleted: Qt.callLater(root._place)
  Component.onDestruction: root._alive = false

  // A parent sized after the build places it then, a tick later as at build
  onWidthChanged: {
    if (!root._placed)
      Qt.callLater(root._place);
  }
  onHeightChanged: {
    if (!root._placed)
      Qt.callLater(root._place);
  }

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
    radius: Style.radius
    scrollKey: root.scrollKey
    width: root.docked ? root.width : Math.min(root.maxWidth, root.width - Widget.spacing * 2)
    height: root.docked ? root.height : Math.min(root.maxHeight, box.fullHeight)
    x: root.docked ? 0 : root._keptSpot.x
    y: root.docked ? 0 : root._keptSpot.y

    header: [
      Item {
        Layout.fillWidth: true
        implicitHeight: headerRow.implicitHeight

        DragArea {
          id: headerDrag
          objectName: "sheetHeaderDrag"
          anchors.fill: parent
          visible: !root.docked
          threshold: 2

          property point _from
          property point _press

          onDragStarted: (x, y) => {
            headerDrag._from = Qt.point(box.x, box.y);
            headerDrag._press = headerDrag.mapToItem(root, x, y);
          }
          onDragMoved: (x, y) => {
            const at = headerDrag.mapToItem(root, x, y);
            root._spot = root._keptInside(Qt.point(headerDrag._from.x + at.x - headerDrag._press.x, headerDrag._from.y + at.y - headerDrag._press.y));
            root._placed = true;
          }
        }

        RowLayout {
          id: headerRow
          anchors.fill: parent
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
