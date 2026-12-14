pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.components.methods
import qs.components.reusable
import qs.services.compositor

// The Monitors tile's picture: the saved arrangement of the connected set
// (the profile MonitorManager would open: the detected one's name, else the
// first), each placed output as a box (a MonitorMap); no saved profile shows
// one 16:9 stand-in.
Item {
  id: root

  readonly property var _profile: (CompositorConfigManager.monitorProfile !== "" ? MonitorsConfig.profiles.find(p => p.name === CompositorConfigManager.monitorProfile) : undefined) ?? MonitorsConfig.profiles[0]
  // Outputs that take part, as MonitorManager.placedRules
  readonly property var _placed: (_profile?.outputs ?? []).filter(rule => !rule.disabled && !rule.mirror)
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
