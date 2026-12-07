import QtQuick
import QtTest
import qs.config
import qs.components.methods
import qs.components.views.Layouts

// LayoutSchematic: a layout's modules, the screen outline and the edge strip
// at the places the detail canvas's calls give, at the tile's size.
TestCase {
  id: root

  name: "LayoutSchematic"
  when: windowShown
  visible: true
  width: 400
  height: 200

  readonly property var places: [
    {
      "x": 0,
      "y": 0,
      "w": 2,
      "h": 1
    },
    {
      "x": 2,
      "y": 1,
      "w": 1,
      "h": 2
    }
  ]
  readonly property var screenBox: ({
      "x": 0,
      "y": 0,
      "w": 8,
      "h": 4
    })

  Harness {
    id: harness
  }

  Component {
    id: schematicComp

    LayoutSchematic {
      width: 400
      height: 200
    }
  }

  function initTestCase() {
    harness.configure({});
  }

  // Fit by the same three calls as the piece
  function fitFor(modules, screenBox) {
    const extent = GridPlacement.schematicExtent(GridPlacement.bounds(modules), screenBox);
    return GridPlacement.canvasFit(extent, 400, 200, 0.6);
  }

  function modules() {
    return root.places.map(place => ({
          "place": place
        }));
  }

  function test_modules_at_canvas_rects() {
    const item = createTemporaryObject(schematicComp, root, {
      "modules": root.modules()
    });
    const fit = root.fitFor(root.modules(), null);
    const drawn = harness.findAll(item, it => it.objectName === "module");
    compare(drawn.length, 2);
    drawn.sort((a, b) => a.x - b.x);
    const want = root.places.map(place => GridPlacement.canvasRect(fit, place)).sort((a, b) => a.x - b.x);
    for (let i = 0; i < 2; i++) {
      fuzzyCompare(drawn[i].x, want[i].x, 0.01);
      fuzzyCompare(drawn[i].y, want[i].y, 0.01);
      fuzzyCompare(drawn[i].width, want[i].width, 0.01);
      fuzzyCompare(drawn[i].height, want[i].height, 0.01);
    }
  }

  function test_modules_centred_in_a_box_of_another_aspect() {
    for (const size of [[13, 4], [4, 2]]) {
      const item = createTemporaryObject(schematicComp, root, {
        "modules": [
          {
            "place": {
              "x": 0,
              "y": 0,
              "w": size[0],
              "h": size[1]
            }
          }
        ]
      });
      const drawn = harness.findAll(item, it => it.objectName === "module");
      compare(drawn.length, 1);
      const box = drawn[0];
      fuzzyCompare(box.x, item.width - (box.x + box.width), 0.5, size + ": left gap = right gap");
      fuzzyCompare(box.y, item.height - (box.y + box.height), 0.5, size + ": top gap = bottom gap");
    }
  }

  function test_screen_outline() {
    const item = createTemporaryObject(schematicComp, root, {
      "modules": root.modules(),
      "screenBox": root.screenBox
    });
    const want = GridPlacement.canvasScreenRect(root.fitFor(root.modules(), root.screenBox), root.screenBox);
    const screen = harness.findAll(item, it => it.objectName === "screen")[0];
    verify(screen.visible);
    fuzzyCompare(screen.x, want.x, 0.01);
    fuzzyCompare(screen.y, want.y, 0.01);
    fuzzyCompare(screen.width, want.width, 0.01);
    fuzzyCompare(screen.height, want.height, 0.01);
  }

  function test_edge_strip() {
    const item = createTemporaryObject(schematicComp, root, {
      "modules": root.modules(),
      "screenBox": root.screenBox,
      "edge": "left"
    });
    const fit = root.fitFor(root.modules(), root.screenBox);
    const screenRect = GridPlacement.canvasScreenRect(fit, root.screenBox);
    const want = GridPlacement.edgeBar(screenRect, "left", screenRect, Math.max(3, fit.gap / 2));
    const strip = harness.findAll(item, it => it.objectName === "strip")[0];
    verify(strip.visible);
    fuzzyCompare(strip.x, want.x, 0.01);
    fuzzyCompare(strip.y, want.y, 0.01);
    fuzzyCompare(strip.width, want.width, 0.01);
    fuzzyCompare(strip.height, want.height, 0.01);
  }

  function test_no_strip_without_screen_or_edge() {
    const noScreen = createTemporaryObject(schematicComp, root, {
      "modules": root.modules(),
      "screenBox": null,
      "edge": "left"
    });
    verify(!harness.findAll(noScreen, it => it.objectName === "strip")[0].visible);
    verify(!harness.findAll(noScreen, it => it.objectName === "screen")[0].visible);
    const noEdge = createTemporaryObject(schematicComp, root, {
      "modules": root.modules(),
      "screenBox": root.screenBox,
      "edge": ""
    });
    verify(!harness.findAll(noEdge, it => it.objectName === "strip")[0].visible);
  }

  function test_no_modules_no_rects() {
    const item = createTemporaryObject(schematicComp, root, {
      "modules": []
    });
    compare(harness.findAll(item, it => it.objectName === "module").length, 0);
  }

  function test_takes_no_input() {
    const item = createTemporaryObject(schematicComp, root, {});
    compare(item.enabled, false);
  }
}
