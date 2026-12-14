// The placement fixtures: plain data, the named screens of the placement
// engine's spec, each a bar set's entries and what ScreenEdgeManager gathers
// besides. tst_PlacementMatrix builds the bar set from them (bar/Fixtures.js
// barSet) and derives the env's connectorGap and islandGaps itself, so a
// fixture never writes either. Not a pragma library: the importing test's
// BarEngine and `BarFixtures` (bar/Fixtures.js) are what the model builders
// below call. barModelOf runs the bar model; rectOf a box's rect; the *Model
// builders make PlacementEngine.model's input.
//
// A builder returns { entries, over, screenName, zones, away, pills?,
// gapsKnown?, wallRoom?, reported?, ownAtReport?, reservedReport?, fullscreen? }:
//   entries, over   as barSet takes them: `over.env` has screenBorder,
//                   borderWidth, radius, screenMargin; `over.gapsOut` is per
//                   edge name. A key left out takes barSet's and
//                   Fixtures.env's default: radius 12, screenMargin 8,
//                   borderWidth 1, screenBorder false, gaps 10 on every edge
//   screenName      the screen (DP-1, 2560x1440: barSet's default output)
//   zones           { [owner]: { screenName, edgeName, size } } (the records
//                   `ScreenEdgeManager.setZone` holds): a `menu:*` owner is an
//                   integrated menu's zone, a `dock:*` one a dock's, which no
//                   placement helper reads today
//   away            the auto-hiding bar ids out of place (ScreenEdgeManager.awayOn)
//   pills           { [barId]: [{ id, start, length, startJoined, endJoined }] }:
//                   each bar's pills at rest, px along the bar from its
//                   window's start (the pill shape EdgeAttach.place reads, with the
//                   pill's id); absent = none
//   widgets         { [pillId]: [{ id, start, length }] }: the widgets of the
//                   section holding that pill, px along the bar from the
//                   section's start (absent: one, the pill's id, over the
//                   whole pill)
//   gapsKnown       whether a compositor backend answered the gaps (absent = true)
//   wallRoom        { [radius]: px }, hand-worked from the fixture's values and
//                   never by calling placement code
//   reported        { top, right, bottom, left }: what the compositor reports
//                   reserved on the screen (absent = no report)
//   ownAtReport     the same: what axiom's own layers reserved then
//   reservedReport  whether the compositor's report counts every program's
//                   layers (absent = false)
//   fullscreen      whether the screen has a fullscreen window (absent = false)
//
// <name>Model() is the fixture's input to PlacementEngine.model: the bar set
// run through the bar model (as ScreenEdgeManager runs it), `state.zones` as
// zone records from the owner keys, `state.reported` from `reported` and
// `ownAtReport`, `state.revealedById` from `away`, `env.supports` from
// `reservedReport`, each bar's `restPills`, `restSections`, `restSpan` and `islandSpan` from
// `pills` (a section each, in the order of BarsConfig.sectionNames, holding
// its `widgets`) and where its window lies (the feeder's, ScreenEdgeManager).
// <name>Solve() is the fixture's input to PlacementEngine.solve: an edge
// popout on the left edge asking for 200 along by 300 deep from the screen's
// start, over <name>Model()'s scene; a row's `with` varies the request.
//
// <name>Drawn() is the fixture's input to PlacementEngine.drawn: `solve`'s
// answer for <name>Solve() at rest (progress 1, nothing gliding), the surface
// drawn 40 px from the screen edge, 300 deep, its joins covering 30 px with
// fillets of 26; a row's `with` varies the motion and the state. Only the
// fixtures a `drawn` row reads have one. pillTopDrawn asks for a bar popout on
// its pill (top edge, `p1`'s start (113), 300 along by 200 deep), the one a
// stretch and a cover need.

var edgeNames = ["top", "right", "bottom", "left"];

// The word of `request.anchor.kind`
var anchorKinds = ["start", "centre", "end"];

// Every fixture of the golden, in the file's words
var goldenFixtureNames = ["userBar4", "cornerSqueeze", "pillTop", "solidPillsTop", "hiddenPillInSolid", "autoHideSolidTop", "nonReservingTop", "floatingNoIslands", "stripTop", "dockBottomLeft", "noBackend"];

