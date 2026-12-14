import QtQuick
import QtTest
import qs.config
import qs.components.methods
import qs.components.views.Settings

// PlacementSample: a box per place on the 16 by 10 cell screen, where
// ScreenEdge.edgeBox puts it, never under one cell.
TestCase {
  id: root

  name: "PlacementSample"
  when: windowShown
  visible: true
  width: 400
  height: 300

  Harness {
    id: harness
  }

  Component {
    id: sampleComp

    PlacementSample {
      width: 320
      height: 200
    }
  }

  function init() {
    harness.configure({});
  }

  function modulesOf(sample) {
    return harness.findAll(sample, it => it.objectName === "module");
  }

  function test_a_box_per_place() {
    const sample = createTemporaryObject(sampleComp, root, {
      "places": [
        {
          "edge": "top",
          "along": 0.5,
          "across": 0,
          "width": 0.5,
          "height": 0.5
        },
        {
          "edge": "left",
          "along": 0.5,
          "across": 0,
          "width": 0.1,
          "height": 0.3
        }
      ]
    });
    compare(root.modulesOf(sample).length, 2);
    compare(sample._modules[0].place, {
      "x": 4,
      "y": 0,
      "w": 8,
      "h": 5
    });
    compare(sample._modules[1].place.x, 0);
    compare(sample._modules[1].place.y, 3.5);
  }

  function test_a_small_box_keeps_one_cell() {
    const sample = createTemporaryObject(sampleComp, root, {
      "places": [
        {
          "edge": "bottom",
          "along": 1,
          "across": 0,
          "width": 0.01,
          "height": 0.01
        }
      ]
    });
    const place = sample._modules[0].place;
    compare(place.w, 1);
    compare(place.h, 1);
    compare(place.x, 15);
    compare(place.y, 9);
  }

  function test_no_places_no_boxes() {
    const sample = createTemporaryObject(sampleComp, root);
    compare(root.modulesOf(sample).length, 0);
  }
}
