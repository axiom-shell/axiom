pragma Singleton
import QtQuick

// Stand-in for the shell's CompositorConfigManager in the layout harness: the
// monitor profile the daemon detected.
QtObject {
  property string monitorProfile: ""
}
