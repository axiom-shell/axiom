import QtQuick
import QtTest
import qs.components.methods
import qs.components.methods.placement
import qs.components.methods.bar
import qs.components.methods.chrome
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
// code under it can change with the data held identical: only `_inputs`
// below changes, to reach the same results through a new API. The data is
// recorded by scripts/dev/fixtures.py golden PlacementMatrix and never
// edited by hand.
//
// `_inputs` gathers what the hosts gather, member by member (each line cites
// its member): EdgePlacement (the frame's and the layout's inputs, from
// ScreenEdgeManager's answers over the bar model), and what BarPopouts and
// EdgePopout add (the popout's anchors, the footprint's origin).
// AttachedSurface and EdgeSurface give the footprint's call and spec. The
// env's connectorGap and islandGaps are derived as ScreenEdgeManager.barEnv
// derives them; the golden holds every value as the helpers return it.
TestCase {
  id: root

  name: "PlacementMatrix"

  GoldenMatrix {
    id: golden

    testCase: root
  }

  // Every fixture of the golden, in the file's words
  readonly property var fixtureNames: ["userBar4", "cornerSqueeze", "pillTop", "solidPillsTop", "hiddenPillInSolid", "autoHideSolidTop", "nonReservingTop", "floatingNoIslands", "stripTop", "dockBottomLeft", "noBackend"]
  readonly property var edgeNames: ["top", "right", "bottom", "left"]
  readonly property var anchorNames: ["start", "centre", "end"]
  // The content's length along the edge, and the box's depth, at every anchor
  readonly property real contentLength: 300
  readonly property real boxDepth: 200

  // A fixture's bar set run through the bar model, as ScreenEdgeManager runs
  // it: `fixture`, the env (`env`, with connectorGap and islandGaps derived
  // after barSet and Fixtures.env fill their defaults), the screen's size and
  // its placed bars
  function _scene(fixture) {
    const set0 = BarFixtures.barSet(fixture.entries, fixture.over);
    const e = BarFixtures.env(set0.env);
    const over = Object.assign({}, fixture.over, {
      "env": Object.assign({}, fixture.over.env, {
        // Appearance.connectorGap: twice the radius (ScreenEdgeManager.barEnv)
        "connectorGap": 2 * e.radius
      }),
      // ScreenEdgeManager.qml:84-88
      "islandGaps": BarEngine.islandGapsOf({
        "gapsOut": set0.gapsOut,
        "gapsKnown": fixture.gapsKnown ?? true,
        "screenMargin": e.screenMargin
      })
    });
    const set = BarFixtures.barSet(fixture.entries, over);
    const input = BarFixtures.modelInput(set, fixture.screenName);
    const output = set.env.outputs.find(o => o.name === fixture.screenName);
    return {
      "fixture": fixture,
      "env": input.env,
      "width": output.width,
      "height": output.height,
      "bars": BarEngine.model(input).bars
    };
  }

  // What the edge `e` (a name) of the screen has, its bars out of place
  // (`away`) absent: ScreenEdgeManager.edgeOn (:230-234, :206, :216-218)
  function _edgeOn(s, away, e) {
    return BarStacks.stackEdgeOf(BarStacks.stacksOn(s.bars, s.fixture.screenName)[e], Object.assign({}, BarEnrich.endsOptions(s.env.gapsOut, s.env.islandGaps, s.env), {
      "away": away
    }));
  }

  // What the integrated menus open on edge `e` reserve together: the sum of
  // the sizes of the fixture's `menu:*` zones there (ScreenEdgeManager.zoneOn,
  // :408-410)
  function _menuZone(s, e) {
    return Object.keys(s.fixture.zones).filter(owner => owner.startsWith("menu:")).map(owner => s.fixture.zones[owner]).filter(zone => zone.screenName === s.fixture.screenName && zone.edgeName === e).reduce((sum, zone) => sum + zone.size, 0);
  }

  // Where a bar's window starts along its edge, at its start or end
  // (ScreenEdgeManager.barStartOn, :267-271)
  function _barStartOn(s, bar, atStart) {
    const end = atStart ? bar.ends.start : bar.ends.end;
    return root._menuZone(s, BarEnds.endEdges(bar)[atStart ? 0 : 1]) + end.yieldLine - end.reach;
  }

  // The gaps a surface held off edge `edgeName` keeps, automatic, not over a
  // fullscreen window (ScreenEdgeManager.detachedGaps, :349-364, reached
  // through heldGaps at distance 0, :373-376)
  function _detachedGaps(s, away, edgeName) {
    const env = s.env;
    const edgeOn = e => root._edgeOn(s, away, e);
    const bar = edgeOn(edgeName).inner;
    // ScreenEdgeManager.windowsPast (:317-320)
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
  // popout and an edge menu on every edge. `held`, `distance` and `heldDepth`
  // are the hosts' (EdgePopout's edge menu is held, 0 across the free
  // screen, its box `boxDepth` deep)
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
      "edgeNames": root.edgeNames,
      "held": false
    });
    list.push({
      "key": "edgeMenu",
      "kind": "edgeMenu",
      "edgeNames": root.edgeNames,
      "held": true
    });
    return list;
  }

  // The perpendicular side `location` (a name) of a surface's frame, as
  // EdgePlacement._side gathers it (:170-186); `barHeld`: the followed bar's
  // end there is held clear of a bar
  function _side(s, away, location, barHeld) {
    const edgeOn = root._edgeOn(s, away, location);
    const zone = root._menuZone(s, location);
    return {
      // surfaceEnd (ScreenEdgeManager.qml:276-284)
      "kind": SurfaceContext.endKind({
        "border": s.env.screenBorder,
        "bar": edgeOn.inner,
        "menuZone": zone
      }),
      // frameLineOn (:422-424), reservedWithMenusOn (:415-417), cornerLineOn (:428-430)
      "frame": edgeOn.frame + zone,
      "reserved": edgeOn.reserved + zone,
      "corner": edgeOn.corner + zone,
      "gapsOut": s.env.gapsOut[location] ?? 0,
      "barHeld": barHeld
    };
  }

  // What the hosts hand the helpers for `surface` on edge `edgeName`: the
  // frame's inputs (EdgePlacement._params, :187-204), its frame (:205), the
  // anchors' span `[hs, he]` in screen px, and what `layout` and `contentFrom`
  // take besides (:252-280)
  function _inputs(s, surface, edgeName) {
    const env = s.env;
    const name = s.fixture.screenName;
    const barPopout = surface.kind === "barPopout";
    const own = barPopout ? surface.bar : null;
    // A bar popout's own bar holds itself shown while it is open (:52-56)
    const away = barPopout ? s.fixture.away.filter(id => id !== own.id) : s.fixture.away;
    const edgeOn = e => root._edgeOn(s, away, e);
    const zone = e => root._menuZone(s, e);
    const vertical = edgeName === "left" || edgeName === "right";
    const span = vertical ? s.height : s.width;
    // :152 -> screenEdgeOpen (ScreenEdgeManager.qml:288-292) over edgesFor (:211-213)
    const bareEdge = !env.screenBorder && !BarStacks.innerBarsOn(s.bars, name)[edgeName];
    // edgeAway (ScreenEdgeManager.qml:238-240; not a bar popout's, :56-59)
    const edgeAway = !barPopout && !env.screenBorder && BarStacks.stacksOn(s.bars, name)[edgeName].length > 0 && edgeOn(edgeName).inner === null;
    const held = surface.held || edgeAway;
    const gaps = held ? root._detachedGaps(s, away, edgeName) : null;
    // The followed bar (:70-84, _attachWindow :78-84): a bar popout's own, or
    // its attachId bar where that differs and is in place; an edge popout's or
    // edge menu's: none if held, else the innermost in place unless solid
    let bar = null;
    if (barPopout) {
      const attached = own.attachId && own.attachId !== own.id ? s.bars.find(b => b.id === own.attachId && b.edgeName === edgeName && b.screenName === name) : undefined;
      bar = attached && !away.includes(attached.id) ? attached : own;
    } else if (!held) {
      const inner = edgeOn(edgeName).inner;
      bar = inner && !inner.solid ? inner : null;
    }
    // :89: how much further from the screen edge the followed bar's outer
    // edge lies than the popout's own bar's
    const attachShift = barPopout ? bar.outer - own.outer : 0;
    // :158 (BarWindow.screenPlaced's estimate, barStartOn)
    const barStart = bar ? root._barStartOn(s, bar, true) : 0;
    // :159
    const barLength = bar ? span - root._barStartOn(s, bar, true) - root._barStartOn(s, bar, false) : span;
    // :200-201 <- BarContainer.qml:49-50: the bar's solve result, requested as
    // _solveRequestFor does (ScreenEdgeManager.qml:161-171), no measures (the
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
      "bar": bar,
      "barStart": barStart,
      "barLength": barLength,
      "islandStart": bar ? barStart + solved.islandStart : 0,
      "islandEnd": bar ? barStart + solved.islandEnd : span,
      "start": root._side(s, away, startSide, bar?.ends?.start?.held ?? false),
      "end": root._side(s, away, endSide, bar?.ends?.end?.held ?? false)
    };
    // :95
    const pillBar = !!bar && (!!bar.pills || !!bar.island);
    // :244-246: the fixture's pills at rest, along the screen
    const pills = pillBar ? (s.fixture.pills?.[bar.id] ?? []).map(p => Object.assign({}, p, {
        "start": p.start + barStart
      })) : [];
    // :250: detachedPush (BarsConfig.detachedPush,
    // BarsConfig.qml:170-174, over windowsPast, ScreenEdgeManager.qml:317-320)
    const gapOut = env.gapsOut[edgeName] ?? 0;
    const windowsPast = bar ? Math.max(edgeOn(edgeName).reserved + gapOut - bar.frame, gapOut - bar.trim) : 0;
    const detachedPush = bar && bar.kind === "none" ? windowsPast - env.connectorGap / 2 : 0;
    // Where the anchors' span lies (their host's coordinates, in screen px):
    // a bar popout's bar window, else the window past what's reserved (:221-222)
    const hs = barPopout ? barStart : params.start.reserved;
    const he = barPopout ? barStart + barLength : span - params.end.reserved;
    return {
      "params": params,
      "frame": SurfaceContext.sides(params),
      "hs": hs,
      "he": he,
      "pills": pills,
      "detachedPush": detachedPush,
      "attachShift": attachShift,
      // :262-267
      "extras": {
        "frameLine": bar ? bar.frame + zone(bar.edgeName) : edgeOn(edgeName).frame + zone(edgeName),
        "reserved": edgeOn(edgeName).reserved + zone(edgeName),
        "ownBar": bar ?? edgeOn(edgeName).inner,
        "across": gaps?.across ?? 0,
        "menuZone": zone(edgeName),
        "bare": false
      }
    };
  }

  // Where the box starts at `anchor` of `p`'s span (`aligned`; its centre is
  // half the content's length on)
  function _alignedAt(p, anchor) {
    return anchor === "start" ? p.hs : anchor === "centre" ? (p.hs + p.he) / 2 - root.contentLength / 2 : p.he - root.contentLength;
  }

  // The box `p` (from _inputs) is placed in at `anchor`
  function _layoutAt(p, anchor) {
    const aligned = root._alignedAt(p, anchor);
    // :240
    const joins = SurfaceContext.joinsOf(p.frame, aligned, root.contentLength, p.params.gap);
    return SurfaceContext.layout(p.frame, Object.assign({}, p.params, p.extras, {
      "pills": p.pills,
      "centre": aligned + root.contentLength / 2,
      "aligned": aligned,
      "length": root.contentLength,
      "startJoined": joins.startJoined,
      "endJoined": joins.endJoined,
      "detachedPush": p.detachedPush
    }));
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

  // The footprint of the surface's box on the screen, as AttachedSurface
  // makes it (:266-267, 285, 297-298, 328) over the values EdgeSurface binds
  // (EdgeSurface.qml:35-48, 69-70, 87-88), at the origin EdgePopout puts it
  // (EdgePopout.qml:81, 178, 472, 558-559). A bar popout's host offsets by
  // its bar window's origin (BarPopouts.qml:56, 262, 271, 401, 441-466): the
  // same value while that window lies at its bar's outer edge and the bar's
  // frame is outer + depth (BarStacks._frameOf: every bar but a solid one
  // with the border on, which no fixture has)
  function _footprint(s, p, layout, edgeName) {
    const env = s.env;
    const frame = p.frame;
    const cornerRadius = Math.max(0, env.radius - env.borderWidth / 2);
    // detachedOffset: the hosts' slideDistance (EdgePopout.qml:96, BarPopouts.qml:267)
    const detachedOffset = layout.slidesFromEdge ? SurfaceContext.slideFrom(layout) : 0;
    const base = {
      "edge": p.params.edge,
      "boxAlong": layout.end - layout.start,
      "boxDepth": root.boxDepth,
      "strokeWidth": env.borderWidth,
      "filletRadius": env.radius,
      "attachFilletRadius": env.radius,
      "startAttachFilletRadius": frame.startEnd.fillet,
      "endAttachFilletRadius": frame.endEnd.fillet,
      "startCornerRadius": cornerRadius,
      "endCornerRadius": cornerRadius,
      "connectorGap": env.connectorGap,
      "startJoined": layout.startJoined,
      "endJoined": layout.endJoined,
      "startFlush": layout.startFlush,
      "endFlush": layout.endFlush,
      "detached": layout.detached,
      "detachedOffset": detachedOffset,
      "backfill": layout.backfill,
      "straight": layout.straight
    };
    // AttachedSurface._spec (:258-265): no submenu
    const spec = Object.assign({}, base, {
      "flushStartThrough": true,
      "flushEndThrough": true,
      "straightJoins": false,
      "startStraightJoin": frame.startEnd.straight,
      "endStraightJoin": frame.endEnd.straight,
      "joinBackfill": 0
    });
    const natural = SurfaceOutline.metrics(base);
    const m = SurfaceOutline.withBoxStart(spec, SurfaceOutline.metrics(spec), natural.naturalBoxStart);
    const vertical = edgeName === "left" || edgeName === "right";
    const w = vertical ? m.depth : natural.alongLength;
    const h = vertical ? natural.alongLength : m.depth;
    // From its own screen edge: the window's attach edge (EdgePopout.qml:81, 472;
    // a bar popout's attachAt is its followed bar's outer + attachFromBar)
    const near = layout.attachAt - layout.backfill - detachedOffset;
    const origins = {
      "top": {
        "x": layout.surfaceStart,
        "y": near
      },
      "left": {
        "x": near,
        "y": layout.surfaceStart
      },
      "bottom": {
        "x": layout.surfaceStart,
        "y": s.height - near - h
      },
      "right": {
        "x": s.width - near - w,
        "y": layout.surfaceStart
      }
    };
    return PopoutGeometry.offset(SurfaceOutline.footprint(spec, m, w, h), origins[edgeName]);
  }

  // Every group's cases of one scene (fixture) into `all`
  function _addScene(all, fixtureName, s) {
    _surfaces(s).forEach(surface => surface.edgeNames.forEach(edgeName => {
        const p = _inputs(s, surface, edgeName);
        const frame = p.frame;
        root.anchorNames.forEach(anchor => {
          const key = `${fixtureName}/${surface.key}/${edgeName}/${anchor}`;
          const layout = _layoutAt(p, anchor);
          const contentFrom = SurfaceContext.contentFrom(Object.assign({}, p.params, {
            "pills": p.pills,
            "centre": root._alignedAt(p, anchor) + root.contentLength / 2,
            "detachedPush": p.detachedPush
          }));
          all.ends[key] = _record({
            "start": frame.startEnd,
            "end": frame.endEnd,
            "wallStart": frame.wallStart,
            "wallEnd": frame.wallEnd
          });
          all.room[key] = _record({
            "startLimit": frame.startLimit,
            "endLimit": frame.endLimit,
            "joinStart": frame.joinStart,
            "joinEnd": frame.joinEnd,
            "contentFromBar": contentFrom + p.attachShift,
            "startInset": frame.startLimit - p.params.start.reserved,
            "endInset": p.params.span - p.params.end.reserved - frame.endLimit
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
            "slideDistance": SurfaceContext.slideFrom(layout)
          });
          // A joined end running into a pill bar's stub isn't recorded: its
          // straight join also reads the pill bar's drawn groups
          const pillJoined = (layout.startJoined && frame.startEnd.sink === "pillBar") || (layout.endJoined && frame.endEnd.sink === "pillBar");
          if (!pillJoined)
            all.footprint[key] = _record(_footprint(s, p, layout, edgeName));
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
    root.fixtureNames.forEach(fixtureName => _addScene(all, fixtureName, _scene(Fixtures[fixtureName]())));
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
      const s = _scene(c.fixture);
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
