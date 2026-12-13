import QtQuick
import QtTest
import qs.components.methods
import qs.components.methods.bar
import qs.components.methods.layer
import qs.components.methods.placement
import "bar/Fixtures.js" as BarFixtures
import "placement/Fixtures.js" as Fixtures

// What holds of every answer PlacementEngine gives, over every golden
// fixture (and `hypr` and `niri`, `hypr` once with other programs' bar
// beside ours, a portrait screen and one at scale 1.25) and every surface,
// edge and anchor: a surface's window covers its box wherever the
// compositor puts it; the room is one whatever the content; a bar popout,
// an edge popout and a dock at one place meet the same ends; a free menu
// over a fullscreen window meets what an edge menu does and sits in the bare
// work area; a toast sits in the area popouts do; the mirror of a scene
// places the mirror of its surface; windows come out in whole px;
// two screens give one scene; equal inputs give equal answers; the hosts'
// `overBars(p)` is `overBarsOf`; the outline is the box and the ends; every
// path of `solve`'s api is answered, with the nulls the spec allows, each
// decided object with its rule. Each stage's mean time is printed as a
// `sweep:` line beside its budget (docs/dev/engines.md, Reactivity and
// budgets); the test fails only on a mean over five times the budget, so a
// slow machine stays green: the printed mean is what is read against it.
TestCase {
  id: root

  name: "PlacementInvariants"

  SweepBudget {
    id: budget

    testCase: root
  }

  // Every fixture of the golden, and the two compositors'
  readonly property var fixtureNames: Fixtures.goldenFixtureNames.concat(["hypr", "niri"])
  // A content that puts a box's edges on whole px, and one at scale 1.25 that doesn't
  readonly property var content: ({
      "length": 300,
      "depth": 200
    })
  readonly property var scaledContent: ({
      "length": 300.8,
      "depth": 160.8
    })
  // Another program's bar beside ours is unsupported for now: a box held to the
  // end of a left or right edge is shifted along by that bar's space and runs
  // past the screen by it, as today's hosts' do
  readonly property var besideMisses: ["hyprBeside/edgePopout:left/end", "hyprBeside/edgePopout:right/end", "hyprBeside/edgeMenu:left/end", "hyprBeside/edgeMenu:right/end", "hyprBeside/dock:left/end", "hyprBeside/dock:right/end"]
  // Every scene the checks run over: { name, fixture, input, model, content }
  readonly property var scenes: {
    const list = root.fixtureNames.map(name => root.sceneOf(name, Fixtures[name](), root.content));
    const other = Fixtures.hypr();
    other.reported.top = 70;
    list.push(root.sceneOf("hyprBeside", other, root.content));
    list.push(root.sceneOf("userBar4Fullscreen", Fixtures.userBar4Fullscreen(), root.content));
    list.push(root.sceneOf("userBar4Scaled", Fixtures.userBar4Scaled(), root.scaledContent));
    list.push(root.sceneOf("portrait", Fixtures.resizedFixture(Fixtures.userBar4(), 1080, 1920), root.content));
    return list;
  }

  function sceneOf(name, fixture, content) {
    const input = Fixtures.modelInput(fixture);
    return {
      "name": name,
      "fixture": fixture,
      "input": input,
      "model": PlacementEngine.model(input),
      "content": content
    };
  }

  function solveInput(scene, request) {
    return {
      "request": request,
      "model": scene.model,
      "prev": null,
      "env": scene.input.env,
      "tuning": PlacementEngine.tuning
    };
  }

  function solve(scene, request) {
    return PlacementEngine.solve(root.solveInput(scene, request));
  }

  // One request: `surface` on `edgeName` ("" for a free menu), its box at
  // `kind` of the edge's length
  function requestOf(scene, surface, edgeName, kind, barId) {
    const screen = scene.input.env.screen;
    const vertical = edgeName === "left" || edgeName === "right";
    const along = vertical ? screen.height : screen.width;
    return {
      "id": surface === "dock" ? "dock:a" : surface + ":" + barId,
      "surface": surface,
      "screenName": scene.fixture.screenName,
      "edgeName": edgeName,
      "anchor": {
        "kind": kind,
        "at": {
          "start": 0,
          "centre": along / 2,
          "end": along
        }[kind],
        "barId": barId,
        "position": {
          "start": 0,
          "centre": 0.5,
          "end": 1
        }[kind]
      },
      "content": scene.content,
      "follow": surface === "barPopout" ? "opener" : "edge",
      "detached": surface === "edgeMenu" || surface === "dock" ? {
        "distance": 0
      } : null
    };
  }

  // Every surface of the scene on every edge it can be on, at each anchor: a
  // bar popout on each bar's edge, an edge popout, an edge menu, a dock and a
  // toast on every edge, and a free menu
  function requestsOf(scene) {
    const list = [];
    for (const bar of Object.values(scene.model.barsById))
      for (const kind of Fixtures.anchorKinds)
        list.push(root.requestOf(scene, "barPopout", bar.edgeName, kind, bar.id));
    for (const surface of ["edgePopout", "edgeMenu", "dock", "toast"])
      for (const edgeName of Fixtures.edgeNames)
        for (const kind of Fixtures.anchorKinds)
          list.push(root.requestOf(scene, surface, edgeName, kind, ""));
    list.push(root.requestOf(scene, "freeMenu", "", "centre", ""));
    return list;
  }

  function tagOf(scene, request) {
    return `${scene.name}/${request.surface}:${request.edgeName}/${request.anchor.kind}`;
  }

  function verifyNone(bad) {
    verify(bad.length === 0, `${bad.length} failures:\n` + bad.slice(0, 10).join("\n"));
  }

  // `rect` seen from the other side of a screen of `width` x `height`: across `vertical` (top and bottom swapped) or not
  function mirrorRect(rect, vertical, width, height) {
    return vertical ? Object.assign({}, rect, {
      "y": height - rect.y - rect.height
    }) : Object.assign({}, rect, {
      "x": width - rect.x - rect.width
    });
  }

  function rectsKey(rects) {
    return JSON.stringify(rects.map(rect => [rect.x, rect.y, rect.width, rect.height].map(px => Math.round(px * 1e6) / 1e6)).sort());
  }

  // The window of a result placed as the compositor does, inside the screen
  // an `ignore` window sees, or inside what its zones leave of it
  function windowRect(scene, request, result) {
    const screen = scene.input.env.screen;
    const w = result.window;
    const zone = side => {
      const edge = scene.model.edges[side];
      return w.exclusion === "normal" ? edge.reserved + edge.menuZone + SurfaceContext.ownZoneExcluded(edge, request.id) + edge.foreign : 0;
    };
    return LayerArrange.place({
      "anchors": w.anchors,
      "margins": w.margins,
      "width": w.size.width,
      "height": w.size.height
    }, {
      "x": zone("left"),
      "y": zone("top"),
      "width": screen.width - zone("left") - zone("right"),
      "height": screen.height - zone("top") - zone("bottom")
    });
  }

  // The window of every surface lies over its box, however the compositor
  // places it, over every scene
  function windowMisses(scenes) {
    const bad = [];
    for (const scene of scenes)
      for (const request of root.requestsOf(scene)) {
        const result = root.solve(scene, request);
        const win = root.windowRect(scene, request, result);
        const box = result.box;
        const eps = 1e-6;
        if (!(win.x <= box.x + eps && win.y <= box.y + eps && win.x + win.width >= box.x + box.width - eps && win.y + win.height >= box.y + box.height - eps))
          bad.push(`${root.tagOf(scene, request)}: window ${JSON.stringify(win)} (${result.window.exclusion}) misses box ${JSON.stringify(Fixtures.rectOf(box))}`);
      }
    return bad;
  }

  function test_window_covers_the_box() {
    root.verifyNone(root.windowMisses(root.scenes).filter(miss => !root.besideMisses.some(tag => miss.startsWith(tag + ":"))));
  }

  // The six misses on the scene with other programs' bar beside ours (reported
  // 70, ours 40): each of the six tags still misses (test_window_covers_the_box fails on any other)
  function test_window_covers_the_box_beside_other_programs() {
    const misses = root.windowMisses(root.scenes.filter(s => s.name === "hyprBeside"));
    for (const tag of root.besideMisses)
      verify(misses.some(miss => miss.startsWith(tag + ":")), tag + " no longer misses: drop it from besideMisses");
    expectFail("", "a box at the end of a left or right edge runs past the screen by the start side's foreign");
    root.verifyNone(misses);
  }

  // Two contents either side of a mode change, taller and shorter, none: one
  // room, and a mode change among the lengths of some request
  function test_one_room_per_surface() {
    const bad = [];
    let flips = 0;
    for (const scene of root.scenes)
      for (const request of root.requestsOf(scene)) {
        const contents = [null,
          {
            "length": 1,
            "depth": 1
          },
          {
            "length": 299,
            "depth": 100
          },
          {
            "length": 301,
            "depth": 400
          },
          {
            "length": 700,
            "depth": 200
          },
          {
            "length": 1500,
            "depth": 40
          }
        ];
        const results = contents.map(content => root.solve(scene, Object.assign({}, request, {
            "content": content
          })));
        for (const result of results.slice(1))
          if (JSON.stringify(result.room) !== JSON.stringify(results[0].room))
            bad.push(`${root.tagOf(scene, request)}: room ${JSON.stringify(result.room)} against ${JSON.stringify(results[0].room)}`);
        if (new Set(results.slice(1).map(result => result.attach.mode)).size > 1)
          flips++;
      }
    verify(flips > 0, "no request changes its mode between the contents: the check would hold of any room");
    root.verifyNone(bad);
  }

  // A bar popout, an edge popout and a dock asking the same place meet the
  // same ends and follow the same bar (the dock owns no zone: a dock's zone lies on its own edge, and a surface's own zone on another edge frees no end, PL-90; an edge with a solid bar inside, an
  // edge popout held away from it, and a screen under a fullscreen window,
  // where an edge popout goes bare and a bar popout and a dock don't, are the
  // exceptions)
  function test_host_parity() {
    const bad = [];
    let compared = 0;
    for (const scene of root.scenes.filter(s => !s.model.fullscreen)) {
      for (const edgeName of Fixtures.edgeNames) {
        const inner = scene.model.barsById[scene.model.edges[edgeName].innerBarId];
        if (inner?.solid)
          continue;
        for (const kind of Fixtures.anchorKinds)
          for (const detached of [null,
            {
              "distance": 0
            }
          ]) {
            const results = ["barPopout", "edgePopout", "dock"].map(surface => root.solve(scene, Object.assign(root.requestOf(scene, surface, edgeName, kind, ""), {
                "id": surface === "dock" ? "dock:main" : `${surface}:`,
                "detached": detached,
                "follow": "edge"
              })));
            if (results[1].attach.edgeAway)
              continue;
            compared++;
            for (const result of results.slice(1))
              if (JSON.stringify([result.ends, result.attach.barId]) !== JSON.stringify([results[0].ends, results[0].attach.barId]))
                bad.push(`${scene.name}/${edgeName}/${kind}: ends or followed bar differ between a bar popout and another surface`);
          }
      }
    }
    verify(compared > 0, "nothing compared");
    root.verifyNone(bad);
  }

  // A free menu over a fullscreen window meets what an edge menu there does
  // (each end's outcome, face, fillet and rule, and `rules.ends`) and sits in
  // the bare work area where FreeMenuPlace puts it
  function test_free_menu_over_fullscreen() {
    const scene = root.scenes.find(s => s.name === "userBar4Fullscreen");
    const gaps = scene.input.env.islandGaps;
    const screen = scene.input.env.screen;
    const free = root.solve(scene, root.requestOf(scene, "freeMenu", "", "centre", ""));
    const kept = end => ({
          "outcome": end.outcome,
          "face": end.face,
          "fillet": end.fillet,
          "rule": end.rule
        });
    for (const edgeName of Fixtures.edgeNames) {
      const menu = root.solve(scene, root.requestOf(scene, "edgeMenu", edgeName, "centre", ""));
      compare(kept(free.ends.start), kept(menu.ends.start), edgeName + " start");
      compare(kept(free.ends.end), kept(menu.ends.end), edgeName + " end");
      compare(free.rules.ends, "edgesBareOverFullscreen");
      compare(menu.rules.ends, "edgesBareOverFullscreen");
    }
    const placed = FreeMenuPlace.place({
      "width": screen.width,
      "height": screen.height,
      "insets": gaps,
      "box": {
        "width": root.content.length,
        "height": root.content.depth
      },
      "opener": null,
      "anchor": {
        "at": "centre"
      },
      "cursor": null,
      "spot": null
    });
    compare(Fixtures.rectOf(free.box), {
      "x": placed.x,
      "y": placed.y,
      "width": root.content.length,
      "height": root.content.depth
    });
    verify(free.box.x >= gaps.left && free.box.y >= gaps.top && free.box.x + free.box.width <= screen.width - gaps.right && free.box.y + free.box.height <= screen.height - gaps.bottom, "inside the bare work area");
  }

  // The area a toast sits in, per side, px from that screen edge: the
  // frame line past the gap or what is reserved, whichever is farther, past other
  // programs' space and, on the sides but its own, every dock band; the gap
  // its own edge's (none attached), the opposite edge's, the start side's, the
  // end side's (`SurfaceRest.autoGaps`)
  function toastAreaOf(scene, request) {
    const gaps = SurfaceRest.autoGaps({
      "request": request,
      "model": scene.model,
      "env": scene.input.env
    });
    const [startName] = ScreenEdge.endEdges(request.edgeName);
    const opposite = ScreenEdge.oppositeName(request.edgeName);
    const area = {};
    for (const side of Fixtures.edgeNames) {
      const edge = scene.model.edges[side];
      const gap = side === request.edgeName ? (request.detached ? gaps.across : 0) : side === opposite ? gaps.across : side === startName ? gaps.start : gaps.end;
      area[side] = Math.max(edge.frameLine + gap, edge.reserved + edge.menuZone) + edge.foreign + (side === request.edgeName ? 0 : SurfaceContext.ownZoneExcluded(edge, request.id));
    }
    return area;
  }

  // A toast's slot lies in that area, against its own edge's side and at its
  // share (`anchor.position`) of the room along it; its box, footprint and outline
  // are the slot, its window covers it, and over a fullscreen window the area is
  // the bare gaps
  function test_toast_area() {
    const bad = [];
    for (const scene of root.scenes)
      for (const request of root.requestsOf(scene).filter(r => r.surface === "toast")) {
        const result = root.solve(scene, request);
        const slot = result.slots[request.id];
        const tag = root.tagOf(scene, request);
        const env = scene.input.env;
        const name = request.edgeName;
        const vertical = name === "left" || name === "right";
        const area = scene.model.fullscreen ? env.islandGaps : root.toastAreaOf(scene, request);
        const room = vertical ? env.screen.height - area.top - area.bottom - slot.height : env.screen.width - area.left - area.right - slot.width;
        const along = vertical ? slot.y - area.top : slot.x - area.left;
        const want = room * request.anchor.position;
        const against = {
          "top": slot.y - area.top,
          "left": slot.x - area.left,
          "bottom": env.screen.height - slot.y - slot.height - area.bottom,
          "right": env.screen.width - slot.x - slot.width - area.right
        }[name];
        if (Math.abs(against) > 1e-6 || Math.abs(along - Math.max(0, want)) > 1e-6)
          bad.push(`${tag}: slot ${JSON.stringify(slot)} off the area ${JSON.stringify(area)} (against ${against}, along ${along} of ${want})`);
        const rect = Fixtures.rectOf(slot);
        if (JSON.stringify([Fixtures.rectOf(result.box), result.footprint[0], result.outline.box]) !== JSON.stringify([rect, rect, rect]))
          bad.push(`${tag}: box, footprint or outline is not the slot`);
        if (!(result.slots[request.id].rule && Object.keys(result.slots).length === 1))
          bad.push(`${tag}: slots is not the one slot with its rule`);
      }
    root.verifyNone(bad);
    // dockBottomLeft: screen 1440 high, bottom frame line 14, bottom dock band
    // 60. A bottom toast reaches past its own dock's band: attached it ends on
    // the frame line, 1440 - 14 = 1426; detached, less `gaps.across` 6, 1420. A
    // right toast keeps clear of the band: frame line 14 + gap 6 + 60 from the
    // bottom, 1440 - 80 = 1360
    const docks = root.scenes.find(s => s.name === "dockBottomLeft");
    const bottom = root.requestOf(docks, "toast", "bottom", "end", "");
    const bottomSlot = detached => root.solve(docks, Object.assign({}, bottom, {
        "detached": detached
      })).slots[bottom.id];
    compare(bottomSlot(null).y + bottomSlot(null).height, 1426, "bottom, attached");
    compare(bottomSlot({
      "distance": 0
    }).y + bottomSlot({
      "distance": 0
    }).height, 1420, "bottom, detached");
    const right = root.requestOf(docks, "toast", "right", "end", "");
    const rightSlot = root.solve(docks, right).slots[right.id];
    compare(rightSlot.y + rightSlot.height, 1360, "right");
  }

  // The mirror of a scene (top and bottom swapped, or left and right where
  // no pill lies along an edge) places the mirror of a surface on a swapped
  // edge: its box, footprint, outline, reach and slot are the original's seen
  // from the other side of the screen
  function test_mirror_per_edge() {
    const bad = [];
    let compared = 0;
    for (const scene of root.scenes) {
      for (const swap of [["top", "bottom"], ["left", "right"]]) {
        const vertical = swap[0] === "top";
        if (!vertical && scene.fixture.pills)
          continue;
        const mirrored = root.sceneOf(scene.name, Fixtures.mirroredFixture(scene.fixture, swap), scene.content);
        const screen = scene.input.env.screen;
        const flip = rect => root.mirrorRect(rect, vertical, screen.width, screen.height);
        for (const request of root.requestsOf(scene).filter(r => swap.includes(r.edgeName))) {
          const other = Object.assign({}, request, {
            "edgeName": swap[1 - swap.indexOf(request.edgeName)]
          });
          const result = root.solve(scene, request);
          const twin = root.solve(mirrored, other);
          compared++;
          const tag = root.tagOf(scene, request);
          const sameRects = (a, b, what) => {
            if (rectsKey(a.map(flip)) !== rectsKey(b))
              bad.push(`${tag}: ${what} ${JSON.stringify(b)} is not the mirror of ${JSON.stringify(a)}`);
          };
          sameRects([Fixtures.rectOf(result.box)], [Fixtures.rectOf(twin.box)], "box");
          sameRects(result.footprint, twin.footprint, "footprint");
          sameRects([result.outline.box], [twin.outline.box], "outline");
          sameRects(result.reach ? [result.reach] : [], twin.reach ? [twin.reach] : [], "reach");
          sameRects(result.slots ? Object.values(result.slots) : [], twin.slots ? Object.values(twin.slots) : [], "slot");
        }
      }
    }
    verify(compared > 0, "nothing compared");
    root.verifyNone(bad);
  }

  // At scale 1.25 a box edge falls on a fraction, and every window is still
  // whole px (the compositor takes integers) and covers it
  function test_windows_are_whole_px() {
    const scene = root.scenes.find(s => s.name === "userBar4Scaled");
    const bad = [];
    for (const request of root.requestsOf(scene)) {
      const w = root.solve(scene, request).window;
      for (const part of [w.margins, w.size])
        for (const key in part)
          if (!Number.isInteger(part[key]))
            bad.push(`${root.tagOf(scene, request)}: ${key} ${part[key]}`);
    }
    root.verifyNone(bad);
  }

  // The scene of a screen is the same for two screens, its name aside, and
  // so is the answer on it
  function test_one_scene_per_screen() {
    const first = Fixtures.userBar4();
    const second = Fixtures.resizedFixture(Object.assign({}, first, {
      "screenName": "DP-2",
      "entries": first.entries.map(entry => Object.assign({}, entry, {
          "monitor": "DP-2"
        }))
    }), 2560, 1440);
    const one = root.sceneOf("DP-1", first, root.content);
    const two = root.sceneOf("DP-2", second, root.content);
    const named = value => JSON.stringify(value).replace(/DP-1/g, "DP-2");
    compare(named(one.model), JSON.stringify(two.model));
    for (const request of root.requestsOf(one))
      compare(named(root.solve(one, request)), JSON.stringify(root.solve(two, Object.assign({}, request, {
        "screenName": "DP-2"
      }))), root.tagOf(one, request));
  }

  // The same inputs answer the same, and an answer never changes its input
  function test_equal_inputs_equal_results() {
    const bad = [];
    for (const scene of root.scenes)
      for (const request of root.requestsOf(scene)) {
        const input = root.solveInput(scene, request);
        const before = JSON.stringify(input);
        const first = PlacementEngine.solve(input);
        const second = PlacementEngine.solve(JSON.parse(before));
        if (JSON.stringify(first) !== JSON.stringify(second))
          bad.push(`${root.tagOf(scene, request)}: two answers differ`);
        if (JSON.stringify(input) !== before)
          bad.push(`${root.tagOf(scene, request)}: the input changed`);
      }
    root.verifyNone(bad);
  }

  // The hosts' `overBars(p)` over a dock entry is `overBarsOf` over what it
  // filters: the shown docks of the screen but the surface's own, whatever the
  // surface, over every detached or attached edge surface
  function test_over_bars_is_the_split() {
    const bad = [];
    let split = 0;
    for (const scene of root.scenes) {
      const screen = scene.input.env.screen;
      const dock = (id, over) => Object.assign({
          "id": id,
          "kind": "dock",
          "screen": screen.name,
          "phase": "open",
          "footprint": [
            {
              "x": screen.width - 60,
              "y": screen.height / 2 - 100,
              "width": 60,
              "height": 200
            }
          ]
        }, over);
      const entries = [dock("dock:b"), dock("dock:c", {
          "phase": "yielded"
        }), dock("dock:d", {
          "screen": "DP-2"
        }), dock("dock:e", {
          "kind": "toast"
        }), dock("dock:a")];
      for (const request of root.requestsOf(scene).filter(r => r.edgeName !== "")) {
        const result = root.solve(scene, request);
        for (const shown of [[], entries]) {
          const via = SurfaceContext.overBars({
            "edge": ScreenEdge.fromName(request.edgeName),
            "frameLine": result.frameLine,
            "width": screen.width,
            "height": screen.height,
            "detached": result.attach.detached,
            "bare": result.rules.ends !== null,
            "footprint": result.footprint,
            "id": request.id,
            "screen": screen.name,
            "entries": shown
          });
          const direct = PlacementEngine.overBarsOf({
            "result": result,
            "docks": shown.length > 0 ? [shown[0].footprint] : []
          });
          if (direct !== null)
            split++;
          if (JSON.stringify(via) !== JSON.stringify(direct))
            bad.push(`${root.tagOf(scene, request)}: overBars ${JSON.stringify(via)} against overBarsOf ${JSON.stringify(direct)}`);
        }
      }
    }
    verify(split > 0, "nothing splits");
    root.verifyNone(bad);
  }

  // The stretch a box (or a submenu's join) carries lies over its whole rest
  // pill, as solved and as drawn (pill space), exact: EdgeAttach.progressStretch
  // never draws it inside the pill, nor does SurfaceDrawn round it inside
  function stretchMisses(tag, result, motion) {
    const bad = [];
    const stretch = result.box?.stretch;
    const pill = result.box?.pill;
    if (stretch && pill && !(stretch.start <= pill.start && stretch.end >= pill.start + pill.length))
      bad.push(`${tag}: box stretch ${JSON.stringify(stretch)} inside pill ${JSON.stringify(pill)}`);
    const rest = result.join?.stretch ? result.join.pill : pill;
    for (const drawn of SurfaceDrawn.pillStretchOf({
      "result": result,
      "motion": motion
    }))
      if (!(drawn.start <= 0 && drawn.end >= rest.length))
        bad.push(`${tag}: drawn stretch ${JSON.stringify(drawn)} inside pill length ${rest.length}`);
    return bad;
  }

  function test_stretch_covers_its_pill() {
    let bad = [];
    const full = {
      "progress": 1,
      "gliding": {}
    };
    for (const scene of root.scenes)
      for (const request of root.requestsOf(scene))
        bad = bad.concat(root.stretchMisses(root.tagOf(scene, request), root.solve(scene, request), full));
    for (const name of ["submenuRightDrawn", "nestedSubmenuDrawn"]) {
      const input = Fixtures[name]();
      bad = bad.concat(root.stretchMisses(name, input.result, input.motion));
    }
    root.verifyNone(bad);
  }

  // The outline is the box's rect and each end's outcome, line and fillet
  function test_outline_is_the_box_and_ends() {
    const bad = [];
    for (const scene of root.scenes)
      for (const request of root.requestsOf(scene)) {
        const result = root.solve(scene, request);
        const outline = result.outline;
        const kept = end => ({
              "outcome": end.outcome,
              "line": end.line,
              "fillet": end.fillet
            });
        const free = request.surface === "freeMenu";
        const want = {
          "edgeName": request.edgeName,
          "box": Fixtures.rectOf(result.box),
          "ends": free ? null : {
            "start": kept(result.ends.start),
            "end": kept(result.ends.end)
          },
          "radius": scene.input.env.radius,
          "detached": result.attach.detached
        };
        if (JSON.stringify(outline) !== JSON.stringify(want))
          bad.push(`${root.tagOf(scene, request)}: outline ${JSON.stringify(outline)} against ${JSON.stringify(want)}`);
      }
    root.verifyNone(bad);
  }

  // The paths of `solve`'s api that are null for `request` over `result`
  // (`content` null or not)
  function nullPathsOf(request, result) {
    const free = request.surface === "freeMenu";
    const toast = request.surface === "toast";
    const paths = [];
    if (!request.content)
      paths.push("box", "attach.mode", "outline", "window", "reach", "footprint", "slideDistance", "slots", "footprints");
    else {
      if (toast || free)
        paths.push("attach.mode");
      if (!result.attach.detached || toast || free)
        paths.push("reach");
      if (free)
        paths.push("slideDistance");
      if (!toast)
        paths.push("slots", "footprints");
    }
    if (!toast)
      paths.push("growth");
    if (!request.content && (toast || free))
      paths.push("slideEdge");
    if (free)
      paths.push("frameLine", "frame");
    if (request.surface !== "submenu")
      paths.push("side", "join", "parentStretch");
    else
      paths.push("attach.mode", "window", "frameLine", "frame");
    if (request.surface === "submenu" && !request.content)
      paths.push("join", "parentStretch");
    else if (request.surface === "submenu" && request.parent.side)
      paths.push("join");
    return paths;
  }

  // Every path of `solve`'s api is answered for `request` over `scene` (a
  // submenu's `parent` rides in its request), null exactly where the spec
  // lets it be; each decided object carries its rule. Returns the misses
  function pathMisses(scene, asked, tag) {
    const bad = [];
    const result = root.solve(scene, asked);
    const nulls = root.nullPathsOf(asked, result);
    for (const path of Object.keys(PlacementEngine.api.solve.out)) {
      const value = Utils.valueAt(result, path.split("."));
      if (value === undefined || (value === null) !== nulls.includes(path))
        bad.push(`${tag}: ${path} is ${JSON.stringify(value)}`);
    }
    const decided = [result.attach, result.ends.start, result.ends.end, result.room, result.reach, result.window].concat(result.slots ? Object.values(result.slots) : [], result.growth ? [result.growth] : []).filter(object => object !== null);
    for (const object of decided)
      if (!object.rule)
        bad.push(`${tag}: ${JSON.stringify(object)} has no rule`);
    if (Object.keys(result.rules).sort().join() !== "box,ends,side,slide" || (asked.content === null && result.rules.box !== null))
      bad.push(`${tag}: rules ${JSON.stringify(result.rules)}`);
    return bad;
  }

  // Every path of `solve`'s api is answered, null exactly where the spec
  // lets it be; each decided object carries its rule
  function test_every_path_answered() {
    let bad = [];
    for (const scene of root.scenes)
      for (const request of root.requestsOf(scene))
        for (const content of [scene.content, null])
          bad = bad.concat(root.pathMisses(scene, Object.assign({}, request, {
            "content": content
          }), root.tagOf(scene, request) + (content ? "" : "/no content")));
    root.verifyNone(bad);
  }

  // The same for a submenu of a bar popout on a pill bar (`submenuRightSolve`) and a submenu of that submenu (`nestedSubmenuSolve`), with content and without
  function test_submenu_paths_answered() {
    let bad = [];
    for (const name of ["submenuRightSolve", "nestedSubmenuSolve"]) {
      const input = Fixtures[name]();
      const scene = {
        "model": input.model,
        "input": input
      };
      for (const content of [input.request.content, null])
        bad = bad.concat(root.pathMisses(scene, Object.assign({}, input.request, {
          "content": content
        }), name + (content ? "" : "/no content")));
    }
    root.verifyNone(bad);
  }

  function test_model_time() {
    const inputs = [];
    for (let cycle = 0; cycle < Math.ceil(200 / root.scenes.length); cycle++)
      for (const scene of root.scenes)
        inputs.push(scene.input);
    budget.check("model", PlacementEngine.model, inputs, "");
  }

  function test_solve_time() {
    const inputs = [];
    for (const scene of root.scenes)
      for (const request of root.requestsOf(scene))
        inputs.push(root.solveInput(scene, request));
    budget.check("solve", PlacementEngine.solve, inputs, "");
  }

  function test_drawn_time() {
    const inputs = [];
    for (let cycle = 0; cycle < 100; cycle++)
      inputs.push(Fixtures.userBar4Drawn(), Fixtures.solidPillsTopDrawn(), Fixtures.pillTopDrawn());
    budget.check("drawn", PlacementEngine.drawn, inputs, "");
  }
}
