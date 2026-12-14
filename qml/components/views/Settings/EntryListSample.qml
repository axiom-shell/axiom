pragma ComponentBehavior: Bound
import QtQuick

// A section's list of entries as one picture (the Dock and OSD tiles', as
// EntryListCard is their card): each enabled entry of `savedEntries` as a box
// `length` along its edge and `depth` across it (fractions of the screen) at
// its configured edge, position and, detached, distance, as `position` and
// `distance` (its reader's) read them (PlacementSample).
PlacementSample {
  id: root

  // The saved entries (DockConfig.docks, OSDConfig.osds)
  required property var savedEntries
  // Where an entry sits along its edge, 0-1, and how far it is held off it, 0-0.5
  // (its reader's position(entry) and distance(entry))
  required property var position
  required property var distance
  required property real length
  required property real depth

  places: root.savedEntries.filter(entry => entry.enabled).map(entry => {
    const sideways = entry.edge === "left" || entry.edge === "right";
    return {
      "edge": entry.edge,
      "along": root.position(entry),
      "distance": entry.detached ? root.distance(entry) : 0,
      "width": sideways ? root.depth : root.length,
      "height": sideways ? root.length : root.depth
    };
  })
}
