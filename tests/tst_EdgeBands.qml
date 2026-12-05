import QtQuick
import QtTest
import qs.components.methods.bar
import qs.components.methods.placement
import "bar/Fixtures.js" as BarFixtures
import "placement/Fixtures.js" as Fixtures

// EdgeBands: a screen's scene, edge by edge. stackEdgeOf is held against
// literals; the fixtures are placement/Fixtures.js' models (userBar4, autoHideSolidTop, stripTop, dockBottomLeft, hypr).
TestCase {
  id: root
  name: "EdgeBands"

  // The edges of a model input, as PlacementEngine.model's first step makes them
  function _edges(input) {
    return EdgeBands.sceneEdges({
      "state": input.state,
      "env": input.env
    });
  }

  // The options a scene gives stackEdgeOf for an edge's stack: the border and
  // margin of the env, the bars not slid in as the away ids
  function _optionsOf(input, stack) {
    return {
      "border": input.env.border,
      "margin": input.env.margin,
      "away": stack.filter(bar => input.state.revealedById[bar.id]?.value !== true).map(bar => bar.id)
    };
  }

  function test_stacks_on_groups_by_edge_in_placed_order() {
    const input = Fixtures.solidPillsTopModel();
    const bars = input.state.bars.slice().reverse();
    const stacks = EdgeBands.stacksOn(bars, "DP-1");
    compare(stacks.top.map(bar => bar.id), ["top", "pill"]);
    compare(stacks.right.length + stacks.bottom.length + stacks.left.length, 0);
  }

  function test_stacks_on_unknown_screen_has_four_empty_stacks_data() {
    return [
      {
        "tag": "unknown",
        "name": "HDMI-9"
      },
      {
        "tag": "undefined",
        "name": undefined
      }
    ];
  }

  function test_stacks_on_unknown_screen_has_four_empty_stacks(data) {
    const stacks = EdgeBands.stacksOn(Fixtures.userBar4Model().state.bars, data.name);
    compare(Object.keys(stacks).sort(), ["bottom", "left", "right", "top"]);
    compare(Fixtures.edgeNames.map(edgeName => stacks[edgeName].length), [0, 0, 0, 0]);
  }

  function test_stack_edge_of_data() {
    return [
      {
        "tag": "userBar4Model",
        "model": "userBar4Model",
        "expected": {
          "reserved": 46,
          "frame": 52,
          "corner": 14,
          "borderStrip": false,
          "solidZone": 0,
          "insideTaken": 32,
          "inner": "top",
          "facing": "top"
        }
      },
      {
        "tag": "autoHideSolidTopModel",
        "model": "autoHideSolidTopModel",
        "expected": {
          "reserved": 0,
          "frame": 0,
          "corner": 0,
          "borderStrip": false,
          "solidZone": 0,
          "insideTaken": 0,
          "inner": null,
          "facing": "top"
        }
      },
      {
        "tag": "stripTopModel",
        "model": "stripTopModel",
        "expected": {
          "reserved": 46,
          "frame": 52,
          "corner": 14,
          "borderStrip": false,
          "solidZone": 0,
          "insideTaken": 32,
          "inner": "top",
          "facing": "top"
        }
      }
    ];
  }

  function test_stack_edge_of(data) {
    const input = Fixtures[data.model]();
    const stack = EdgeBands.stacksOn(input.state.bars, "DP-1").top;
    const edge = EdgeBands.stackEdgeOf(stack, root._optionsOf(input, stack));
    Object.keys(data.expected).forEach(field => compare(edge[field]?.id ?? edge[field], data.expected[field], field));
  }

  function test_bands_menu_zone_lies_at_the_screen_edge_and_shifts_the_bar() {
    const edge = root._edges(Fixtures.stripTopModel()).top;
    compare(edge.bands.length, 2);
    compare(edge.bands[0], {
      "owner": "menu:a",
      "kind": "menu",
      "face": "strip",
      "near": 0,
      "far": 120,
      "shown": true,
      "reserves": true,
      "rule": "bandFromZone"
    });
    compare(edge.bands[1].owner, "top");
    compare(edge.bands[1].near, 13 + 120);
    compare(edge.bands[1].far, 52 + 120);
    compare(edge.bands[1].rule, "bandFromBar");
  }

  function test_lines_menu_zone_is_in_frame_corner_and_windows_lines() {
    const edge = root._edges(Fixtures.stripTopModel()).top;
    compare(edge.menuZone, 120);
    compare(edge.frameLine, 52 + 120);
    compare(edge.cornerLine, 14 + 120);
    compare(edge.windowsLine, 46 + 120 + 6);
  }

  function test_band_from_bar_a_bar_not_slid_in_is_not_shown() {
    const bar = Fixtures.autoHideSolidTopModel().state.bars[0];
    const band = EdgeBands.bandFromBar(bar, 0, false, false);
    compare(band.shown, false);
    compare(band.reserves, bar.reserves);
    compare(band.owner, "top");
  }

  function test_face_of_data() {
    return [
      {
        "tag": "a solid bar is the border's stroke while the border is on",
        "kind": "solid",
        "border": true,
        "face": "border"
      },
      {
        "tag": "a solid bar is its own stroke with the border off",
        "kind": "solid",
        "border": false,
        "face": "stroke"
      },
      {
        "tag": "pills",
        "kind": "pills",
        "border": true,
        "face": "pills"
      },
      {
        "tag": "island",
        "kind": "island",
        "border": false,
        "face": "islands"
      },
      {
        "tag": "islandPills",
        "kind": "islandPills",
        "border": true,
        "face": "islands"
      },
      {
        "tag": "a transparent bar",
        "kind": "none",
        "border": true,
        "face": "none"
      },
      {
        "tag": "a menu zone is a strip",
        "kind": "menu",
        "border": true,
        "face": "strip"
      },
      {
        "tag": "a dock is never met",
        "kind": "dock",
        "border": false,
        "face": "none"
      }
    ];
  }

  function test_face_of(data) {
    compare(EdgeBands.faceOf(data.kind, data.border), data.face);
  }

  function test_bands_carry_their_face() {
    compare(root._edges(Fixtures.userBar4Model()).top.bands.map(band => band.face), ["none"]);
    compare(root._edges(Fixtures.stripTopModel()).top.bands.map(band => band.face), ["strip", "none"]);
    compare(root._edges(Fixtures.dockBottomLeftModel()).bottom.bands.map(band => band.face), ["none"]);
    compare(root._edges(Fixtures.solidPillsTopModel()).top.bands.map(band => band.face), ["stroke", "pills"]);
    compare(Fixtures.hiddenPillInSolidBorderSolve().model.edges.top.bands.map(band => band.face), ["border", "pills"]);
  }

  function test_bars_by_id_holds_each_bar_of_the_state() {
    const input = Fixtures.solidPillsTopModel();
    const scene = PlacementEngine.model(input);
    compare(Object.keys(scene.barsById), ["top", "pill"]);
    input.state.bars.forEach(bar => verify(scene.barsById[bar.id] === bar, bar.id));
    compare(scene.barsById.pill.restPills.map(pill => pill.id), ["p1"]);
    compare(scene.barsById.pill.restSpan, {
      "start": 0,
      "end": 2560
    });
    compare(scene.barsById.pill.islandSpan, {
      "start": 10,
      "end": 2550
    });
    compare(PlacementEngine.model(Fixtures.staleRevealModel()).barsById.b2, undefined);
  }

  function test_dock_bands_sum_as_the_old_registry() {
    const edges = root._edges(Fixtures.dockBottomLeftModel());
    const depth = edge => edges[edge].bands.filter(band => band.kind === "dock").reduce((sum, band) => sum + band.far - band.near, 0);
    compare(depth("bottom"), 60);
    compare(depth("left"), 50);
    compare(depth("top"), 0);
  }

  function test_dock_bands_lie_inside_what_is_reserved() {
    const edges = root._edges(Fixtures.dockBottomLeftModel());
    compare(edges.bottom.bands[0].near, edges.bottom.reserved);
    compare(edges.bottom.windowsLine, 14 + 60 + 6);
    compare(edges.left.windowsLine, 14 + 50 + 6);
  }

  function test_foreign_of_data() {
    const env = reserved => ({
          "supports": {
            "reservedReport": reserved
          }
        });
    const report = (reserved, own) => ({
          "reserved": {
            "top": reserved
          },
          "ownAtReport": {
            "top": own
          }
        });
    return [
      {
        "tag": "reported past our own",
        "report": report(70, 40),
        "env": env(true),
        "foreign": 30,
        "lags": false,
        "rule": "reportedLessOwn"
      },
      {
        "tag": "reported as ours",
        "report": report(40, 40),
        "env": env(true),
        "foreign": 0,
        "lags": false,
        "rule": "reportedLessOwn"
      },
      {
        "tag": "reported behind ours",
        "report": report(40, 60),
        "env": env(true),
        "foreign": 0,
        "lags": true,
        "rule": "reportedLessOwn"
      },
      {
        "tag": "no key",
        "report": report(70, 40),
        "env": env(false),
        "foreign": 0,
        "lags": false,
        "rule": "foreignOnlyWhereReported"
      },
      {
        "tag": "no report",
        "report": undefined,
        "env": env(true),
        "foreign": 0,
        "lags": false,
        "rule": "foreignOnlyWhereReported"
      }
    ];
  }

  function test_foreign_of(data) {
    compare(EdgeBands.foreignOf(data.report, "top", data.env), {
      "foreign": data.foreign,
      "lags": data.lags,
      "rule": data.rule
    });
  }

  function test_scene_problems_one_for_each_edge_behind() {
    const input = Fixtures.hyprModel();
    input.state.reported["DP-1"].ownAtReport.top = 60;
    const problems = EdgeBands.sceneProblems(root._edges(input));
    compare(problems.length, 1);
    compare(problems[0].code, "reportedLags");
    compare(problems[0].key, "top");
  }

  function test_end_kind_is_what_the_inner_bar_meets() {
    const input = Fixtures.userBar4Model();
    const edges = root._edges(input);
    compare(edges.top.endKind, SurfaceContext.endKind({
      "border": true,
      "bar": EdgeBands.stacksOn(input.state.bars, "DP-1").top[0],
      "menuZone": 0
    }));
    compare(edges.left.endKind.kind, "border");
  }

  function test_work_area_is_the_screen_less_every_windows_line() {
    const edges = {};
    Fixtures.edgeNames.forEach((edgeName, index) => {
      edges[edgeName] = {
        "windowsLine": 10 * (index + 1)
      };
    });
    compare(EdgeBands.workAreaInsideWindowsLines(edges, {
      "width": 1000,
      "height": 500
    }), {
      "x": 40,
      "y": 10,
      "width": 1000 - 40 - 20,
      "height": 500 - 10 - 30,
      "rule": "workAreaInsideWindowsLines"
    });
  }

  function test_work_area_never_below_zero_and_no_screen_is_zero_by_zero() {
    const edges = {
      "top": {
        "windowsLine": 300
      },
      "right": {
        "windowsLine": 300
      },
      "bottom": {
        "windowsLine": 300
      },
      "left": {
        "windowsLine": 300
      }
    };
    const small = EdgeBands.workAreaInsideWindowsLines(edges, {
      "width": 400,
      "height": 400
    });
    compare([small.width, small.height], [0, 0]);
    const none = EdgeBands.workAreaInsideWindowsLines(edges, null);
    compare([none.width, none.height], [0, 0]);
  }

  function test_empty_input_gives_what_stack_edge_of_gives_an_empty_stack_data() {
    return [
      {
        "tag": "border on",
        "border": true
      },
      {
        "tag": "border off",
        "border": false
      }
    ];
  }

  function test_empty_input_gives_what_stack_edge_of_gives_an_empty_stack(data) {
    const env = {
      "screen": null,
      "border": data.border,
      "margin": 14,
      "gapsOut": {
        "top": 6,
        "right": 6,
        "bottom": 6,
        "left": 6
      },
      "supports": {
        "reservedReport": false
      }
    };
    const state = {
      "bars": [],
      "zones": [],
      "reported": {},
      "revealedById": {},
      "fullscreen": false,
      "overlayOpen": false
    };
    const scene = PlacementEngine.model({
      "state": state,
      "env": env
    });
    const line = data.border ? 14 : 0;
    Fixtures.edgeNames.forEach(edgeName => {
      const edge = scene.edges[edgeName];
      compare(edge.stack, []);
      compare(edge.bands, []);
      compare(edge.innerBarId, null);
      compare(edge.facingBarId, null);
      compare(edge.foreign, 0);
      compare(edge.reserved, line);
      compare(edge.frame, line);
      compare(edge.corner, line);
      compare(edge.borderStrip, false);
      compare(edge.solidZone, 0);
      compare(edge.insideTaken, 0);
      compare(edge.menuZone, 0);
      compare(edge.frameLine, line);
      compare(edge.cornerLine, line);
      compare(edge.windowsLine, line + 6);
      compare(edge.endKind, SurfaceContext.endKind({
        "border": data.border,
        "bar": null,
        "menuZone": 0
      }));
    });
    compare(scene.workArea.width, 0);
    compare(scene.workArea.height, 0);
    compare(scene.problems, []);
  }
}