// The one rest pill of the pill bars here, 100-400 px along the bar
function _pill() {
  return {
    "id": "p1",
    "start": 100,
    "length": 300,
    "startJoined": false,
    "endJoined": false
  };
}

function _fixture(entries, over, extra) {
  return Object.assign({
    "entries": entries,
    "over": over ?? {},
    "screenName": "DP-1",
    "zones": {},
    "away": []
  }, extra);
}

// The user's bar: border on, width 1, radius 26, screen margin 14, compositor
// gaps 6; one top bar with no surface, reserving, thickness 26, edge padding 6.
// The windows line on the top edge is 52 = margin 14 + thickness 26 + 2 x edge
// padding 6 (a transparent bar inside the border is 1 + 6 + 26 + 6 = 39 deep
// from where it lies at margin - 1 = 13; it reserves that less its gaps_out
// trim, and the windows line adds gaps_out back). The frame's corner arc ends
// at margin + radius, so the room a wall fillet has is 52 - (14 + radius):
// 12 at radius 26, 8 at 30, -12 at 50.
function userBar4() {
  return _fixture([
    {
      "id": "top",
      "surface": "none",
      "thickness": 26,
      "edgePadding": 6
    }
  ], {
    "env": {
      "screenBorder": true,
      "borderWidth": 1,
      "radius": 26,
      "screenMargin": 14
    },
    "gapsOut": {
      "top": 6,
      "right": 6,
      "bottom": 6,
      "left": 6
    }
  }, {
    "wallRoom": {
      "26": 12,
      "30": 8,
      "50": -12
    }
  });
}

// userBar4 with the top bar 15 thick: the windows line is 14 + 15 + 2 x 6 = 41,
// the room 41 - (14 + 26) = 1, below the floor of 2
function cornerSqueeze() {
  const f = userBar4();
  f.entries[0].thickness = 15;
  f.wallRoom = {
    "26": 1
  };
  return f;
}

// userBar4 with the top bar a pill bar, one pill at rest
function pillTop() {
  const f = userBar4();
  f.entries[0].surface = "pills";
  f.pills = {
    "top": [_pill()]
  };
  delete f.wallRoom;
  return f;
}

// pillTop plus a left pill bar whose one pill `l1` starts clear of the top
// corner, past the far wall of a 200-deep box on the top bar: nothing there
// carries a join into the left bar's end
function pillTopLeft() {
  const f = pillTop();
  f.entries.push({
    "id": "left",
    "surface": "pills",
    "edge": "left",
    "thickness": 26,
    "edgePadding": 6
  });
  f.pills.left = [
    {
      "id": "l1",
      "start": 400,
      "length": 300,
      "startJoined": false,
      "endJoined": false
    }
  ];
  return f;
}

// pillTop with its pill shorter than a fillet's curve: 100-130 px along the bar
function pillTopShort() {
  const f = pillTop();
  f.pills.top[0].length = 30;
  return f;
}

// pillTop with the bar auto-hiding, hidden, the border on as userBar4's
function hiddenPillTop() {
  const f = pillTop();
  f.entries[0].autoHide = "always";
  f.away = ["top"];
  return f;
}

// A reserving pill bar with a reserving transparent bar inside it, border off
function pillsNoneTop() {
  return _fixture([
    {
      "id": "pill",
      "surface": "pills"
    },
    {
      "id": "inner",
      "surface": "none"
    }
  ], {}, {
    "pills": {
      "pill": [_pill()]
    }
  });
}

// A reserving solid top bar with a pill bar inside it, border off
function solidPillsTop() {
  return _fixture([
    {
      "id": "top",
      "surface": "bar"
    },
    {
      "id": "pill",
      "surface": "pills"
    }
  ], {}, {
    "pills": {
      "pill": [_pill()]
    }
  });
}

// solidPillsTop with the pill bar auto-hiding, hidden
function hiddenPillInSolid() {
  const f = solidPillsTop();
  f.entries[1].autoHide = "always";
  f.away = ["pill"];
  return f;
}

