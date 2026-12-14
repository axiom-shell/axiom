pragma Singleton
import QtQuick

// Stand-in for the shell's DevManager in the layout harness: dev mode is off
// (the Settings detail's banner reads `enabled`).
QtObject {
  property bool enabled: false
}
