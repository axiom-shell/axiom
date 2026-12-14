pragma ComponentBehavior: Bound
import QtQuick
import qs.config

// The OSD tile's picture: each enabled OSD as a thin bar (EntryListSample).
EntryListSample {
  savedEntries: OSDConfig.osds
  position: osd => OSDConfig.position(osd)
  distance: osd => OSDConfig.distance(osd)
  length: 0.3
  depth: 0.05
}