// An auto-hiding solid top bar, hidden, border off
function autoHideSolidTop() {
  return _fixture([
    {
      "id": "top",
      "surface": "bar",
      "autoHide": "always"
    }
  ], {}, {
    "away": ["top"]
  });
}

// A shown transparent top bar reserving nothing
function nonReservingTop() {
  return _fixture([
    {
      "id": "top",
      "surface": "none",
      "reserveSpace": false
    }
  ]);
}

// `nonReservingTop` with the bar solid and the screen border on: the bar covers the border, its frame at its outer edge
function nonReservingSolidTopBorder() {
  const f = nonReservingTop();
  f.entries[0].surface = "bar";
  f.over = {
    "env": {
      "screenBorder": true
    }
  };
  return f;
}

// `nonReservingTop` with an inner accent line: its `trim` is 0, so windows keep `gapsOut` past it
function nonReservingInnerAccentTop() {
  return _fixture([
    {
      "id": "top",
      "surface": "none",
      "reserveSpace": false,
      "style": {
        "accentLine": "inner"
      }
    }
  ]);
}

// A floating pill bar (an island per group) showing no islands
function floatingNoIslands() {
  return _fixture([
    {
      "id": "top",
      "surface": "pills",
      "floating": true
    }
  ]);
}

// A floating pill bar (an island per group) with one island showing, border on
function floatingIslandTop() {
  const f = floatingNoIslands();
  f.over = {
    "env": {
      "screenBorder": true
    }
  };
  f.pills = {
    "top": [_pill()]
  };
  return f;
}

// hiddenPillInSolid with the screen border on
function hiddenPillInSolidBorder() {
  const f = hiddenPillInSolid();
  f.over = {
    "env": {
      "screenBorder": true
    }
  };
  return f;
}

// userBar4 with a fullscreen window on the screen
function userBar4Fullscreen() {
  const f = userBar4();
  f.fullscreen = true;
  return f;
}

// userBar4 on a 2048 x 1152 output: 2560 x 1440 at scale 1.25, in logical px,
// where a content of 300.8 x 160.8 (376 x 201 device px) puts box edges on
// fractions
function userBar4Scaled() {
  return resizedFixture(userBar4(), 2048, 1152);
}

// `fixture` on an output of `width` x `height`
function resizedFixture(fixture, width, height) {
  return Object.assign({}, fixture, {
    "over": Object.assign({}, fixture.over, {
      "env": Object.assign({}, fixture.over.env, {
        "outputs": [
          {
            "name": fixture.screenName,
            "width": width,
            "height": height
          }
        ]
      })
    })
  });
}

// userBar4 plus an integrated top menu's zone of 120
function stripTop() {
  const f = userBar4();
  f.zones = {
    "menu:a": {
      "screenName": "DP-1",
      "edgeName": "top",
      "size": 120
    }
  };
  delete f.wallRoom;
  return f;
}

// userBar4 plus two docks, which no helper reads: it records what userBar4 does
function dockBottomLeft() {
  const f = userBar4();
  f.zones = {
    "dock:a": {
      "screenName": "DP-1",
      "edgeName": "bottom",
      "size": 60
    },
    "dock:b": {
      "screenName": "DP-1",
      "edgeName": "left",
      "size": 50
    }
  };
  delete f.wallRoom;
  return f;
}

// userBar4's bar with no compositor backend: no gaps, none answered
function noBackend() {
  const f = userBar4();
  f.over.gapsOut = {
    "top": 0,
    "right": 0,
    "bottom": 0,
    "left": 0
  };
  f.gapsKnown = false;
  delete f.wallRoom;
  return f;
}

// A reserving solid top bar, border off, compositor gaps 6: Hyprland, whose
// report counts every program's layers, at what axiom's own reserved then
function hypr() {
  return _fixture([
    {
      "id": "top",
      "surface": "bar"
    }
  ], {
    "gapsOut": {
      "top": 6,
      "right": 6,
      "bottom": 6,
      "left": 6
    }
  }, {
    "reported": {
      "top": 40,
      "right": 0,
      "bottom": 0,
      "left": 0
    },
    "ownAtReport": {
      "top": 40,
      "right": 0,
      "bottom": 0,
      "left": 0
    },
    "reservedReport": true
  });
}

