import QtQuick
import QtTest
import qs.components.views.Settings

// EntryListSample: each enabled entry of a section's list as a box at its
// edge, position and, detached, distance (PlacementSample).
TestCase {
  id: root

  name: "EntryListSample"
  when: windowShown
  visible: true
  width: 400
  height: 300

  Harness {
    id: harness
  }

  Component {
    id: sampleComp

    EntryListSample {
      width: 320
      height: 200
      position: entry => entry.position / 100
      distance: entry => entry.distance / 100
      length: 0.4
      depth: 0.08
    }
  }

  function init() {
    harness.configure({});
  }

  // A disabled entry is not drawn; a detached one is held `distance` off its
  // edge, as the reader reads it
  function test_an_enabled_detached_entry_is_a_box_held_off_its_edge() {
    const sample = createTemporaryObject(sampleComp, root, {
      "savedEntries": [
        {
          "enabled": false,
          "edge": "left",
          "position": 50,
          "detached": true,
          "distance": 50
        },
        {
          "enabled": true,
          "edge": "left",
          "position": 50,
          "detached": true,
          "distance": 50
        }
      ]
    });
    compare(sample._modules.length, 1);
    const place = sample._modules[0].place;
    fuzzyCompare(place.x, 0.46 * 16, 1e-9);
    fuzzyCompare(place.y, 3, 1e-9);
    fuzzyCompare(place.w, 0.08 * 16, 1e-9);
    fuzzyCompare(place.h, 4, 1e-9);
  }

  function test_an_attached_entry_ignores_its_distance() {
    const sample = createTemporaryObject(sampleComp, root, {
      "savedEntries": [
        {
          "enabled": true,
          "edge": "bottom",
          "position": 50,
          "detached": false,
          "distance": 50
        }
      ]
    });
    fuzzyCompare(sample._modules[0].place.y, 9, 1e-9);
  }
}
