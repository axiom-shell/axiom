pragma ComponentBehavior: Bound
import QtQuick
import qs.config

// The OSD tile's picture: each enabled OSD as a thin bar at its configured
// edge, position and distance (PlacementSample).
PlacementSample {
  places: OSDConfig.osds.filter(osd => osd.enabled).map(osd => {
    const sideways = osd.edge === "left" || osd.edge === "right";
    return {
      "edge": osd.edge,
      "along": OSDConfig.position(osd),
      "across": osd.detached ? OSDConfig.distance(osd) : 0,
      "width": sideways ? 0.05 : 0.3,
      "height": sideways ? 0.3 : 0.05
    };
  })
}
