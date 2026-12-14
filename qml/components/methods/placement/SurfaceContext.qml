pragma Singleton
import QtQuick

// What a surface growing out of a screen edge follows, and the frame it
// is placed in, for each kind of surface alike: bar popouts, edge popouts
// (OSDs, floating edge menus, the attached launcher) and docks.
// One answer per intersection, so if a corner fillets (or doesn't) for one
// of them it does for all (tests/tst_SurfaceContext.qml). Pure: callers pass
// the bars (BarEngine.model entries) and the shape metrics.
// A submenu's rules are SubmenuPlace's; it takes its parent's shadow and
// stretch bounds from here.
//
// EdgeAttach places the box along its edge; this decides what it's given:
// the bar it follows and whether it's detached (surfaceAttachOf), how it
// casts its shadow (shadow), the frame its ends and bar give it (sides) and
// how far it slides (slideDistanceOf). What its ends do, the walls and the
// room kept at each are SurfaceEnds'; its box over that frame is SurfaceBox's.
QtObject {
  id: root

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

  // Where the widget a surface opened from rests, from where `request.anchor.
  // gliding` (its bar's glides when the host took the anchor; absent keys at
  // rest) has it: `{ entries: [{ key, start }], restShift, rule }`, or null
  // when the request is detached, its bar is missing or has no rest pills, or
  // no rest section holds the anchor's point. `entries`: the glides it
  // follows (`section:<name>`, then `widget:<id>` where a widget holds the
  // point), `start` their rest starts (a widget's from its section's) in bar
  // px; `restShift`: how far, px along, its rest lies from where it was
  // taken. `input`: request, model
  function attachGlideOf(input) {
    const {
      request,
      model
    } = input;
    const bar = model.barsById[request.anchor?.barId];
    if (request.detached || !bar || bar.restPills.length === 0)
      return null;
    const taken = request.anchor.gliding ?? {};
    const point = root.restCenterOf(request, root._boxCenterOf(request)) - bar.restSpan.start;
    const at = (key, rest) => taken[key] ?? rest;
    const held = (span, from) => point >= from + span.start && point < from + span.start + span.length;
    const section = bar.restSections.find(rest => held(at("section:" + rest.name, rest), 0));
    if (!section)
      return null;
    const sectionStart = at("section:" + section.name, section).start;
    const widget = section.widgets.find(rest => held(at("widget:" + rest.id, rest), sectionStart));
    const entries = [
      {
        "key": "section:" + section.name,
        "start": section.start
      }
    ].concat(widget ? [
      {
        "key": "widget:" + widget.id,
        "start": widget.start
      }
    ] : []);
    return {
      "entries": entries,
      "restShift": entries.reduce((sum, entry) => sum + entry.start - (taken[entry.key]?.start ?? entry.start), 0),
      "rule": "anchorGlidesWithPill"
    };
  }

  // `request` with its anchor (`anchor.at`) and `rest` (`start`, `end`,
  // `centre`) moved to where its widget rests (`glide.restShift`), so every
  // stage reads the anchor at rest; as sent without a glide. `input`: request,
  // glide
  function requestAtRestOf(input) {
    const {
      request,
      glide
    } = input;
    if (!glide)
      return request;
    const by = glide.restShift;
    return Object.assign({}, request, {
      "anchor": Object.assign({}, request.anchor, {
        "at": request.anchor.at + by
      }),
      "rest": request.rest && Object.assign({}, request.rest, {
        "start": request.rest.start + by,
        "end": request.rest.end + by,
        "centre": request.rest.centre + by
      })
    });
  }

  // `glide` with `boxRestShift`, how far each part of the placed box (`value`
  // its content's, `start` and `end` its ends') rests from where it was when
  // the host took the anchor: `{ value, start, end, rules: { value, start,
  // end } }`, `glide.restShift` (`anchorGlidesWithPill`) where it lies at its
  // anchor, else 0 (`boxKeepsEnds`): a joined end, and every part where the
  // content is pushed back from a limit or the length cut to the room. Null
  // without a glide. `input`: glide, box, request, length
  function boxGlideOf(input) {
    const {
      glide,
      box,
      request,
      length
    } = input;
    if (!glide)
      return null;
    const whole = !!box && (box.contentStart !== Math.round(root.alignedAt(request, length)) || length < request.content.length);
    const kept = {
      "value": whole,
      "start": whole || !!box?.startJoined,
      "end": whole || !!box?.endJoined
    };
    const part = name => kept[name] ? 0 : glide.restShift;
    const rule = name => kept[name] ? "boxKeepsEnds" : "anchorGlidesWithPill";
    return Object.assign({}, glide, {
      "boxRestShift": {
        "value": part("value"),
        "start": part("start"),
        "end": part("end"),
        "rules": {
          "value": rule("value"),
          "start": rule("start"),
          "end": rule("end")
        }
      }
    });
  }

  // How a surface casts its shadow: { look ("style": BarStyle's, "bar":
  // its bar's) }. It takes it from what it grows out of, so joined shapes
  // cast one shadow (BlurBacking groups them by look) running unbroken
  // round them (a submenu takes its parent's):
  //   a detached box, BarStyle's
  //   out of a bar (its pills, islands, outer edge, or a solid bar's own
  //   stroke with the border off), the bar's
  //   out of the border's stroke or off a bare edge, BarStyle's
  // `input`: { detached, bar (enriched, or null), onBar (it grows out of the
  //   bar: onPill, merged, or bar.innerStroke) }
  function shadow(input) {
    return {
      "look": !input.detached && input.bar && input.onBar ? "bar" : "style"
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
  //   startJoinable/endJoinable), strokeInset (how far its window reaches onto the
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
   *   ends ({ start, end }: what `solve` decided, SurfaceEnds.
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
    const bySide = {
      "start": root._sideOf(input, "start"),
      "end": root._sideOf(input, "end")
    };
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

  // One side of `sides`' frame, `side` ("start" or "end"): { end (its
  // _sideEndOf, strokeInset widened), limit, stroke (the perpendicular
  // stroke's outer edge, or the island's reach), join (where a joined end
  // sits), wall (where a wall stops, or undefined) }. `input` as sides'
  function _sideOf(input, side) {
    const bar = input.bar ?? null;
    const island = !!bar?.island;
    const fm = SurfaceEnds.ownFilletMargin(input.bareEdge, input.stroke, input.radius);
    const room = SurfaceEnds.endRoom(input.bareEdge, input.border, input.stroke, input.radius);
    // Along the edge from its start: a side's distance from its own edge
    const at = d => side === "start" ? d : input.span - d;
    const sign = side === "start" ? 1 : -1;
    const islandAt = side === "start" ? input.islandStart : input.islandEnd;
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
      limit = at(Math.max(q.reserved, q.frame + (input.gaps?.[side] ?? 0)));
    else if (input.detached)
      limit = at(SurfaceEnds.wallLine(q.frame, q.reserved, q.gapsOut));
    else if (e.wall) {
      sideFm = SurfaceEnds.ownFilletMargin(input.bareEdge, input.stroke, e.fillet);
      wall = at(e.line - sideFm);
      limit = at(e.line);
    } else if (island)
      limit = islandAt + sign * fm;
    else
      limit = at(q.frame) + sign * room;
    const strokeGap = e.kind === "bare" ? 0 : input.stroke;
    const stroke = island ? islandAt : at(q.frame - strokeGap);
    const barAt = side === "start" ? input.barStart : input.barStart + input.barLength;
    const unjoined = bar ? barAt : at(q.frame);
    // Its window reaches back past where windows start as far as its
    // surface may: a joined end onto the stroke it sits on, an unjoined
    // one to where its fillet starts (a wall's past the windows' line,
    // over what's reserved there), or that part of it is clipped
    const from = input.held || input.detached ? limit : limit - sign * sideFm;
    const reach = Math.ceil(sign * (at(q.reserved) - from));
    return {
      "end": Object.assign({}, e, {
        "strokeInset": Math.max(e.strokeInset, reach)
      }),
      "limit": limit,
      "stroke": stroke,
      "join": e.joins ? stroke : unjoined,
      "wall": wall
    };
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
}