// hypr on niri, which reports axiom's own layers: its report equals
// ownAtReport, so without the key nothing is other programs'
function niri() {
  const f = hypr();
  f.reservedReport = false;
  return f;
}

// pillTopLeft seen from the other side: the side pill bar, still id `left`,
// on the right edge
function pillTopRight() {
  return mirroredFixture(pillTopLeft(), ["left", "right"]);
}

// `fixture` with the two edge names in `edgeNames` swapped (["top", "bottom"]
// or ["left", "right"]) on every bar entry's edge, every zone and every
// per-edge key (`reported`, `ownAtReport`, `over.gapsOut`, `over.islandGaps`):
// the same screen seen from the other side. Pills stay as given (px along
// their bar)
function mirroredFixture(fixture, edgeNames) {
  const swap = name => name === edgeNames[0] ? edgeNames[1] : name === edgeNames[1] ? edgeNames[0] : name;
  const swapKeys = record => record === undefined ? undefined : Object.assign({}, ...Object.keys(record).map(key => ({
        [swap(key)]: record[key]
      })));
  const over = Object.assign({}, fixture.over);
  for (const key of ["gapsOut", "islandGaps"])
    if (over[key] !== undefined)
      over[key] = swapKeys(over[key]);
  const mirrored = Object.assign({}, fixture, {
    "entries": fixture.entries.map(entry => Object.assign({}, entry, {
        "edge": swap(entry.edge ?? "top")
      })),
    "over": over,
    "zones": Object.assign({}, ...Object.keys(fixture.zones).map(owner => ({
          [owner]: Object.assign({}, fixture.zones[owner], {
            "edgeName": swap(fixture.zones[owner].edgeName)
          })
        })))
  });
  for (const key of ["reported", "ownAtReport"])
    if (fixture[key] !== undefined)
      mirrored[key] = swapKeys(fixture[key]);
  return mirrored;
}

// A box's x, y, width and height, as the tests compare rects
function rectOf(box) {
  return {
    "x": box.x,
    "y": box.y,
    "width": box.width,
    "height": box.height
  };
}

// The bar set of `fixture` run through the bar model, as ScreenEdgeManager
// runs it: the env (`env`, with connectorGap and islandGaps derived after
// barSet and BarFixtures.env fill their defaults), the screen and its placed
// bars
function barModelOf(fixture) {
  const set0 = BarFixtures.barSet(fixture.entries, fixture.over);
  const e = BarFixtures.env(set0.env);
  const over = Object.assign({}, fixture.over, {
    "env": Object.assign({}, fixture.over.env, {
      "connectorGap": 2 * e.radius
    }),
    "islandGaps": BarEngine.islandGapsOf({
      "gapsOut": set0.gapsOut,
      "gapsKnown": fixture.gapsKnown ?? true,
      "screenMargin": e.screenMargin
    })
  });
  const set = BarFixtures.barSet(fixture.entries, over);
  const input = BarFixtures.modelInput(set, fixture.screenName);
  return {
    "fixture": fixture,
    "env": input.env,
    "screen": set.env.outputs.find(o => o.name === fixture.screenName),
    "bars": BarEngine.model(input).bars
  };
}

// What the integrated menus open on `edgeName` of the fixture's screen
// reserve together: the sum of the sizes of its `menu:*` zones there
// (ScreenEdgeManager.zoneOn)
function zoneOn(fixture, edgeName) {
  return Object.keys(fixture.zones).filter(owner => owner.startsWith("menu:")).map(owner => fixture.zones[owner]).filter(zone => zone.screenName === fixture.screenName && zone.edgeName === edgeName).reduce((sum, zone) => sum + zone.size, 0);
}

