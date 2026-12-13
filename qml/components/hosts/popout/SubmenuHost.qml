pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

import qs.components.reusable
import qs.components.methods

// A popout host's submenu (SubPopout, one level deep) and everything the
// two share, the same for a bar popout and an edge popout: what the submenu
// asks of the box (`stretch`, the answer of the submenu's own placement,
// drawn animated), the side it opened on (`openToLeft`), the box at rest it
// attaches to, and what it leaves open in the box's strokes (submenuHole,
// submenuJoinSpan), which the host's EdgeSurface and EdgePlacement take. The
// submenu reads it as its `slot`.
Item {
  id: root

  // The popout host (BarPopouts, EdgePopout: a PopoutWrapperBase)
  required property var wrapper
  required property ShellScreen screen
  // The host's surface (an EdgeSurface: the submenu casts its shadow as
  // it does), the box's content box in its
  // window, and where that window is on screen: null until known
  required property var popupSurface
  property rect boxRect: Qt.rect(0, 0, 0, 0)
  property var popupScreenOrigin: null
  // Glide the stretch (once the host's box has settled)
  property bool animate: false
  // What the host draws its content at (BarPopouts.zoom): the submenu draws
  // its own at the same, so a tray submenu matches its tray popout
  property real zoom: 1

  // The host's EdgePlacement, and how far its coordinates are from its
  // window's along the edge
  required property var geometry
  property real windowShift: 0

  readonly property int edge: root.geometry.edge
  readonly property bool vertical: root.edge === ScreenEdge.Left || root.edge === ScreenEdge.Right
  // The side its submenu opened on (its placement's answer, room included:
  // the arrow points where it opens)
  readonly property bool openToLeft: sub.placement.side === "left"
  // Joined at the bar side, the stroke the box's wall there ran flush into
  // carries on past it, under the submenu
  readonly property bool sideJoined: root.stretch?.joined ?? false

  // The submenu, opened by a PopoutAnchor in the host's content (its
  // window's popoutHost)
  readonly property SubPopout submenu: sub
  readonly property bool open: sub.occupied
  SubPopout {
    id: sub
    screen: root.screen
    host: root.wrapper
    slot: root
  }

  // What an open submenu asks of the box (its placement's `parentStretch`: {
  // top, bottom, joined, startSquareCorner, endSquareCorner, startSquareNear,
  // endSquareNear }), along y in both orientations: submenus open to the left
  // or right. It reaches past the box's top or bottom to carry one longer than
  // its side, and squares its corner where one runs flush to its end, as a
  // pill does for a popout. It grows out before the submenu slides out
  // (`contextReady`), and draws back once it has gone, as a pill does for a
  // popout; a stretch changing while it's out (gliding to a sibling's
  // submenu) glides there.
  readonly property var stretch: root.wrapper.occupied ? sub.placement.parentStretch : null
  property real _progress: root.stretch ? 1 : 0
  Glide on _progress {
    enabled: root.animate
  }
  property real shownStretchTop: root.stretchTop
  property real shownStretchBottom: root.stretchBottom
  Glide on shownStretchTop {
    enabled: root.animate
  }
  Glide on shownStretchBottom {
    enabled: root.animate
  }
  // Whether the box has grown out as far as the submenu asks: it slides
  // out only then (SubPopout)
  readonly property bool contextReady: !root.stretch || (root.stretch.top <= 0 && root.stretch.bottom <= 0) || root._progress >= 1
  // Across a top or bottom edge's box (along a side edge's, the box
  // reaches past its content's ends instead): as asked, and as drawn
  readonly property real stretchTop: root.stretch?.top ?? 0
  readonly property real stretchBottom: root.stretch?.bottom ?? 0
  readonly property real stretchAcross: root.vertical ? 0 : root.stretchTop + root.stretchBottom
  readonly property real shownStretchAcross: root.vertical ? 0 : root.shownStretchTop + root.shownStretchBottom
  // The box at rest, without the stretch: what the submenu attaches to
  readonly property rect attachBox: Qt.rect(root.boxRect.x, root.boxRect.y + root.shownStretchTop, root.boxRect.width, root.boxRect.height - root.shownStretchTop - root.shownStretchBottom)
  // How far down from attachBox's top `item` (in the content) is, the box
  // at rest
  function anchorOffsetOf(item) {
    return item.mapToItem(root.popupSurface.contentBox, 0, 0).y - root.shownStretchTop;
  }

  // Set by the submenu, in the host's window: the stroke it covers on the
  // box's side and, joined to the box's bar side, the stretch of the stroke
  // it joins that it covers beside the box ({ start, end }, x)
  property var submenuHole: null
  property var submenuJoinSpan: null
  // The hole a submenu leaves in the box's side follows it sliding, in
  // its own window: shown in the host's only once that one commits again
  onSubmenuHoleChanged: nudge.burst()
  FrameNudge {
    id: nudge
    parent: root.wrapper.window?.contentItem ?? null
  }

  // ...and for the host's EdgePlacement, in its coordinates along the
  // edge: the stretch of the stroke a joined submenu covers beside the box,
  // and the pill reach under it as it slides (its drawn stretch)
  readonly property var joinSpan: root.submenuJoinSpan ? {
    "start": root.submenuJoinSpan.start - root.windowShift,
    "end": root.submenuJoinSpan.end - root.windowShift
  } : null
  readonly property var submenuReach: sub.placement.drawn.stretch[0] ?? null

  // For the host's surface: its stroke holes (the submenu's opening in the
  // box's side, and joined at the bar side, the fillet there)
  readonly property var strokeHoles: root.popupSurface.submenuHoles(root.submenuHole, root.sideJoined, root.openToLeft)
}
