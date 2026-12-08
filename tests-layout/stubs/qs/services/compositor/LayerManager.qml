pragma Singleton
import QtQuick

// Stand-in for the shell's LayerManager in the layout harness: no layer
// rects, nothing reserved.
QtObject {
  property var rects: ({})
  property var reserved: ({})
}
