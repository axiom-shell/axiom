pragma Singleton
import QtQuick
import qs.services.core

// Reader for the Monitors section: the monitor profiles ({ id, name,
// outputs: [MonitorRule] }), edited in Settings › Monitors (MonitorManager) and
// applied on each hotplug by the daemon
QtObject {
  id: root

  readonly property var _c: ConfigManager.live.Monitors

  // A monitor connected or removed as a notification, where no OSD shows
  // `monitor` (OSDConfig.routeOf)
  readonly property bool notify: _c.notify

  // Goes through a string so a config change leaving them unchanged doesn't
  // notify their readers
  readonly property string _profilesJson: JSON.stringify(_c.items)
  readonly property var profiles: JSON.parse(_profilesJson)
}
