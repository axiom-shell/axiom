pragma Singleton
import QtQuick
import qs.components.methods

// One surface at rest on a screen's scene (pure): PlacementEngine.solve's
// stage file. `surfaceRestOf` answers `{ attach, ends, room, box, outline,
// reach, slideEdge, slideDistance, rules, problems, frameLine, screen }`.
// `request` is `{ id, surface, screenName, edgeName, anchor: { kind, at,
// barId }, content, follow, detached }` (`prev` is not read yet);
// `anchor.kind` names which point of the box lies at `anchor.at`, screen px
// along the edge: its `start`, `centre` or `end`.
// `attach` the bar it follows, whether it is detached and `mode` (how the
// box grows from its bar: null without a box), `ends` `{ start, end }` what
// each end does, `room` `{ along, across, rule }` what the box may fill
// whatever its content (`roomIgnoresContent`), `box` its box (null without
// `content`: `layout`'s answer in screen px, held and detached ones too,
// with `near`, `far`, `x`, `y`, `width` and `height` its rect on the screen),
// `outline` what chrome draws round it (`{ edgeName, box, ends, radius,
// detached }`), `slideEdge` the screen edge it slides in from `{ edgeName }`
// and `slideDistance` how far back from its attach edge its window's edge
// lies (null for a free menu), `reach` (`reachCoversGap`) the rect from the
// screen edge to a detached box's near side, null attached, `rules` `{ box,
// ends, slide }` the rule that decided its box (`anchorWithinRoom` where
// `room.along` capped it), what its ends met over a fullscreen window
// (`edgesBareOverFullscreen`) and how it slides, `frameLine` the line across
// it used, `screen` the screen's `{ name, width, height }`.
// Over a fullscreen window an edge popout, edge menu, free menu, OSD,
// launcher or toast is placed on a bare scene (every edge without bars,
// zones or border, windows keeping the island gaps), held. A free menu has
// no edge: it runs none of the edge stages, its box is FreeMenuPlace's over
// the work area less every shown bar's line plus the gap, its ends are free.
// It runs the stages on one record, each from the keys the stages before it
// set: bare scene, attach, ends, held, gaps, detachedPush, dockZone, params,
// frame, room, length, box, slideEdge, slideDistance, outline, reach
// (SurfaceContext.surfaceAttachOf, surfaceEndsOf, boxParamsOf,
// surfaceFrameOf, surfaceBoxOf, slideDistanceOf; SurfaceRects.surfaceRectOf).
// Named from PlacementEngine only.
QtObject {
  id: root

  // One surface at rest: see the purpose comment
  function surfaceRestOf(input, tuning) {
    const bare = root.edgesBareOverFullscreen(input);
    const s = Object.assign({}, input, {
      "tuning": tuning,
      "bare": bare
    }, bare ? root._bareSceneOf(input.model, input.env) : null);
    if (bare)
      s.request = Object.assign({}, s.request, {
        "detached": s.request.detached ?? {
          "distance": 0
        }
      });
    if (s.request.surface === "freeMenu") {
      s.attach = {
        "barId": "",
        "detached": true,
        "edgeAway": false,
        "pills": [],
        "pillId": "",
        "mode": null,
        "rule": "detachedOnce"
      };
      s.ends = root._freeEndsOf(s);
      s.box = root._freeMenuBoxOf(s);
    } else {
      s.attach = SurfaceContext.surfaceAttachOf(s);
      s.ends = SurfaceContext.surfaceEndsOf(s);
      s.held = !!s.request.detached || s.attach.edgeAway;
      s.gaps = s.held ? root.detachedGaps(s) : null;
      s.detachedPush = root.detachedGap(s);
      s.dockZone = ["top", "right", "bottom", "left"].reduce((zones, name) => Object.assign(zones, {
          [name]: SurfaceContext.ownZoneExcluded(s.model.edges[name], s.request.id)
        }), {});
      s.params = SurfaceContext.boxParamsOf(s);
      s.frame = SurfaceContext.surfaceFrameOf(s);
      s.room = root.surfaceRoomOf(s);
      s.length = root.anchorWithinRoom(s);
      s.box = SurfaceContext.surfaceBoxOf(s);
      if (s.box)
        s.box = Object.assign({}, s.box, SurfaceRects.surfaceRectOf(s));
      s.slideDistance = s.box ? SurfaceContext.slideDistanceOf(s.box) : null;
    }
    s.slideEdge = root.slideEdgeOf(s);
    s.outline = root.outlineOf(s);
    s.reach = root.surfaceReachOf(s);
    return root._restResultOf(s);
  }

  // The result record from the accumulated `s`
  function _restResultOf(s) {
    const {
      request,
      env,
      model,
      room,
      box
    } = s;
    let boxRule = null;
    if (box && request.surface === "freeMenu")
      boxRule = model.workArea.rule;
    else if (box)
      boxRule = request.content.length > room.along ? "anchorWithinRoom" : "ownZoneExcluded";
    return {
      "attach": Object.assign({}, s.attach, {
        "mode": box?.mode ?? null
      }),
      "ends": s.ends,
      "room": room ?? null,
      "box": box,
      "outline": s.outline,
      "reach": s.reach,
      "slideEdge": s.slideEdge,
      "slideDistance": s.slideDistance ?? null,
      "rules": {
        "box": boxRule,
        "ends": s.bare ? "edgesBareOverFullscreen" : null,
        "slide": s.attach.rule
      },
      "problems": [],
      "frameLine": s.params?.frameLine ?? null,
      "screen": {
        "name": env.screen.name,
        "width": env.screen.width,
        "height": env.screen.height
      }
    };
  }

  // Whether a surface is placed on the bare scene: its screen has a
  // fullscreen window and it is one of the surfaces whose hosts go bare over
  // one (not a bar popout, dock, integrated menu, submenu or trigger).
  // `input`: request, model
  function edgesBareOverFullscreen(input) {
    return !!input.model.fullscreen && ["edgePopout", "edgeMenu", "freeMenu", "osd", "launcher", "toast"].includes(input.request.surface);
  }

  // The scene over a fullscreen window: `{ model, env }` with every edge
  // empty (no bars, zones, border or other programs' space), windows
  // starting `env.islandGaps` in, built as PlacementEngine.model builds one
  function _bareSceneOf(model, env) {
    const bareEnv = Object.assign({}, env, {
      "border": false,
      "gapsOut": env.islandGaps
    });
    const edges = EdgeBands.sceneEdges({
      "state": {
        "bars": [],
        "zones": [],
        "reported": {},
        "revealedById": {}
      },
      "env": bareEnv
    });
    return {
      "model": {
        "edges": edges,
        "barsById": {},
        "workArea": EdgeBands.workAreaInsideWindowsLines(edges, env.screen),
        "fullscreen": true,
        "overlayOpen": model.overlayOpen,
        "problems": []
      },
      "env": bareEnv
    };
  }

  // A free menu's ends: both free, bare over a fullscreen window, else
  // meeting nothing. `s`: env, bare
  function _freeEndsOf(s) {
    const end = {
      "outcome": "free",
      "line": null,
      "fillet": s.env.radius,
      "sink": null,
      "sinkId": null,
      "face": s.bare ? "bare" : null,
      "rule": "detachedOnce",
      "rules": {
        "fillet": null,
        "own": null
      }
    };
    return {
      "start": end,
      "end": Object.assign({}, end)
    };
  }

  // A free menu's box `{ x, y, width, height }` (null without content):
  // FreeMenuPlace's, centred in the work area, kept clear on each side of
  // the work area's edge and of its edge's bars line plus the gap (the
  // farther inner side of any shown bar, or the edge's frame line where that
  // lies farther: a bar reserving nothing, or a solid one the border covers,
  // is kept clear of too). `s`: request, model, env
  function _freeMenuBoxOf(s) {
    const {
      request,
      model,
      env
    } = s;
    if (!request.content)
      return null;
    const area = model.workArea;
    const work = {
      "top": area.y,
      "left": area.x,
      "bottom": env.screen.height - area.y - area.height,
      "right": env.screen.width - area.x - area.width
    };
    const inset = side => {
      const edge = model.edges[side];
      const shown = edge.stack.map(id => edge.bands.find(band => band.owner === id)).filter(band => band.shown);
      return Math.max(work[side], Math.max(edge.frameLine, ...shown.map(band => band.far)) + env.gapsOut[side]);
    };
    const box = {
      "width": request.content.length,
      "height": request.content.depth
    };
    const place = FreeMenuPlace.place({
      "width": env.screen.width,
      "height": env.screen.height,
      "insets": {
        "top": inset("top"),
        "bottom": inset("bottom"),
        "left": inset("left"),
        "right": inset("right")
      },
      "box": box,
      "opener": null,
      "anchor": {
        "at": "centre"
      },
      "cursor": null,
      "spot": null
    });
    return Object.assign({
      "x": place.x,
      "y": place.y
    }, box);
  }

  // The screen edge a surface slides in from, `{ edgeName }`: its own edge,
  // a free menu's the one nearest its box (FreeMenuPlace.nearestEdge, null
  // without a box). `input`: request, env, box
  function slideEdgeOf(input) {
    const {
      request,
      env,
      box
    } = input;
    if (request.surface !== "freeMenu")
      return {
        "edgeName": request.edgeName
      };
    return box ? {
      "edgeName": FreeMenuPlace.nearestEdge(box.x + box.width / 2, box.y + box.height / 2, env.screen.width, env.screen.height)
    } : null;
  }

  // What chrome draws round a box, `{ edgeName, box, ends, radius, detached }`
  // (a free menu's edgeName "" and ends null), null without a box: the box's
  // rect on the screen, each end's `outcome`, `line` and `fillet`. `input`:
  // request, env, attach, ends, box
  function outlineOf(input) {
    const {
      request,
      env,
      attach,
      ends,
      box
    } = input;
    if (!box)
      return null;
    const free = request.surface === "freeMenu";
    const end = side => ({
          "outcome": ends[side].outcome,
          "line": ends[side].line,
          "fillet": ends[side].fillet
        });
    return {
      "edgeName": free ? "" : request.edgeName,
      "box": {
        "x": box.x,
        "y": box.y,
        "width": box.width,
        "height": box.height
      },
      "ends": free ? null : {
        "start": end("start"),
        "end": end("end")
      },
      "radius": env.radius,
      "detached": attach.detached
    };
  }

  // What a detached box covers on its way in: `{ x, y, width, height, rule }`,
  // the rect from the screen edge to the box's near side across the box's
  // span along it (screen px, the box's rect as shifted by what other
  // programs reserve), null attached, without a box and for a toast or free
  // menu. `input`: request, env, attach, box
  function surfaceReachOf(input) {
    const {
      request,
      attach,
      box
    } = input;
    if (!box || !attach.detached || request.surface === "toast" || request.surface === "freeMenu")
      return null;
    return Object.assign(root.reachCoversGap(input), {
      "rule": "reachCoversGap"
    });
  }

  // The reach's rect (see surfaceReachOf). `input`: request, env, box
  function reachCoversGap(input) {
    const {
      request,
      env,
      box
    } = input;
    const vertical = request.edgeName === "left" || request.edgeName === "right";
    const start = vertical ? box.y : box.x;
    const length = vertical ? box.height : box.width;
    return ScreenEdge.rectFrom({
      "edge": ScreenEdge.fromName(request.edgeName),
      "width": env.screen.width,
      "height": env.screen.height,
      "back": 0,
      "start": start,
      "near": 0,
      "length": length,
      "depth": box.near
    });
  }

  // How much room a box held off the edge `request.edgeName` keeps at each of
  // its sides, px, the gaps windows keep from the frame lines there with
  // the bars on the edge reserving their space (what ScreenEdgeManager.autoGaps
  // answers): `{ across, start, end }`. A floating bar's island lines up with
  // its float gap across, the bar's edge windows start past it, every other
  // side where windows start (`env.gapsOut`, a floating bar's `env.islandGaps`)
  // past its frame line, never less than 0. `input`: request, model, env
  function autoGaps(input) {
    const {
      request,
      model,
      env
    } = input;
    const name = request.edgeName;
    const bar = model.barsById[model.edges[name].innerBarId] ?? null;
    const windowGap = side => {
      const edge = model.edges[side];
      const gapsOut = env.gapsOut[side] ?? 0;
      if (bar?.island && side === name)
        return bar.floatingGap;
      if (side === name && bar)
        return Math.max(0, edge.reserved + gapsOut - edge.frame, gapsOut - bar.trim);
      return Math.max(0, edge.reserved + ((bar?.island ? env.islandGaps : env.gapsOut)[side] ?? 0) - edge.frame);
    };
    const [startName, endName] = ScreenEdge.endEdges(name);
    return {
      "across": windowGap(name),
      "start": windowGap(startName),
      "end": windowGap(endName)
    };
  }

  // The gaps a box held off the edge keeps (ScreenEdgeManager.detachedGaps):
  // the automatic ones, the one across pushed in by `request.detached.distance`
  // (0-0.5) of the room left between them and the opposite edge's, so 0 is
  // where the automatic gap holds it and 0.5 centres it. `input`: request,
  // model, env
  function detachedGaps(input) {
    const {
      request,
      model,
      env
    } = input;
    const gaps = root.autoGaps(input);
    const distance = request.detached?.distance ?? 0;
    if (!(distance > 0))
      return gaps;
    const name = request.edgeName;
    const far = ScreenEdge.name(ScreenEdge.opposite(ScreenEdge.fromName(name)));
    const vertical = name === "left" || name === "right";
    const room = (vertical ? env.screen.width : env.screen.height) - model.edges[name].frameLine - gaps.across - model.edges[far].frameLine - root.autoGaps({
      "request": {
        "edgeName": far
      },
      "model": model,
      "env": env
    }).across;
    return {
      "across": gaps.across + Math.min(distance, 0.5) * Math.max(0, room - (request.content?.depth ?? 0)),
      "start": gaps.start,
      "end": gaps.end
    };
  }

  // How far past half a connector gap past a transparent bar's inner edge a
  // box detached from it sits so it starts in line with the windows (the
  // lexicon's name for BarsConfig.detachedPush): where windows start with the
  // bar reserving its space (past what reserves the edge, gaps_out on, at
  // least gaps_out less the bar's `trim`) less half a connector gap; 0 for
  // any other followed bar or none. `input`: request, model, env, attach
  function detachedGap(input) {
    const {
      request,
      model,
      env,
      attach
    } = input;
    const bar = model.barsById[attach.barId];
    if (!bar || bar.kind !== "none")
      return 0;
    const gapsOut = env.gapsOut[request.edgeName] ?? 0;
    return Math.max(model.edges[request.edgeName].reserved + gapsOut - bar.frame, gapsOut - bar.trim) - env.connectorGap / 2;
  }

  // What the box may fill, whatever its content: `{ along, across, rule }`.
  // `input`: request, model, env, attach, ends, frame, params
  function surfaceRoomOf(input) {
    return Object.assign(root.roomIgnoresContent(input), {
      "rule": "roomIgnoresContent"
    });
  }

  // The room along the edge, from where its start end stops to where its end
  // end does (a joined end at its join, else at its limit; clipped to the
  // islands standing on a floating bar's), and across it, from the deepest
  // line the box may attach at to the opposite edge's reserved space: held,
  // a connector gap short of the automatic gap past the frame line;
  // following a bar, the bar's outer edge plus the deepest it may attach
  // whatever its length (at the anchor's point); else the default line.
  // Reads no content. `input`: as surfaceRoomOf
  function roomIgnoresContent(input) {
    const {
      request,
      model,
      env,
      attach,
      ends,
      frame,
      params
    } = input;
    const start = ends.start.outcome === "join" ? frame.joinStart : frame.startLimit;
    const end = ends.end.outcome === "join" ? frame.joinEnd : frame.endLimit;
    const island = !!params.bar?.island && attach.pills.length > 0;
    const vertical = request.edgeName === "left" || request.edgeName === "right";
    const far = model.edges[ScreenEdge.name(ScreenEdge.opposite(ScreenEdge.fromName(request.edgeName)))];
    let attachLine = SurfaceContext.attachBaseOf(params);
    if (input.held)
      attachLine = params.frameLine + root.autoGaps(input).across - params.gap / 2;
    else if (params.bar)
      attachLine = params.frameLine - params.bar.depth + SurfaceContext.contentFrom(Object.assign({}, params, {
        "centre": request.anchor.at
      }));
    return {
      "along": island ? Math.min(end, frame.islandEnd) - Math.max(start, frame.islandStart) : end - start,
      "across": (vertical ? env.screen.width : env.screen.height) - far.reserved - far.menuZone - attachLine
    };
  }

  // The box's length along its edge: the content's, no more than the room
  // along (null without content). `input`: request, room
  function anchorWithinRoom(input) {
    const {
      request,
      room
    } = input;
    return request.content ? Math.min(request.content.length, room.along) : null;
  }
}
