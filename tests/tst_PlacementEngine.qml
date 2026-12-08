import QtQuick
import QtTest
import qs.components.methods.bar
import qs.components.methods.placement
import "bar/Fixtures.js" as BarFixtures
import "placement/Fixtures.js" as Fixtures
import "placement/Rows.js" as Rows

// The placement engine's contract (PlacementEngine): the rows of tests/placement/Rows.js.
TestCase {
  id: root
  name: "PlacementEngine"
  when: windowShown

  EngineRows {
    id: rows
    testCase: root
    facade: PlacementEngine
    fixtures: Fixtures
    rows: Rows.rows
  }

  function test_rows_data() {
    return rows.data();
  }

  function test_rows(data) {
    rows.run(data);
  }

  // A request without content has no box: each path of the box is null, each of the scene's is answered; a free menu answers no edge path
  function test_solve_without_content() {
    const input = Fixtures.userBar4Solve();
    input.request = Object.assign({}, input.request, {
      "content": null
    });
    const result = PlacementEngine.solve(input);
    compare(result.box, null);
    compare(result.rules.box, null);
    compare(result.attach.mode, null);
    compare(result.room.rule, "roomIgnoresContent");
    verify(result.room.along > 0 && result.room.across > 0, "room along and across");
    compare(result.frameLine, input.model.edges.left.frameLine);
    compare(result.screen.name, input.env.screen.name);
    compare(result.slideEdge, {
      "edgeName": "left"
    });
    compare(result.rules.ends, null);
    compare(result.rules.slide, result.attach.rule);
    compare(result.slideDistance, null);
    compare(result.outline, null);
    compare(result.reach, null);
    const free = PlacementEngine.solve(Object.assign({}, input, {
      "request": Object.assign({}, input.request, {
        "surface": "freeMenu",
        "edgeName": ""
      })
    }));
    for (const path of ["box", "room", "frameLine", "slideEdge", "slideDistance", "outline", "reach"])
      compare(free[path], null, path);
    compare(free.ends.start.outcome, "free");
    compare(free.ends.start.face, null);
    compare(free.attach.detached, true);
    compare(free.rules.slide, "detachedOnce");
  }

  // Over a fullscreen window the scene is the bare one: the model over an empty screen with the island gaps (not the windows' gaps), off fullscreen, answers the same but the bare rule; an edge surface there is held at distance 0 unless it asks for a hold of its own
  function test_bare_scene_replaces_the_bars() {
    const request = {
      "surface": "freeMenu",
      "edgeName": "",
      "content": {
        "length": 300,
        "depth": 200
      }
    };
    const withBars = Fixtures.userBar4FullscreenSolve();
    withBars.env = Object.assign({}, withBars.env, {
      "gapsOut": {
        "top": 31,
        "right": 31,
        "bottom": 31,
        "left": 31
      }
    });
    const without = Fixtures.userBar4FullscreenSolve();
    without.env = Object.assign({}, withBars.env, {
      "border": false,
      "gapsOut": withBars.env.islandGaps
    });
    without.model = PlacementEngine.model({
      "state": {
        "bars": [],
        "zones": [],
        "reported": {},
        "revealedById": {},
        "fullscreen": false,
        "overlayOpen": false
      },
      "env": without.env
    });
    for (const surface of ["freeMenu", "edgeMenu"]) {
      const asked = Object.assign({}, request, {
        "surface": surface,
        "edgeName": surface === "freeMenu" ? "" : "top",
        "anchor": {
          "kind": "start",
          "at": 400
        },
        "detached": {
          "distance": 0
        }
      });
      const bars = PlacementEngine.solve(Object.assign({}, withBars, {
        "request": Object.assign({}, withBars.request, asked)
      }));
      const empty = PlacementEngine.solve(Object.assign({}, without, {
        "request": Object.assign({}, without.request, asked)
      }));
      compare(Object.assign({}, bars, {
        "rules": null,
        "ends": null
      }), Object.assign({}, empty, {
        "rules": null,
        "ends": null
      }), surface);
      if (surface === "edgeMenu") {
        compare(bars.ends, empty.ends, surface);
        const heldAsked = Object.assign({}, asked);
        delete heldAsked.detached;
        const held = PlacementEngine.solve(Object.assign({}, withBars, {
          "request": Object.assign({}, withBars.request, heldAsked)
        }));
        compare(held, bars, surface + " held by default");
        compare(held.attach.detached, true, surface);
      }
      compare(bars.rules.ends, "edgesBareOverFullscreen", surface);
      compare(empty.rules.ends, null, surface);
    }
  }
}
