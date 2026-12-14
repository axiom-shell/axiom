pragma ComponentBehavior: Bound
import QtQuick
import qs.config

// The Dock tile's picture: each enabled dock as a bar (EntryListSample).
EntryListSample {
  savedEntries: DockConfig.docks
  position: dock => DockConfig.position(dock)
  distance: dock => DockConfig.distance(dock)
  length: 0.4
  depth: 0.08
}
