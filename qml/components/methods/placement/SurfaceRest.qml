pragma Singleton
import QtQuick
import qs.components.methods

// One surface at rest on a screen's scene (pure): PlacementEngine.solve's
// stage file. `surfaceRestOf` answers `{ attach, ends, room, box, outline,
// reach, window, footprint, slots, footprints, slideEdge, slideDistance, growth,
// side, join, parentStretch, rules, problems, frameLine, frame, screen }`.
// `request` is `{ id, surface, screenName, edgeName, anchor: { kind, at, barId,
// x, y, position, gliding }, content, rest, follow, detached, slides, origin, opener,
// cursor, spot, gap, spacing, slideEdge, growth, barsKeptRevealed }`;
// `anchor.kind` names which point of the box lies at `anchor.at`, screen px
// along: `start`, `centre` or `end` (a free menu's, `at` unread: `centre`,
// `cursor` or `point` at `x`/`y` %); `anchor.gliding` the glides of its bar
// where the host took it (a widget's popout or menu), so the anchor is placed
// where its widget rests; `origin` `{ x, y, width, height, known, window }` the layer's rect, `window` the window it is of where that is not this cut's (an adapter's rest cut).
// `attach` the bar it follows, whether it is detached and `mode` (how the box
// grows from its bar: null without a box), `ends` `{ start, end }` what each
// end does, `room` `{ along, across, rule }` what the box may fill whatever its
// content (`roomIgnoresContent`; a free menu's free area), `box` its box (null without `content`:
// `layout`'s answer in screen px, held and detached ones too, with `near`,
// `far`, `x`, `y`, `width` and `height` its rect on the screen), `outline` what
// chrome draws round it (`{ edgeName, box, ends, radius, detached }`),
// `slideEdge` the screen edge it slides in from `{ edgeName }` and
// `slideDistance` how far back from its attach edge its window's edge lies
// (null for a free menu), `reach` (`reachCoversGap`) the rect from the screen
// edge to a detached box's near side, null attached, `window` its layer window
// `{ anchors, margins, size, exclusion, rule }` (whole px), `footprint` what it
// covers (rects on the screen; `problems` holds `originEstimated` where the
// layer's origin isn't known), a toast set's `slots` `{ [id]: { x, y, width,
// height, hidden, leave, rule } }` (`content.rows` newest first, each member
// `{ id, length, depth }`; a `content { length, depth }` request is one row
// keyed `request.id`) in popouts' area (its box is theirs), `footprints` `{ [id]:
// rects }` each member's, `growth` `{ direction, pinned, rule }` which way the
// box grows (a toast set's in every cut, from `request.anchor.position` 0-1
// along the edge; a bar popout's in a cut whose `request.growth` `{
// anchorStart, anchorLength, openLength, maxLength }` screen px asks it, from
// the frame's limits), a toast's `request.gap` px or null for Auto,
// `request.spacing` px between members detached and `request.slideEdge` `{
// edgeName }` the edge asked or null, `rules` `{ box, ends, side, slide }`
// the rule that decided
// its box (`anchorWithinRoom` where the room its content reaches at its anchor
// capped it), what its ends met over a fullscreen window
// (`edgesBareOverFullscreen`; `keptRevealedCountsAsRevealed` where a kept bar counted shown) and how it slides, `frameLine` the line across it
// used, `frame` its `sides()`, `screen` the screen's `{ name, width, height }`.
// Over a fullscreen window an edge popout, edge menu, free menu, OSD, launcher
// or toast is placed on a bare scene (every edge without bars, zones or border,
// windows keeping the island gaps), held. A free menu has no edge: it runs none
// of the edge stages, its box is FreeMenuPlace's over the work area less every
// shown bar's line plus the gap, its ends are free and its `frame` null.
// The stages run on one record, each from the keys before it: bare scene,
// kept bars shown (keptRevealed), glide, request at rest, attach, ends, held, gaps, detachedGap, dockZone, params, frame, room,
// joins, length, ends and frame at that length (boxEndsOf), box (a toast's:
// insets, growth, slots, box), growth (a bar popout's), slideEdge,
// slideDistance, the slots' `hidden` and `leave`, outline, reach, window,
// footprint, footprints (the producers: SurfaceContext, SurfaceEnds, SurfaceBox, SurfaceRects,
// EdgeAttach, ToastMotion).
// A submenu (`request.parent`, its parent's answer) runs SubmenuPlace's
// stages instead: its `side` (left or right of its parent, `rules.side`), its
// `join` on the parent's bar side and the `parentStretch` it asks of the
// parent's box are answered, null for every other surface; it has no window.
// Named from PlacementEngine only.
QtObject {
  id: root

  // One surface at rest: see the purpose comment
  function surfaceRestOf(input, tuning) {
    const bare = root.edgesBareOverFullscreen(input);
    const s = Object.assign({}, input, {
      "tuning": tuning,
      "bare": bare
    }, bare ? EdgeBands.bareSceneOf(input.model, input.env) : null);
    if (bare)
      s.request = Object.assign({}, s.request, {
        "detached": s.request.detached ?? {
          "distance": 0
        }
      });
    s.keptRevealed = SurfaceSticky.keptRevealedCountsAsRevealed(s);
    s.model = s.keptRevealed.model;
    if (s.request.surface === "freeMenu")
      root._freeStagesOf(s);
    else if (s.request.surface === "submenu")
      SubmenuPlace.submenuStagesOf(s);
    else
      root._edgeStagesOf(s);
    s.slideEdge = root.slideEdgeOf(s);
    s.slideDistance = root._slideDistanceOf(s);
    s.slots = s.slots && ToastMotion.toastMotionOf(s);
    s.outline = root.outlineOf(s);
    s.reach = root.surfaceReachOf(s);
    s.window = s.box && s.request.surface !== "submenu" ? SurfaceRects.surfaceWindowOf(s) : null;
    s.footprint = s.box ? SurfaceRects.footprintOf(s) : null;
    s.footprints = s.slots && ToastMotion.toastFootprintsOf(s);
    return SurfaceSticky.stickyResultOf(Object.assign({}, input, {
      "result": root._restResultOf(s)
    }));
  }

  // A free menu's stages: no edge, so attached to none, ends free, its box
  // FreeMenuPlace's
  function _freeStagesOf(s) {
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
    s.freePlace = SurfaceRects.freeMenuPlaceOf(s);
    s.box = s.freePlace.box;
  }

  // An edge surface's stages up to its box (a toast's: its slot)
  function _edgeStagesOf(s) {
    s.glide = SurfaceContext.attachGlideOf(s);
    s.request = SurfaceContext.requestAtRestOf(s);
    s.attach = SurfaceContext.surfaceAttachOf(s);
    s.ends = SurfaceEnds.surfaceEndsOf(s);
    s.held = !!s.request.detached || s.attach.edgeAway;
    s.gaps = s.held ? root.detachedGaps(s) : null;
    s.detachedGap = root.detachedGap(s);
    s.dockZone = ["top", "right", "bottom", "left"].reduce((zones, name) => Object.assign(zones, {
        [name]: SurfaceEnds.ownZoneExcluded(s.model.edges[name], s.request.id)
      }), {});
    s.params = SurfaceBox.boxParamsOf(s);
    s.frame = SurfaceBox.surfaceFrameOf(s);
    s.room = root.surfaceRoomOf(s);
    if (s.request.surface === "toast") {
      s.box = null;
      s.growth = ToastMotion.stackGrowsAwayFromEdge(s);
      if (s.request.content) {
        s.insets = ToastMotion.toastInsetsOf(Object.assign({}, s, {
          "gaps": root.autoGaps(s)
        }));
        s.slots = ToastMotion.toastSlotsOf(s);
        const near = s.insets[s.request.edgeName];
        const box = ToastMotion.toastBoxOf(s);
        s.box = Object.assign(box, {
          "near": near,
          "far": near + (s.request.edgeName === "left" || s.request.edgeName === "right" ? box.width : box.height)
        });
      }
      return;
    }
    s.joins = s.request.content ? SurfaceBox.joinsOf(s.frame, SurfaceContext.restSpanOf(s.request), s.params.gap) : null;
    s.length = root.anchorWithinRoom(s);
    s.ends = SurfaceBox.boxEndsOf(s);
    s.frame = SurfaceBox.surfaceFrameOf(s);
    s.box = SurfaceBox.surfaceBoxOf(s);
    s.box = s.box && Object.assign({}, s.box, SurfaceRects.surfaceRectOf(s));
    s.ends = SurfaceBox.boxPillEndsOf(s);
    s.growth = s.request.growth ? EdgeAttach.growthPinnedAtOpen(s) : null;
  }

  // How far back from its attach edge its window's edge lies, px: an edge
  // surface's (SurfaceContext.slideDistanceOf), a toast's 0 attached, else
  // its slot's from the edge it slides in from; null without a box and for a
  // free menu. `s`: request, env, box, slideEdge
  function _slideDistanceOf(s) {
    if (!s.box || s.request.surface === "freeMenu")
      return null;
    if (s.request.surface === "toast")
      return s.request.detached ? ToastMotion.toastSlideDistanceOf(s) : 0;
    return SurfaceContext.slideDistanceOf(s.box, s.request);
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
    let boxRule = s.boxRule ?? null;
    if (box && request.surface === "freeMenu")
      boxRule = model.workArea.rule;
    else if (box && request.surface === "toast")
      boxRule = Object.values(s.slots)[0].rule;
    else if (box && !boxRule)
      boxRule = s.length < request.content.length ? "anchorWithinRoom" : "ownZoneExcluded";
    return {
      "attach": Object.assign({}, s.attach, {
        "mode": box?.mode ?? null,
        "glide": SurfaceContext.boxGlideOf(s)
      }),
      "ends": s.ends,
      "room": room ?? s.freePlace?.room ?? null,
      "box": box,
      "outline": s.outline,
      "reach": s.reach,
      "window": s.window,
      "footprint": s.footprint?.rects ?? null,
      "slots": s.slots ?? null,
      "footprints": s.footprints ?? null,
      "growth": s.growth ?? null,
      "slideEdge": s.slideEdge,
      "slideDistance": s.slideDistance ?? null,
      "side": s.side ?? null,
      "join": s.join ?? null,
      "parentStretch": s.parentStretch ?? null,
      "rules": {
        "box": boxRule,
        "ends": s.bare ? "edgesBareOverFullscreen" : s.keptRevealed.rule,
        "side": s.side ? "sideByRoom" : null,
        "slide": s.attach.rule
      },
      "problems": s.footprint?.problems ?? [],
      "frameLine": request.surface === "toast" && s.slideEdge ? model.edges[s.slideEdge.edgeName].frameLine : s.params?.frameLine ?? null,
      "frame": s.frame ?? null,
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

  // The screen edge a surface slides in from, `{ edgeName }`: its own edge, a
  // free menu's its place's (`freePlace.slideEdge`: its widget's edge, else the
  // one nearest its box) and a toast's ToastMotion.slideEdge of its stack (null
  // without a box for both). `input`: request, env, box, freePlace
  function slideEdgeOf(input) {
    const {
      request,
      box
    } = input;
    if (request.surface === "toast")
      return box ? ToastMotion.slideEdge(input) : null;
    if (request.surface !== "freeMenu")
      return {
        "edgeName": request.edgeName
      };
    return box ? {
      "edgeName": input.freePlace.slideEdge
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
  // the bars on the edge reserving their space: `{ across, start, end }`. A
  // floating bar's island lines up with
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

  // The gaps a box held off the edge keeps: the automatic ones, the one
  // across pushed in by `request.detached.distance` (0-0.5) of the room left
  // between them and the opposite edge's, less its depth (`detached.depth`,
  // else `content.depth`), so 0 is where the automatic gap holds it and 0.5
  // centres it. `input`: request, model, env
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
    const far = ScreenEdge.oppositeName(name);
    const vertical = name === "left" || name === "right";
    const room = (vertical ? env.screen.width : env.screen.height) - model.edges[name].frameLine - gaps.across - model.edges[far].frameLine - root.autoGaps({
      "request": {
        "edgeName": far
      },
      "model": model,
      "env": env
    }).across;
    return {
      "across": gaps.across + Math.min(distance, 0.5) * Math.max(0, room - (request.detached?.depth ?? request.content?.depth ?? 0)),
      "start": gaps.start,
      "end": gaps.end
    };
  }

  // How far past half a connector gap past a transparent bar's inner edge a
  // box detached from it sits so it starts in line with the windows: where
  // windows start with the bar reserving its space (past what reserves the edge, gaps_out on, at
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

  // The room along the edge where each end that may join does (_roomAlongOf),
  // and across it, from the deepest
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
      ends,
      params
    } = input;
    const vertical = request.edgeName === "left" || request.edgeName === "right";
    const far = model.edges[ScreenEdge.oppositeName(request.edgeName)];
    let attachLine = SurfaceEnds.attachBaseOf(params);
    if (input.held)
      attachLine = params.frameLine + root.autoGaps(input).across - params.gap / 2;
    else if (params.bar)
      attachLine = params.frameLine - params.bar.depth + SurfaceBox.contentFrom(Object.assign({}, params, {
        "centre": SurfaceContext.restCenterOf(request, request.anchor.at)
      }));
    return {
      "along": root._roomAlongOf(input, ends.start.outcome === "join", ends.end.outcome === "join"),
      "across": (vertical ? env.screen.width : env.screen.height) - far.reserved - far.menuZone - attachLine
    };
  }

  // Along the edge from where its start end stops to where its end end does
  // (a joined end at its join, else at its limit), clipped to the islands
  // standing on a floating bar's. `input`: attach, frame, params
  function _roomAlongOf(input, startJoined, endJoined) {
    const frame = input.frame;
    const start = startJoined ? frame.joinStart : frame.startLimit;
    const end = endJoined ? frame.joinEnd : frame.endLimit;
    const island = !!input.params.bar?.island && input.attach.pills.length > 0;
    return island ? Math.min(end, frame.islandEnd) - Math.max(start, frame.islandStart) : end - start;
  }

  // The box's length along its edge: the content's, no more than the room
  // at its anchor, where only the ends its content joins do (null without
  // content). `input`: request, attach, frame, params, joins
  function anchorWithinRoom(input) {
    const {
      request,
      joins
    } = input;
    return request.content ? Math.min(request.content.length, root._roomAlongOf(input, joins.startJoined, joins.endJoined)) : null;
  }
}
