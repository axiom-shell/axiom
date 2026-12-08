pragma Singleton
import QtQuick

// Stand-in for qs.config MenusConfig in the layout harness: every menu hangs
// on an edge.
QtObject {
  // The Menu definition's groups (TargetSettings' menu groups): Placement with its Screen edge
  readonly property var fieldGroups: [
    {
      "title": "Placement",
      "keys": ["edge"],
      "schema": {
        "edge": {
          "type": "string",
          "title": "Screen edge",
          "default": "left",
          "enum": ["top", "bottom", "left", "right"]
        }
      }
    }
  ]

  function isFree(menu) {
    return false;
  }
}
