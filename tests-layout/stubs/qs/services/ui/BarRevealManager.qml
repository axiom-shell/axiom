pragma Singleton
import QtQuick

// Stand-in for the shell's BarRevealManager in the layout harness: no bar
// pinned.
QtObject {
  readonly property var pinned: ({})
}
