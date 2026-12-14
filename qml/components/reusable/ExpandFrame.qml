pragma ComponentBehavior: Bound
import QtQuick

import qs.config

// A card box that grows out of a rect (`from`: [x, y, w, h] px in this
// frame, null for the whole frame) to the frame less `inset` on every side,
// and shrinks back into `from` on collapse() (the modules or tiles behind it
// stay dimmed). open(from) first puts the box on `from` un-animated, then
// grows it, and `settled` fires once it is grown; collapse(), an outside
// click or Escape in a user shrinks it, `closed` fires and it is hidden. Its
// children sit at the grown box's place whatever the box's, at the grown
// size, so they lay out once and the box only reveals them. The keyboard
// goes to the frame on open (or to `focusHolder`) and back to where it was on
// collapse().
Item {
  id: root

  // Where the grow starts and the shrink ends: [x, y, w, h] px, or null for
  // the whole frame
  property var from: null
  // The room left around the grown box
  property real inset: Widget.spacing
  // Growing or grown (false from collapse() until the next open(), and on
  // the tick open() puts the box on `from`)
  readonly property bool shown: root._grown
  // What takes the keys when open() hands them over, at its tick (null: the frame)
  property Item focusHolder: null
  // The children: at the grown box's place
  default property alias content: slot.data

  signal closed
  signal settled

  // -- Implementation --
  property bool _grown: false
  // Hidden until opened and again once shrunk
  property bool _present: false
  // Animates the box only once it's been put on `from`
  property bool _animate: false
  // Where the keyboard was before, given back on collapse
  property var _focusBefore: null

  readonly property var _from: root.from ?? [0, 0, root.width, root.height]

  visible: root._present

  function open(from) {
    root.from = from;
    root._animate = false;
    root._grown = false;
    root._present = true;
    Qt.callLater(() => {
      root._animate = true;
      root._grown = true;
      glideTimeout.restart();
      root._focusBefore = root.Window.window?.activeFocusItem ?? null;
      (root.focusHolder ?? root).forceActiveFocus();
    });
  }

  function collapse() {
    if (!root._grown)
      return;
    root._grown = false;
    glideTimeout.restart();
    // The keys leave the hidden frame: given back to a scope it sits in, they would come back to it
    root.focus = false;
    if (root.focusHolder)
      root.focusHolder.focus = false;
    if (root._focusBefore)
      root._focusBefore.forceActiveFocus();
    root._focusBefore = null;
  }

  // The glide has ended: grown (settled), or back in `from` (hidden)
  Timer {
    id: glideTimeout
    interval: Appearance.animNormal
    onTriggered: {
      if (root._grown) {
        root.settled();
        return;
      }
      root._present = false;
      root.closed();
    }
  }

  // Clicks around the box don't reach the faded modules
  Pressable {
    tabStop: false
    tinted: false
    enabled: root.visible
    onClicked: root.collapse()
  }

  Surface {
    id: box
    tone: "surface"
    // Opaque over the dimmed modules, and outlined even in a menu without
    // module borders, as it floats over them
    solid: true
    outlined: true
    x: root.shown ? root.inset : root._from[0]
    y: root.shown ? root.inset : root._from[1]
    width: root.shown ? root.width - root.inset * 2 : root._from[2]
    height: root.shown ? root.height - root.inset * 2 : root._from[3]
    opacity: root.shown ? 1 : 0
    clip: true

    Glide on x {
      enabled: root._animate
      duration: Appearance.animNormal
    }
    Glide on y {
      enabled: root._animate
      duration: Appearance.animNormal
    }
    Glide on width {
      enabled: root._animate
      duration: Appearance.animNormal
    }
    Glide on height {
      enabled: root._animate
      duration: Appearance.animNormal
    }
    Glide on opacity {
      enabled: root._animate
    }

    // Takes clicks inside the box, so only those outside collapse it (and
    // keeps the arrow over it: the outside Pressable's hand stops here)
    MouseArea {
      objectName: "insideSink"
      anchors.fill: parent
      cursorShape: Qt.ArrowCursor
    }

    // At the grown box's place whatever the box's, so it never moves
    Item {
      id: slot
      x: root.inset - box.x
      y: root.inset - box.y
      width: root.width - root.inset * 2
      height: root.height - root.inset * 2
    }
  }
}
