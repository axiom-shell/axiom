pragma Singleton
import QtQuick

// Outlines of bar widget backgrounds as SVG paths, from one outline spec
// (BarShapes.outline: its length, thickness, radius, caps, seams, tab and
// open ends): the outline (path), a double outline's lines moved in
// (offsetPath), a dash pattern's halves (dashPath), Ends only's marks
// (marks) and a flared tab's fillets (fillets). A cap's points (capPoints,
// capPoint) and a tab's sides are BarTabs'.
QtObject {
  id: root

  // The outline of a background (outline spec `outline`, BarShapes.outline) as
  // an SVG path in its item's coordinates. `inset` shrinks it all round,
  // so an outline's stroke stays inside, except at a seam (`startSeam`/
  // `endSeam`), where it meets a powerline neighbour and both strokes lie
  // on the shared edge; caps keep their depth for the full thickness, so
  // neighbours' edges still meet. A tab's (`tab`) is its own: see
  // _tabPath. An open end (`startOpen`/`endOpen`) keeps no inset there
  // either, so the two meet; `open` (a stroke's path) leaves the line
  // across it out, so no divider shows where they meet, and a tab's outer
  // edge too.
  function path(outline, inset, open) {
    if (outline.tab)
      return root._tabPath(outline, inset, open === true, 0);
    const caps = root._capsOf(outline, inset);
    return root._outline(outline.length, caps.head, caps.tail, outline.vertical, open === true && outline.startOpen, open === true && outline.endOpen);
  }

  // The outline of a background (path's, for outline spec `outline`), its line
  // moved `inset` in all
  // round, square to every edge (a double outline's lines): a slant's or
  // an arrow's side stays parallel to the shape's, a round corner keeps
  // its centre. `alongStart`/`alongEnd` move the caps' lines by a
  // different amount (0 at a powerline seam, where the line lies on the
  // shared edge). Empty when the inset leaves no room.
  // A tab's (`tab`) is open along its outer edge, as its outline is, and
  // any at an open end (`startOpen`/`endOpen`), whose lines run right to
  // it. The spec's seams are left to `alongStart`/`alongEnd`.
  function offsetPath(outline, inset, alongStart, alongEnd) {
    if (outline.tab)
      return root._tabPath(outline, inset, true, inset);
    if (outline.depth - inset * 2 <= 0)
      return "";
    const head = root._offsetCap(outline.startCap, true, outline.depth, outline.radius, inset, outline.startOpen ? 0 : alongStart);
    const tail = root._offsetCap(outline.endCap, false, outline.depth, outline.radius, inset, outline.endOpen ? 0 : alongEnd);
    return root._outline(outline.length, head, tail, outline.vertical, outline.startOpen, outline.endOpen);
  }

  // An outline for a dash pattern to run along (path's for outline spec
  // `outline` at `inset`, as open paths):
  // halves mirroring each other, each from the middle of the long sides
  // out round its own end, so a dash pattern started the same way on both
  // (OutlineStroke centres a dash on their start) meets each end alike,
  // wherever the outline would start. The start's half runs from the
  // middle of the side at the top (in item coordinates; the left on a
  // vertical bar) round the start cap to the middle of the other side,
  // the end's likewise; at an open end, the two sides alone, each from
  // its middle out. A tab's sides run from the middle of its inner side
  // out to the edge it hangs from, a flared one's to its fillets, which
  // are drawn solid apart (fillets): a dash pattern can't match on them.
  function dashPath(outline, inset) {
    if (outline.tab)
      return root._tabDashPath(outline, inset);
    const length = outline.length;
    const caps = root._capsOf(outline, inset);
    const head = caps.head, tail = caps.tail;
    const pen = root._pen(length, outline.vertical);
    const top = [(head[0].x + length - tail[0].x) / 2, head[0].y];
    const bottom = [(head[head.length - 1].x + length - tail[tail.length - 1].x) / 2, head[head.length - 1].y];
    // Each end's half: down its cap's points (the start's arcs mirrored,
    // as marks has them), or its two sides alone where it's open
    const half = (pts, place, atStart, open) => {
      if (open)
        return `M ${pen.pt(top)} ` + pen.lineTo(place(pts[0])) + `M ${pen.pt(bottom)} ` + pen.lineTo(place(pts[pts.length - 1]));
      let d = `M ${pen.pt(top)} ` + pen.lineTo(place(pts[0]));
      for (let k = 1; k < pts.length; k++) {
        const arc = pts[k].arc && atStart ? Object.assign({}, pts[k].arc, {
          "sweep": 1 - pts[k].arc.sweep
        }) : pts[k].arc;
        d += pen.lineTo(place(pts[k]), arc);
      }
      return d + pen.lineTo(bottom);
    };
    return (half(head, pen.atStart, true, outline.startOpen) + half(tail, pen.atEnd, false, outline.endOpen)).trim();
  }

  // An outline at its ends only (outlineStroke `ends`), as open SVG paths
  // over path's outline (outline spec `outline`) at `inset`: each cap's line with arms a quarter of
  // the thickness along the bar from its two corners, so it reads as a
  // bracket (round or flat `[ ]`, a slant's, an arrow's), but a capsule's
  // `( )` (and a powerline's half circles) alone. At a seam the cap before draws
  // the one mark (`startSeam` leaves the start out, and puts no inset on
  // the end there).
  // A tab's (`tab`): its two sides, open at the edge it hangs from
  // (_tabMarks). An open end (`startOpen`/`endOpen`) has no mark: the run
  // carries on past it.
  function marks(outline, inset) {
    if (outline.tab)
      return root._tabMarks(outline, inset, outline.tab.thickness / 4);
    const depth = outline.depth, radius = outline.radius;
    const pen = root._pen(outline.length, outline.vertical);
    const arm = depth / 4;
    // Brackets: every mark but a capsule's or a half circle's has arms
    const armed = cap => ["round", "flat", "slant", "arrowOut", "arrowIn"].includes(cap);
    // The mark down one end, top to bottom: each arc is the one into the
    // point it reaches, as drawn at the end; down the start, mirrored, it
    // sweeps the other way
    const mark = (cap, atStart, seam) => {
      const pts = root._offsetCap(cap, atStart, depth, radius, inset, seam ? 0 : inset);
      const place = atStart ? pen.atStart : pen.atEnd;
      const first = pts[0], last = pts[pts.length - 1];
      let d = "M " + pen.pt(place(armed(cap) ? {
        "x": first.x + arm,
        "y": first.y
      } : first)) + " ";
      if (armed(cap))
        d += pen.lineTo(place(first));
      for (let k = 1; k < pts.length; k++) {
        const arc = pts[k].arc && atStart ? Object.assign({}, pts[k].arc, {
          "sweep": 1 - pts[k].arc.sweep
        }) : pts[k].arc;
        d += pen.lineTo(place(pts[k]), arc);
      }
      if (armed(cap))
        d += pen.lineTo(place({
          "x": last.x + arm,
          "y": last.y
        }));
      return d;
    };
    const startMark = outline.startSeam || outline.startOpen ? "" : mark(outline.startCap, true, false);
    const endMark = outline.endOpen ? "" : mark(outline.endCap, false, outline.endSeam);
    return startMark + endMark;
  }

  // A flared tab's fillets alone (dashPath's other part) in outline spec
  // `outline` at `inset`, from the edge it hangs from in to each side, as open
  // paths: "" with none (no tab, square, or an end held by a corner's
  // curve or open)
  function fillets(outline, inset) {
    if (!outline.tab)
      return "";
    const t = BarTabs.sides(outline, inset, 0);
    const fillet = (pts, atEnd) => `M ${t.at(pts[0], atEnd)} ` + t.lineTo(pts[1], atEnd, pts[1].arc, true);
    const headFillet = t.headFillet && !outline.startOpen ? fillet(t.head, false) : "";
    const tailFillet = t.tailFillet && !outline.endOpen ? fillet(t.tail, true) : "";
    return (headFillet + tailFillet).trim();
  }

  // A tab's outline (path with a `tab`): along its start side from the
  // outer edge in, along its inner side, back out along its end side,
  // then closed along the outer edge, or left open there (`open`, an
  // outline: a tab has no line along the edge it hangs from). Its outer
  // side keeps no inset, so a stroke runs right to that edge. `grow`:
  // BarTabs.sides'. Left open, an open end (the spec's `startOpen`/
  // `endOpen`) has no side: the line runs along the inner side to it.
  function _tabPath(outline, inset, open, grow) {
    const t = BarTabs.sides(outline, inset, grow);
    const head = t.head, tail = t.tail;
    const skipHead = open && outline.startOpen, skipTail = open && outline.endOpen;
    let d = `M ${t.at(head[skipHead ? head.length - 1 : 0], false)} `;
    for (let k = 1; k < head.length && !skipHead; k++)
      d += t.lineTo(head[k], false, head[k].arc, true);
    d += t.lineTo(tail[tail.length - 1], true, null, false);
    for (let k = tail.length - 2; k >= 0 && !skipTail; k--)
      d += t.lineTo(tail[k], true, tail[k + 1].arc, false);
    return open ? d.trim() : d + "Z";
  }

  // A tab's Ends only marks (marks with a `tab`): each side from the outer
  // edge in, round its inner corner and an arm `arm` along the inner side
  // (a `[ ]` open at the edge it hangs from), none at an open end
  function _tabMarks(outline, inset, arm) {
    const t = BarTabs.sides(outline, inset, 0);
    const mark = (pts, atEnd) => {
      const last = pts[pts.length - 1];
      let d = `M ${t.at(pts[0], atEnd)} `;
      for (let k = 1; k < pts.length; k++)
        d += t.lineTo(pts[k], atEnd, pts[k].arc, true);
      return d + t.lineTo({
        "x": last.x + arm,
        "y": last.y
      }, atEnd, null, true);
    };
    const headMark = outline.startOpen ? "" : mark(t.head, false);
    const tailMark = outline.endOpen ? "" : mark(t.tail, true);
    return headMark + tailMark;
  }

  // A tab's dashed outline (dashPath with a `tab`): each side from the
  // middle of the inner side out, round its inner corner and up to the
  // edge it hangs from, or to its fillet, which `fillets` draws solid
  function _tabDashPath(outline, inset) {
    const t = BarTabs.sides(outline, inset, 0);
    const half = (pts, atEnd, open, fillet) => {
      const last = pts.length - 1;
      let d = `M ${t.at({
        "x": t.room / 2,
        "y": pts[last].y
      }, false)} ` + t.lineTo(pts[last], atEnd, null, false);
      for (let k = last - 1; k >= (fillet ? 1 : 0) && !open; k--)
        d += t.lineTo(pts[k], atEnd, pts[k + 1].arc, false);
      return d;
    };
    return (half(t.head, false, outline.startOpen, t.headFillet) + half(t.tail, true, outline.endOpen, t.tailFillet)).trim();
  }

  // A background's two caps' points (BarTabs.capPoints) in item coordinates,
  // for outline spec `outline` at `inset` (path's): { head, tail }, each end's
  // line along the bar keeping no inset at a seam or an open end
  function _capsOf(outline, inset) {
    const depth = outline.depth;
    const h = Math.max(0, depth - inset * 2);
    const r = Math.min(outline.radius, h / 2);
    const along0 = outline.startSeam || outline.startOpen ? 0 : inset;
    const along1 = outline.endSeam || outline.endOpen ? 0 : inset;
    const shift = along => q => Object.assign({}, q, {
          "x": along + q.x,
          "y": inset + q.y
        });
    return {
      "head": BarTabs.capPoints({
        "cap": outline.startCap,
        "atStart": true,
        "depth": h,
        "capLength": BarShapes.capLength(outline.startCap, depth),
        "radius": r
      }).map(shift(along0)),
      "tail": BarTabs.capPoints({
        "cap": outline.endCap,
        "atStart": false,
        "depth": h,
        "capLength": BarShapes.capLength(outline.endCap, depth),
        "radius": r
      }).map(shift(along1))
    };
  }

  // A closed path from a start cap's and an end cap's points (BarTabs.capPoints', x
  // in from their own end, y across the whole thickness), or left open
  // at its start or end (`startOpen`/`endOpen`): no line across that end,
  // only the long sides running to it
  function _outline(length, head, tail, vertical, startOpen, endOpen) {
    const pen = root._pen(length, vertical);
    const first = pen.pt(pen.atStart(head[0])), last = pen.pt(pen.atStart(head[head.length - 1]));
    if (startOpen && endOpen)
      return `M ${first} ` + pen.lineTo(pen.atEnd(tail[0])) + `M ${pen.pt(pen.atEnd(tail[tail.length - 1]))} ` + pen.lineTo(pen.atStart(head[head.length - 1])).trim();
    if (endOpen) {
      // From the end's bottom corner, back up the start, to its top corner
      let d = `M ${pen.pt(pen.atEnd(tail[tail.length - 1]))} ` + `L ${last} `;
      for (let k = head.length - 2; k >= 0; k--)
        d += pen.lineTo(pen.atStart(head[k]), head[k + 1].arc);
      return (d + pen.lineTo(pen.atEnd(tail[0]))).trim();
    }
    let d = `M ${first} ` + pen.lineTo(pen.atEnd(tail[0]));
    for (let k = 1; k < tail.length; k++)
      d += pen.lineTo(pen.atEnd(tail[k]), tail[k].arc);
    d += pen.lineTo(pen.atStart(head[head.length - 1]));
    if (startOpen)
      return d.trim();
    // Back up the start: each step takes the arc that led into the point
    // it leaves (mirrored and reversed, so the sweep stays the same). A
    // straight last step back to the first point is the close's.
    for (let k = head.length - 2; k > 0 || (k === 0 && head[1].arc); k--)
      d += pen.lineTo(pen.atStart(head[k]), head[k + 1].arc);
    return d + "Z";
  }

  // SVG steps for a background `length` long: a cap's point at the start
  // or the end as [along, across], and a line or arc to one
  function _pen(length, vertical) {
    // A vertical bar swaps the axes: a reflection, which flips arcs
    const pt = uv => vertical ? `${uv[1]} ${uv[0]}` : `${uv[0]} ${uv[1]}`;
    return {
      "pt": pt,
      "atStart": q => [q.x, q.y],
      "atEnd": q => [length - q.x, q.y],
      "lineTo": (uv, arc) => arc ? `A ${arc.r} ${arc.r} 0 0 ${vertical ? 1 - arc.sweep : arc.sweep} ${pt(uv)} ` : `L ${pt(uv)} `
    };
  }

  // A cap's line moved in from the edge it outlines, as BarTabs.capPoints' (x
  // in from its end, y across the whole thickness `depth`): `inset` in
  // from the long sides and `along` square to the cap's own edge, so a
  // slant or an arrow's line runs parallel to it (a double outline's
  // lines, an Ends only mark). A round cap's radius `radius` shrinks by the
  // inset, a capsule's or a half circle's by what's square to it.
  function _offsetCap(cap, atStart, depth, radius, inset, along) {
    const p = BarTabs.capPoint;
    const d = BarShapes.capLength(cap, depth);
    const half = depth / 2;
    const bottom = depth - inset;
    // How far along a line square to an edge `step` along per `rise`
    // across moves to lie `along` from it
    const shifted = (step, rise) => along * Math.sqrt(step * step + rise * rise) / rise;
    switch (cap) {
    case "round":
      {
        const rr = Math.max(0, Math.min(radius - inset, half - inset));
        if (rr <= 0)
          return [p(along, inset), p(along, bottom)];
        return [p(along + rr, inset), p(along, inset + rr, {
            "r": rr,
            "sweep": 1
          }), p(along, bottom - rr), p(along + rr, bottom, {
            "r": rr,
            "sweep": 1
          })];
      }
    case "capsule":
    case "roundOut":
    case "roundIn":
      return root._offsetHalfCircle(cap, depth, inset, along);
    case "arrowOut":
      {
        const a = shifted(d, half);
        const x = a + d * (half - inset) / half;
        return [p(x, inset), p(a, half), p(x, bottom)];
      }
    case "arrowIn":
      {
        const a = shifted(d, half);
        const x = a + d * inset / half;
        return [p(x, inset), p(a + d, half), p(x, bottom)];
      }
    case "slant":
      {
        const a = shifted(d, depth);
        const at = y => a + d * (atStart ? 1 - y / depth : y / depth);
        return [p(at(inset), inset), p(at(bottom), bottom)];
      }
    default:
      return [p(along, inset), p(along, bottom)];
    }
  }

  // _offsetCap's points for a half-circle cap (capsule, roundOut, roundIn)
  function _offsetHalfCircle(cap, depth, inset, along) {
    const p = BarTabs.capPoint;
    const half = depth / 2;
    const bottom = depth - inset;
    if (cap === "capsule")
      return [p(half, inset), p(half, bottom, {
          "r": half - inset,
          "sweep": 1
        })];
    const d = BarShapes.capLength(cap, depth);
    if (cap === "roundOut") {
      // A half circle about (d, half), its radius less `along`
      const rr = half - along;
      const x = d - Math.sqrt(Math.max(0, rr * rr - (half - inset) * (half - inset)));
      return [p(x, inset), p(x, bottom, {
          "r": rr,
          "sweep": 1
        })];
    }
    // A half circle about (0, half), bowed in, its radius more `along`
    const rr = half + along;
    const x = Math.sqrt(Math.max(0, rr * rr - (half - inset) * (half - inset)));
    return [p(x, inset), p(x, bottom, {
        "r": rr,
        "sweep": 0
      })];
  }
}