// Where a bar's window starts along its edge, at its start or end: the menu
// zone, the end's yield line less its reach (ScreenEdgeManager.barStartOn)
function barStartOn(fixture, bar, atStart) {
  const end = atStart ? bar.ends.start : bar.ends.end;
  return zoneOn(fixture, BarEnds.endEdges(bar)[atStart ? 0 : 1]) + end.yieldLine - end.reach;
}

// What the owner feeds with a bar of `scene` (barModelOf): its pills at rest
// in screen px, from the fixture's, and where its window lies along its edge,
// from where the bar starts and ends there (barStartOn) and where its
// islands may reach (BarEngine.solve)
function _restOf(scene, bar) {
  const fixture = scene.fixture;
  const span = bar.vertical ? scene.screen.height : scene.screen.width;
  const start = barStartOn(fixture, bar, true);
  const length = span - start - barStartOn(fixture, bar, false);
  const solved = BarEngine.solve({
    "request": {
      "id": bar.id,
      "start": start,
      "length": length,
      "measures": []
    },
    "model": {
      "bars": scene.bars
    },
    "env": scene.env,
    "tuning": BarEngine.tuning
  });
  return {
    "restPills": (fixture.pills?.[bar.id] ?? []).map(pill => ({
          "id": pill.id,
          "start": start + pill.start,
          "end": start + pill.start + pill.length,
          "island": bar.island
        })),
    "restSections": (fixture.pills?.[bar.id] ?? []).map((pill, i) => ({
          "name": ["left", "center", "right"][i],
          "start": pill.start,
          "length": pill.length,
          "widgets": fixture.widgets?.[pill.id] ?? [
            {
              "id": pill.id,
              "start": 0,
              "length": pill.length
            }
          ]
        })),
    "restSpan": {
      "start": start,
      "end": start + length
    },
    "islandSpan": {
      "start": start + solved.islandStart,
      "end": start + solved.islandEnd
    }
  };
}

// PlacementEngine.model's input for `fixture`
function modelInput(fixture) {
  const scene = barModelOf(fixture);
  const reportOf = edges => Object.assign({}, ...edgeNames.map(edgeName => ({
        [edgeName]: edges?.[edgeName] ?? 0
      })));
  return {
    "state": {
      "bars": scene.bars.map(bar => Object.assign({}, bar, _restOf(scene, bar))),
      "zones": Object.keys(fixture.zones).map(owner => Object.assign({
        "id": owner,
        "kind": owner.split(":")[0]
      }, fixture.zones[owner])),
      "reported": fixture.reported ? {
        [fixture.screenName]: {
          "reserved": reportOf(fixture.reported),
          "ownAtReport": reportOf(fixture.ownAtReport)
        }
      } : {},
      "revealedById": Object.assign({}, ...scene.bars.map(bar => ({
          [bar.id]: {
            "value": !fixture.away.includes(bar.id),
            "rule": bar.autoHiding ? "revealedOnceInPlace" : "shownWithoutAutoHide"
          }
        }))),
      "fullscreen": fixture.fullscreen ?? false,
      "overlayOpen": false
    },
    "env": {
      "screen": scene.screen,
      "border": scene.env.screenBorder,
      "strokeWidth": scene.env.borderWidth,
      "radius": scene.env.radius,
      "margin": scene.env.screenMargin,
      "connectorGap": scene.env.connectorGap,
      "gapsOut": scene.env.gapsOut,
      "islandGaps": scene.env.islandGaps,
      "supports": {
        "reservedReport": fixture.reservedReport ?? false
      }
    }
  };
}

function userBar4Model() {
  return modelInput(userBar4());
}

function dockBottomLeftModel() {
  return modelInput(dockBottomLeft());
}

function noBackendModel() {
  return modelInput(noBackend());
}

function stripTopModel() {
  return modelInput(stripTop());
}

function solidPillsTopModel() {
  return modelInput(solidPillsTop());
}

function hyprModel() {
  return modelInput(hypr());
}

function niriModel() {
  return modelInput(niri());
}

function autoHideSolidTopModel() {
  return modelInput(autoHideSolidTop());
}

