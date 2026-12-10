pragma Singleton
import QtQuick

// Stand-in for the shell's CompositorManager in the layout harness: what a
// compositor can't do (`supports`) and the words for it, and the members
// ScreenEdgeManager reads, each empty (no outputs, no fullscreen).
QtObject {
  property var supports: ({})
  property var backend: null
  property var gapsOut: ({
      "top": 0,
      "bottom": 0,
      "left": 0,
      "right": 0
    })
  property var outputs: []

  function unsupportedNote(capability) {
    return "Not supported here";
  }

  function hasFullscreen(name) {
    return false;
  }

  function refresh() {
  }
}
