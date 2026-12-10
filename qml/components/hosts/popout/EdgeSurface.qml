pragma ComponentBehavior: Bound
import QtQuick

import qs.config
import qs.components.reusable
import qs.components.methods
import qs.components.methods.chrome
import qs.components.hosts.chrome

// An AttachedSurface growing out of a screen edge, wired from its
// EdgePlacement (`geometry`) and, for a host with submenus, its
// SubmenuHost: whether it's detached, runs straight off its edge, how its
// ends join or run flush, its backfill, who fills it (the blur window, or
// itself: solid while blur is paused for a fullscreen window, and the part
// of a detached box over the bars as it slides in, ownFillRect), how it
// casts its shadow, what's left open in its strokes and shadow under a
// submenu, the corners a submenu squares, and its BlurShape. The same for bar popouts, edge
// popouts and docks: hosts set where it is, its box, `active`, colours and
// content.
AttachedSurface {
  id: root

  // Its EdgePlacement
  required property var geometry
  property var submenu: null
  // Its window's screen name and whether it shows, for its BlurShape
  property string screenName: ""
  property bool windowShown: false
  // Clipped there, in screen coordinates (BlurShape.clipRect)
  property var blurClip: null
  // Animate the corners a submenu squares (once the host has settled)
  property bool animateShape: false
  // The rank its BlurShape paints at (BlurShape.paintRank): the toast
  // stack's attached box sets its own
  property int paintRank: PaintOrder.rankOf("surface")

  edge: root.geometry.edge
  castShadow: true
  connectorGap: root.geometry.connectorGap
  detached: root.geometry.attachDetached
  straight: root.geometry.straight
  startJoined: root.geometry.place.startJoined
  endJoined: root.geometry.place.endJoined
  startFlush: root.geometry.place.startFlush
  endFlush: root.geometry.place.endFlush
  startStraightJoin: root.geometry.startStraightJoin
  endStraightJoin: root.geometry.endStraightJoin
  startAttachFilletRadius: root.geometry.startFillet
  endAttachFilletRadius: root.geometry.endFillet
  backfill: root.geometry.backfill

  // Over the bars it draws its box itself, in its coordinates: the split's
  // `over` less the window's origin and its own position, the same origin
  // and position its BlurShape's place reads, so the part over the bars and
  // the cut move together
  ownFillRect: root.geometry.overBars ? PopoutGeometry.offset([root.geometry.overBars.over], {
    "x": -((root.geometry.origin?.x ?? 0) + root.x),
    "y": -((root.geometry.origin?.y ?? 0) + root.y)
  })[0] : null

  backed: root.geometry.backed
  opaque: root.geometry.opaque
  shadowLook: root.geometry.shadowLook

  // Under a submenu: its opening in the box's side, and the fillet where it
  // joins the bar side
  strokeHoles: root.submenu?.strokeHoles ?? []
  // Square where a submenu runs flush to the box's end, or (a detached
  // box) its near corner
  readonly property var _side: root.submenu?.side ?? null
  startCornerRadius: root._side?.squareStartCorner ? 0 : root.cornerRadius
  endCornerRadius: root._side?.squareEndCorner ? 0 : root.cornerRadius
  startNearRadius: root._side?.squareStartNear ? 0 : Appearance.borderRadius
  endNearRadius: root._side?.squareEndNear ? 0 : Appearance.borderRadius
  Glide on startCornerRadius {
    enabled: root.animateShape
  }
  Glide on endCornerRadius {
    enabled: root.animateShape
  }
  Glide on startNearRadius {
    enabled: root.animateShape
  }
  Glide on endNearRadius {
    enabled: root.animateShape
  }
  // Joined at the bar side, the stroke its wall there ran flush into
  // carries on past it, under the submenu
  flushStartThrough: !((root.submenu?.sideJoined ?? false) && root.submenu.openToLeft)
  flushEndThrough: !((root.submenu?.sideJoined ?? false) && !root.submenu.openToLeft)

  BlurShape {
    source: root
    screen: root.screenName
    x: (root.geometry.origin?.x ?? 0) + root.x
    y: (root.geometry.origin?.y ?? 0) + root.y
    shown: root.backed && root.windowShown && !root.hollow
    clipRect: root.blurClip
    overBars: root.geometry.overBars
    paintRank: root.paintRank
  }
}
