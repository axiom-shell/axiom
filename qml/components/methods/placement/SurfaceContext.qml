pragma Singleton
import QtQuick
import qs.components.methods
import qs.components.methods.chrome

// What a surface growing out of a screen edge touches, and every rule that
// follows from it, for each kind of surface alike: bar popouts, edge popouts
// (OSDs, floating edge menus, the attached launcher), docks and submenus.
// One answer per intersection, so if a corner fillets (or doesn't) for one
// of them it does for all (tests/tst_SurfaceContext.qml). Pure: callers pass
// the bars (BarEngine.model entries) and the shape metrics.
//
// EdgeAttach places the box along its edge; this decides what it's given:
// which ends may join, which are walls, the room kept at each, whether it's
// detached, and how it casts its shadow.
// For `solve` it also gathers the box's params and frame (boxParamsOf,
// surfaceFrameOf), settles its ends at its length (boxEndsOf), places it
// (surfaceBoxOf) and says how far it slides (slideDistanceOf).
// An end at a wall stands on the windows line, its fillet shrunk to the room
// there (wallFillet).
QtObject {
  id: root

  // Room a side wall's fillet takes along the edge: none on a bare screen
  // edge, which the surface runs straight off, else ChromeEngine.filletMargin's (none
  // with a radius too tight for one)
  function ownFilletMargin(ownBare, stroke, radius) {
    return ownBare ? 0 : ChromeEngine.filletMargin({
      "strokeWidth": stroke,
      "radius": radius
    }).margin;
  }

  // The least room a box keeps from an end it doesn't join: its fillet's,
  // past the frame's rounded inner corner while the border is on, so the
  // fillet's arc starts where the corner's ends
  function endRoom(ownBare, border, stroke, radius) {
    return root.ownFilletMargin(ownBare, stroke, radius) + (border && !ownBare ? radius : 0);
  }

  // Where a wall stands, from the perpendicular screen edge: where windows
  // start past what's there (its reserved space and gaps_out), no nearer
  // than its frame line (a bar reserving nothing)
  function wallLine(frameLine, reserved, gapsOut) {
    return Math.max(frameLine, reserved + gapsOut);
  }

  // Where a surface meeting a wall stands and how round its fillet there is,
  // from the perpendicular screen edge: the end always on the windows line
  // (`windows`, wallLine), its fillet the radius while the room between that
  // line and where the frame's rounded inner corner ends (`corner`,
  // the scene's `edges.*.cornerLine`, plus the radius while the border is on)
  // holds it, else shrunk to that room, never below the floor
  // (wallFilletFloorWins); a bare own edge has no fillet.
  // `input`: windows, corner, border, ownBare, stroke, radius, in px, and
  // floorBorders (the smallest fillet in border widths,
  // PlacementEngine.tuning.wallFilletFloorBorders).
  // Returns { line, fillet, rule }
  function wallFillet(input) {
    const clear = input.corner + (input.border && !input.ownBare ? input.radius : 0);
    const room = Math.floor(input.windows - clear);
    if (input.ownBare || input.radius <= 0)
      return {
        "line": input.windows,
        "fillet": 0,
        "rule": "wallFillet"
      };
    if (room >= root._wallFloorOf(input))
      return {
        "line": input.windows,
        "fillet": Math.min(input.radius, room),
        "rule": "wallFillet"
      };
    return root.wallFilletFloorWins(input);
  }

  // A wall too tight for its fillet keeps the floor: `floorBorders` border
  // widths (or the radius, if smaller), which then runs that much under the
  // bar. `input` as wallFillet's. Returns { line, fillet, rule }
  function wallFilletFloorWins(input) {
    return {
      "line": input.windows,
      "fillet": root._wallFloorOf(input),
      "rule": "wallFilletFloorWins"
    };
  }

  function _wallFloorOf(input) {
    return Math.min(input.radius, input.floorBorders * input.stroke);
  }

  // A shown bar is never covered, reserving space or not: its end
  // stops at the windows' line as wallFillet has it, however little the bar
  // reserves. `input` as wallFillet's. Returns { line, fillet, rule,
  // filletRule (wallFillet's) }
  function shownBarNeverCovered(input) {
    const wall = root.wallFillet(input);
    return {
      "line": wall.line,
      "fillet": wall.fillet,
      "rule": "shownBarNeverCovered",
      "filletRule": wall.rule
    };
  }

  // -- One surface at rest, from the scene (PlacementEngine.solve) --

  // The bar a surface follows, its id, or "" for none: an opener's bar, or
  // the bar it is attached to (`attachId`) while that one is in place on the
  // same edge; else, for a surface that follows its edge, the innermost bar
  // in place unless it is solid (a solid bar's stroke is joined, not
  // followed); none while `held`. `input`: request, model, held
  function followOneBar(input) {
    const {
      request,
      model,
      held
    } = input;
    if (held)
      return "";
    const edge = model.edges[request.edgeName];
    if (request.follow !== "opener") {
      const inner = model.barsById[edge.innerBarId];
      return inner && !inner.solid ? inner.id : "";
    }
    const own = model.barsById[request.anchor.barId];
    if (!own)
      return "";
    const attached = model.barsById[own.attachId];
    if (!attached || attached.id === own.id || attached.edgeName !== request.edgeName)
      return own.id;
    return edge.bands.find(band => band.owner === attached.id).shown ? attached.id : own.id;
  }

  // The rest pills of `bar` in EdgeAttach.place's shape with their ids,
  // screen px along its edge: a pill at an end the bar lets pills join runs
  // on to it (BarPills.pillRects), so it joins there when it starts or ends
  // where the bar does
  function _placePillsOf(bar) {
    return bar.restPills.map(pill => ({
          "id": pill.id,
          "start": pill.start,
          "length": pill.end - pill.start,
          "startJoined": !pill.island && bar.ends.start.joinable && pill.start === bar.restSpan.start,
          "endJoined": !pill.island && bar.ends.end.joinable && pill.end === bar.restSpan.end
        }));
  }

  // Where a box of `length` starts along its edge, screen px: the point of
  // it `request.anchor.at` names (`anchor.kind`: its start, centre or end)
  function alignedAt(request, length) {
    const {
      kind,
      at
    } = request.anchor;
    if (kind === "centre")
      return at - length / 2;
    return kind === "end" ? at - length : at;
  }

  // Where the box would be centred along its edge, screen px: half its
  // content on from where it starts
  function _boxCenterOf(request) {
    const length = request.content?.length ?? 0;
    return root.alignedAt(request, length) + length / 2;
  }

  // Where the box would rest along its edge, `{ start, end }` screen px:
  // `request.rest`'s, else its content's span at its anchor. It decides
  // the joins (joinsOf)
  function restSpanOf(request) {
    if (request.rest)
      return request.rest;
    const start = root.alignedAt(request, request.content.length);
    return {
      "start": start,
      "end": start + request.content.length
    };
  }

  // The point along the edge the box picks its pill at, screen px:
  // `request.rest.centre`, else the caller's own `center`
  function restCenterOf(request, center) {
    return request.rest?.centre ?? center;
  }

  // What a surface follows and whether it is a box of its own, from its
  // `request` on `model`'s scene (`env`): `{ barId, detached, edgeAway,
  // pills, pillId, rule }`. `edgeAway`: its edge has bars, all out of place,
  // and no border, so nothing there to attach to (not a bar popout's: its
  // own bar holds itself shown). `detached`: asked to be, edgeAway, past a
  // transparent bar, or on a floating bar showing no islands (EdgeAttach
  // `modesAt` plain there). `pills`: the followed bar's rest pills
  // (_placePillsOf), `pillId` the one under the box's centre, "" for none.
  // `rule` is detachedOnce when detached, else followOneBar
  function surfaceAttachOf(input) {
    const {
      request,
      model,
      env
    } = input;
    const edge = model.edges[request.edgeName];
    const edgeAway = request.surface !== "barPopout" && !env.border && edge.stack.length > 0 && edge.innerBarId === null;
    const held = !!request.detached || edgeAway;
    const barId = root.followOneBar({
      "request": request,
      "model": model,
      "held": held
    });
    const bar = model.barsById[barId] ?? null;
    const pills = bar ? root._placePillsOf(bar) : [];
    const centre = root.restCenterOf(request, root._boxCenterOf(request));
    const modes = bar ? EdgeAttach.modesAt({
      "pills": pills,
      "pillBar": !!bar.pills,
      "island": !!bar.island,
      "centre": centre,
      "between": true
    }) : [];
    const detached = held || (!!bar && (bar.kind === "none" || (!!bar.island && modes[0] === "plain")));
    return {
      "barId": barId,
      "detached": detached,
      "edgeAway": edgeAway,
      "pills": pills,
      "pillId": EdgeAttach.pillAt(pills, centre)?.id ?? "",
      "rule": detached ? "detachedOnce" : "followOneBar"
    };
  }

  // The perpendicular edge's band an end meets when there is none: the
  // screen border if it is on, else a bare screen edge
  function _edgeFaceOf(border) {
    return {
      "face": border ? "border" : "bare",
      "shown": true,
      "reserves": true,
      "owner": null
    };
  }

  // A hidden bar is skipped: of an edge's `bands` (its bars', outer first)
  // the innermost one slid in, else the edge's own face (`border`)
  function faceOfInnermostShown(bands, border) {
    const shown = bands.filter(band => band.shown);
    return shown.length > 0 ? shown[shown.length - 1] : root._edgeFaceOf(border);
  }

  // The EndOutcomes cell of `band` (a scene band, or _edgeFaceOf's) on `side`
  function _bandCell(band, side) {
    return EndOutcomes.outcomeOf({
      "face": band.face,
      "shown": band.shown,
      "reserves": band.reserves,
      "side": side
    });
  }

  // What an end meets on `edge` (the scene's perpendicular one): the menu
  // strip open there, else its innermost bar, looked past while it is hidden
  // (faceOfInnermostShown), else the edge's own face. `{ band, cell,
  // skipped }`, `cell` that of `band` (`skipped`: a hidden bar was looked past)
  function _metOn(edge, border) {
    const bars = edge.stack.map(id => edge.bands.find(band => band.owner === id));
    const first = edge.bands.find(band => band.kind === "menu") ?? bars[bars.length - 1] ?? root._edgeFaceOf(border);
    const cell = root._bandCell(first, "perpendicular");
    if (cell.then !== "faceOfInnermostShown")
      return {
        "band": first,
        "cell": cell,
        "skipped": false
      };
    const band = root.faceOfInnermostShown(bars, border);
    return {
      "band": band,
      "cell": root._bandCell(band, "perpendicular"),
      "skipped": true
    };
  }

  // The fillet of an end joined to the pill bar `bar` that `input`'s surface
  // meets at `atStart` of it, and its rule: where the surface's far wall
  // (`reach` px from its screen edge) meets the bar, the pills as laid out
  // (bar px) carry the join on, or not (EdgeAttach.pillJoinFilleted); a pill
  // shorter than the fillet shrinks it (pillFitRadii). Without a `reach`
  // (null: the wall is not known before the box, when the surface follows a
  // bar, its attach depends on the box, or has no content depth) the fillet
  // is the radius, as at an end the box stops short of (boxEndsOf).
  // `input`: request, env
  function _pillJoinFilletAt(input, bar, reach) {
    const {
      request,
      env
    } = input;
    if (reach === null)
      return {
        "fillet": env.radius,
        "rule": "pillJoinFilleted"
      };
    const vertical = request.edgeName === "left" || request.edgeName === "right";
    const atStart = request.edgeName === "left" || request.edgeName === "top";
    const across = vertical ? env.screen.width : env.screen.height;
    const wall = (atStart ? reach : across - reach) - bar.restSpan.start;
    const carries = pill => EdgeAttach.pillJoinFilleted([pill], wall, atStart, env.radius, bar.mergeGap ?? 0, env.strokeWidth);
    const carrying = bar.restPills.map(pill => ({
          "start": pill.start - bar.restSpan.start,
          "length": pill.end - pill.start
        })).filter(carries);
    if (carrying.length === 0)
      return {
        "fillet": 0,
        "rule": "pillJoinFilleted"
      };
    return EdgeAttach.pillFitRadii(carrying[atStart ? 0 : carrying.length - 1], env.radius) ?? {
      "fillet": env.radius,
      "rule": "pillJoinFilleted"
    };
  }

  // An end that stops at a wall: where windows start past what the
  // perpendicular edge `perpName` holds, its fillet shrunk to the room
  // (`met.cell`: wallFillet, or shownBarNeverCovered, which this reaches by
  // too). `input`: request, model, env, tuning
  function _walledEnd(input, perpName, met) {
    const {
      request,
      model,
      env,
      tuning
    } = input;
    const edge = model.edges[perpName];
    const wallInput = {
      "windows": root.wallLine(edge.frameLine, edge.reserved + edge.menuZone, env.gapsOut[perpName]),
      "corner": edge.cornerLine,
      "border": env.border,
      "ownBare": root._bareEdgeOf(model, env, request.edgeName),
      "stroke": env.strokeWidth,
      "radius": env.radius,
      "floorBorders": tuning.wallFilletFloorBorders
    };
    const wall = met.cell.then === "wallFillet" ? root.wallFillet(wallInput) : root.shownBarNeverCovered(wallInput);
    return {
      "outcome": "wall",
      "line": wall.line,
      "fillet": wall.fillet,
      "rule": wall.rule,
      "filletRule": wall.filletRule ?? wall.rule
    };
  }

  // An end that joins what it meets: the cell's sink (the frame, a bar, the
  // screen) and, for a pill bar, the fillet its pills carry it on with
  function _joiningEnd(input, met) {
    const join = typeof met.cell.then === "object" ? met.cell.then : {
      "outcome": "join",
      "sink": "bar"
    };
    const {
      request,
      model,
      env,
      attach
    } = input;
    const edge = model.edges[request.edgeName];
    const walled = attach.barId === "" && request.content?.depth !== undefined;
    const reach = walled ? root.attachBaseOf({
      "reserved": edge.reserved + edge.menuZone,
      "bareEdge": root._bareEdgeOf(model, env, request.edgeName),
      "stroke": env.strokeWidth
    }) + request.content.depth - env.strokeWidth / 2 : null;
    const pillJoin = met.cell.then === "pillJoinFilleted" ? root._pillJoinFilletAt(input, model.barsById[met.band.owner], reach) : null;
    return {
      "outcome": join.outcome,
      "sink": join.sink,
      "sinkId": join.sink === "bar" ? met.band.owner : null,
      "fillet": pillJoin?.fillet ?? input.env.radius,
      "rule": met.cell.rule,
      "filletRule": pillJoin?.rule ?? null
    };
  }

  // What one end of a surface does, `endName` ("start" or "end") of it,
  // meeting `perpName`'s band, over the followed bar's face (`own`:
  // _bandCell's). In order: a detached box is free; an end meeting a wall
  // stops at it unless its own bar holds that end clear already (an island
  // bar's end, kept to the windows); an island's ends run flush; an end
  // meeting an edge whose dock band the box keeps clear of is free; else the
  // end joins what it meets
  function _surfaceEndOf(input, perpName, endName, own) {
    const {
      request,
      model,
      env,
      attach
    } = input;
    const met = root._metOn(model.edges[perpName], env.border);
    const wall = met.cell.then === "wallFillet" || met.cell.then === "shownBarNeverCovered";
    const ownEndHeld = own.band.face === "islands" && (model.barsById[attach.barId]?.ends[endName].held ?? false);
    let decided;
    if (attach.detached)
      decided = {
        "outcome": "free",
        "fillet": env.radius,
        "rule": "detachedOnce"
      };
    else if (wall && !ownEndHeld)
      decided = root._walledEnd(input, perpName, met);
    else if (own.cell.then.outcome === "flush")
      decided = {
        "outcome": "flush",
        "fillet": env.radius,
        "rule": own.cell.rule
      };
    else if (root.ownZoneExcluded(model.edges[perpName], request.id) > 0)
      decided = {
        "outcome": "free",
        "fillet": env.radius,
        "rule": "ownZoneExcluded"
      };
    else
      decided = root._joiningEnd(input, met);
    const looked = met.skipped && (decided.outcome === "join" || decided.outcome === "wall");
    return {
      "outcome": decided.outcome,
      "line": decided.line ?? null,
      "fillet": decided.fillet,
      "sink": decided.sink ?? null,
      "sinkId": decided.sinkId ?? null,
      "face": met.band.face,
      "rule": looked ? "faceOfInnermostShown" : decided.rule,
      "rules": {
        "fillet": decided.filletRule ?? null,
        "own": own.cell.rule
      }
    };
  }

  // What each end of a surface does against what it meets, `{ start, end }`
  // ({ outcome ("join", "wall", "flush" or "free"), line (a wall's, screen
  // px from the perpendicular edge, else null), fillet (px), sink ("frame",
  // "bar", "screen" or null), sinkId (the bar a joined end covers the
  // stroke of), face (what it meets), rule, rules: { fillet, own } }, from
  // the request on `model`'s scene (`env`, `tuning`) and what `attach`
  // decided. The end's `rule` is its cell's (EndOutcomes), wallFillet's for a
  // wall, ownZoneExcluded's for a free end beside another edge's dock band,
  // or faceOfInnermostShown where a hidden bar was looked past.
  function surfaceEndsOf(input) {
    const {
      request,
      model,
      env,
      attach
    } = input;
    const [startEdge, endEdge] = ScreenEdge.endEdges(request.edgeName);
    const ownBand = model.edges[request.edgeName].bands.find(band => band.owner === attach.barId) ?? root._edgeFaceOf(env.border);
    const own = {
      "band": ownBand,
      "cell": root._bandCell(Object.assign({}, ownBand, {
        "shown": true
      }), "own")
    };
    return {
      "start": root._surfaceEndOf(input, startEdge, "start", own),
      "end": root._surfaceEndOf(input, endEdge, "end", own)
    };
  }

  // A box floating free of the edges (a free menu, surfaces/menu/
  // FreeMenu): a box of its own that meets nothing, joins and runs flush
  // to nothing and runs straight off no edge (with no bar, it casts
  // BarStyle's shadow). Its `place` is the part of EdgeAttach.place's
  // answer an AttachedSurface and a submenu read
  function free() {
    return {
      "detached": true,
      "straight": false,
      "backfill": 0,
      "place": {
        "startJoined": false,
        "endJoined": false,
        "startFlush": false,
        "endFlush": false
      }
    };
  }

  // How a surface casts its shadow: { look ("style": BarStyle's, "bar":
  // its bar's) }. It takes it from what it grows out of, so joined shapes
  // cast one shadow (BlurBacking groups them by look) running unbroken
  // round them (a submenu takes its parent's):
  //   a detached box, BarStyle's
  //   out of a bar (its pills, islands, outer edge, or a solid bar's own
  //   stroke with the border off), the bar's
  //   out of the border's stroke or off a bare edge, BarStyle's
  // `s`: { detached, bar (enriched, or null), onBar (it grows out of the
  //   bar: onPill, merged, or bar.innerStroke) }
  function shadow(s) {
    return {
      "look": !s.detached && s.bar && s.onBar ? "bar" : "style"
    };
  }

  // -- One surface on an edge, whoever hosts it --
  // Everything below is in screen px along the edge (0 at its start: the
  // top or left screen edge), across it in px from the screen edge, so a
  // bar popout, an edge popout and a dock at the same place get the same
  // answer. EdgePlacement gathers the inputs and converts to its host's
  // window.

  // One end of a surface as `sides` and `layout` read it, from what `solve`
  // decided (`end`, an `ends.<side>`) and the surface. `s`: held,
  // ownIsland (growing out of a floating bar's islands), ownEndHeld (its
  // bar's end is held clear of the bar there, so its islands already keep
  // to the windows: no wall), stroke (borderWidth).
  // Returns { kind (what it meets: "border", "bare", "solidStroke",
  //   "pillBar" or "wall"), joins (may join it: EdgeAttach.joins'
  //   startOk/endOk), strokeInset (how far its window reaches onto the
  //   stroke there, for a joined end to sit on its outer edge), straight (a
  //   joined end runs straight off it rather than curving in with a
  //   fillet; a pill bar's end decides that itself, `result.ends`' fillet),
  //   wall (its box stops in line with the windows there, its fillet past
  //   them), island (a wall that is a floating bar's), sink (where the
  //   stroke a joined end covers is left open: "border", "solid" or
  //   "pillBar"; null for none), fillet, and at a wall line and rule
  //   (wallFillet's; else undefined) }
  function _sideEndOf(end, s) {
    const kind = ({
        "border": "border",
        "strip": "border",
        "bare": "bare",
        "stroke": "solidStroke",
        "pills": "pillBar",
        "none": "wall",
        "islands": "wall"
      })[end.face];
    const joins = end.outcome === "join";
    return {
      "kind": kind,
      "joins": joins,
      "strokeInset": joins && kind !== "bare" ? s.stroke : 0,
      "straight": kind === "bare",
      "wall": !s.held && kind === "wall" && !s.ownEndHeld,
      "island": kind === "wall" && end.face === "islands",
      "sink": joins ? ({
          "border": "border",
          "strip": "border",
          "stroke": "solid",
          "pills": "pillBar"
        })[end.face] ?? null : null,
      "fillet": end.fillet,
      "line": end.line ?? undefined,
      "rule": end.outcome === "wall" ? end.rules.fillet : undefined
    };
  }

  /**
   * What a surface's ends meet and the room it has along its edge, before
   * its box is known. `p`:
   *   span (the edge's length), border (the screen border is on), bareEdge
   *     (its own edge is bare), gap (connector gap), stroke, radius
   *   held, gaps ({ start, end } from the frame lines, held only)
   *   ends ({ start, end }: what `solve` decided, SurfaceContext.
   *     surfaceEndsOf), detached (`solve`'s attach.detached: a box of its
   *     own)
   *   bar (the enriched bar it follows, or null), barStart, barLength
   *     (where that bar's window lies along the edge), islandStart,
   *     islandEnd (where its islands may reach)
   *   start, end: per perpendicular side { frame (its frame line: what an
   *     unjoined end measures its room from), reserved (where windows
   *     start, before gaps_out), gapsOut, barHeld (the followed bar's end
   *     there is held clear of a bar) }, each in px from that side's own
   *     screen edge
   * Returns { startEnd, endEnd (_sideEndOf, their strokeInset widened to
   *   reach an unjoined end's fillet where it starts short of `reserved`,
   *   and their `fillet` (the end's radius: a wall's shrunk to the room
   *   there) with, at a wall, `line` and `rule` (wallFillet; else
   *   undefined)),
   *   startLimit, endLimit (where an unjoined box may reach, fillets in),
   *   joinStart, joinEnd (where a joined end sits),
   *   strokeFrom, strokeTo (the perpendicular strokes' outer edges, or a
   *   floating bar's island reach), wallStart, wallEnd (where a surface
   *   meeting a wall stops, its fillet included: wallFillet; or undefined),
   *   pillFrom, pillTo, islandStart, islandEnd }
   */
  function sides(input) {
    const bar = input.bar ?? null;
    const island = !!bar?.island;
    const fm = root.ownFilletMargin(input.bareEdge, input.stroke, input.radius);
    const room = root.endRoom(input.bareEdge, input.border, input.stroke, input.radius);
    // Along the edge from its start: a side's distance from its own edge
    const at = (side, d) => side === "start" ? d : input.span - d;
    const sign = side => side === "start" ? 1 : -1;
    const detached = input.detached;
    const bySide = {};
    for (const side of ["start", "end"]) {
      const q = input[side];
      const e = root._sideEndOf(input.ends[side], {
        "held": input.held,
        "ownIsland": island,
        "ownEndHeld": island && !!q.barHeld,
        "stroke": input.stroke
      });
      // Unjoined: held, its gap past the frame line (no nearer than where
      // windows start); detached, in line with the windows (it has no
      // fillet to keep clear of the frame's corner); at a wall, in line
      // with the windows past it, its fillet shrunk to the room left
      // (the end's); on a floating bar, its islands' reach; else the
      // frame's corner room
      let limit, wall, sideFm = fm;
      if (input.held)
        limit = at(side, Math.max(q.reserved, q.frame + (input.gaps?.[side] ?? 0)));
      else if (detached)
        limit = at(side, root.wallLine(q.frame, q.reserved, q.gapsOut));
      else if (e.wall) {
        sideFm = root.ownFilletMargin(input.bareEdge, input.stroke, e.fillet);
        wall = at(side, e.line - sideFm);
        limit = at(side, e.line);
      } else if (island)
        limit = (side === "start" ? input.islandStart : input.islandEnd) + sign(side) * fm;
      else
        limit = at(side, q.frame) + sign(side) * room;
      const stroke = island ? (side === "start" ? input.islandStart : input.islandEnd) : at(side, q.frame - (e.kind === "bare" ? 0 : input.stroke));
      const unjoined = bar ? (side === "start" ? input.barStart : input.barStart + input.barLength) : at(side, q.frame);
      // Its window reaches back past where windows start as far as its
      // surface may: a joined end onto the stroke it sits on, an unjoined
      // one to where its fillet starts (a wall's past the windows' line,
      // over what's reserved there), or that part of it is clipped
      const from = input.held || detached ? limit : limit - sign(side) * sideFm;
      const reach = Math.ceil(sign(side) * (at(side, q.reserved) - from));
      bySide[side] = {
        "end": Object.assign({}, e, {
          "strokeInset": Math.max(e.strokeInset, reach)
        }),
        "limit": limit,
        "stroke": stroke,
        "join": e.joins ? stroke : unjoined,
        "wall": wall
      };
    }
    return {
      "startEnd": bySide.start.end,
      "endEnd": bySide.end.end,
      "startLimit": bySide.start.limit,
      "endLimit": bySide.end.limit,
      "joinStart": bySide.start.join,
      "joinEnd": bySide.end.join,
      "strokeFrom": bySide.start.stroke,
      "strokeTo": bySide.end.stroke,
      "wallStart": bySide.start.wall,
      "wallEnd": bySide.end.wall,
      "pillFrom": bar ? input.barStart : bySide.start.join,
      "pillTo": bar ? input.barStart + input.barLength : bySide.end.join,
      "islandStart": input.islandStart,
      "islandEnd": input.islandEnd
    };
  }

  // Which ends a box resting over `span` ({ start, end }) joins, given its
  // frame (EdgeAttach.joins)
  function joinsOf(f, span, gap) {
    return EdgeAttach.joins(span.start, span.end - span.start, f.startLimit, f.endLimit, gap, f.startEnd.joins, f.endEnd.joins);
  }

  /**
   * How deep a box grown in `mode` (EdgeAttach.place's) attaches, from the
   * followed bar's `bar` outer edge, across it. `p`: stroke, detachedGap.
   * Returns { attachFromBar: where the attach edge goes (the border's
   * stroke, past the frame a pill bar on the border reaches back over: its
   * stripCover, for a box grown from the outer edge; a pill's or island's
   * far stroke; a solid bar's own inner stroke; or a transparent bar's
   * inner edge, moved so its box is in line with the windows,
   * the detachedGap, as SurfaceRest.detachedGap decides it), attachClearance: the extra depth a merged
   * box's content keeps clear of where the pills would be by }
   */
  function _attachFor(mode, bar, p) {
    if (!bar)
      return {
        "attachFromBar": 0,
        "attachClearance": 0
      };
    const island = !!bar.island;
    const pillFoot = bar.pills || island ? (island ? bar.depth : bar.pillDepth) - p.stroke : 0;
    const stripCover = bar.stripCover ?? 0;
    const merged = mode === "merged";
    const fromOuter = merged || mode === "between";
    const onPill = mode === "pill" || mode === "island";
    return {
      "attachFromBar": fromOuter ? stripCover : onPill ? pillFoot : bar.depth - (bar.innerStroke ? p.stroke : 0) + (p.detachedGap ?? 0),
      "attachClearance": merged ? pillFoot - stripCover : 0
    };
  }

  /**
   * The deepest a box centred at `p.centre` may attach, from the followed
   * bar's outer edge, whatever its length: the most of `_attachFor`'s
   * attachFromBar + attachClearance over the modes it may land in
   * (EdgeAttach.modesAt), which a box between pills flips between as its
   * length crosses the clear-of threshold. For what must be fitted
   * without the box's length (a popout's room), as `atIsland` is decided
   * without it. `between` is always on, as `layout` passes it to
   * EdgeAttach.place. `p`: layout's pills, centre, detachedGap, stroke, bar.
   */
  function contentFrom(p) {
    const bar = p.bar ?? null;
    const modes = EdgeAttach.modesAt({
      "pills": p.pills ?? [],
      "pillBar": !!bar?.pills,
      "island": !!bar?.island,
      "centre": p.centre,
      "between": true
    });
    return Math.max(...modes.map(m => {
      const a = root._attachFor(m, bar, p);
      return a.attachFromBar + a.attachClearance;
    }));
  }

  // Where a box goes by default across its edge, from the screen edge: on
  // the stroke of what reserves it (`p`: reserved, bareEdge, stroke)
  function attachBaseOf(params) {
    return params.reserved - (params.bareEdge ? 0 : params.stroke);
  }

  // What the box keeps clear of on the perpendicular scene edge `edge`: the
  // dock bands there that are not `owner`'s (a surface never keeps clear of
  // its own zone), px
  function ownZoneExcluded(edge, owner) {
    return edge.bands.filter(band => band.kind === "dock" && band.owner !== owner).reduce((sum, band) => sum + band.far - band.near, 0);
  }

  // What EdgeAttach.place takes to place the box in its frame (`f`,
  // sides()), `layout`'s and `surfaceBoxOf`'s alike. `p`: bar, pills,
  // centre, aligned, length, startJoined, endJoined, bareEdge, border, gap,
  // stroke, radius, as layout()'s
  function _placeInputOf(f, p) {
    const bar = p.bar ?? null;
    return {
      "pills": p.pills ?? [],
      "pillBar": !!bar?.pills,
      "island": !!bar?.island,
      "merge": bar?.mergeGap ?? 0,
      "centre": p.centre,
      "aligned": p.aligned,
      "length": p.length,
      "startJoined": p.startJoined,
      "endJoined": p.endJoined,
      "joinStart": f.joinStart,
      "joinEnd": f.joinEnd,
      "startLimit": f.startLimit,
      "endLimit": f.endLimit,
      "wallStart": f.wallStart,
      "wallEnd": f.wallEnd,
      "startFillet": f.startEnd.fillet,
      "endFillet": f.endEnd.fillet,
      "islandStart": f.islandStart,
      "islandEnd": f.islandEnd,
      "straight": p.bareEdge,
      "straightMerged": !p.border,
      "between": true,
      "pillGrows": true,
      "pillJoins": true,
      "joinableStart": f.startEnd.joins,
      "joinableEnd": f.endEnd.joins,
      "pillFrom": f.pillFrom,
      "pillTo": f.pillTo,
      "gap": p.gap,
      "stroke": p.stroke,
      "radius": p.radius
    };
  }

  // What `sides` and `layout` both take for a request's box over the scene,
  // gathered once: the followed bar's rest span and islands, the
  // perpendicular edges' lines with the docks there but its own kept clear
  // of (ownZoneExcluded), `layout`'s lines across and its pills. `input`:
  // request, model, env, attach, held, gaps, detachedGap. No `centre`,
  // `aligned`, `length` or joins: those follow the box's length
  function boxParamsOf(input) {
    const {
      request,
      model,
      env,
      attach,
      held,
      gaps,
      detachedGap
    } = input;
    const edge = model.edges[request.edgeName];
    const bar = model.barsById[attach.barId] ?? null;
    const vertical = request.edgeName === "left" || request.edgeName === "right";
    const sideNames = ScreenEdge.endEdges(request.edgeName);
    const span = vertical ? env.screen.height : env.screen.width;
    const whole = {
      "start": 0,
      "end": span
    };
    const along = bar?.restSpan ?? whole;
    const islands = bar?.islandSpan ?? whole;
    const side = (perpName, endName) => {
      const perp = model.edges[perpName];
      const docks = root.ownZoneExcluded(perp, request.id);
      return {
        "frame": perp.frameLine + docks,
        "reserved": perp.reserved + perp.menuZone + docks,
        "gapsOut": env.gapsOut[perpName],
        "barHeld": bar?.ends[endName].held ?? false
      };
    };
    return {
      "span": span,
      "border": env.border,
      "bareEdge": root._bareEdgeOf(model, env, request.edgeName),
      "gap": env.connectorGap,
      "stroke": env.strokeWidth,
      "radius": env.radius,
      "held": held,
      "gaps": gaps,
      "bar": bar,
      "barStart": along.start,
      "barLength": along.end - along.start,
      "islandStart": islands.start,
      "islandEnd": islands.end,
      "start": side(sideNames[0], "start"),
      "end": side(sideNames[1], "end"),
      "detached": attach.detached,
      "pills": attach.pills,
      "frameLine": bar ? bar.frame + model.edges[bar.edgeName].menuZone : edge.frameLine,
      "reserved": edge.reserved + edge.menuZone,
      "menuZone": edge.menuZone,
      "ownBar": bar ?? model.barsById[edge.innerBarId] ?? null,
      "detachedGap": detachedGap,
      "across": gaps?.across ?? 0
    };
  }

  // The frame (sides()) of a request's box: `boxParamsOf`' `params` with
  // what `solve` decided at its ends. `input`: params, ends
  function surfaceFrameOf(input) {
    return root.sides(Object.assign({}, input.params, {
      "ends": input.ends
    }));
  }

  // Whether the scene's edge `edgeName` is bare: no border and no bar on it
  function _bareEdgeOf(model, env, edgeName) {
    return model.edges[edgeName].stack.length === 0 && !env.border;
  }

  // The ends as the box meets them: an end a pill bar's join filleted
  // (pillJoinFilleted) keeps that fillet only where the box joins (`joins`,
  // joinsOf); short of it, the radius, as where the join's wall isn't known.
  // Without a length, `ends` as they are. `input`: env, ends, joins, length
  function boxEndsOf(input) {
    const {
      env,
      ends,
      joins,
      length
    } = input;
    if (length === null)
      return ends;
    const reached = (end, joined) => joined || end.rules.fillet !== "pillJoinFilleted" ? end : Object.assign({}, end, {
        "fillet": env.radius
      });
    return {
      "start": reached(ends.start, joins.startJoined),
      "end": reached(ends.end, joins.endJoined)
    };
  }

  // The ends with each pill-bar end the box joins decided at the box's far
  // wall (`box.far`, less half a stroke), as _pillJoinFilletAt decides it:
  // the radius it curves with, shrunk to a short pill, or 0 where no pill
  // carries the join past the wall. Every other end, and every end without a
  // box, as it is. `input`: request, model, env, ends, box
  function boxPillEndsOf(input) {
    const {
      request,
      model,
      env,
      ends,
      box
    } = input;
    if (!box)
      return ends;
    const reach = box.far - env.strokeWidth / 2;
    const atBox = (end, joined) => {
      if (!joined || end.outcome !== "join" || end.rules.fillet !== "pillJoinFilleted")
        return end;
      const decided = root._pillJoinFilletAt({
        "request": request,
        "env": env
      }, model.barsById[end.sinkId], reach);
      return Object.assign({}, end, {
        "fillet": decided.fillet,
        "rules": Object.assign({}, end.rules, {
          "fillet": decided.rule
        })
      });
    };
    return {
      "start": atBox(ends.start, box.startJoined),
      "end": atBox(ends.end, box.endJoined)
    };
  }

  // The box of a request with content at rest, `layout`'s answer in screen
  // px for a box of `length` along its edge (`request.anchor` the point of
  // it at `at`) in its `frame` (surfaceFrameOf), over `params`
  // (boxParamsOf), joining the ends its content does (`joins`). Null without
  // a length. `input`: request, frame, params, joins, length
  function surfaceBoxOf(input) {
    const {
      request,
      frame,
      params,
      joins,
      length
    } = input;
    if (length === null)
      return null;
    const aligned = root.alignedAt(request, length);
    return root.layout(frame, Object.assign({}, params, {
      "aligned": aligned,
      "centre": root.restCenterOf(request, aligned + length / 2),
      "length": length
    }, joins));
  }

  /**
   * The box placed in its frame (`f`, sides()) and all that follows from
   * where it lands. `p`, as sides()'s (less its `ends`), and:
   *   detached (`solve`'s attach.detached),
   *   pills (the followed bar's pills or islands, along the edge), centre,
   *     aligned, length (the content's), startJoined, endJoined (joinsOf)
   *   frameLine (across: the inner side of the followed bar, wherever it
   *     lies among bars stacked on the edge, else of what's on its own
   *     edge), reserved (where windows start across it), detachedGap
   *     (for the followed bar), ownBar (the
   *     followed bar, else the innermost on its edge, for the shadow), across (held: the gap from the frame
   *     line across the edge), menuZone (what integrated edge
   *     menus reserve on its edge); over a fullscreen window (`bare`),
   *     which covers the bars and the border, the host passes its frame and
   *     reservations as 0
   * Returns EdgeAttach.place's result and: merged, onPill, detached,
   *   straight, backfill, attachClearance, attachFill, attachAt (across, from the
   *   screen edge), attachBase (where it goes by default: on the stroke of
   *   what reserves the edge), attachFromBar (the same from the followed
   *   bar's outer edge), barOuter, ownSink, shadow, stretchFrom, stretchTo
   *   (where a joined submenu's reach along its pill stays),
   *   slidesFromEdge, frameLine (the one it used: where a detached box sliding
   *   in stops drawing itself and the backing window takes over, overBars)
   */
  function layout(f, p) {
    const bar = p.bar ?? null;
    const island = !!bar?.island;
    const place = EdgeAttach.place(root._placeInputOf(f, p));
    const merged = place.mode === "merged";
    // Grown from the followed bar's outer edge: a pill bar showing no
    // pills (merged), or between pills or islands clear of them
    const fromOuter = merged || place.mode === "between";
    const onPill = place.mode === "pill" || place.mode === "island";
    const detached = p.detached;
    const barOuter = bar ? p.frameLine - bar.depth : 0;
    const attach = root._attachFor(place.mode, bar, p);
    const attachFromBar = attach.attachFromBar;
    // Held, a connector gap short of where the box goes; following a bar,
    // as that meets it; else on the stroke of what reserves the edge
    const attachBase = root.attachBaseOf(p);
    const attachAt = p.held ? p.frameLine + (p.across ?? 0) - p.gap / 2 : bar ? barOuter + attachFromBar : attachBase;
    // The stroke it stands on along its own edge: the border's, or with
    // the border off a solid bar's own (not a pill's or island's: the bar
    // opens that itself; nor a bare edge's; nor the border's where it
    // isn't on the followed bar, stacked inside another or, solid, outside
    // the one the border's strip lies over: BarStacks' offBorder)
    let ownSink;
    if (detached || onPill || (bar && !bar.solid && !fromOuter) || p.bareEdge)
      ownSink = null;
    else if (p.border && bar?.offBorder)
      ownSink = null;
    else if (fromOuter)
      ownSink = p.border ? "border" : null;
    else
      ownSink = p.border ? "border" : "solid";
    const ownBar = p.ownBar ?? null;
    // How deep the plain fill it joins runs, from the screen edge to its
    // attach edge: the border's margin, or a floating or pill bar's empty
    // depth it grows over (merged, between). A host takes it off its
    // padding on the attach side (never the stroke), so its content is as
    // far from the screen edge as from its other sides, where the padding
    // alone used to sit on top of the margin. None where it stands on
    // something with content of its own (a pill or island, a solid bar,
    // an integrated menu), nor held or detached (a box of its own)
    const plainJoin = !p.held && !detached && !onPill && (bar ? fromOuter : !ownBar) && !((p.menuZone ?? 0) > 0);
    return Object.assign({}, place, {
      "merged": merged,
      "onPill": onPill,
      "detached": detached,
      "straight": fromOuter ? !p.border : place.mode === "plain" && p.bareEdge,
      "backfill": !detached && onPill ? 1 : 0,
      "attachClearance": attach.attachClearance,
      "attachFill": plainJoin ? Math.max(0, attachAt) : 0,
      "attachAt": attachAt,
      "attachBase": attachBase,
      "attachFromBar": attachFromBar,
      "barOuter": barOuter,
      "ownSink": ownSink,
      "shadow": root.shadow({
        "detached": detached,
        "bar": ownBar,
        "onBar": onPill || fromOuter || (ownBar?.innerStroke ?? false)
      }),
      // A joined submenu's reach along the pill it stands on stays between
      // the strokes at the edge's ends
      "stretchFrom": f.strokeFrom,
      "stretchTo": f.strokeTo,
      // A detached box slides in from off the screen, over the bars and
      // border
      "slidesFromEdge": detached,
      "frameLine": p.frameLine ?? 0
    });
  }

  /**
   * How far back from its attach edge a detached box's window edge lies:
   * on the screen edge (attachAt is measured from it), so the box slides in
   * from off the screen, over the bars and border, and rests where it
   * attaches. 0 for an attached box, or one its host doesn't slide in
   * (`request.slides` false: it fades in where it sits, or keeps the window
   * it opened with while open).
   */
  function slideDistanceOf(layout, request) {
    return layout.detached && request?.slides !== false ? layout.attachAt : 0;
  }

  /**
   * The hosts' entry to SurfaceRects.overBarsSplitOf: where a box sliding
   * in from screen edge `edge` draws itself and where the backing window
   * does (`{ over, past, rule }`, or null). `p`:
   *   edge (ScreenEdge), frameLine (the inner side of what's on it, px from
   *   the screen edge), width, height (the screen), detached, bare (over a
   *   fullscreen window), footprint (its resting box, rects on the screen),
   *   id (its own entry's, skipped), screen (its screen's name), entries
   *   (PopoutManager.entries)
   * Only the docks shown on this screen count (not itself, not one giving
   * way).
   */
  function overBars(p) {
    return SurfaceRects.overBarsSplitOf({
      "result": {
        "slideEdge": {
          "edgeName": ScreenEdge.name(p.edge)
        },
        "footprint": p.footprint ?? [],
        "attach": {
          "detached": p.detached
        },
        "rules": {
          "ends": p.bare ? "edgesBareOverFullscreen" : null
        },
        "frameLine": p.frameLine,
        "screen": {
          "name": p.screen,
          "width": p.width,
          "height": p.height
        }
      },
      "docks": PopoutGeometry.dockFootprintsOf(p.entries, p.screen, p.id)
    });
  }

  /**
   * How a submenu joined at its parent's bar side meets the stroke there
   * at its outer wall: with its fillet (and the corner past it) curving
   * into the stroke, or running straight up into it, squared. Decided from
   * where things rest, never as drawn. `p`:
   *   wall (the submenu's outer wall, at rest), before (it opens toward
   *   the edge's start), radius, stroke, merge (mergeGap)
   *   own: the parent's pill or island as its box stretches it ({ index,
   *     start, end, startSquare, endSquare, startJoined, endJoined }), or null
   *     off a pill (the border's or a solid bar's stroke)
   *   pills: every pill or island at rest ({ start, length }, indexed as
   *     the bar's), stretchFrom, stretchTo (where a stretch may reach)
   *   strokeFrom, strokeTo (off a pill: how far the stroke runs)
   * Returns { fillet, stretch (the parent's pill stretched for it, or
   * null), at (where along the edge that stretch reaches for it) }.
   * Where a pill shows past the wall and starts within the fillet, its
   * corner and `merge` of it (its own, or a neighbour), it's carried on
   * past the fillet and its corner, by the rule a pill bar's joined end
   * follows (EdgeAttach.pillJoinFilleted): a wall running straight into a
   * pill that carries on past it met it at a bare right angle. Otherwise
   * the pill runs to the wall and squares.
   */
  function submenuJoin(p) {
    const before = !!p.before, wall = p.wall, need = p.radius * 2;
    const sign = before ? -1 : 1;
    const own = p.own ?? null;
    if (!own)
      return {
        "fillet": before ? wall - need >= p.strokeFrom : wall + need <= p.strokeTo,
        "stretch": null,
        "at": null
      };
    // Its own as the box stretches it, beside the others at rest
    const pills = (p.pills ?? []).filter((q, i) => i !== own.index).concat([
      {
        "start": own.start,
        "length": own.end - own.start
      }
    ]);
    const carried = EdgeAttach.pillJoinFilleted(pills, wall, !before, p.radius, p.merge ?? 0, p.stroke);
    const grown = wall + sign * need;
    const limit = before ? p.stretchFrom : p.stretchTo;
    const fillet = carried && sign * (limit - grown) >= 0;
    const at = fillet ? grown : before ? Math.max(wall, limit) : Math.min(wall, limit);
    const start = before ? Math.min(own.start, at) : own.start;
    const end = before ? own.end : Math.max(own.end, at);
    return {
      "fillet": fillet,
      "at": at,
      "stretch": {
        "index": own.index,
        "start": start,
        "end": end,
        "startSquare": (before && !fillet && at < own.start) || !!own.startSquare,
        "endSquare": (!before && !fillet && at > own.end) || !!own.endSquare,
        "startJoined": !!own.startJoined,
        "endJoined": !!own.endJoined
      }
    };
  }

  /**
   * A submenu placed along its parent's side (y in the parent's window), as
   * a bar popout is along a pill: the parent's box at rest is its pill, and
   * the content stays level with the hovered item, moved only to stay
   * within reach or nudged up to an end rather than leave an empty sliver
   * (EdgeAttach.place's `nudge`). `p`:
   *   attach ({ start, length }: the parent's side at rest), wanted (where
   *     the box would start, level with its item), length (the box's)
   *   joinTop, joinBottom (an end joins the stroke the parent grows from,
   *     at `joinLine`), freeTop, freeBottom (an end of the side with no
   *     corner, which a side short of room for its fillet runs flush to),
   *     growsUp (longer than the side, it hangs past its top instead)
   *   screenFrom, screenTo (the screen's room inside what's reserved)
   *   gap, stroke, radius
   * Any other end (a joined parent's) keeps a fillet and the parent's
   * corner clear of it. Returns EdgeAttach.place's result.
   */
  function submenuPlace(p) {
    const need = ChromeEngine.filletMargin({
      "strokeWidth": p.stroke,
      "radius": p.radius
    }).margin + p.radius;
    const top = p.joinTop ? p.joinLine : p.attach.start + (p.freeTop ? 0 : need);
    const bottom = p.joinBottom ? p.joinLine : p.attach.start + p.attach.length - (p.freeBottom ? 0 : need);
    let aligned = p.wanted;
    if (!p.joinBottom)
      aligned = Math.min(aligned, p.screenTo - p.length);
    if (!p.joinTop)
      aligned = Math.max(aligned, p.screenFrom);
    return EdgeAttach.place({
      "pills": [
        {
          "start": p.attach.start,
          "length": p.attach.length,
          "startJoined": !!p.joinTop,
          "endJoined": !!p.joinBottom
        }
      ],
      "pillBar": true,
      "island": false,
      "merge": 0,
      "centre": aligned + p.length / 2,
      "aligned": aligned,
      "length": p.length,
      "joinStart": p.growsUp ? Math.min(top, bottom - p.length) : top,
      "joinEnd": bottom,
      "nudge": true,
      "gap": p.gap,
      "stroke": p.stroke,
      "radius": p.radius
    });
  }
}
