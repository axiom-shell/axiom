pragma ComponentBehavior: Bound
import QtQuick
import qs.services.ui

// The jump an open surface makes to where it would open now, shared by
// EdgePopout, ToastStack and FreeMenu: a fullscreen window on its screen
// coming or going, or its screen's auto-hiding bars going out of place or
// back, moves it at once with no animation. `fullscreen` follows
// `fullscreenNow` only while not `occupied`, and at the jump (`snapping`);
// `jumping` is the span a host holds its glide or slide off: from the trigger
// to the tick after the snap.
// `fullscreenNow` is read raw, as the layer service reads it: `_snap` runs in
// the same deferred batch as LayerManager's pass, so the host's placement and
// BlurManager's backing change together, with no frame between (the layer
// service's `hasFullscreen` here would put `_snap` a batch later).
QtObject {
  id: root

  // The surface's screen (a ShellScreen, read as `screen?.name`)
  property var screen
  // The host holds its window (a closing one too): the latch follows only while not
  property bool occupied: false
  // Open and not closing: a change jumps only then
  property bool active: false
  property bool fullscreenNow: false

  property ClosedLatch _latch: ClosedLatch {
    source: root.fullscreenNow
    closed: !root.occupied || root.snapping
  }
  readonly property bool fullscreen: root._latch.value ?? false
  readonly property bool snapping: _snapping
  readonly property bool jumping: _jumping
  property bool _snapping: false
  property bool _jumping: false

  onFullscreenNowChanged: root._jump()
  // The auto-hiding bars on its screen out of place, as a string so it
  // changes only when the set does
  readonly property string _away: ScreenEdgeManager.awayOn(root.screen).join(" ")
  on_AwayChanged: root._jump()
  function _jump() {
    // Closed, it follows anyway; closing, it's on its way out
    if (!root.active)
      return;
    root._jumping = true;
    // Once the latches' sources have followed (its own and its hosts', each
    // closed on `snapping`): this handler can run before their bindings do,
    // and would latch the old value
    Qt.callLater(root._snap); // allowed: settle once the latches' sources follow
  }
  function _snap() {
    root._snapping = true;
    root._snapping = false;
    Qt.callLater(() => root._jumping = false); // allowed: settle `jumping` ends a tick after the snap
  }
}
