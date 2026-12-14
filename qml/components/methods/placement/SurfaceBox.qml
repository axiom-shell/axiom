pragma Singleton
import QtQuick
import qs.components.methods

// A surface's box at rest on its edge, for each kind of surface alike: the
// params and frame it is placed in (boxParamsOf, surfaceFrameOf), the ends
// as the box meets them (boxEndsOf, boxPillEndsOf), which ends it joins
// (joinsOf), and where it lands (surfaceBoxOf, layout), over EdgeAttach.place
// and SurfaceContext.sides. Pure: callers pass the scene, the request and
// the shape metrics.
QtObject {
  id: root

  // Which ends a box resting over `span` ({ start, end }) joins, given its
  // frame (EdgeAttach.joins)
  function joinsOf(frame, span, gap) {
    return EdgeAttach.joins({
      "start": span.start,
      "length": span.end - span.start,
      "startLimit": frame.startLimit,
      "endLimit": frame.endLimit,
      "gap": gap,
      "startJoinable": frame.startEnd.joins,
      "endJoinable": frame.endEnd.joins
    });
  }

  /**
   * How deep a box grown in `mode` (EdgeAttach.place's) attaches, from the
   * followed bar's `bar` outer edge, across it. `params`: stroke, detachedGap.
   * Returns { attachFromBar: where the attach edge goes (the border's
   * stroke, past the frame a pill bar on the border reaches back over: its
   * stripCover, for a box grown from the outer edge; a pill's or island's
   * far stroke; a solid bar's own inner stroke; or a transparent bar's
   * inner edge, moved so its box is in line with the windows, the
   * detachedGap, as SurfaceRest.detachedGap decides it), attachClearance: the
   * extra depth a merged box's content keeps clear of where the pills would be
   * by }
   */
  function _attachFor(mode, bar, params) {
    if (!bar)
      return {
        "attachFromBar": 0,
        "attachClearance": 0
      };
    const barDepth = bar.island ? bar.depth : bar.pillDepth;
    const pillFoot = bar.pills || bar.island ? barDepth - params.stroke : 0;
    const stripCover = bar.stripCover ?? 0;
    const merged = mode === "merged";
    const fromOuter = merged || mode === "between";
    const onPill = mode === "pill" || mode === "island";
    const innerStroke = bar.innerStroke ? params.stroke : 0;
    const innerEdge = bar.depth - innerStroke + (params.detachedGap ?? 0);
    const fromBar = onPill ? pillFoot : innerEdge;
    return {
      "attachFromBar": fromOuter ? stripCover : fromBar,
      "attachClearance": merged ? pillFoot - stripCover : 0
    };
  }

  /**
   * The deepest a box centred at `params.centre` may attach, from the followed
   * bar's outer edge, whatever its length: the most of `_attachFor`'s
   * attachFromBar + attachClearance over the modes it may land in
   * (EdgeAttach.modesAt), which a box between pills flips between as its
   * length crosses the clear-of threshold. For what must be fitted
   * without the box's length (a popout's room). `between` is always on, as `layout` passes it to
   * EdgeAttach.place. `params`: layout's pills, centre, detachedGap, stroke, bar.
   */
  function contentFrom(params) {
    const bar = params.bar ?? null;
    const modes = EdgeAttach.modesAt({
      "pills": params.pills ?? [],
      "pillBar": !!bar?.pills,
      "island": !!bar?.island,
      "centre": params.centre,
      "between": true
    });
    return Math.max(...modes.map(m => {
      const a = root._attachFor(m, bar, params);
      return a.attachFromBar + a.attachClearance;
    }));
  }

  // What EdgeAttach.place takes to place the box in its frame (`frame`,
  // sides()), `layout`'s and `surfaceBoxOf`'s alike. `params`: bar, pills,
  // centre, aligned, length, startJoined, endJoined, bareEdge, border, gap,
  // stroke, radius, as layout()'s
  function _placeInputOf(frame, params) {
    const bar = params.bar ?? null;
    return {
      "pills": params.pills ?? [],
      "pillBar": !!bar?.pills,
      "island": !!bar?.island,
      "merge": bar?.mergeGap ?? 0,
      "centre": params.centre,
      "aligned": params.aligned,
      "length": params.length,
      "startJoined": params.startJoined,
      "endJoined": params.endJoined,
      "joinStart": frame.joinStart,
      "joinEnd": frame.joinEnd,
      "startLimit": frame.startLimit,
      "endLimit": frame.endLimit,
      "wallStart": frame.wallStart,
      "wallEnd": frame.wallEnd,
      "startFillet": frame.startEnd.fillet,
      "endFillet": frame.endEnd.fillet,
      "islandStart": frame.islandStart,
      "islandEnd": frame.islandEnd,
      "straight": params.bareEdge,
      "straightMerged": !params.border,
      "between": true,
      "pillGrows": true,
      "pillJoins": true,
      "startJoinable": frame.startEnd.joins,
      "endJoinable": frame.endEnd.joins,
      "pillFrom": frame.pillFrom,
      "pillTo": frame.pillTo,
      "gap": params.gap,
      "stroke": params.stroke,
      "radius": params.radius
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
      const docks = SurfaceEnds.ownZoneExcluded(perp, request.id);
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
      "bareEdge": SurfaceEnds.bareEdgeOf(model, env, request.edgeName),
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
    return SurfaceContext.sides(Object.assign({}, input.params, {
      "ends": input.ends
    }));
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
  // wall (`box.far`, less half a stroke), as SurfaceEnds.pillJoinFilletAt decides it:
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
      const decided = SurfaceEnds.pillJoinFilletAt({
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
    const aligned = SurfaceContext.alignedAt(request, length);
    return root.layout(frame, Object.assign({}, params, {
      "aligned": aligned,
      "centre": SurfaceContext.restCenterOf(request, aligned + length / 2),
      "length": length
    }, joins));
  }

  // The stroke a box stands on along its own edge: the border's, or with
  // the border off a solid bar's own (not a pill's or island's: the bar
  // opens that itself; nor a bare edge's; nor the border's where it
  // isn't on the followed bar, stacked inside another or, solid, outside
  // the one the border's strip lies over: BarStacks' offBorder). `fromOuter`
  // and `onPill` as layout()'s. "border", "solid" or null for none
  function _ownSinkOf(params, fromOuter, onPill) {
    const bar = params.bar ?? null;
    if (params.detached || onPill || (bar && !bar.solid && !fromOuter) || params.bareEdge)
      return null;
    if (params.border && bar?.offBorder)
      return null;
    if (fromOuter)
      return params.border ? "border" : null;
    return params.border ? "border" : "solid";
  }

  /**
   * The box placed in its frame (`frame`, sides()) and all that follows from
   * where it lands. `params`, as sides()'s (less its `ends`), and:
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
  function layout(frame, params) {
    const bar = params.bar ?? null;
    const place = EdgeAttach.place(root._placeInputOf(frame, params));
    const merged = place.mode === "merged";
    // Grown from the followed bar's outer edge: a pill bar showing no
    // pills (merged), or between pills or islands clear of them
    const fromOuter = merged || place.mode === "between";
    const onPill = place.mode === "pill" || place.mode === "island";
    const detached = params.detached;
    const barOuter = bar ? params.frameLine - bar.depth : 0;
    const attach = root._attachFor(place.mode, bar, params);
    const attachFromBar = attach.attachFromBar;
    // Held, a connector gap short of where the box goes; following a bar,
    // as that meets it; else on the stroke of what reserves the edge
    const attachBase = SurfaceEnds.attachBaseOf(params);
    const heldAt = params.frameLine + (params.across ?? 0) - params.gap / 2;
    const followedAt = bar ? barOuter + attachFromBar : attachBase;
    const attachAt = params.held ? heldAt : followedAt;
    const ownSink = root._ownSinkOf(params, fromOuter, onPill);
    const ownBar = params.ownBar ?? null;
    // How deep the plain fill it joins runs, from the screen edge to its
    // attach edge: the border's margin, or a floating or pill bar's empty
    // depth it grows over (merged, between). A host takes it off its
    // padding on the attach side (never the stroke), so its content is as
    // far from the screen edge as from its other sides, where the padding
    // alone used to sit on top of the margin. None where it stands on
    // something with content of its own (a pill or island, a solid bar,
    // an integrated menu), nor held or detached (a box of its own)
    const plainJoin = !params.held && !detached && !onPill && (bar ? fromOuter : !ownBar) && !((params.menuZone ?? 0) > 0);
    const record = {
      "merged": merged,
      "onPill": onPill,
      "detached": detached,
      "straight": fromOuter ? !params.border : place.mode === "plain" && params.bareEdge,
      "backfill": !detached && onPill ? 1 : 0,
      "attachClearance": attach.attachClearance,
      "attachFill": plainJoin ? Math.max(0, attachAt) : 0,
      "attachAt": attachAt,
      "attachBase": attachBase,
      "attachFromBar": attachFromBar,
      "barOuter": barOuter,
      "ownSink": ownSink,
      "shadow": SurfaceContext.shadow({
        "detached": detached,
        "bar": ownBar,
        "onBar": onPill || fromOuter || (ownBar?.innerStroke ?? false)
      }),
      // A joined submenu's reach along the pill it stands on stays between
      // the strokes at the edge's ends
      "stretchFrom": frame.strokeFrom,
      "stretchTo": frame.strokeTo,
      // A detached box slides in from off the screen, over the bars and
      // border
      "slidesFromEdge": detached,
      "frameLine": params.frameLine ?? 0
    };
    return Object.assign({}, place, record);
  }
}