// Two top bars, `b1` outer and `b2`, the scene knowing only `b1` while the
// reveal state still lists both (it lags a config edit by a run)
function staleRevealModel() {
  const input = modelInput(_fixture([
    {
      "id": "b1",
      "surface": "bar"
    },
    {
      "id": "b2",
      "surface": "pills"
    }
  ]));
  input.state.bars = input.state.bars.filter(bar => bar.id === "b1");
  return input;
}

// PlacementEngine.solve's input for `fixture`: the request (an edge popout on
// the left edge, its content 200 along by 300 deep, from the screen's start,
// following the edge's bar) over the fixture's scene
function _solveOf(fixture) {
  const input = modelInput(fixture);
  return {
    "request": {
      "id": "s",
      "surface": "edgePopout",
      "screenName": fixture.screenName,
      "edgeName": "left",
      "anchor": {
        "kind": "start",
        "at": 0,
        "barId": ""
      },
      "content": {
        "length": 200,
        "depth": 300
      },
      "follow": "edge",
      "detached": null
    },
    "model": PlacementEngine.model(input),
    "prev": null,
    "env": input.env,
    "tuning": PlacementEngine.tuning
  };
}

// PlacementEngine.solve's input for `after` (_solveOf's request on `edgeName`)
// with `prev` the answer to the same request over `before`'s scene
function _stickyOf(before, after, edgeName) {
  const request = fixture => {
    const input = _solveOf(fixture);
    input.request.edgeName = edgeName;
    return input;
  };
  return Object.assign(request(after), {
    "prev": PlacementEngine.solve(request(before))
  });
}

// autoHideSolidTop's scene after the bar slid out, its `prev` the answer with
// it shown
function autoHideSolidTopStickySolve() {
  const shown = autoHideSolidTop();
  shown.away = [];
  return _stickyOf(shown, autoHideSolidTop(), "left");
}

// stripTop's scene, its `prev` the answer before the menu's strip opened
function stripTopStickySolve() {
  return _stickyOf(userBar4(), stripTop(), "left");
}

// A top popout over a scene of `b1` alone, its `prev` the answer over `b1`
// and `b2` (the bar it followed)
function barGoneStickySolve() {
  const both = _fixture([
    {
      "id": "b1",
      "surface": "bar"
    },
    {
      "id": "b2",
      "surface": "pills"
    }
  ]);
  return _stickyOf(both, _fixture([both.entries[0]]), "top");
}

function userBar4Solve() {
  return _solveOf(userBar4());
}

// PlacementEngine.solve's input for a toast stack on userBar4's scene: not an
// edge popout asking 200 by 300 like _solveOf's, a set request on the top
// edge at `anchor.position` 1 of three rows `t1`, `t2`, `t3` (360 long, 80,
// 120 and 80 deep, newest first), 10 apart, held off the edge (detached at
// distance 0) with no set gap and no slide edge asked
function toast3Solve() {
  const input = userBar4Solve();
  input.request = Object.assign(input.request, {
    "id": "toasts",
    "surface": "toast",
    "edgeName": "top",
    "anchor": {
      "kind": "start",
      "at": 0,
      "barId": "",
      "position": 1
    },
    "content": {
      "rows": [
        {
          "id": "t1",
          "length": 360,
          "depth": 80
        },
        {
          "id": "t2",
          "length": 360,
          "depth": 120
        },
        {
          "id": "t3",
          "length": 360,
          "depth": 80
        }
      ]
    },
    "detached": {
      "distance": 0
    },
    "gap": null,
    "spacing": 10,
    "slideEdge": null
  });
  return input;
}

function cornerSqueezeSolve() {
  return _solveOf(cornerSqueeze());
}

function pillTopSolve() {
  return _solveOf(pillTop());
}

function pillTopLeftSolve() {
  return _solveOf(pillTopLeft());
}

function pillTopRightSolve() {
  return _solveOf(pillTopRight());
}

function pillTopShortSolve() {
  return _solveOf(pillTopShort());
}

function hiddenPillTopSolve() {
  return _solveOf(hiddenPillTop());
}

function hiddenPillInSolidBorderSolve() {
  return _solveOf(hiddenPillInSolidBorder());
}

function pillsNoneTopSolve() {
  return _solveOf(pillsNoneTop());
}

