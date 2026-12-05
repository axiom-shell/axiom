pragma Singleton
import QtQuick
import qs.components.methods

// The outline of a surface that grows out of an edge (AttachedSurface): a
// content box joined to the attach edge by two concave fillets, or a plain
// box held off it. One set of metrics, so the drawn shape, the footprint
// other surfaces collide with (PopoutGeometry) and the copies the blur
// window draws all agree.
//
// Edge-local coordinates: u runs along the attach edge, v away from it
// (v = 0 is the attach edge), laid out as if attached to the Top edge and
// mapped onto the real one by `toItem`. `edge` is a ScreenEdge. No files,
// services or config: the caller passes the shape's settings in a spec:
//   { edge, boxAlong, boxDepth, strokeWidth, filletRadius,
//     attachFilletRadius, startAttachFilletRadius, endAttachFilletRadius, cornerRadius, startCornerRadius,
//     endCornerRadius, connectorGap, startJoined, endJoined, startFlush, endFlush, flushStartThrough, flushEndThrough,
//     detached, detachedOffset, backfill, straight, straightJoins,
//     startStraightJoin, endStraightJoin, joinBackfill }
// (startStraightJoin/End: one joined end's, where the edges it meets
// differ, a bare screen edge at one and a solid bar's stroke at the
// other; each defaults to straightJoins. joinBackfill: the row a surface
// covers past its joined ends (a submenu's, beside its parent's backfill),
// which a straight join's far wall runs on through. attachFilletRadius:
// the attach side's fillets' alone, where they and the far corners are
// scaled to fit a fixed depth, fitRadii; defaults to filletRadius, which
// joined ends keep. startAttachFilletRadius/End: one end's attach fillet
// alone, where the two differ (a wall end's shrunk to the room); each
// defaults to attachFilletRadius)
QtObject {
  id: root

  // An attach-side fillet and the far corner beyond it, both scaled by the
  // same ratio when together they're deeper than `room` (the most fillet
  // + corner a fixed-depth box such as a pill fits: withBoxStart's room),
  // so the two arcs meet as one S-curve rather than the corner being cut
  // down to what the fillet leaves. -> { fillet, corner }
  function fitRadii(room, fillet, corner) {
    const total = fillet + corner;
    if (!(total > room) || total <= 0)
      return {
        "fillet": fillet,
        "corner": corner
      };
    const k = Math.max(0, room) / total;
    return {
      "fillet": fillet * k,
      "corner": corner * k
    };
  }

  // Room a side wall's fillet takes along the edge: its arc's run, from
  // where it leaves the stroke it grows from to the wall's stroke centre,
  // so nothing straight of its own runs on along that stroke past it; 0 when
  // the radius is too tight for one (see `metrics`' `sharp`). Rounded up to a whole pixel so a
  // surface's item, fillet ends and walls sit on whole pixels with its
  // content; the arc keeps its place, a straight run of under a pixel
  // leading into it
  function filletMargin(stroke, radius) {
    return root.tooTightForFillet({
      "strokeWidth": stroke,
      "radius": radius
    }) ? 0 : Math.ceil(radius - stroke / 2);
  }

  // Whether a radius is under half the stroke: too tight for a fillet, so
  // the walls run straight into what they attach to
  function tooTightForFillet(input) {
    const {
      strokeWidth,
      radius
    } = input;
    return radius < strokeWidth / 2;
  }

  // The room a side wall's fillet takes, on whole pixels (ChromeEngine.filletMargin):
  // `{ margin, rule }`
  function filletMarginOnWholePixel(input) {
    const {
      strokeWidth,
      radius
    } = input;
    if (root.tooTightForFillet(input))
      return {
        "margin": 0,
        "rule": "tooTightForFillet"
      };
    return {
      "margin": root.filletMargin(strokeWidth, radius),
      "rule": "filletMarginOnWholePixel"
    };
  }

  // Where a stroke hole lies across a stroke, wherever a copy draws it (every
  // stroke-hole publisher reads it through ChromeEngine.strokeHoleAcross): the
  // stroke's own width and the anti-aliased fringe a pixel either side.
  // `near` is the stroke's edge at the smaller coordinate across it, as px;
  // `{ near, far, rule }` is where the hole begins and ends across
  function strokeAndFringe(input) {
    const {
      near,
      strokeWidth
    } = input;
    return {
      "near": near - 1,
      "far": near + strokeWidth + 1,
      "rule": "strokeAndFringe"
    };
  }

  // A stretch of a stroke left open, on whole pixels so neither the stroke
  // nor a fillet's cap half-covers one (ChromeEngine.opening): `{ start, end,
  // startFillet?, endFillet?, rule }`, or null when nothing is left of it
  // (`nothingLeftOpen`)
  function openingOnWholePixels(input) {
    const {
      start,
      end,
      startFillet,
      endFillet
    } = input;
    const s = Math.ceil(start), e = Math.floor(end);
    if (e <= s)
      return null;
    if ((startFillet ?? 0) > 0 || (endFillet ?? 0) > 0)
      return root.filletFitsOpening({
        "start": s,
        "end": e,
        "startFillet": startFillet,
        "endFillet": endFillet
      });
    return {
      "start": s,
      "end": e,
      "rule": "openingOnWholePixels"
    };
  }

  // An opening with the radius a surface curves into the stroke with at an
  // end (`startFillet`/`endFillet`, set only when > 0), no more than the
  // stretch: the start's first, the end's from what is left
  function filletFitsOpening(input) {
    const {
      start,
      end,
      startFillet,
      endFillet
    } = input;
    const o = {
      "start": start,
      "end": end,
      "rule": "filletFitsOpening"
    };
    const room = end - start;
    if ((startFillet ?? 0) > 0)
      o.startFillet = Math.max(0, Math.min(startFillet, room));
    if ((endFillet ?? 0) > 0)
      o.endFillet = Math.max(0, Math.min(endFillet, room - (o.startFillet ?? 0)));
    return o;
  }

  // Everything derived from a spec, in edge-local coordinates
  function metrics(s) {
    const half = s.strokeWidth / 2;
    const R = s.filletRadius;
    // The attach side's fillets (their own radius: fitRadii), each end's own
    const Ra = s.attachFilletRadius ?? R;
    const startR = s.startAttachFilletRadius ?? Ra;
    const endR = s.endAttachFilletRadius ?? Ra;
    const detached = !!s.detached;
    const back = detached ? 0 : (s.backfill ?? 0);
    const lead = detached ? (s.detachedOffset ?? 0) : 0;
    // A radius under half the stroke is too tight for a fillet: the walls
    // run straight into what they attach to
    const sharp = R < half;
    const startFilleted = !(startR < half) && !s.startJoined && !s.startFlush && !s.straight;
    const endFilleted = !(endR < half) && !s.endJoined && !s.endFlush && !s.straight;
    const startStraightJoin = !!(s.startStraightJoin ?? s.straightJoins) || sharp;
    const endStraightJoin = !!(s.endStraightJoin ?? s.straightJoins) || sharp;
    const joinFillet = (!!s.startJoined && !startStraightJoin) || (!!s.endJoined && !endStraightJoin);
    // A fillet's room along the edge: its arc's run (filletMargin)
    const startMargin = startFilleted ? root.filletMargin(s.strokeWidth, startR) : 0;
    const endMargin = endFilleted ? root.filletMargin(s.strokeWidth, endR) : 0;
    const alongLength = startMargin + s.boxAlong + endMargin;
    const cs = s.startCornerRadius ?? s.cornerRadius;
    const ce = s.endCornerRadius ?? s.cornerRadius;
    let naturalBoxStart;
    if (detached) {
      naturalBoxStart = lead + s.connectorGap / 2;
    } else {
      const fillet = startFilleted || endFilleted ? Math.max(startFilleted ? startR : 0, endFilleted ? endR : 0) + half : 0;
      naturalBoxStart = Math.max(0, Math.min(s.connectorGap / 2, Math.ceil(fillet + Math.max(cs, ce) + half - s.boxDepth)));
    }
    return withBoxStart(s, {
      "half": half,
      "startAttachR": startR,
      "endAttachR": endR,
      "back": back,
      "sharp": sharp,
      "startFilleted": startFilleted,
      "endFilleted": endFilleted,
      "straightJoins": startStraightJoin && endStraightJoin,
      "startStraightJoin": startStraightJoin,
      "endStraightJoin": endStraightJoin,
      "joinFillet": joinFillet,
      "throughStart": !!s.startFlush && (s.flushStartThrough ?? true),
      "throughEnd": !!s.endFlush && (s.flushEndThrough ?? true),
      // How far a straight joined end's far wall runs on past it, through
      // the row joinBackfill covers, into the stroke it joins (drawn beside
      // that row's fill, outside the outline): stopped at the end, it left
      // that row's pixel of wall open, a notch in the line
      "joinThroughStart": !!s.startJoined && startStraightJoin ? (s.joinBackfill ?? 0) : 0,
      "joinThroughEnd": !!s.endJoined && endStraightJoin ? (s.joinBackfill ?? 0) : 0,
      "startMargin": startMargin,
      "endMargin": endMargin,
      "alongLength": alongLength,
      "naturalBoxStart": naturalBoxStart,
      "sideU": startMargin + half,
      "farSideU": startMargin + s.boxAlong - half
    }, naturalBoxStart);
  }

  // The metrics with the box starting `boxStart` from the attach edge (a
  // bar's pills keep a half connector gap instead of the natural start).
  // Each far corner is capped at the room the box has, as a Rectangle's
  // radius is: past it, a wall would run backwards and the outline cross
  // itself. The radius never changes the box's size.
  function withBoxStart(s, m, boxStart) {
    const h = m.half;
    const along = Math.max(0, s.boxAlong / 2 - h);
    const room = (filleted, R) => Math.max(0, Math.min(along, boxStart + s.boxDepth - h - (filleted ? h + R : 0)));
    return Object.assign({}, m, {
      "startCornerRadius": Math.min(s.startCornerRadius ?? s.cornerRadius, room(m.startFilleted, m.startAttachR)),
      "endCornerRadius": Math.min(s.endCornerRadius ?? s.cornerRadius, room(m.endFilleted, m.endAttachR)),
      "boxStart": boxStart,
      "depth": m.back + boxStart + s.boxDepth + s.connectorGap / 2 + (m.joinFillet ? s.filletRadius : 0),
      "farV": boxStart + s.boxDepth - m.half
    });
  }

  // An edge-local point in the item's coordinates (`w`/`h` its size)
  function toItem(edge, w, h, back, u, v) {
    switch (edge) {
    case ScreenEdge.Left:
      return {
        "x": v + back,
        "y": u
      };
    case ScreenEdge.Right:
      return {
        "x": w - v - back,
        "y": u
      };
    case ScreenEdge.Bottom:
      return {
        "x": u,
        "y": h - v - back
      };
    default:
      return {
        "x": u,
        "y": v + back
      };
    }
  }

  // An edge-local rect (u, v, along, deep) in the item's coordinates
  function rectFrom(edge, w, h, back, u, v, along, deep) {
    const a = toItem(edge, w, h, back, u, v);
    const b = toItem(edge, w, h, back, u + along, v + deep);
    return {
      "x": Math.min(a.x, b.x),
      "y": Math.min(a.y, b.y),
      "width": Math.abs(b.x - a.x),
      "height": Math.abs(b.y - a.y)
    };
  }

  // The content box at rest, in the item's coordinates
  function boxRect(s, m, w, h) {
    return rectFrom(s.edge, w, h, m.back, m.startMargin, m.boxStart, s.boxAlong, s.boxDepth);
  }

  // A path-building context: SVG pieces from edge-local points. The sweep
  // flag is for the arc as drawn on the Top edge (y down); reflections
  // (bottom, left) flip it.
  function _pen(s, m, w, h) {
    const mirrored = s.edge === ScreenEdge.Bottom || s.edge === ScreenEdge.Left;
    const pt = (u, v) => {
      const p = toItem(s.edge, w, h, m.back, u, v);
      return p.x + " " + p.y;
    };
    return {
      "move": (u, v) => "M " + pt(u, v) + " ",
      "line": (u, v) => "L " + pt(u, v) + " ",
      "arc": (r, clockwise, u, v) => "A " + r + " " + r + " 0 0 " + ((clockwise !== mirrored) ? 1 : 0) + " " + pt(u, v) + " "
    };
  }

  // The outline from the start end to the end end: side walls (or joins)
  // and the far edge, shared by the fill and the stroke. `startWith(u, v)`
  // begins it (a move, or a line continuing the fill). A joined end's
  // fillet runs from `joinV` (default: where it meets the stroke it joins,
  // farV + R) along its own arc.
  function _outline(s, m, p, startWith, joinV, capInset) {
    const R = s.filletRadius, Rs = m.startAttachR, Re = m.endAttachR, cs = m.startCornerRadius, ce = m.endCornerRadius, h = m.half;
    const sideU = m.sideU, farSideU = m.farSideU, farV = m.farV, L = m.alongLength;
    const jv = joinV ?? farV + R;
    // How far in from the end the fillet's arc is at jv
    const ju = h + R - Math.sqrt(Math.max(0, R * R - (farV + R - jv) * (farV + R - jv)));
    // An attach-side fillet's line along the edge starts `ci` in from the
    // end, or its arc does where it reaches that far (`du` past the arc's
    // end on the edge)
    const ci = capInset ?? 0;
    const arcV = (Ra, du) => h + Ra - Math.sqrt(Math.max(0, Ra * Ra - du * du));
    // A flush wall runs on through the backfill, its stroke covering the
    // end of the stroke it continues there, which the backfill leaves open
    const fv0 = m.throughStart ? -m.back : 0, fv1 = m.throughEnd ? -m.back : 0;
    let d = "";
    if (s.startJoined && m.startStraightJoin) {
      d += startWith(0, farV);
    } else if (s.startJoined) {
      d += startWith(ju, jv);
      d += p.arc(R, true, h + R, farV);
    } else if (!m.startFilleted) {
      d += startWith(sideU, fv0);
      d += p.line(sideU, farV - cs);
      d += p.arc(cs, false, sideU + cs, farV);
    } else {
      if (sideU - Rs >= ci) {
        d += startWith(ci, h);
        d += p.line(sideU - Rs, h);
      } else {
        d += startWith(ci, arcV(Rs, ci - (sideU - Rs)));
      }
      d += p.arc(Rs, true, sideU, h + Rs);
      d += p.line(sideU, farV - cs);
      d += p.arc(cs, false, sideU + cs, farV);
    }
    if (s.endJoined && m.endStraightJoin) {
      d += p.line(L, farV);
    } else if (s.endJoined) {
      d += p.line(L - h - R, farV);
      d += p.arc(R, true, L - ju, jv);
    } else if (!m.endFilleted) {
      d += p.line(farSideU - ce, farV);
      d += p.arc(ce, false, farSideU, farV - ce);
      d += p.line(farSideU, fv1);
    } else {
      d += p.line(farSideU - ce, farV);
      d += p.arc(ce, false, farSideU, farV - ce);
      d += p.line(farSideU, h + Re);
      if (farSideU + Re <= L - ci) {
        d += p.arc(Re, true, farSideU + Re, h);
        d += p.line(L - ci, h);
      } else {
        d += p.arc(Re, true, L - ci, arcV(Re, farSideU + Re - (L - ci)));
      }
    }
    return d;
  }

  // Fill: the outline, closed back along the attach edge (and behind it by
  // the backfill). Joined ends also cover the perpendicular stroke up to
  // the fillet: a pixel short of where it meets that stroke, which the
  // fillet's stroke covers there, the fillet's edge leaving its arc there
  // too. A filleted end's fill along the attach edge stops a pixel short
  // of its end likewise. Wherever a stroke ends with a flat cap on another
  // surface's stroke, the fill reaching that cap (or a sliver of it running
  // down beside the arc to it) showed through the cap's anti-aliased edge
  // as a dark notch in the stroke it meets.
  function fillPath(s, m, w, h) {
    if (w <= 0 || h <= 0)
      return "";
    const p = _pen(s, m, w, h);
    const R = s.filletRadius, b = -m.back, L = m.alongLength;
    const joinV = m.farV + R - 1;
    // The backfill stops short of a flush end's wall, squarely, where the
    // stroke of what it attaches to carries on behind it
    const u0 = m.throughStart ? s.strokeWidth : 0, u1 = m.throughEnd ? L - s.strokeWidth : L;
    let d;
    if (s.startJoined)
      d = p.move(0, b) + p.line(0, m.startStraightJoin ? m.farV : joinV) + _outline(s, m, p, p.line, joinV, 1);
    else if (s.startFlush)
      d = p.move(u0, b) + (m.throughStart ? "" : p.line(0, 0)) + _outline(s, m, p, p.line, joinV, 1);
    else if (!m.startFilleted)
      d = _outline(s, m, p, p.move, joinV, 1);
    else
      d = _outline(s, m, p, (u, v) => p.move(u, 0) + p.line(u, v), joinV, 1);
    if (s.endJoined && !m.endStraightJoin)
      d += p.line(L, joinV);
    else if (!s.endJoined && m.endFilleted)
      d += p.line(L - 1, 0);
    else if (s.endFlush && !m.throughEnd)
      d += p.line(L, 0);
    return d + p.line(u1, b) + p.line(u0, b) + "Z";
  }

  // Stroke: the outline alone, open along the attach edge and on joined
  // ends, whose ends sit exactly on the strokes they continue
  function strokePath(s, m, w, h) {
    if (w <= 0 || h <= 0)
      return "";
    const p = _pen(s, m, w, h);
    return _outline(s, m, p, p.move);
  }

  // What the surface covers, as rects in the item's coordinates: the box,
  // the fillets beside it at the attach edge (their whole squares), a
  // joined end's fillet past the far edge, and the backfill row behind the
  // attach edge. Detached, the box alone (its corners as square: a
  // touch of a corner's curve counts). Other surfaces overlapping any
  // of them collide with it (PopoutGeometry).
  function footprint(s, m, w, h) {
    const R = s.filletRadius, back = m.back;
    const rect = (u, v, along, deep) => rectFrom(s.edge, w, h, back, u, v, along, deep);
    if (s.detached)
      return [boxRect(s, m, w, h)];
    // Attached, the box reaches back to the attach edge
    const out = [rect(m.startMargin, 0, s.boxAlong, m.boxStart + s.boxDepth)];
    if (m.startFilleted && m.startMargin > 0)
      out.push(rect(0, 0, m.startMargin, m.startAttachR + m.half));
    if (m.endFilleted && m.endMargin > 0)
      out.push(rect(m.startMargin + s.boxAlong, 0, m.endMargin, m.endAttachR + m.half));
    if (s.startJoined && !m.startStraightJoin)
      out.push(rect(0, m.farV, m.half + R, R + m.half));
    if (s.endJoined && !m.endStraightJoin)
      out.push(rect(m.alongLength - m.half - R, m.farV, m.half + R, R + m.half));
    if (back > 0)
      out.push(rect(0, -back, m.alongLength, back));
    return out.filter(r => r.width > 0 && r.height > 0);
  }

  /**
   * The fill as a blur region, for a compositor that blurs only what a
   * window asks (supports.blurRegion): pieces in the item's coordinates,
   * out to the stroke's outer edge, slid by `dx`/`dy` and cut to the item
   * (as the slide clips it). Each piece is a rect { x, y, width, height,
   * topLeft, topRight, bottomLeft, bottomRight (corner radii), cuts }, its
   * `cuts` taken out of it alone ({ x, y, width, height, ellipse, radius }:
   * a concave fillet's circle). Detached, the box with its far corners
   * rounded as drawn and its near ones `near` ({ start, end }).
   */
  function blurRegion(s, m, w, h, dx, dy, near) {
    const R = s.filletRadius, Rs = m.startAttachR, Re = m.endAttachR, half = m.half, L = m.alongLength, back = m.back;
    const outer = r => r > 0 ? r + half : 0;
    const far = m.farV + half;
    // Edge-local pieces: u, v, along, deep, corner radii (start/end, far/
    // near) and circles cut out ({ u, v, r }: the centre)
    const pieces = [];
    if (s.detached) {
      pieces.push({
        "u": m.startMargin,
        "v": m.boxStart,
        "along": s.boxAlong,
        "deep": s.boxDepth,
        "startFar": outer(m.startCornerRadius),
        "endFar": outer(m.endCornerRadius),
        "startNear": near?.start ?? 0,
        "endNear": near?.end ?? 0
      });
    } else {
      // The box, back to the backfill's far side
      const u0 = m.startFilleted ? m.startMargin : 0, u1 = m.endFilleted ? L - m.endMargin : L;
      pieces.push({
        "u": u0,
        "v": -back,
        "along": u1 - u0,
        "deep": back + far,
        "startFar": s.startJoined ? 0 : outer(m.startCornerRadius),
        "endFar": s.endJoined ? 0 : outer(m.endCornerRadius)
      });
      if (back > 0)
        pieces.push({
          "u": 0,
          "v": -back,
          "along": L,
          "deep": back
        });
      // The attach edge's fillets: their squares less the circle beyond
      // their arc (out to the stroke's outer side, towards its centre)
      if (m.startFilleted && m.startMargin > 0)
        pieces.push({
          "u": 0,
          "v": 0,
          "along": m.startMargin,
          "deep": half + Rs,
          "cuts": [
            {
              "u": m.sideU - Rs,
              "v": half + Rs,
              "r": Rs - half
            }
          ]
        });
      if (m.endFilleted && m.endMargin > 0)
        pieces.push({
          "u": L - m.endMargin,
          "v": 0,
          "along": m.endMargin,
          "deep": half + Re,
          "cuts": [
            {
              "u": m.farSideU + Re,
              "v": half + Re,
              "r": Re - half
            }
          ]
        });
      // A joined end's fillet curving from the far wall into what it joins
      if (s.startJoined && !m.startStraightJoin)
        pieces.push({
          "u": 0,
          "v": m.farV,
          "along": half + R,
          "deep": R,
          "cuts": [
            {
              "u": half + R,
              "v": m.farV + R,
              "r": R - half
            }
          ]
        });
      if (s.endJoined && !m.endStraightJoin)
        pieces.push({
          "u": L - half - R,
          "v": m.farV,
          "along": half + R,
          "deep": R,
          "cuts": [
            {
              "u": L - half - R,
              "v": m.farV + R,
              "r": R - half
            }
          ]
        });
    }
    const out = pieces.filter(p => p.along > 0 && p.deep > 0).map(p => {
      const r = rectFrom(s.edge, w, h, back, p.u, p.v, p.along, p.deep);
      const piece = Object.assign({}, r, {
        "topLeft": 0,
        "topRight": 0,
        "bottomLeft": 0,
        "bottomRight": 0,
        "cuts": (p.cuts ?? []).filter(c => c.r > 0).map(c => {
          const at = toItem(s.edge, w, h, back, c.u, c.v);
          return {
            "x": at.x - c.r,
            "y": at.y - c.r,
            "width": c.r * 2,
            "height": c.r * 2,
            "ellipse": true,
            "radius": 0
          };
        })
      });
      // Each corner's radius onto the item corner it lands on
      const corner = (u, v, radius) => {
        if (!(radius > 0))
          return;
        const at = toItem(s.edge, w, h, back, u, v);
        const left = Math.abs(at.x - r.x) < Math.abs(at.x - (r.x + r.width));
        const top = Math.abs(at.y - r.y) < Math.abs(at.y - (r.y + r.height));
        piece[(top ? "top" : "bottom") + (left ? "Left" : "Right")] = radius;
      };
      corner(p.u, p.v + p.deep, p.startFar);
      corner(p.u + p.along, p.v + p.deep, p.endFar);
      corner(p.u, p.v, p.startNear);
      corner(p.u + p.along, p.v, p.endNear);
      return piece;
    });
    return placeRegion(out, dx ?? 0, dy ?? 0, {
      "x": 0,
      "y": 0,
      "width": w,
      "height": h
    });
  }

  /**
   * Blur region pieces (blurRegion's) moved by `dx`/`dy` and cut to `clip`
   * ({ x, y, width, height }, null for none), in whole pixels (a region's):
   * a piece cut short keeps its corners' radii, no bigger than it is.
   */
  function placeRegion(pieces, dx, dy, clip) {
    const out = [];
    for (const p of pieces) {
      let x0 = p.x + dx, y0 = p.y + dy, x1 = x0 + p.width, y1 = y0 + p.height;
      if (clip) {
        x0 = Math.max(x0, clip.x);
        y0 = Math.max(y0, clip.y);
        x1 = Math.min(x1, clip.x + clip.width);
        y1 = Math.min(y1, clip.y + clip.height);
      }
      x0 = Math.floor(x0);
      y0 = Math.floor(y0);
      x1 = Math.ceil(x1);
      y1 = Math.ceil(y1);
      if (x1 <= x0 || y1 <= y0)
        continue;
      const most = Math.floor(Math.min(x1 - x0, y1 - y0) / 2);
      const radius = r => Math.min(most, Math.round(r ?? 0));
      out.push({
        "x": x0,
        "y": y0,
        "width": x1 - x0,
        "height": y1 - y0,
        "topLeft": radius(p.topLeft),
        "topRight": radius(p.topRight),
        "bottomLeft": radius(p.bottomLeft),
        "bottomRight": radius(p.bottomRight),
        "cuts": (p.cuts ?? []).map(c => ({
              "x": Math.round(c.x + dx),
              "y": Math.round(c.y + dy),
              "width": Math.round(c.width),
              "height": Math.round(c.height),
              "ellipse": c.ellipse === true,
              "radius": Math.round(c.radius ?? 0)
            }))
      });
    }
    return out;
  }
}
