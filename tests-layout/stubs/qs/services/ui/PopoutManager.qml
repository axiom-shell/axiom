pragma Singleton
import QtQuick

// Stand-in for the shell's PopoutManager in the layout harness: no popout
// open.
QtObject {
  readonly property var entries: []
}
