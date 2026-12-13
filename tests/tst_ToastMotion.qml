import QtQuick
import QtTest
import qs.components.methods
import qs.components.methods.placement

TestCase {
  name: "ToastMotion"

  // The edge a 360x100 stack at (x, y) on a 1920x1080 screen slides in from,
  // as the engine's request asks it: `edge` a ScreenEdge (its own), `asked`
  // an edge name or null
  function edgeFor(edge, x, y, attached, asked) {
    return ScreenEdge.fromName(ToastMotion.slideEdge({
      "request": {
        "edgeName": ScreenEdge.name(edge),
        "detached": attached ? null : {
          "distance": 0
        },
        "slideEdge": asked ? {
          "edgeName": asked
        } : null
      },
      "box": {
        "x": x,
        "y": y,
        "width": 360,
        "height": 100
      },
      "env": {
        "screen": {
          "width": 1920,
          "height": 1080
        }
      }
    }).edgeName);
  }

  function test_slide_edge_detached_nearest() {
    compare(edgeFor(ScreenEdge.Top, 1548, 50), ScreenEdge.Right, "top right, under a bar: the right edge is nearer (12 px) than the top (50)");
    compare(edgeFor(ScreenEdge.Top, 12, 50), ScreenEdge.Left);
    compare(edgeFor(ScreenEdge.Top, 780, 50), ScreenEdge.Top, "centred on the top edge");
    compare(edgeFor(ScreenEdge.Bottom, 780, 930), ScreenEdge.Bottom);
    compare(edgeFor(ScreenEdge.Right, 1548, 490), ScreenEdge.Right);
    compare(edgeFor(ScreenEdge.Top, 1548, 12), ScreenEdge.Top, "a tie goes to its own edge");
    compare(edgeFor(ScreenEdge.Bottom, 1548, 968), ScreenEdge.Bottom);
  }

  function test_slide_edge_attached_and_asked() {
    compare(edgeFor(ScreenEdge.Top, 1548, 12, true), ScreenEdge.Top, "attached: out of its own edge");
    compare(edgeFor(ScreenEdge.Right, 1548, 0, true), ScreenEdge.Right);
    compare(edgeFor(ScreenEdge.Top, 1548, 50, false, "top"), ScreenEdge.Top, "the asked edge wins");
    compare(edgeFor(ScreenEdge.Top, 780, 50, true, "left"), ScreenEdge.Left);
  }

  function stackGrowthOf(edgeName, position) {
    return ToastMotion.stackGrowsAwayFromEdge({
      "request": {
        "edgeName": edgeName,
        "anchor": {
          "position": position
        }
      }
    });
  }

  function test_growth() {
    compare(stackGrowthOf("top", 1), {
      "direction": "down",
      "pinned": NaN,
      "rule": "stackGrowsAwayFromEdge"
    });
    compare(stackGrowthOf("bottom", 0).direction, "up", "bottom stacks grow up");
    compare(stackGrowthOf("left", 0).direction, "down");
    compare(stackGrowthOf("right", 0.5).direction, "down", "from the middle, down");
    compare(stackGrowthOf("right", 1).direction, "up", "from the bottom end, up");
  }

  function test_rows() {
    compare(ToastMotion.rows([80, 100, 60], 8), {
      "offsets": [0, 88, 196],
      "length": 256
    });
    compare(ToastMotion.rows([], 8), {
      "offsets": [],
      "length": 0
    });
  }

  function test_leave() {
    compare(ToastMotion.leave(0, ScreenEdge.Top, 80, 300), {
      "shift": {
        "x": 0,
        "y": -300
      },
      "tuck": false
    }, "the edge toast slides all the way out");
    compare(ToastMotion.leave(2, ScreenEdge.Top, 80, 300), {
      "shift": {
        "x": 0,
        "y": -40
      },
      "tuck": true
    }, "a lower one tucks behind those nearer the edge");
    compare(ToastMotion.leave(2, ScreenEdge.Right, 80, 400), {
      "shift": {
        "x": 400,
        "y": 0
      },
      "tuck": false
    }, "sliding sideways passes no other toast");
  }

  // A stack of two rows (80 and 120 along the screen) on `edgeName` at
  // `position`, 10 apart, in the area `insets`; its set request over a
  // 1920x1080 screen
  function setOf(edgeName, position, detached) {
    const vertical = edgeName === "left" || edgeName === "right";
    const rows = [80, 120].map((extent, i) => ({
          "id": "t" + (i + 1),
          "length": vertical ? extent : 360,
          "depth": vertical ? 360 : extent
        }));
    const request = {
      "id": "toasts",
      "edgeName": edgeName,
      "detached": detached ? {
        "distance": 0
      } : null,
      "spacing": 10,
      "anchor": {
        "position": position
      },
      "content": {
        "rows": rows
      }
    };
    return {
      "request": request,
      "env": {
        "screen": {
          "width": 1920,
          "height": 1080
        }
      },
      "insets": {
        "top": 50,
        "right": 6,
        "bottom": 6,
        "left": 20
      },
      "growth": ToastMotion.stackGrowsAwayFromEdge({
        "request": request
      })
    };
  }

  function test_slots_stack_by_their_extent_down_the_screen() {
    const top = ToastMotion.toastSlotsOf(setOf("top", 0, true));
    compare(top.t1, {
      "x": 20,
      "y": 50,
      "width": 360,
      "height": 80,
      "rule": "slotsIgnoreOutcomes"
    }, "a top stack starts at the area's corner");
    compare(top.t2.y, 140, "the next by the first's depth and the spacing");
    const bottom = ToastMotion.toastSlotsOf(setOf("bottom", 0, true));
    compare(bottom.t1.y, 1080 - 6 - 80, "a bottom stack grows up from the edge");
    compare(bottom.t2.y, 1080 - 6 - 80 - 10 - 120);
    const right = ToastMotion.toastSlotsOf(setOf("right", 0.25, true));
    compare([right.t1.x, right.t1.width, right.t1.height], [1920 - 6 - 360, 360, 80], "a side stack runs by its rows' lengths");
    compare(right.t1.y, 50 + (1080 - 50 - 6 - 80) * 0.25, "its first row at the share of the room");
    compare(right.t2.y, right.t1.y + 90);
    const up = ToastMotion.toastSlotsOf(setOf("right", 1, true));
    compare(up.t2.y, up.t1.y + 80 - 90 - 120, "from the bottom end it grows up");
    const attached = ToastMotion.toastSlotsOf(setOf("top", 0, false));
    compare(attached.t2.y, 130, "attached rows touch");
  }

  function test_one_row_content_keeps_its_rule() {
    const input = setOf("right", 1, true);
    input.request.content = {
      "length": 200,
      "depth": 300
    };
    compare(ToastMotion.toastSlotsOf(input), {
      "toasts": {
        "x": 1920 - 6 - 300,
        "y": 1080 - 6 - 200,
        "width": 300,
        "height": 200,
        "rule": "ownZoneExcluded"
      }
    });
  }

  function test_box_and_footprints_are_the_slots() {
    const slots = ToastMotion.toastSlotsOf(setOf("top", 0, true));
    compare(ToastMotion.toastBoxOf({
      "slots": slots
    }), {
      "x": 20,
      "y": 50,
      "width": 360,
      "height": 210
    });
    compare(ToastMotion.toastFootprintsOf({
      "slots": slots
    }).t2, [
      {
        "x": 20,
        "y": 140,
        "width": 360,
        "height": 120
      }
    ]);
  }

  function motionOf(edgeName, slideName, detached) {
    const input = setOf(edgeName, 0, detached);
    const edges = ["top", "right", "bottom", "left"].reduce((all, name) => Object.assign(all, {
        [name]: {
          "foreign": 0
        }
      }), {});
    return ToastMotion.toastMotionOf(Object.assign(input, {
      "model": {
        "edges": edges
      },
      "slots": ToastMotion.toastSlotsOf(input),
      "slideEdge": {
        "edgeName": slideName
      }
    }));
  }

  function test_hidden_and_leave_per_member() {
    const attached = motionOf("top", "top", false);
    compare(attached.t1.hidden, {
      "x": 0,
      "y": -80
    }, "attached: out by its own extent");
    compare(attached.t2.hidden, {
      "x": 0,
      "y": -120
    });
    compare(attached.t2.leave, {
      "shift": {
        "x": 0,
        "y": -60
      },
      "tuck": true
    }, "a lower one tucks under the others");
    const detached = motionOf("top", "left", true);
    compare(detached.t1.hidden, {
      "x": -380,
      "y": 0
    }, "detached: its extent and its distance from the edge it slides from");
    compare(detached.t2.leave, {
      "shift": {
        "x": -380,
        "y": 0
      },
      "tuck": false
    }, "sliding sideways passes no other toast");
  }

  function test_set_gap_replaces_the_automatic_ones() {
    const edges = ["top", "right", "bottom", "left"].reduce((all, name) => Object.assign(all, {
        [name]: {
          "frameLine": 14,
          "reserved": 0,
          "menuZone": 0,
          "foreign": 0
        }
      }), {});
    const input = {
      "request": {
        "edgeName": "top",
        "detached": {
          "distance": 0
        },
        "gap": null
      },
      "model": {
        "edges": edges
      },
      "gaps": {
        "across": 6,
        "start": 7,
        "end": 8
      },
      "dockZone": {
        "top": 0,
        "right": 0,
        "bottom": 0,
        "left": 0
      }
    };
    compare(ToastMotion.toastInsetsOf(input), {
      "top": 20,
      "right": 22,
      "bottom": 20,
      "left": 21
    }, "Auto: across, start and end");
    input.request.gap = 12;
    compare(ToastMotion.toastInsetsOf(input), {
      "top": 26,
      "right": 26,
      "bottom": 26,
      "left": 26
    }, "a set gap on every side");
  }
}
