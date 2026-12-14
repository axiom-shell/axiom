pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.components.methods
import qs.components.reusable
import qs.services.compositor

// The Monitors tile's picture: the saved arrangement of the connected set
// (the profile the daemon matched to the connected set,
// CompositorConfigManager.monitorProfile, else the first saved one;
// MonitorManager would build a new one from the live outputs, which the tile
// doesn't read), each placed output as a box (a MonitorMap); no saved profile
// shows one 16:9 stand-in.
Item {
  id: root

  readonly property var _profile: (CompositorConfigManager.monitorProfile !== "" ? MonitorsConfig.profiles.find(p => p.name === CompositorConfigManager.monitorProfile) : undefined) ?? MonitorsConfig.profiles[0]
  readonly property var _placed: (_profile?.outputs ?? []).filter(rule => MonitorLayout.isPlaced(rule))
  readonly property var _rects: _profile ? _placed.map(rule => MonitorLayout.ruleRect(rule, null)) : MonitorLayout.fillMissing([null])

  enabled: false

  MonitorMap {
    anchors.fill: parent
    rects: root._rects
    model: root._rects
    margin: Widget.px(2)

    delegate: Rectangle {
      radius: Style.radius
      color: Style.surfaceRaised
      border.color: Style.borderStrong
    }
  }
}
