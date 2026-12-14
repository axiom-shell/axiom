pragma Singleton
import QtQuick
import qs.components.methods
import qs.components.methods.chrome

// What each end of a surface does against what it meets, and the rules that
// decide it, for each kind of surface alike: a joined end (a pill shorter
// than its fillet shrinks it, pillFitRadii), a wall at the
// windows' line with its fillet shrunk to the room there (wallFillet), a
// flush or free end, the room an end keeps (endRoom, ownFilletMargin) and
// where the box goes by default across its edge (attachBaseOf). Pure:
// callers pass the scene's model and the shape metrics. SurfaceContext.sides
// reads the rooms; SurfaceBox the pill join (pillJoinFilletAt) and the bare
// edge (bareEdgeOf).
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
  function pillJoinFilletAt(input, bar, reach) {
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
    const carries = pill => EdgeAttach.pillJoinFilleted({
        "pills": [pill],
        "wall": wall,
        "atStart": atStart,
        "radius": env.radius,
        "merge": bar.mergeGap ?? 0,
        "stroke": env.strokeWidth
      });
    const carrying = bar.restPills.map(pill => ({
          "start": pill.start - bar.restSpan.start,
          "length": pill.end - pill.start
        })).filter(carries);
    if (carrying.length === 0)
      return {
        "fillet": 0,
        "rule": "pillJoinFilleted"
      };
    return root.pillFitRadii(carrying[atStart ? 0 : carrying.length - 1], env.radius) ?? {
      "fillet": env.radius,
      "rule": "pillJoinFilleted"
    };
  }

  // The fillet of a join onto `pill` (`{ start, length }` as laid out) when
  // the pill is shorter than the fillet's curve and its own corner (twice
  // `radius`): the curve shrinks to half the pill's length, never below 0,
  // and the pill keeps its length. `{ fillet, rule }`, or null for a pill
  // that fits the radius whole
  function pillFitRadii(pill, radius) {
    if (pill.length >= radius * 2)
      return null;
    return {
      "fillet": Math.max(0, Math.floor(pill.length / 2)),
      "rule": "pillFitRadii"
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
      "ownBare": root.bareEdgeOf(model, env, request.edgeName),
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
      "bareEdge": root.bareEdgeOf(model, env, request.edgeName),
      "stroke": env.strokeWidth
    }) + request.content.depth - env.strokeWidth / 2 : null;
    const pillJoin = met.cell.then === "pillJoinFilleted" ? root.pillJoinFilletAt(input, model.barsById[met.band.owner], reach) : null;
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

  // Whether the scene's edge `edgeName` is bare: no border and no bar on it
  function bareEdgeOf(model, env, edgeName) {
    return model.edges[edgeName].stack.length === 0 && !env.border;
  }
}