function autoHideSolidTopSolve() {
  return _solveOf(autoHideSolidTop());
}

function nonReservingTopSolve() {
  return _solveOf(nonReservingTop());
}

function nonReservingSolidTopBorderSolve() {
  return _solveOf(nonReservingSolidTopBorder());
}

function userBar4FullscreenSolve() {
  return _solveOf(userBar4Fullscreen());
}

function nonReservingInnerAccentTopSolve() {
  return _solveOf(nonReservingInnerAccentTop());
}

function dockBottomLeftSolve() {
  return _solveOf(dockBottomLeft());
}

function floatingNoIslandsSolve() {
  return _solveOf(floatingNoIslands());
}

function floatingIslandTopSolve() {
  return _solveOf(floatingIslandTop());
}

function stripTopSolve() {
  return _solveOf(stripTop());
}

function hyprSolve() {
  return _solveOf(hypr());
}

function niriSolve() {
  return _solveOf(niri());
}

// PlacementEngine.drawn's input for `solve`'s `input`: its answer at rest,
// the surface drawn as the header says
function _drawnOf(input) {
  const edgeName = input.request.edgeName;
  const vertical = edgeName === "left" || edgeName === "right";
  return {
    "result": PlacementEngine.solve(input),
    "motion": {
      "progress": 1,
      "gliding": {}
    },
    "state": {
      "edgeName": edgeName,
      "screenDepth": vertical ? input.env.screen.width : input.env.screen.height,
      "surface": {
        "acrossAt": 40,
        "depth": 300,
        "cover": {
          "start": 30,
          "end": 30
        },
        "fillet": {
          "start": 26,
          "end": 26
        }
      }
    }
  };
}

function userBar4Drawn() {
  return _drawnOf(userBar4Solve());
}

function solidPillsTopDrawn() {
  return _drawnOf(_solveOf(solidPillsTop()));
}

// Sets `input`'s request to a top bar popout from `at` px along (`kind:
// start`, `barId: "top"`), 300 along by 200 deep, following its opener, and
// returns `input`
function barPopoutOf(input, at) {
  input.request = Object.assign(input.request, {
    "surface": "barPopout",
    "edgeName": "top",
    "anchor": {
      "kind": "start",
      "at": at,
      "barId": "top"
    },
    "content": {
      "length": 300,
      "depth": 200
    },
    "follow": "opener"
  });
  return input;
}

function pillTopDrawn() {
  // the top bar starts at 13: the border's margin 14 less the 1 px it reaches
  // back over the border (BarEnds.endOnFrame); p1 starts 100 px into it
  return _drawnOf(barPopoutOf(pillTopSolve(), 113));
}

// PlacementEngine.solve's input for a bar popout in the middle of its pill:
// pillTop with two pills (`p1` 1100-1500 px along the bar, `p2` 2000-2300),
// `p1`'s section `left` holding two widgets (`w0`, 60 long at its start, and
// `p1w`, 340 long, which the popout's anchor lies in), and a popout 300 along
// by 200 deep from x 1173: its box, joined at neither end, lies inside its
// pill, on a 2560-wide screen
function pillTopMidSolve() {
  const fixture = pillTop();
  fixture.pills.top = [
    Object.assign(_pill(), {
      "start": 1100,
      "length": 400
    }),
    Object.assign(_pill(), {
      "id": "p2",
      "start": 2000,
      "length": 300
    })
  ];
  fixture.widgets = {
    "p1": [
      {
        "id": "w0",
        "start": 0,
        "length": 60
      },
      {
        "id": "p1w",
        "start": 60,
        "length": 340
      }
    ]
  };
  return barPopoutOf(_solveOf(fixture), 1173);
}

// pillTopMidSolve's `drawn` input, as pillTopDrawn is pillTopSolve's
function pillTopMidDrawn() {
  return _drawnOf(pillTopMidSolve());
}

