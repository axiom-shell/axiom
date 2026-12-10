pragma Singleton
import QtQuick

// Stand-in for qs.config MenusConfig in the layout harness: a menu is free
// when its placement says so, and the schema's labels.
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

  readonly property var placementLabels: ({
      "edge": "Edge",
      "strip": "Strip",
      "free": "Free"
    })
  readonly property var edgeLabels: ({
      "top": "Top",
      "bottom": "Bottom",
      "left": "Left",
      "right": "Right"
    })
  readonly property var freeAnchorLabels: ({
      "centre": "Center",
      "cursor": "Cursor",
      "placed": "Placed"
    })

  function isFree(menu) {
    return menu?.placement === "free";
  }
}
