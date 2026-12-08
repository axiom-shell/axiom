pragma Singleton
import QtQuick
import qs.components.methods

// One surface at rest on a screen's scene (pure): PlacementEngine.solve's
// stage file. `surfaceRestOf` answers `{ attach, ends, room, box, rules,
// problems, frameLine, screen }`. `request` is `{ id, surface, screenName,
// edgeName, anchor: { kind, at, barId }, content, follow, detached }` (`prev`
// is not read yet); `anchor.kind` names which point of the box lies at
// `anchor.at`, screen px along the edge: its `start`, `centre` or `end`.
// `attach` the bar it follows, whether it is detached and `mode` (how the
// box grows from its bar: null without a box), `ends` `{ start, end }` what
// each end does, `room` `{ along, across, rule }` what the box may fill
// whatever its content (`roomIgnoresContent`), `box` its box (null without
// `content`: `layout`'s answer in screen px, held and detached ones too,
// with `near`, `far`, `x`, `y`, `width` and `height` its rect on the screen),
// `rules` `{ box }` the rule that decided it (`anchorWithinRoom` where
// `room.along` capped it), `frameLine` the line across it used, `screen` the
// screen's `{ name, width, height }`.
// It runs the stages on one record, each from the keys the stages before it
// set: attach, ends, held, gaps, detachedPush, dockZone, params, frame, room,
// length, box (SurfaceContext.surfaceAttachOf, surfaceEndsOf, boxParamsOf,
// surfaceFrameOf, surfaceBoxOf; SurfaceRects.surfaceRectOf).
// Named from PlacementEngine only.
QtObject {
  id: root

  // One surface at rest: see the purpose comment
  function surfaceRestOf(input, tuning) {
    const s = Object.assign({}, input, {
      "tuning": tuning
    });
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
    return root._restResultOf(s);
  }

  // The result record from the accumulated `s`
  function _restResultOf(s) {
    const {
      request,
      env,
      room,
      box
    } = s;
    const rule = box && request.content.length > room.along ? "anchorWithinRoom" : "ownZoneExcluded";
    return {
      "attach": Object.assign({}, s.attach, {
        "mode": box?.mode ?? null
      }),
      "ends": s.ends,
      "room": room,
      "box": box,
      "rules": {
        "box": box ? rule : null
      },
      "problems": [],
      "frameLine": s.params.frameLine,
      "screen": {
        "name": env.screen.name,
        "width": env.screen.width,
        "height": env.screen.height
      }
    };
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

  // What the box may fill, whatever its content: `{ along, across, rule }`,
  // null for a free menu (no edge). `input`: request, model, env, attach,
  // ends, frame, params
  function surfaceRoomOf(input) {
    if (input.request.surface === "freeMenu")
      return null;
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
