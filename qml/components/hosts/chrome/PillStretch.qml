pragma ComponentBehavior: Bound
import QtQuick

import qs.components.reusable

// Publishes a surface's pill (or island) stretch (`restStretch`), its
// openings and its end reaches to the bar it stands on (`container`, a
// BarContainer): it registers itself there (setPublisher) while it has one
// and drops off when the bar changes or this goes, and the bar's `drawn`
// reads `stretch`, `openings` and `endReaches` by binding, so nothing is
// sent.
//
// The pace is the surface's own: the pill grows out to the stretch
// (`progress`, animFast) before the surface slides out onto it (`ready`),
// and draws back once the surface has gone (the stretch cleared), so the
// two never drift apart. The bar draws what it's published, as published: it
// animates none of it. A stretch changing while it's out (a switch in
// place, a resize) glides there. Its ends follow the surface as it is drawn
// (`startShift`, `endShift`), as its `opening` does, outside that glide.
QtObject {
  id: root

  property var container: null
  // The stretch asked of the pill it stands on at rest (pill space: `{
  // barId, pillId, start, end, ... }`, px from that pill's start, with the
  // flags EdgeAttach.place gives it), and that pill (`{ id, start, end }`,
  // screen px)
  property var restStretch: null
  property var restPill: null
  // Where the surface covers the pill's (or island's) far stroke, along
  // the bar ({ start, end }), left open there
  property var opening: null
  // How far its surface is drawn off its rest place at its start and its end,
  // px along: added to the published stretch's ends, so it follows the
  // surface as its `opening` does
  property real startShift: 0
  property real endShift: 0
  // A pill asked to run from an end of the bar ({ atStart, to, straight },
  // BarPills.endReaches), grown there if there's none: a surface joining
  // this bar from the perpendicular edge. Published as given: it follows the
  // surface along its slide itself (EdgePlacement's join contact), so it holds nothing back.
  property var endReach: null
  // The stretch follows its surface along a slide by itself (a submenu's
  // pill reach, published as its outer wall is drawn): drawn as published, at once
  property bool tracks: false

  // Whether its surface is to show (open, not closing): set by the host
  property bool open: false
  // Whether the pill has grown out to the stretch, so the surface may slide
  // out onto it. Once ready it holds while the surface stays open, so a
  // stretch changing meanwhile (a switch in place, a resize) never pulls
  // the surface back.
  readonly property bool ready: root._latched || (root._armed && root._readyNow)
  readonly property bool _readyNow: !root.container || !root.restStretch || root.progress >= 1
  // Open for a turn of the event loop: a host's stretch comes in with its
  // content, in the same pass that opens it, so it's judged only after
  property bool _armed: false
  property bool _latched: false
  function _relatch() {
    // Gone meanwhile
    if (!root)
      return;
    if (!root.open) {
      root._armed = false;
      root._latched = false;
    } else if (root._armed && root._readyNow) {
      root._latched = true;
    }
  }
  onOpenChanged: {
    if (!root.open) {
      root._relatch();
      return;
    }
    // One asked for just before it opened again, while drawing back
    root._take();
    Qt.callLater(() => { // allowed: settle the surface's content arrives in the pass that opens it
      if (!root || !root.open)
        return;
      root._armed = true;
      root._relatch();
    });
  }
  // Later: it changes while `ready` is being evaluated
  on_ReadyNowChanged: Qt.callLater(root._relatch) // allowed: settle `ready` is being evaluated

  // How far out the pill is toward the stretch it shows (0..1): out while
  // there's a stretch, back once it clears
  property real progress: root.restStretch && root.container ? 1 : 0
  Glide on progress {
    enabled: !root.tracks
  }
  // Once out, its ends glide to a new stretch only where `glides` is set: off
  // where the surface's box eases its own size (an edge popout's), so the pill
  // follows it as published rather than chasing it with a second ease
  property bool glides: true
  // The stretch it shows: the one asked for, kept while it draws back
  // after that clears
  property var _shown: null
  // The stretch has cleared: its ends draw back to the pill's own
  property bool _drawingBack: false
  // Whether the ends glide to where they are asked next: out and back always
  // (the pill eases out before the surface slides, and back after), a change
  // while out only where `glides`. Decided as the stretch changes, before the
  // ends are asked to move
  property bool _endsGlide: false
  // The ends in px from the rest pill's start: from the pill's own to the
  // stretch's and back; as published while it tracks
  readonly property real _pillLength: root.restPill ? root.restPill.end - root.restPill.start : 0
  property real _shownStart: root._drawingBack || !root._shown ? 0 : root._shown.start
  property real _shownEnd: root._drawingBack || !root._shown ? root._pillLength : root._shown.end
  Glide on _shownStart {
    enabled: !root.tracks && root._endsGlide
  }
  Glide on _shownEnd {
    enabled: !root.tracks && root._endsGlide
  }
  // A closing surface never moves, so neither does its stretch: one asked for
  // while it closes is left out (its content unloading may move its box
  // for a pass, which drew the pill back toward another one), unless it
  // tracks its surface or nothing shows yet
  function _take() {
    if (!root.restStretch || !root.open && !root.tracks && root._shown)
      return;
    root._endsGlide = root.glides || root._drawingBack || root.progress < 1;
    root._drawingBack = false;
    root._shown = root.restStretch;
  }
  onRestStretchChanged: {
    if (!root.restStretch) {
      root._endsGlide = true;
      root._drawingBack = true;
    }
    root._take();
  }
  onProgressChanged: {
    if (root.progress <= 0 && !root.restStretch)
      root._shown = null;
  }
  // What it publishes: the stretch as drawn, its ends in px from the rest
  // pill's start; the opening and the end reach, each as a list of what
  // there is
  readonly property var _drawn: {
    const shown = root._shown;
    if (!shown || !root.restPill || root.progress <= 0)
      return null;
    return Object.assign({}, shown, {
      "start": root._shownStart + root.startShift,
      "end": root._shownEnd + root.endShift
    });
  }
  readonly property var stretch: root._drawn
  readonly property var openings: root.opening ? [root.opening] : []
  readonly property var endReaches: root.endReach ? [root.endReach] : []

  // The bar it is registered with: members at rest, the values it
  // publishes read by binding
  property var _registered: null
  function _register() {
    if (root._registered === root.container)
      return;
    root._unregister();
    root._registered = root.container;
    root._registered?.setPublisher(root, root);
  }
  function _unregister() {
    try {
      root._registered?.dropPublisher(root);
    } catch (e) {
      // The bar went first (a reload)
    }
    root._registered = null;
  }
  onContainerChanged: root._register()
  Component.onCompleted: root._register()
  Component.onDestruction: root._unregister()
}
