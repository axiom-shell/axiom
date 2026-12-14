pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.components.methods

// The Launcher tile's picture: its window at its configured edge, position
// and distance, as wide as its width is of this screen's (PlacementSample).
PlacementSample {
  places: [
    {
      "edge": ScreenEdge.name(LauncherConfig.edge),
      "along": LauncherConfig.position,
      "distance": LauncherConfig.detached ? LauncherConfig.distance : 0,
      "width": Math.min(1, LauncherConfig.width / Math.max(1, Screen.width)),
      "height": 0.4
    }
  ]
}