// PlacementEngine.solve's input for a submenu (`surface: "submenu"`) of
// pillTopMidSolve's bar popout, on a 2560-wide screen, so (a) its box centre
// (1323) lies past 0.5 and short of 0.55 of the screen's width (it prefers
// right, and has more room on its left); the submenu (120 along, 150 deep,
// level with the parent's item 40 px below its top) (b) opens right, joined at
// its start (the parent's bar side), (c) its outer wall (1622) lies short of
// `p2` (2013) by more than the pill bar's merge, so its join runs straight; and
// a content 1130 deep (d) runs past the right of the screen (1460 + 1130) and
// fits on its left (1173 - 1130). Its request is built from the parent's answer
// as the adapter's `asParent` builds it (no submenu stretch), without an
// `origin`
function submenuRightSolve() {
  const input = pillTopMidSolve();
  const parent = PlacementEngine.solve(input);
  input.request = {
    "id": "s/submenu",
    "surface": "submenu",
    "screenName": input.request.screenName,
    "edgeName": "",
    "anchor": {
      "kind": "start",
      "at": parent.box.y + 40,
      "barId": ""
    },
    "content": {
      "length": 120,
      "depth": 150
    },
    "parent": {
      "box": parent.box,
      "edgeName": "top",
      "ends": parent.ends,
      "attach": parent.attach,
      "side": null
    }
  };
  return input;
}

// submenuRightSolve's child drawn, fully out under a parent half out. A submenu's
// drawn `state` is on the edge it grows from (its request has no edge), the
// screen's width its depth across it
function submenuRightDrawn() {
  const input = submenuRightSolve();
  const drawn = _drawnOf(input);
  drawn.state.edgeName = drawn.result.slideEdge.edgeName;
  drawn.state.screenDepth = input.env.screen.width;
  drawn.motion = {
    "progress": 1,
    "parent": {
      "progress": 0.5
    },
    "gliding": {}
  };
  return drawn;
}

// submenuRightSolve's submenu as the parent of a submenu: its answer is the
// parent's, so it (i) opens right, (ii) is joined at its start, (iii) has its
// box centre past 0.55 of the x span (the centre rule alone would open its child left), (iv)
// leaves room on its right for a content 200 deep and not for 1000, and on its
// left for 1000, and (v) its child, 120 long, level with its top, starts at
// 118 (90 where a submenu parent is not read as a side-edge parent: its ends
// then count as free at neither side). Built as the parent's adapter builds a
// parent (`side` its answer's, `edgeName` empty); no `origin`
function nestedSubmenuSolve() {
  const input = submenuRightSolve();
  const parent = PlacementEngine.solve(input);
  input.request = {
    "id": input.request.id + "/submenu",
    "surface": "submenu",
    "screenName": input.request.screenName,
    "edgeName": "",
    "anchor": {
      "kind": "start",
      "at": parent.box.y,
      "barId": ""
    },
    "content": {
      "length": 120,
      "depth": 200
    },
    "parent": {
      "box": parent.box,
      "edgeName": "",
      "ends": parent.ends,
      "attach": parent.attach,
      "side": parent.side
    }
  };
  return input;
}

// nestedSubmenu's child drawn, fully out under a parent half out
function nestedSubmenuDrawn() {
  const input = nestedSubmenuSolve();
  const drawn = _drawnOf(input);
  drawn.state.edgeName = drawn.result.slideEdge.edgeName;
  drawn.state.screenDepth = input.env.screen.width;
  drawn.motion = {
    "progress": 1,
    "parent": {
      "progress": 0.5
    },
    "gliding": {}
  };
  return drawn;
}

// overBarsOf's input: a box detached on the right edge of a 1000 x 600 screen
// whose bars' inner side is 40 px in, no docks shown (`docks`: each shown
// dock's rects); rows change it by `with`
function overBarsRight() {
  return {
    "result": {
      "slideEdge": {
        "edgeName": "right"
      },
      "footprint": [
        {
          "x": 600,
          "y": 450,
          "width": 300,
          "height": 80
        }
      ],
      "attach": {
        "detached": true
      },
      "rules": {
        "ends": null
      },
      "frameLine": 40,
      "screen": {
        "name": "DP-1",
        "width": 1000,
        "height": 600
      }
    },
    "docks": []
  };
}
