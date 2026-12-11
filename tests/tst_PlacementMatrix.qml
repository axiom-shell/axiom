import QtQuick
import QtTest
import qs.components.methods
import qs.components.methods.placement
import qs.components.methods.bar
import "bar/Fixtures.js" as BarFixtures
import "placement/Fixtures.js" as Fixtures
import "placement/PlacementMatrix.js" as Matrix

// Characterization of today's surface placement, one group per answer the
// hosts take from the helpers: what each end meets (`ends`), the room along
// the edge (`room`), the box (`box`), its window (`window`), its footprint
// on the screen (`footprint`) and how it slides in (`slideEdge`). The
// surfaces are a bar popout (one per bar), an edge popout and an edge menu
// (held) on each edge, at three places along it, over the named fixtures
// (placement/Fixtures.js). Recorded (placement/PlacementMatrix.js) so the
// code under it can change with the data held identical. The data is
// recorded by scripts/dev/fixtures.py golden PlacementMatrix and never
// edited by hand.
//
// `room`, `box`, `footprint` and `slideEdge` are what PlacementEngine.solve
// answers for a request with content (`_addScene`), `ends` and `window`
// SurfaceContext.sides over the frame inputs `_inputs` gathers, member by
// member, as EdgePlacement did before it sent one request (each line cites
// that member at 4521f942): the frame's inputs, from ScreenEdgeManager's
// answers over the bar model, and what BarPopouts and EdgePopout added (the
// popout's anchors). The env's connectorGap and islandGaps are derived as
// ScreenEdgeManager.barEnv derives them; the golden holds every value as the helpers return it.
TestCase {
  id: root

  name: "PlacementMatrix"

  GoldenMatrix {
    id: golden

    testCase: root
  }

  // Every fixture of the golden, in the file's words
  // The content's length along the edge, and the box's depth, at every anchor
  readonly property real contentLength: 300
  readonly property real boxDepth: 200

  // What the edge `e` (a name) of the screen has, its bars out of place
  // (`away`) absent: the scene's edge (PlacementEngine.model over the placed
  // bars, no zones or report; ScreenEdgeManager.edgeOn's `reserved`, `frame`,
  // `borderStrip`, `solidZone`, `insideTaken`, and `inner` as the bar)
  function _edgeOn(s, away, e) {
    const scene = PlacementEngine.model({
      "state": {
        "bars": s.bars.map(bar => Object.assign({}, bar, {
            "restPills": []
          })),
        "zones": [],
        "reported": {},
        "revealedById": Object.assign({}, ...s.bars.map(bar => ({
              [bar.id]: {
                "value": !away.includes(bar.id),
                "rule": bar.autoHiding ? "revealedOnceInPlace" : "shownWithoutAutoHide"
              }
            }))),
        "fullscreen": false,
        "overlayOpen": false
      },
      "env": {
        "screen": s.screen,
        "border": s.env.screenBorder,
        "strokeWidth": s.env.borderWidth,
        "radius": s.env.radius,
        "margin": s.env.screenMargin,
        "connectorGap": s.env.connectorGap,
        "gapsOut": s.env.gapsOut,
        "islandGaps": s.env.islandGaps,
        "supports": {
          "reservedReport": false
        }
      }
    });
    const edge = scene.edges[e];
    return Object.assign({}, edge, {
      "inner": s.bars.find(bar => bar.id === edge.innerBarId) ?? null
    });
  }

  // The gaps a surface held off edge `edgeName` keeps, automatic, not over a
  // fullscreen window (ScreenEdgeManager.autoGaps, as
  // `SurfaceRest.detachedGaps` reaches it at distance 0)
  function _detachedGaps(s, away, edgeName) {
    const env = s.env;
    const edgeOn = e => root._edgeOn(s, away, e);
    const bar = edgeOn(edgeName).inner;
    // ScreenEdgeManager.windowsPast (:500)
    const windowsPast = (side, frame, trim) => Math.max(edgeOn(side).reserved + (env.gapsOut[side] ?? 0) - frame, (env.gapsOut[side] ?? 0) - trim);
    const windowGap = side => bar?.island && side === edgeName ? bar.floatingGap : side === edgeName && bar ? Math.max(0, windowsPast(side, edgeOn(side).frame, bar.trim)) : Math.max(0, edgeOn(side).reserved + (bar?.island ? env.islandGaps : env.gapsOut)[side] - edgeOn(side).frame);
    const vertical = edgeName === "left" || edgeName === "right";
    return {
      "across": windowGap(edgeName),
      "start": windowGap(vertical ? "top" : "left"),
      "end": windowGap(vertical ? "bottom" : "right")
    };
  }

  // The surfaces of a scene: a bar popout per bar on its own edge, an edge
  // popout and an edge menu on every edge. `held` is the hosts' `detached`
  // (EdgePopout's edge menu is detached, 0 across the free screen, its box
  // `boxDepth` deep)
  function _surfaces(s) {
    const list = [];
    s.bars.forEach(bar => list.push({
        "key": "barPopout:" + bar.id,
        "kind": "barPopout",
        "bar": bar,
        "edgeNames": [bar.edgeName],
        "held": false
      }));
    list.push({
      "key": "edgePopout",
      "kind": "edgePopout",
      "edgeNames": Fixtures.edgeNames,
      "held": false
    });
    list.push({
      "key": "edgeMenu",
      "kind": "edgeMenu",
      "edgeNames": Fixtures.edgeNames,
      "held": true
    });
    return list;
  }

  // The perpendicular side `location` (a name) of a surface's frame, as
  // EdgePlacement._side gathered it (4521f942); `barHeld`: the followed
  // bar's end there is held clear of a bar
  function _side(s, away, location, barHeld) {
    const edgeOn = root._edgeOn(s, away, location);
    const zone = Fixtures.zoneOn(s.fixture, location);
    return {
      // frameLineOn, reservedWithMenusOn (EdgePlacement._side at 4521f942)
      "frame": edgeOn.frame + zone,
      "reserved": edgeOn.reserved + zone,
      "gapsOut": s.env.gapsOut[location] ?? 0,
      "barHeld": barHeld
    };
  }

  // What the hosts hand the helpers for `surface` on edge `edgeName`: the
  // frame's inputs (EdgePlacement._params at 4521f942, :187-204), its frame
  // (:205), the anchors' span `[hs, he]` in screen px, and the `solveInput`
  // a box is asked of
  function _inputs(s, surface, edgeName) {
    const env = s.env;
    const name = s.fixture.screenName;
    const barPopout = surface.kind === "barPopout";
    const own = barPopout ? surface.bar : null;
    // A bar popout's own bar holds itself shown while it is open (:52-56)
    const away = barPopout ? s.fixture.away.filter(id => id !== own.id) : s.fixture.away;
    const vertical = edgeName === "left" || edgeName === "right";
    const span = vertical ? s.screen.height : s.screen.width;
    // :152 -> screenEdgeOpen (ScreenEdgeManager.qml:471) over innerBarsOn
    const bareEdge = !env.screenBorder && !BarStacks.innerBarsOn(s.bars, name)[edgeName];
    // What EdgePlacement asks PlacementEngine.solve (the request, no
    // content) over the fixture's scene, `away` as the host's: the bar it
    // follows, whether it is detached, what its ends do
    const input = Fixtures.modelInput(Object.assign({}, s.fixture, {
      "away": away
    }));
    const solveInput = {
      "request": {
        "id": surface.key,
        "surface": surface.kind === "barPopout" ? "barPopout" : "edgePopout",
        "screenName": name,
        "edgeName": edgeName,
        "anchor": {
          "kind": "start",
          "at": 0,
          "barId": barPopout ? own.id : ""
        },
        "content": null,
        "follow": barPopout ? "opener" : "edge",
        "detached": surface.held ? {
          "distance": 0
        } : null
      },
      "model": PlacementEngine.model(input),
      "prev": null,
      "env": input.env,
      "tuning": PlacementEngine.tuning
    };
    const result = PlacementEngine.solve(solveInput);
    const held = surface.held || result.attach.edgeAway;
    const gaps = held ? root._detachedGaps(s, away, edgeName) : null;
    const bar = result.attach.barId === "" ? null : s.bars.find(b => b.id === result.attach.barId);
    // :158 (BarWindow.screenPlaced's estimate, barStartOn)
    const barStart = bar ? Fixtures.barStartOn(s.fixture, bar, true) : 0;
    // :159
    const barLength = bar ? span - Fixtures.barStartOn(s.fixture, bar, true) - Fixtures.barStartOn(s.fixture, bar, false) : span;
    // :200-201 <- BarContainer.qml:49-50: the bar's solve result, requested as
    // _solveRequestFor does (ScreenEdgeManager.qml:164-174), no measures (the
    // limits read none)
    const solved = bar ? BarEngine.solve({
      "request": {
        "id": bar.id,
        "start": barStart,
        "length": barLength,
        "measures": []
      },
      "model": {
        "bars": s.bars
      },
      "env": env,
      "tuning": BarEngine.tuning
    }) : null;
    const startSide = vertical ? "top" : "left";
    const endSide = vertical ? "bottom" : "right";
    const params = {
      "edge": ScreenEdge.fromName(edgeName),
      "span": span,
      "border": env.screenBorder,
      "bareEdge": bareEdge,
      // :61 (Appearance.connectorGap)
      "gap": env.connectorGap,
      "stroke": env.borderWidth,
      "radius": env.radius,
      "held": held,
      "gaps": gaps,
      "bare": false,
      "bar": bar,
      "barStart": barStart,
      "barLength": barLength,
      "islandStart": bar ? barStart + solved.islandStart : 0,
      "islandEnd": bar ? barStart + solved.islandEnd : span,
      "start": root._side(s, away, startSide, bar?.ends?.start?.held ?? false),
      "end": root._side(s, away, endSide, bar?.ends?.end?.held ?? false)
    };
    // Where the anchors' span lies (their host's coordinates, in screen px):
    // a bar popout's bar window, else the window past what's reserved (:221-222)
    const hs = barPopout ? barStart : params.start.reserved;
    const he = barPopout ? barStart + barLength : span - params.end.reserved;
    return {
      "params": params,
      "frame": SurfaceContext.sides(Object.assign({}, params, {
        "ends": result.ends,
        "detached": result.attach.detached
      })),
      "hs": hs,
      "he": he,
      "solveInput": solveInput
    };
  }

  // Where the box starts at `anchor` of `p`'s span (`aligned`; its centre is
  // half the content's length on)
  function _alignedAt(p, anchor) {
    return anchor === "start" ? p.hs : anchor === "centre" ? (p.hs + p.he) / 2 - root.contentLength / 2 : p.he - root.contentLength;
  }

  // A record as a string, its keys sorted at every depth (a key valued
  // `undefined` is absent, as JSON.stringify drops it). The records are the
  // helpers' own objects, whose key order may change when the helpers move, so
  // the keys are sorted to hold the golden identical across those moves
  // (Shared.canonical keeps key order)
  function _sorted(value) {
    if (Array.isArray(value))
      return value.map(root._sorted);
    if (value === null || typeof value !== "object")
      return value;
    const out = {};
    Object.keys(value).sort().forEach(key => out[key] = root._sorted(value[key]));
    return out;
  }

  function _record(fields) {
    return JSON.stringify(root._sorted(fields));
  }

  // Every group's cases of one scene (fixture) into `all`
  function _addScene(all, fixtureName, s) {
    _surfaces(s).forEach(surface => surface.edgeNames.forEach(edgeName => {
        const p = _inputs(s, surface, edgeName);
        const frame = p.frame;
        Fixtures.anchorKinds.forEach(anchor => {
          const key = `${fixtureName}/${surface.key}/${edgeName}/${anchor}`;
          // What solve answers for the request with content, the box's centre at
          // the anchor's point
          const request = p.solveInput.request;
          const result = PlacementEngine.solve(Object.assign({}, p.solveInput, {
            "request": Object.assign({}, request, {
              "anchor": Object.assign({}, request.anchor, {
                "kind": "centre",
                "at": root._alignedAt(p, anchor) + root.contentLength / 2
              }),
              "content": {
                "length": root.contentLength,
                "depth": root.boxDepth
              }
            })
          }));
          const layout = result.box;
          all.ends[key] = _record({
            "start": frame.startEnd,
            "end": frame.endEnd,
            "wallStart": frame.wallStart,
            "wallEnd": frame.wallEnd
          });
          all.room[key] = _record({
            "along": result.room.along,
            "across": result.room.across
          });
          all.box[key] = _record({
            "mode": layout.mode,
            "start": layout.start,
            "end": layout.end,
            "contentStart": layout.contentStart,
            "startJoined": layout.startJoined,
            "endJoined": layout.endJoined,
            "startFlush": layout.startFlush,
            "endFlush": layout.endFlush,
            "startMargin": layout.startMargin,
            "endMargin": layout.endMargin,
            "attachAt": layout.attachAt,
            "detached": layout.detached,
            "straight": layout.straight,
            "ownSink": layout.ownSink
          });
          all.window[key] = _record({
            "startStrokeInset": frame.startEnd.strokeInset,
            "endStrokeInset": frame.endEnd.strokeInset,
            "innerStart": p.params.start.reserved,
            "gaps": p.params.gaps
          });
          all.slideEdge[key] = _record({
            "slidesFromEdge": layout.slidesFromEdge,
            "slideDistance": result.slideDistance
          });
          // A joined end running into a pill bar's stub isn't recorded: its
          // straight join also reads the pill bar's drawn groups
          const pillJoined = (layout.startJoined && frame.startEnd.sink === "pillBar") || (layout.endJoined && frame.endEnd.sink === "pillBar");
          if (!pillJoined)
            all.footprint[key] = _record(result.footprint);
        });
      }));
  }

  function groups() {
    const all = {
      "ends": {},
      "room": {},
      "box": {},
      "window": {},
      "footprint": {},
      "slideEdge": {}
    };
    Fixtures.goldenFixtureNames.forEach(fixtureName => _addScene(all, fixtureName, Fixtures.barModelOf(Fixtures[fixtureName]())));
    return all;
  }

  function _withRadius(fixture, radius) {
    return Object.assign({}, fixture, {
      "over": Object.assign({}, fixture.over, {
        "env": Object.assign({}, fixture.over.env, {
          "radius": radius
        })
      })
    });
  }

  // The user's wall end, worked by hand from the fixtures' values (their
  // comments) and never from placement code: the left edge popout's start
  // end (on the top bar) has its line on the windows line, 52 (41 at
  // cornerSqueeze), and its fillet the room there when that holds the floor
  // min(radius, 2 x borderWidth), else the floor
  function test_wall_room_literals() {
    const cases = [
      {
        "name": "userBar4 at 26",
        "fixture": Fixtures.userBar4(),
        "radius": 26,
        "line": 52,
        "fillet": 12,
        "rule": "wallFillet"
      },
      {
        "name": "userBar4 at 30",
        "fixture": _withRadius(Fixtures.userBar4(), 30),
        "radius": 30,
        "line": 52,
        "fillet": 8,
        "rule": "wallFillet"
      },
      {
        "name": "userBar4 at 50",
        "fixture": _withRadius(Fixtures.userBar4(), 50),
        "radius": 50,
        "line": 52,
        "fillet": 2,
        "rule": "wallFilletFloorWins"
      },
      {
        "name": "cornerSqueeze",
        "fixture": Fixtures.cornerSqueeze(),
        "radius": 26,
        "line": 41,
        "fillet": 2,
        "rule": "wallFilletFloorWins"
      }
    ];
    cases.forEach(c => {
      const s = Fixtures.barModelOf(c.fixture);
      const surface = {
        "kind": "edgePopout",
        "held": false
      };
      const end = _inputs(s, surface, "left").frame.startEnd;
      const room = c.fixture.wallRoom[c.radius];
      const floor = Math.min(c.radius, 2 * s.env.borderWidth);
      compare(end.line, c.line, `${c.name}: line`);
      compare(end.fillet, room >= floor ? room : floor, `${c.name}: fillet is the room, else the floor`);
      compare(end.fillet, c.fillet, `${c.name}: fillet`);
      compare(end.rule, c.rule, `${c.name}: rule`);
    });
  }

  function test_matrix() {
    golden.check(root.groups(), Matrix.expected);
  }
}
