pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.services.compositor
import qs.services.ui
import qs.components.methods

// Where a layer-shell `window` is on its screen, as LayerManager works it
// out from how every window there asks to be laid out (and reports this
// one's): for surfaces whose fill the blur window draws, the joins in the
// border's stroke and popouts' footprints (PopoutClaim). A window that
// reserves space has an origin only while mapped; one that doesn't has
// one before it maps, where it will go.
QtObject {
  id: root

  required property var window
  // The window's edge: where it's estimated to be while it has no origin
  property int edge: ScreenEdge.Top
  // Its WlrLayershell.layer (an attached property, unreadable from here):
  // bound to its window's slot's `layer`
  property int layer: WlrLayer.Top
  // Where it most likely starts along its edge while it has no origin,
  // when its owner knows better than centred (a bar, BarManager.
  // barStartOn); NaN for centred
  property real estimatedStart: NaN

  readonly property string _outputName: root.window?.screen?.name ?? ""

  // How it asks to be laid out (LayerArrange.arrange's surfaces)
  readonly property var _spec: {
    const w = root.window;
    if (!w || root._outputName === "")
      return null;
    const a = w.anchors, m = w.margins;
    const anchors = {
      "left": !!a.left,
      "right": !!a.right,
      "top": !!a.top,
      "bottom": !!a.bottom
    };
    const vertical = anchors.left !== anchors.right;
    const zone = w.exclusionMode === ExclusionMode.Ignore ? -1 : w.exclusionMode === ExclusionMode.Auto ? (vertical ? w.implicitWidth : w.implicitHeight) : w.exclusiveZone;
    return {
      "outputName": root._outputName,
      "namespace": root.window?.layerNamespace ?? "",
      "layer": LayerManager.layerName(root.layer),
      "anchors": anchors,
      "margins": {
        "left": m.left,
        "right": m.right,
        "top": m.top,
        "bottom": m.bottom
      },
      // Stretched between the edges it's anchored to on both sides
      "width": anchors.left && anchors.right ? 0 : w.implicitWidth,
      "height": anchors.top && anchors.bottom ? 0 : w.implicitHeight,
      "zone": zone,
      "mapped": w.visible
    };
  }
  on_SpecChanged: root._report()
  Component.onCompleted: root._report()
  // Lets go of its window first: the dying window's last changes (it
  // unmaps as its answer goes) must not report it again
  Component.onDestruction: {
    root.window = null;
    LayerManager.dropLayerSpec(root);
  }
  function _report() {
    if (root._spec)
      LayerManager.setLayerSpec(root, root._spec);
    else
      LayerManager.dropLayerSpec(root);
  }

  readonly property var _rect: LayerManager.rectOf(root)
  readonly property var origin: root._rect ? Qt.point(root._rect.x, root._rect.y) : null
  // Its rect on its screen `{ x, y, width, height }` as LayerManager arranges
  // it, null while unknown: `origin` with the layer's size
  // (EdgePlacement.origin)
  readonly property var layerRect: root._rect
  // The window on screen: what of a surface in it shows, BlurShape.clipRect
  readonly property rect screenRect: Qt.rect(root.origin?.x ?? 0, root.origin?.y ?? 0, root.window?.width ?? 0, root.window?.height ?? 0)

  // Where it is, else where it most likely is: on its edge, centred along
  // it (what's reserved at either end roughly balancing). Close enough for
  // which popouts overlap (PopoutManager), never for drawing.
  readonly property point placed: root.origin ?? root._estimate
  readonly property point _estimate: {
    const sw = root.window?.screen?.width ?? 0, sh = root.window?.screen?.height ?? 0;
    const w = root.window?.width ?? 0, h = root.window?.height ?? 0;
    const vertical = root.edge === ScreenEdge.Left || root.edge === ScreenEdge.Right;
    const along = isNaN(root.estimatedStart) ? ((vertical ? sh - h : sw - w) / 2) : root.estimatedStart;
    return Qt.point(vertical ? (root.edge === ScreenEdge.Right ? sw - w : 0) : along, vertical ? along : (root.edge === ScreenEdge.Bottom ? sh - h : 0));
  }

  // Known, or given up on: a surface the blur window backs waits for this
  // before it shows (else its first frames fill and shadow themselves
  // beside backed ones), but never longer than a moment (a window on a
  // screen LayerManager doesn't lay out has no origin). Timed from when
  // the origin went missing, not from mapping: an edge popout waits for
  // this before its window maps.
  readonly property bool settled: root.origin !== null || root._timedOut
  property bool _timedOut: false
  property Timer _timeout: Timer {
    interval: 400
    running: root.origin === null && root.window !== null
    onTriggered: root._timedOut = true
  }
  onOriginChanged: {
    if (root.origin !== null)
      root._timedOut = false;
  }

  // Its watchdog has looked at its window's first frame
  property bool _warned: false
  // A window the backing window backs, drawn before it was placed, shows
  // its chrome beside a fill that isn't there yet (a seam): said once, at
  // its first frame
  property Connections _firstFrame: Connections {
    target: root.window?.contentItem?.Window.window ?? null
    enabled: !root._warned
    function onFrameSwapped() {
      root._warned = true;
      if (root.origin === null && BlurManager.backingOn(root._outputName))
        console.warn(`${root.window?.layerNamespace ?? ""} on ${root._outputName}: drawn before it was placed`);
    }
  }
}
