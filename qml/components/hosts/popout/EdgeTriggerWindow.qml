pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.config
import qs.services.ui
import qs.components.methods
import qs.components.hosts.window

// A thin hover strip on a screen edge that fires `triggered` once the
// pointer has rested on it for `hoverDelay`. Without `takesInput` it stays
// mapped but inert (an unmapped window is deleted, with its GL context)
PanelWindow {
  id: root

  signal triggered

  // The pointer is on the strip (never while it takes no input: a disabled
  // MouseArea keeps its last hover until a leave)
  readonly property bool containsMouse: root.takesInput && mouseArea.containsMouse

  // A ScreenEdge value, shared with bars and popouts
  property int edge: ScreenEdge.Right
  // Along the edge: 0-1 of the free length, plus pixels
  property real position: 0.5
  property real positionOffset: 0

  // Length along the edge: the length of what it opens (its depth across
  // the edge is fixed, ScreenEdge.triggerSize)
  required property int triggerLength
  property int hoverDelay: PopoutsConfig.openDelay
  // The strip hovers and counts; off, it is mapped with no input
  property bool takesInput: true

  // Integrated edge menus' zones (ScreenEdgeManager) move the surfaces this
  // triggers inwards, so the trigger follows: past a zone on its own edge,
  // and along it as the edge's free length shrinks from either end
  readonly property bool _vertical: root.edge === ScreenEdge.Left || root.edge === ScreenEdge.Right
  property real zone: ScreenEdgeManager.sceneOn(root.screen?.name ?? "").edges[ScreenEdge.name(root.edge)].menuZone
  property real startInset: ScreenEdgeManager.sceneOn(root.screen?.name ?? "").edges[root._vertical ? "top" : "left"].menuZone
  property real endInset: ScreenEdgeManager.sceneOn(root.screen?.name ?? "").edges[root._vertical ? "bottom" : "right"].menuZone
  // Its centre along the edge in screen px, overriding the above (NaN:
  // from `position`)
  property real centre: NaN
  // The trigger's centre along the edge, within the free length
  readonly property real _centre: !isNaN(root.centre) ? root.centre : root.startInset + ((root._vertical ? root.screen?.height ?? 0 : root.screen?.width ?? 0) - root.startInset - root.endInset) * root.position + root.positionOffset

  readonly property string layerNamespace: "axiom-edge-trigger"
  WlrLayershell.namespace: root.layerNamespace
  WlrLayershell.layer: slot.layer
  // Whether its host wants it: its slot's `wanted`
  property bool slotWanted: true
  // Mapped while its host wants it, once the windows before it in the stack have mapped
  visible: slot.shown
  LayerSlot {
    id: slot
    window: root
    wanted: root.slotWanted
  }
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  mask: root.takesInput ? null : root._noInput
  property Region _noInput: Region {}
  onTakesInputChanged: {
    if (!root.takesInput)
      hoverTimer.stop();
  }

  // Anchor the attach edge, plus both sides of the perpendicular axis: a
  // wlr-layer-shell margin only takes effect on an anchored edge, and
  // positioning along the edge (the margins below) needs both anchored,
  // not just one, else the surface centers itself.
  anchors {
    left: root.edge !== ScreenEdge.Right
    right: root.edge !== ScreenEdge.Left
    top: root.edge !== ScreenEdge.Bottom
    bottom: root.edge !== ScreenEdge.Top
  }

  implicitWidth: root._vertical ? ScreenEdge.triggerSize : root.triggerLength
  implicitHeight: root._vertical ? root.triggerLength : ScreenEdge.triggerSize

  margins {
    left: root.edge === ScreenEdge.Left ? root.zone : root._vertical ? 0 : Math.max(0, root._centre - root.triggerLength / 2)
    right: root.edge === ScreenEdge.Right ? root.zone : root._vertical ? 0 : Math.max(0, (root.screen?.width ?? 0) - root._centre - root.triggerLength / 2)
    top: root.edge === ScreenEdge.Top ? root.zone : !root._vertical ? 0 : Math.max(0, root._centre - root.triggerLength / 2)
    bottom: root.edge === ScreenEdge.Bottom ? root.zone : !root._vertical ? 0 : Math.max(0, (root.screen?.height ?? 0) - root._centre - root.triggerLength / 2)
  }

  MouseArea {
    id: mouseArea
    anchors.fill: parent
    enabled: root.takesInput
    hoverEnabled: true
    onEntered: hoverTimer.restart()
    onExited: hoverTimer.stop()
  }

  Timer {
    id: hoverTimer
    interval: root.hoverDelay
    onTriggered: {
      if (mouseArea.containsMouse)
        root.triggered();
    }
  }
}
