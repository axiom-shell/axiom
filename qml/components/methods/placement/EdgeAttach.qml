pragma Singleton
import QtQuick
import qs.components.methods
import qs.components.methods.chrome

// Where a box that grows out of a screen edge goes along it: bar popouts,
// edge popouts (the launcher, OSDs, floating edge menus) and anything else
// drawn with AttachedSurface. One set of rules, so they all meet the frame,
// a bar's pills and a floating bar's islands the same way.
//
// Everything is along the edge in one coordinate system of the caller's
// (a bar window's, an edge popout's), and lengths are in px. No files,
// services or config: the caller passes the shape metrics.
//
// The content always sits where it wants (the caller's `aligned` start),
// moved only to stay within reach: the box grows around it to meet what
// it attaches to, rather than the content moving to make the box fit.
// Out of a pill or island, a box whose side ends just short of the pill's
// end (too close for a fillet) would grow flush to it, empty. With
// `pillGrows` (bar popouts, edge popouts, docks) the pill grows instead,
// past its end far enough to carry the fillet, and the box keeps to its
// content. Where a pill can't grow (submenus, whose "pill" is their
// parent's box) `nudge` moves the content the least way that leaves no
// empty growth: up to that end, or back far enough for the fillet. Either
// is less than a fillet's room, so it stays over its anchor.
//
// - A box whose fillet would come within a connector gap of a
//   perpendicular edge it can join (the border, a solid bar) joins it
//   instead (`joins`): the box reaches to that stroke, flush on it.
// - On a pill bar or a floating bar it grows out of the pill (or island)
//   under its centre, else the nearest one. A side whose fillet lands on
//   it (or on neighbours a stretch comes within `merge` of) keeps it; any
//   other reaches to its end and runs flush into it, the pill stretched to
//   the box where the box goes past it. Where that end is a pill joining
//   the perpendicular edge, the box joins that edge too. A pill bar
//   showing no pills has nothing to grow out of: the box grows from its
//   outer edge (`merged`). With `between`, a box centred between pills (or
//   islands) that keeps clear of them grows from the bar's outer edge too,
//   over the bar (`between`), rather than out of the nearest.
// - At an end with nothing to join (another bar on the perpendicular
//   edge, an integrated menu's strip) the caller may set a wall: where
//   the surface stops, its fillet included, and it never joins that
//   edge. SurfaceContext.sides puts it a fillet short of where windows
//   start, so the box stands on the windows line, its fillet past it,
//   shrunk to the room left before the frame's corner
//   (SurfaceEnds.wallFillet).
// - With no radius a fillet and corner take no room, so a side reaching
//   the pill's end exactly runs flush into it, whether or not the pill can
//   grow, its wall continuing the pill's edge. Standing on the pill's
//   corner instead, its backfill cut the end of that edge's stroke away: a
//   notch where a submenu met its parent's square corner.
QtObject {
  id: root

  // Each end's fillet margin, from the end's own fillet radius
  // (`startFillet`/`endFillet`, else `radius`)
  function _filletMargins(s) {
    return {
      "start": ChromeEngine.filletMargin({
        "strokeWidth": s.stroke,
        "radius": s.startFillet ?? s.radius
      }).margin,
      "end": ChromeEngine.filletMargin({
        "strokeWidth": s.stroke,
        "radius": s.endFillet ?? s.radius
      }).margin
    };
  }

  // Whether a box wanting `start` to `start + length` joins the
  // perpendicular edges: when it would be pushed back from one, or leave
  // less than a connector gap between its fillet and it. `startLimit`/`endLimit` are the
  // nearest and furthest its box may reach unjoined (its fillets' room
  // included); `length` Infinity (content that fills any room) joins both.
  function joins(input) {
    const endless = !isFinite(input.length);
    return {
      "startJoined": !!input.startJoinable && (endless || input.start < input.startLimit + input.gap),
      "endJoined": !!input.endJoinable && (endless || input.start + input.length > input.endLimit - input.gap)
    };
  }

  // Which way a bar popout grows while it's open, so its controls (kept on
  // the side it grows from) never move: away from the bar on a horizontal
  // one (`up` from a bottom bar), and along a vertical one `down` from
  // where it opened centred on its anchor, or `up` from its end when its
  // most length wouldn't fit below (a widget low on the bar). With room
  // neither way, the way with more. `input`: request (edgeName, growth `{
  // anchorStart, anchorLength, openLength (the box's length as it opened),
  // maxLength (the most it may grow to) }`, screen px), frame (startLimit,
  // endLimit: where an unjoined box keeps within). Returns { direction:
  // "down" | "up", pinned: along a vertical bar, where the box's start (down)
  // or end (up) stays, NaN on a horizontal one, whose box stays centred, rule }
  function growthPinnedAtOpen(input) {
    const growth = input.request.growth, edgeName = input.request.edgeName;
    const startLimit = input.frame.startLimit, endLimit = input.frame.endLimit;
    if (edgeName === "top" || edgeName === "bottom")
      return {
        "direction": edgeName === "bottom" ? "up" : "down",
        "pinned": NaN,
        "rule": "growthPinnedAtOpen"
      };
    const start = Math.max(startLimit, Math.min(growth.anchorStart + (growth.anchorLength - growth.openLength) / 2, endLimit - growth.openLength));
    const end = start + growth.openLength;
    const length = Math.max(growth.maxLength, growth.openLength);
    const down = start + length <= endLimit || (end - length < startLimit && endLimit - start >= end - startLimit);
    return {
      "direction": down ? "down" : "up",
      "pinned": down ? start : end,
      "rule": "growthPinnedAtOpen"
    };
  }

  // The pill (or island) a box centred at `at` belongs to, with its
  // index: the one under the centre, or for an island the nearest
  function pillAt(pills, at, island) {
    let best = -1, bestDistance = Infinity;
    pills.forEach((p, i) => {
      const distance = Math.max(0, p.start - at, at - (p.start + p.length));
      if (distance < bestDistance) {
        best = i;
        bestDistance = distance;
      }
    });
    if (best < 0 || (bestDistance > 0 && !island))
      return null;
    return Object.assign({
      "index": best
    }, pills[best]);
  }

  // The box's place along the edge. `input`:
  //   pills [{ start, length, startJoined, endJoined }], pillBar (on a pill
  //     bar, even with none showing; else whether there are pills), island
  //     (they're a floating bar's islands), merge (mergeGap), centre
  //     (picks the pill)
  //   aligned (where the content's box would start), length (its length)
  //   startJoined, endJoined (from `joins`), joinStart, joinEnd (where joined
  //     ends sit: the perpendicular strokes' outer edges)
  //   startLimit, endLimit (the range an unjoined box keeps within, fillets'
  //     room in)
  //   islandStart, islandEnd (where islands may reach)
  //   straight (a plain box's attach edge is a bare screen edge),
  //   straightMerged (likewise for one grown from a pill bar's outer edge)
  //   pillJoins (on a pill bar, a box joining a perpendicular edge joins
  //     it from any pill, which stretches on to that edge, from `pillFrom`
  //     or to `pillTo`, where the bar's ends are, and joins it too; and
  //     startJoinable/endJoinable, whether that end can join at all: a
  //     side whose pill runs on past `startLimit`/`endLimit` joins it there)
  //   between (centred between pills or islands, a box that keeps more
  //     than `merge` and two fillets' room from each grows from the bar's
  //     outer edge over the bar rather than out of the nearest)
  //   pillGrows (a pill or island grows past its end to carry a fillet
  //     its side lands just short of, rather than the box growing empty to
  //     that end; see above)
  //   nudge (without pillGrows: out of a pill or island, the content may
  //     move a little rather than the box growing empty to the pill's end:
  //     the content moves whichever way is shorter, up to that end or
  //     back far enough for the fillet, growing nothing; either is less
  //     than a fillet's room)
  //   gap (connector gap), stroke, radius
  //   startFillet, endFillet (optional: each end's fillet radius, a wall
  //     end's shrunk to the room there, SurfaceEnds.wallFillet; else
  //     radius)
  //   wallStart, wallEnd (optional: at an end with nothing to join, where
  //     the surface stops, its fillet included; replaces startLimit/endLimit there, and
  //     out of a pill or island also keeps that end's fillet and the pill's
  //     corner inside what it may reach, joinStart/joinEnd or
  //     islandStart/islandEnd)
  // Returns { mode: "plain" | "pill" | "island" | "merged" | "between",
  //   pill, start, end (the box), grow (the box past `length`),
  //   contentStart (where the content's `length` starts) and
  //   contentOffset (from the box's start), startJoined, endJoined,
  //   startFlush, endFlush, startMargin, endMargin (the surface's fillet
  //   room), surfaceStart, surfaceLength,
  //   stretch ({ index, start, end, startNeeded, endNeeded (the box's own
  //   ends, start and end their union with the pill), startSquare, endSquare,
  //   startJoined, endJoined } or null) }
  function place(input) {
    const pills = input.pills ?? [];
    const modes = root.modesAt(input);
    if (modes[0] === "merged" || modes[0] === "plain")
      return root._offPills(input, modes[0], modes[0] === "merged" ? !!input.straightMerged : !!input.straight);
    if (modes[0] === "between") {
      const free = root._offPills(input, "between", !!input.straightMerged);
      if (root._clearOf(pills, free, ChromeEngine.filletMargin({
        "strokeWidth": input.stroke,
        "radius": input.radius
      }).margin * 2, input.merge ?? 0))
        return free;
    }
    return root._onPill(input, pills, root.pillAt(pills, input.centre, true), !input.island);
  }

  // The modes `place` may pick for a box centred at `input.centre`, whatever
  // its length (`input`: place's pills, pillBar, island, centre, between): the
  // one it takes when the box keeps clear of the pills where it is
  // centred between them comes first. Which of the rest it takes depends
  // on the box's length, so a caller that must not depend on that (the
  // room a popout is fitted in) reads them all
  function modesAt(input) {
    const pills = input.pills ?? [];
    // A pill bar showing no pills still grows from its outer edge
    const pillBar = !input.island && (input.pillBar ?? pills.length > 0);
    const pill = pills.length > 0 && (input.island || pillBar) ? root.pillAt(pills, input.centre, true) : null;
    if (pill === null)
      return [pillBar ? "merged" : "plain"];
    const onPill = input.island ? "island" : "pill";
    return input.between && root.pillAt(pills, input.centre, false) === null ? ["between", onPill] : [onPill];
  }

  // A box grown from the edge itself (or a bar's outer edge) rather than
  // out of a pill or island: its content where it wants, kept within
  // reach, a fillet each side unless joined or `straight`
  function _offPills(s, mode, straight) {
    const fm = root._filletMargins(s);
    const length = s.length;
    // On whole pixels: a fillet ending mid-pixel leaves a pale pixel in
    // the stroke it joins
    // (at a wall, the fillet inside it too)
    const unjoinedLo = isFinite(s.wallStart ?? NaN) ? s.wallStart + fm.start : s.startLimit;
    const unjoinedHi = isFinite(s.wallEnd ?? NaN) ? s.wallEnd - fm.end : s.endLimit;
    const lo = s.startJoined ? s.joinStart : unjoinedLo;
    const hi = s.endJoined ? s.joinEnd : unjoinedHi;
    const content = Math.round(Math.max(lo, Math.min(s.aligned, hi - length)));
    const start = s.startJoined ? s.joinStart : content;
    const end = s.endJoined ? s.joinEnd : content + length;
    const startMargin = !s.startJoined && !straight ? fm.start : 0;
    const endMargin = !s.endJoined && !straight ? fm.end : 0;
    return {
      "mode": mode,
      "pill": null,
      "start": start,
      "end": end,
      "grow": end - start - length,
      "contentStart": content,
      "contentOffset": content - start,
      "startJoined": !!s.startJoined,
      "endJoined": !!s.endJoined,
      "startFlush": false,
      "endFlush": false,
      "startMargin": startMargin,
      "endMargin": endMargin,
      "surfaceStart": start - startMargin,
      "surfaceLength": startMargin + (end - start) + endMargin,
      "stretch": null
    };
  }

  // Whether box `b` keeps more than `merge`, and at least `room` (both
  // their fillets), from every pill: pills closer than `merge` draw as
  // one, and its fillet and a pill's would overlap closer than `room`
  function _clearOf(pills, b, room, merge) {
    return pills.every(p => {
      const gap = Math.max(p.start - b.end, b.start - (p.start + p.length));
      return gap > merge && gap >= room;
    });
  }

  /**
   * The stretch of a perpendicular edge's stroke that a surface joined to
   * it at an end covers, as the border takes it ({ edge, start, end }, px
   * along that edge): its fill runs along it from the surface's own edge
   * to its join's fillet. `input`: `edgeName` is the surface's edge ("top",
   * "bottom", "left" or "right"), `atStart` the end joined (top or left), `acrossAt` and
   * `depth` where the surface's item starts across its edge and how deep
   * it is (on screen), `cover` how far in from its attach side the join
   * covers (AttachedSurface.joinCover), `span` the screen's size across.
   * With `fillet` (AttachedSurface.joinFillet, > 0), also the radius it
   * curves into the stroke with at the far end of its cover (`endFillet`
   * from the near side, `startFillet` from the far one), which the border's
   * shadow follows round rather than leaving out the square it sits in.
   */
  function joinOpening(input) {
    const far = input.edgeName === "right" || input.edgeName === "bottom";
    const reach = far ? input.acrossAt + input.depth - input.cover : input.acrossAt + input.cover;
    const opening = {
      "edge": ScreenEdge.endEdges(input.edgeName)[input.atStart ? 0 : 1],
      "start": far ? reach : 0,
      "end": far ? input.span : reach
    };
    if ((input.fillet ?? 0) > 0)
      opening[far ? "startFillet" : "endFillet"] = Math.max(0, Math.min(input.fillet, opening.end - opening.start));
    return opening;
  }

  /**
   * Where a stroke hole lies along a stroke: the span the covering
   * surface runs over (`start`, `end`), run on a pixel past an end of the
   * stroked box (`boxStart`, `boxEnd`) it reaches, the anti-aliased
   * fringe ChromeEngine.strokeHoleAcross takes across: there the covering surface's
   * wall runs on from the box's own and draws that fringe itself. An end
   * with no wall (a joined end) passes -Infinity or Infinity. Returns
   * { start, end }.
   */
  function strokeHoleAlong(start, end, boxStart, boxEnd) {
    return {
      "start": start <= boxStart ? Math.min(start, boxStart - 1) : start,
      "end": end >= boxEnd ? Math.max(end, boxEnd + 1) : end
    };
  }

  /**
   * Whether a surface's end joined to a pill bar curves into its far
   * stroke with a fillet (`ends.<side>.fillet`) rather than running
   * straight into a stub squared at its wall. `input`: `pills` are that bar's own
   * pills as laid out ({ start, length }, before any surface stretches
   * them), `wall` where the surface's far wall meets it (the bar's
   * coordinates), `atStart` whether the surface is at the bar's start end,
   * `radius` the fillet's (and the pill's corner's), `merge` its
   * mergeGap, `stroke` its stroke width.
   *
   * Filleted where a pill shows past the wall at all (past its outer
   * edge, half a stroke out, where a straight join would square it) and
   * starts within the fillet, its own corner and `merge` of it: the join
   * stretches it out to carry both. A pill showing past the wall can't
   * square at it (a stretch only grows): squared where it is, it stood
   * out of the wall's line, and a straight join there met its side in a
   * bare T.
   */
  function pillJoinFilleted(input) {
    const need = input.radius * 2;
    const edge = input.stroke / 2 + 0.5;
    return (input.pills ?? []).some(p => input.atStart ? p.start + p.length > input.wall + edge && p.start <= input.wall + need + input.merge : p.start < input.wall - edge && p.start + p.length >= input.wall - need - input.merge);
  }

  // How far the pill (or island) `own` reaches toward `target` (before it
  // when `before`): its own end, or that of the neighbours a stretch to
  // there would come within `merge` of, which then draw as one with it
  // (BarPills.stretchIslands)
  function _islandReach(pills, own, target, before, merge) {
    let reach = before ? own.start : own.start + own.length;
    const beyond = pills.filter(p => before ? p.start < own.start : p.start > own.start);
    const others = beyond.sort((a, b) => before ? b.start - a.start : a.start - b.start);
    for (const p of others) {
      if ((before ? target - (p.start + p.length) : p.start - target) > merge)
        break;
      reach = before ? p.start : p.start + p.length;
    }
    return reach;
  }

  // Growing out of pill (or island) `own`; a pill bar's (`isPill`) pills
  // may join the perpendicular edges at the bar's ends
  function _onPill(s, pills, own, isPill) {
    // Within reach: a pill bar's frame, or where islands may go
    const [reachStart, reachEnd] = isPill ? [s.joinStart, s.joinEnd] : [s.islandStart, s.islandEnd];
    const fm = root._filletMargins(s);
    const need0 = fm.start + s.radius, need1 = fm.end + s.radius;
    // At a wall, the fillet inside it, and that end's fillet and the pill's
    // corner inside the reach (the pill can't grow past the wall), so the
    // side never runs flush past the wall: short of room, the content
    // moves in; a wall end's fillet shrinks to the room (wallFillet), the
    // pill's corner keeps its radius
    const lo = isFinite(s.wallStart ?? NaN) ? Math.max(s.wallStart + fm.start, reachStart + need0) : reachStart;
    const hi = isFinite(s.wallEnd ?? NaN) ? Math.min(s.wallEnd - fm.end, reachEnd - need1) : reachEnd;
    const content = Math.round(Math.max(lo, Math.min(s.aligned, hi - s.length)));
    const placed = root._onPillAt(s, pills, own, isPill, content);
    // One side runs flush to the pill's end with empty box before it: try
    // the content up to that end, or back far enough for its fillet, and
    // take the nearer that grows nothing (the other side unchanged)
    if (!s.nudge || s.pillGrows || placed.grow <= 0 || placed.startJoined || placed.endJoined || placed.startFlush === placed.endFlush)
      return placed;
    const empty = placed.startFlush ? content - placed.start : placed.end - (content + s.length);
    const toward = placed.startFlush ? -empty : empty;
    const away = placed.startFlush ? need0 - empty : empty - need1;
    const tries = Math.abs(toward) <= Math.abs(away) ? [toward, away] : [away, toward];
    for (const shift of tries) {
      const moved = content + Math.round(shift);
      if (moved < lo || moved > hi - s.length)
        continue;
      const nudged = root._onPillAt(s, pills, own, isPill, moved);
      if (nudged.grow === 0 && !nudged.startJoined && !nudged.endJoined)
        return nudged;
    }
    return placed;
  }

  // Which sides of the box out of pill `own` run flush or join, and how far the pill reaches each way (`reach`)
  function _pillSidesAt(s, pills, own, isPill, content) {
    const fm = root._filletMargins(s);
    const length = s.length, r = s.radius;
    // Room past the box for a fillet: its margin, and the pill's rounded
    // corner beyond, which a fillet can't land on
    const need0 = fm.start + r, need1 = fm.end + r;
    const from = root._islandReach(pills, own, content - need0, true, s.merge);
    const to = root._islandReach(pills, own, content + length + need1, false, s.merge);
    // A side whose fillet doesn't fit reaches to the pill's end, or past it
    // the pill stretching to it, running flush into it; or where that's a
    // pill joining the perpendicular edge, joining that edge too. With
    // `pillGrows`, a side short of that end keeps its fillet instead, the
    // pill growing past its end to carry it, unless it can't grow there
    // (it joins the edge, or the fillet would pass where pills may reach)
    const [lo, hi] = isPill ? [s.joinStart, s.joinEnd] : [s.islandStart, s.islandEnd];
    // A pill running past where an unjoined box may reach (`startLimit`/`endLimit`: on
    // past a perpendicular bar's far stroke, at a corner its bar owns)
    // joins an edge that can be joined (`startJoinable`/`endJoinable`)
    // rather than a flush side running on past there behind what's on it
    const overStart = !!s.pillJoins && !!s.startJoinable && from < s.startLimit;
    const overEnd = !!s.pillJoins && !!s.endJoinable && to > s.endLimit;
    const edgeStart = isPill && !isFinite(s.wallStart ?? NaN) && (pills.some(p => p.startJoined && p.start === from) || !!s.pillJoins && !!s.startJoined || overStart);
    const edgeEnd = isPill && !isFinite(s.wallEnd ?? NaN) && (pills.some(p => p.endJoined && p.start + p.length === to) || !!s.pillJoins && !!s.endJoined || overEnd);
    // Too tight a radius for a fillet or corner (none needs room): a side
    // reaching the pill's end runs flush into it, its wall continuing the
    // pill's, rather than standing on its corner, where the box's backfill
    // cut the pill's stroke short
    const sharp = need0 <= 0 && need1 <= 0;
    const grows0 = !!s.pillGrows && !sharp && content >= from && content - need0 >= lo && !edgeStart;
    const grows1 = !!s.pillGrows && !sharp && content + length <= to && content + length + need1 <= hi && !edgeEnd;
    // A side that joins the edge (`startJoined`/`endJoined`: within a connector
    // gap of it, see joins) does where its pill can reach it, as does one
    // whose fillet would pass the stroke there (a pill joining the edge may
    // run on past it, under a bar that makes way for this one at that
    // corner)
    const past0 = edgeStart && (content - need0 < lo || !!s.startJoined), past1 = edgeEnd && (content + length + need1 > hi || !!s.endJoined);
    const short0 = (content - need0 < from || sharp && content <= from || past0) && !grows0;
    const short1 = (content + length + need1 > to || sharp && content + length >= to || past1) && !grows1;
    return {
      "reach": {
        "start": from,
        "end": to
      },
      "startJoined": short0 && edgeStart,
      "endJoined": short1 && edgeEnd,
      "startFlush": short0 && !edgeStart,
      "endFlush": short1 && !edgeEnd
    };
  }

  // The box out of pill (or island) `own` with its content at `content`
  function _onPillAt(s, pills, own, isPill, content) {
    const fm = root._filletMargins(s);
    const sides = root._pillSidesAt(s, pills, own, isPill, content);
    const startJoined = sides.startJoined, endJoined = sides.endJoined, startFlush = sides.startFlush, endFlush = sides.endFlush;
    const unjoinedStart = startFlush ? Math.min(content, sides.reach.start) : content;
    const unjoinedEnd = endFlush ? Math.max(content + s.length, sides.reach.end) : content + s.length;
    const start = startJoined ? s.joinStart : unjoinedStart;
    const end = endJoined ? s.joinEnd : unjoinedEnd;
    const startMargin = startJoined || startFlush ? 0 : fm.start;
    const endMargin = endJoined || endFlush ? 0 : fm.end;
    const surfaceStart = start - startMargin;
    const surfaceLength = startMargin + (end - start) + endMargin;
    // To a flush side's end, squaring the pill's corner there, else far
    // enough for the fillet; joined, to the bar's end (where a joined pill
    // already reaches), joining the edge there
    const unjoinedStretchStart = startFlush ? start : Math.min(own.start, surfaceStart - s.radius);
    const unjoinedStretchEnd = endFlush ? end : Math.max(own.start + own.length, surfaceStart + surfaceLength + s.radius);
    const stretchFrom = startJoined ? Math.min(sides.reach.start, s.pillFrom ?? s.joinStart) : unjoinedStretchStart;
    const stretchTo = endJoined ? Math.max(sides.reach.end, s.pillTo ?? s.joinEnd) : unjoinedStretchEnd;
    // The ends the box itself needs, its fillets' reach where filleted
    const startNeeded = startJoined || startFlush ? stretchFrom : surfaceStart - s.radius;
    const endNeeded = endJoined || endFlush ? stretchTo : surfaceStart + surfaceLength + s.radius;
    return {
      "mode": isPill ? "pill" : "island",
      "pill": own,
      "start": start,
      "end": end,
      "grow": end - start - s.length,
      "contentStart": content,
      "contentOffset": content - start,
      "startJoined": startJoined,
      "endJoined": endJoined,
      "startFlush": startFlush,
      "endFlush": endFlush,
      "startMargin": startMargin,
      "endMargin": endMargin,
      "surfaceStart": surfaceStart,
      "surfaceLength": surfaceLength,
      "stretch": stretchFrom !== own.start || stretchTo !== own.start + own.length || startFlush || endFlush ? {
        "index": own.index,
        "start": stretchFrom,
        "end": stretchTo,
        "startNeeded": startNeeded,
        "endNeeded": endNeeded,
        "startSquare": startFlush,
        "endSquare": endFlush,
        "startJoined": startJoined,
        "endJoined": endJoined
      } : null
    };
  }

  // Where a spot dragged to (0-1 from the top left) attaches: the edge nearest it as `edgeName` (the input's, while the spot is as near it), `along` and `across` (0-0.5) it, and `detached` once `across` reaches `tuning.attachSnap`, for a surface that floats: `{ edgeName, along, across, detached, rule }`
  function attachSnap(input, tuning) {
    const p = ScreenEdge.spotPlace(input.spot.x, input.spot.y, input.edgeName);
    return {
      "edgeName": p.edge,
      "along": p.along,
      "across": p.across,
      "detached": input.floats && p.across >= tuning.attachSnap,
      "rule": "attachSnap"
    };
  }
}
