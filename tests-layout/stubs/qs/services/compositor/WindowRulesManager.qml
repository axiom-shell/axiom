pragma Singleton
import QtQuick

// Stand-in for the shell's WindowRulesManager in the layout harness: no bar
// hidden by a window rule.
QtObject {
  readonly property var hideBarOn: []
}
