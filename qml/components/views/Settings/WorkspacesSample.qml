pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.components.views.base

// The Workspaces tile's picture: the workspace grid, boardColumns by
// boardRows cells (a LayoutSchematic).
Item {
  id: root

  enabled: false

  LayoutSchematic {
    anchors.fill: parent
    modules: Array.from({
      "length": WorkspacesConfig.boardColumns * WorkspacesConfig.boardRows
    }, (cell, index) => ({
          "place": {
            "x": index % WorkspacesConfig.boardColumns,
            "y": Math.floor(index / WorkspacesConfig.boardColumns),
            "w": 1,
            "h": 1
          }
        }))
  }
}
