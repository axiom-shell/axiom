import QtQuick
import QtTest
import qs.components.methods

TestCase {
  name: "ScreenEdge"

  function test_order() {
    compare([ScreenEdge.Top, ScreenEdge.Bottom, ScreenEdge.Left, ScreenEdge.Right], [0, 1, 2, 3], "code indexes arrays by this order");
  }

  function test_name_round_trip() {
    compare(ScreenEdge.name(ScreenEdge.Top), "top");
    compare(ScreenEdge.name(ScreenEdge.Right), "right");
    for (const edge of [ScreenEdge.Top, ScreenEdge.Bottom, ScreenEdge.Left, ScreenEdge.Right])
      compare(ScreenEdge.fromName(ScreenEdge.name(edge)), edge);
    compare(ScreenEdge.fromName("middle"), -1, "an unknown name has no edge");
    compare(ScreenEdge.fromName(undefined), -1);
  }

  function test_opposite() {
    compare(ScreenEdge.opposite(ScreenEdge.Top), ScreenEdge.Bottom);
    compare(ScreenEdge.opposite(ScreenEdge.Bottom), ScreenEdge.Top);
    compare(ScreenEdge.opposite(ScreenEdge.Left), ScreenEdge.Right);
    compare(ScreenEdge.opposite(ScreenEdge.Right), ScreenEdge.Left);
  }

  function test_from_config() {
    compare(ScreenEdge.fromConfig("left"), ScreenEdge.Left);
    compare(ScreenEdge.fromConfig("bottom"), ScreenEdge.Bottom);
    compare(ScreenEdge.fromConfig("middle"), ScreenEdge.Top, "anything else is Top");
    compare(ScreenEdge.fromConfig(""), ScreenEdge.Top);
    compare(ScreenEdge.fromConfig(undefined), ScreenEdge.Top);
  }

  function test_edge_spot() {
    compare(ScreenEdge.edgeSpot("top", 0.25, 0.1), Qt.point(0.25, 0.1));
    compare(ScreenEdge.edgeSpot("bottom", 0.25, 0.1), Qt.point(0.25, 0.9));
    compare(ScreenEdge.edgeSpot("left", 0.25, 0.1), Qt.point(0.1, 0.25));
    compare(ScreenEdge.edgeSpot("right", 0.25, 0.1), Qt.point(0.9, 0.25));
    compare(ScreenEdge.edgeSpot("", 0.5, 0), Qt.point(0.5, 1), "anything else is the bottom edge");
  }

  function expectBox(got, want, message) {
    for (const key of ["x", "y", "width", "height"])
      fuzzyCompare(got[key], want[key], 1e-9, `${message} ${key}`);
  }

  function test_edge_box_edges() {
    // A 0.2 × 0.1 box, centred at 0.5 along its edge, held 0.5 (centred across)
    expectBox(ScreenEdge.edgeBox({
      "edge": "top",
      "along": 0.5,
      "distance": 0.5,
      "width": 0.2,
      "height": 0.1
    }), {
      "x": 0.4,
      "y": 0.45,
      "width": 0.2,
      "height": 0.1
    }, "top");
    expectBox(ScreenEdge.edgeBox({
      "edge": "bottom",
      "along": 0.5,
      "distance": 0.5,
      "width": 0.2,
      "height": 0.1
    }), {
      "x": 0.4,
      "y": 0.45,
      "width": 0.2,
      "height": 0.1
    }, "bottom");
    expectBox(ScreenEdge.edgeBox({
      "edge": "left",
      "along": 0.5,
      "distance": 0.5,
      "width": 0.2,
      "height": 0.1
    }), {
      "x": 0.4,
      "y": 0.45,
      "width": 0.2,
      "height": 0.1
    }, "left");
    expectBox(ScreenEdge.edgeBox({
      "edge": "right",
      "along": 0.5,
      "distance": 0.5,
      "width": 0.2,
      "height": 0.1
    }), {
      "x": 0.4,
      "y": 0.45,
      "width": 0.2,
      "height": 0.1
    }, "right");
  }

  function test_edge_box_is_rect_from() {
    // Well inside the screen it is rectFrom's one formula, with no clamp
    for (const edge of ["top", "bottom", "left", "right"]) {
      const sideways = edge === "left" || edge === "right";
      const length = sideways ? 0.1 : 0.2;
      const depth = sideways ? 0.2 : 0.1;
      expectBox(ScreenEdge.edgeBox({
        "edge": edge,
        "along": 0.5,
        "distance": 0.2,
        "width": 0.2,
        "height": 0.1
      }), ScreenEdge.rectFrom({
        "edge": ScreenEdge.fromConfig(edge),
        "width": 1,
        "height": 1,
        "back": 0,
        "start": 0.5 - length / 2,
        "near": ScreenEdge.heldAcross(0.2, 1, depth),
        "length": length,
        "depth": depth
      }), edge);
    }
  }

  function test_edge_box_kept_on_screen() {
    expectBox(ScreenEdge.edgeBox({
      "edge": "top",
      "along": 0,
      "distance": 0,
      "width": 0.2,
      "height": 0.1
    }), {
      "x": 0,
      "y": 0,
      "width": 0.2,
      "height": 0.1
    }, "a corner box stays inside");
    expectBox(ScreenEdge.edgeBox({
      "edge": "bottom",
      "along": 1,
      "distance": 1,
      "width": 0.2,
      "height": 0.1
    }), {
      "x": 0.8,
      "y": 0.45,
      "width": 0.2,
      "height": 0.1
    }, "the far end, a distance past 0.5 centred");
    expectBox(ScreenEdge.edgeBox({
      "edge": "right",
      "along": 0.5,
      "distance": 5,
      "width": 0.2,
      "height": 0.1
    }), {
      "x": 0.4,
      "y": 0.45,
      "width": 0.2,
      "height": 0.1
    }, "across is held to the screen");
  }

  function test_edge_box_detached() {
    const box = ScreenEdge.edgeBox({
      "edge": "left",
      "along": 0.5,
      "distance": 0.3,
      "width": 0.2,
      "height": 0.1
    });
    fuzzyCompare(box.x, 0.24, 1e-9, "held 0.3 of the room left past its depth");
  }

  function test_held_across() {
    compare(ScreenEdge.heldAcross(0, 1, 0.4), 0, "attached");
    fuzzyCompare(ScreenEdge.heldAcross(0.5, 1, 0.4), 0.3, 1e-9, "0.5 centres it");
    fuzzyCompare(ScreenEdge.heldAcross(0.9, 1, 0.4), 0.3, 1e-9, "past 0.5 still centres it");
    fuzzyCompare(ScreenEdge.heldAcross(0.25, 1000, 200), 200, 1e-9, "in px as in fractions");
    compare(ScreenEdge.heldAcross(0.5, 0.3, 0.4), 0, "no room past its depth");
  }

  function test_spot_place_nearest() {
    compare(ScreenEdge.spotPlace(0.3, 0.1, "bottom"), {
      "edge": "top",
      "along": 0.3,
      "across": 0.1
    });
    const right = ScreenEdge.spotPlace(0.95, 0.4, "top");
    compare(right.edge, "right");
    compare(right.along, 0.4);
    fuzzyCompare(right.across, 0.05, 1e-9);
    compare(ScreenEdge.spotPlace(0.2, 0.6, "top").edge, "left");
    compare(ScreenEdge.spotPlace(0.5, 0.75, "top").edge, "bottom");
  }

  function test_spot_place_round_trip() {
    // Spots nearer their own edge than the ends (further in, another
    // edge is nearer)
    for (const edge of ["top", "bottom", "left", "right"])
      for (const [along, across] of [[0.2, 0], [0.5, 0.3], [0.5, 0.45], [0.8, 0.15]]) {
        const spot = ScreenEdge.edgeSpot(edge, along, across);
        const place = ScreenEdge.spotPlace(spot.x, spot.y, edge);
        compare(place.edge, edge, `${edge} ${along} ${across}`);
        fuzzyCompare(place.along, along, 1e-9);
        fuzzyCompare(place.across, across, 1e-9);
      }
  }

  function test_spot_place_ties_keep_preferred() {
    compare(ScreenEdge.spotPlace(0.5, 0.5, "right").edge, "right", "the middle keeps the current edge");
    compare(ScreenEdge.spotPlace(0.5, 0.5, "left").across, 0.5);
    compare(ScreenEdge.spotPlace(0, 0, "left").edge, "left", "a corner keeps either edge it's on");
    compare(ScreenEdge.spotPlace(0, 0, "bottom").edge, "top", "else the first in order");
    compare(ScreenEdge.spotPlace(0.5, 0.5, undefined).edge, "top");
  }

  function test_spot_place_clamps() {
    compare(ScreenEdge.spotPlace(-0.5, 1.4, "bottom"), {
      "edge": "bottom",
      "along": 0,
      "across": 0
    });
  }

  function test_to_item_edges() {
    // 100 wide, 50 high; 10 along the edge, 5 away from it
    compare(ScreenEdge.toItem({
      "edge": ScreenEdge.Top,
      "width": 100,
      "height": 50,
      "back": 0,
      "along": 10,
      "across": 5
    }), {
      "x": 10,
      "y": 5
    });
    compare(ScreenEdge.toItem({
      "edge": ScreenEdge.Bottom,
      "width": 100,
      "height": 50,
      "back": 0,
      "along": 10,
      "across": 5
    }), {
      "x": 10,
      "y": 45
    });
    compare(ScreenEdge.toItem({
      "edge": ScreenEdge.Left,
      "width": 50,
      "height": 100,
      "back": 1,
      "along": 10,
      "across": 5
    }), {
      "x": 6,
      "y": 10
    });
    compare(ScreenEdge.toItem({
      "edge": ScreenEdge.Right,
      "width": 50,
      "height": 100,
      "back": 0,
      "along": 10,
      "across": 5
    }), {
      "x": 45,
      "y": 10
    });
  }

  function test_rect_from_edges() {
    // 100 wide, 50 high; from 10 along, 5 away, 20 long and 8 deep
    const from = edge => ScreenEdge.rectFrom({
        "edge": edge,
        "width": 100,
        "height": 50,
        "back": 0,
        "start": 10,
        "near": 5,
        "length": 20,
        "depth": 8
      });
    compare(from(ScreenEdge.Top), {
      "x": 10,
      "y": 5,
      "width": 20,
      "height": 8
    });
    compare(from(ScreenEdge.Bottom), {
      "x": 10,
      "y": 37,
      "width": 20,
      "height": 8
    });
  }
}
