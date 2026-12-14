pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.components.methods

// The Notifications tile's picture: a toast at its configured edge and
// position, as wide as its width is of this screen's (PlacementSample).
PlacementSample {
  places: [
    {
      "edge": ScreenEdge.name(NotificationsConfig.edge),
      "along": NotificationsConfig.position,
      "distance": 0,
      "width": Math.min(1, NotificationsConfig.width / Math.max(1, Screen.width)),
      "height": 0.14
    }
  ]
}
