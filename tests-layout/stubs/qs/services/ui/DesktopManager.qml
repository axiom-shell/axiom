pragma Singleton
import QtQuick

// Stand-in for the shell's DesktopManager in the layout harness: the monitors
// the desktop editor offers (a test sets `targets`: [{ key, label }]) and the
// one selected.
QtObject {
  property var targets: []
  property string selectedTarget: "primary"

  function selectTarget(key) {
    selectedTarget = key;
  }
}
