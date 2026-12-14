pragma ComponentBehavior: Bound
import QtQuick
import qs.config

// The Dock tile's picture: each enabled dock as a bar at its configured
// edge, position and distance (PlacementSample).
PlacementSample {
  places: DockConfig.docks.filter(dock => dock.enabled).map(dock => {
    const sideways = dock.edge === "left" || dock.edge === "right";
    return {
      "edge": dock.edge,
      "along": DockConfig.position(dock),
      "across": dock.detached ? DockConfig.distance(dock) : 0,
      "width": sideways ? 0.08 : 0.4,
      "height": sideways ? 0.4 : 0.08
    };
  })
}
