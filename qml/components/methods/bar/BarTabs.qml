pragma Singleton
import QtQuick

// Tabs (the look's shape `tab`): a widget's background reaching from it out
// to the outer edge of what it sits on, its outer corners square or flared
// (a concave fillet), its inner ones rounded. The fillet a bar's tabs share
// (tabFillet), a tab's shape (tab), what bounds its ends (tabLimits), how
// far its content moves across (tabShift), and its two sides' points
// (sides), which BarOutlines draws, and where they reach across a bar
// (tabEdge). A cap's points down one end (capPoints, capPoint) are here
// too: a tab's side where its cap isn't a tab's is them, and BarOutlines
// draws every background's caps from them.
QtObject {
  id: root

  // The one fillet radius every flared tab on a bar takes (tabCorners
  // flared; 0 square), on both sides, a run's ends included, so all its
  // tabs look alike: the inner corners' radius, but no more than half the
  // configured gap between widgets (`spacing`: two neighbours' fillets
  // then meet in it, never crossing) nor the room at the ends where a
  // fillet sits (`endRoom`, BarEnds.tabEndRoom). From config alone, never
  // the gaps as drawn: a gap a spacer widens changes nothing.
  function tabFillet(input) {
    const {
      radius,
      thickness,
      corners,
      spacing,
      endRoom
    } = input;
    if (corners !== "flared")
      return 0;
    return Math.max(0, Math.min(radius, thickness / 2, spacing / 2, endRoom));
  }

  // A box's tab on `barConfig` (an enriched bar config: its look's shape, its
  // radius, thickness and edge), its ends bounded by `limits` (tabLimits),
  // or null where the look's shape isn't a tab
  function barTab(barConfig, limits) {
    const shape = barConfig.look.shape;
    return shape.name === "tab" ? root.tab({
      "radius": barConfig.radius,
      "thickness": barConfig.thickness,
      "fillet": shape.tabFillet,
      "outerStart": !(barConfig.right || barConfig.bottom),
      "limits": limits
    }) : null;
  }

  // A tab (widgetShape tab) reaches from the widget out to the outer edge
  // of what it sits on, where its sides meet that edge squarely or with a
  // concave fillet of `fillet` (tabFillet); its inner corners take the
  // widget radius, at most half the bar's `thickness`. `limits` [start,
  // end] (tabLimits) are what bounds each end along the bar, or null: an
  // end nearer a bound than its corner's radius takes that corner's curve
  // on its outer corner instead of a fillet. `outerStart`: the outer edge
  // is at the start of `across` (a top or left bar).
  // -> { outerStart, radius, start: { fillet, corner }, end } (corner:
  // { radius, gap } or null), an outline spec's `tab` (BarShapes.outline)
  function tab(input) {
    const {
      radius,
      thickness,
      fillet,
      outerStart,
      limits
    } = input;
    const r = Math.max(0, Math.min(radius, thickness / 2));
    const end = limit => {
      const gap = Math.max(0, limit?.gap ?? 0);
      if (limit && gap < limit.radius)
        return {
          "fillet": 0,
          "corner": {
            "radius": limit.radius,
            "gap": gap
          }
        };
      return {
        "fillet": fillet,
        "corner": null
      };
    };
    return {
      "outerStart": outerStart,
      "thickness": thickness,
      "radius": r,
      "start": end(limits?.[0] ?? null),
      "end": end(limits?.[1] ?? null)
    };
  }

  // How far across a tab's content (and the separator marks between tabs)
  // moves to sit centred in the tab: half its `reach` past the widget,
  // toward the edge it hangs from (`outerFar`: past the far side, a bottom
  // or right bar), whole pixels
  function tabShift(reach, outerFar) {
    return Math.round(reach / 2) * (outerFar ? 1 : -1);
  }

  // A tab's `reach` past the widget across, toward the edge it hangs from
  // (`outerFar`: past the far side): { near, far }, how far it reaches
  // before the widget's near side and past its far one (BarShapes.boxRect's)
  function reachAcross(reach, outerFar) {
    return {
      "near": outerFar ? 0 : reach,
      "far": outerFar ? reach : 0
    };
  }

  // What bounds a tab running `start` to `end` along the bar at each end:
  // the inner side of the surface it hangs from, from `bounds` [{ start,
  // end, startCornerRadius, endCornerRadius }] (the curves of its corners at each of
  // its ends: an island's, the rounded border's), as tab's `limits`:
  // [{ gap, radius }, …], or null where none holds it, an end no nearer
  // its bound than the curve's radius included (tab draws it as with
  // none), so the limits only change where they change the tab
  function tabLimits(start, end, bounds) {
    const middle = (start + end) / 2;
    const bound = (bounds ?? []).find(b => b.start <= middle && middle <= b.end) ?? null;
    if (!bound)
      return [null, null];
    const limit = (gap, radius) => gap < radius ? {
        "gap": gap,
        "radius": radius
      } : null;
    return [limit(start - bound.start, bound.startCornerRadius), limit(bound.end - end, bound.endCornerRadius)];
  }

  // A point of a cap's line (capPoints'): { x, y, arc }, arc null when it has none
  function capPoint(x, y, arc) {
    return {
      "x": x,
      "y": y,
      "arc": arc ?? null
    };
  }

  // A cap's points down one end, top to bottom: { x, y, arc } with x in
  // from that end and arc { r, sweep } (sweep as drawn at the far end of
  // a horizontal bar) on the way into the point, for a cap `depth` across and `capLength` long
  // with round corners of `radius`. A slant is the one cap that differs
  // at the start: a parallelogram leans the same way at both.
  function capPoints(input) {
    const {
      cap,
      atStart,
      depth,
      capLength,
      radius
    } = input;
    const p = root.capPoint;
    switch (cap) {
    case "round":
      if (radius <= 0)
        return [p(0, 0), p(0, depth)];
      return [p(radius, 0), p(0, radius, {
          "r": radius,
          "sweep": 1
        }), p(0, depth - radius), p(radius, depth, {
          "r": radius,
          "sweep": 1
        })];
    case "capsule":
      return [p(depth / 2, 0), p(depth / 2, depth, {
          "r": depth / 2,
          "sweep": 1
        })];
    case "arrowOut":
      return [p(capLength, 0), p(0, depth / 2), p(capLength, depth)];
    case "arrowIn":
      return [p(0, 0), p(capLength, depth / 2), p(0, depth)];
    case "slant":
      return atStart ? [p(capLength, 0), p(0, depth)] : [p(0, 0), p(capLength, depth)];
    case "roundOut":
      return [p(capLength, 0), p(capLength, depth, {
          "r": depth / 2,
          "sweep": 1
        })];
    case "roundIn":
      return [p(0, 0), p(0, depth, {
          "r": depth / 2,
          "sweep": 0
        })];
    case "curve":
      // An arc through both corners bulging `capLength` out at the middle
      return [p(capLength, 0), p(capLength, depth, {
          "r": capLength > 0 ? (depth * depth / 4 + capLength * capLength) / (2 * capLength) : depth,
          "sweep": 1
        })];
    default:
      return [p(0, 0), p(0, depth)];
    }
  }

  // A side of a tab that isn't a tab's (a merged run's flat middle,
  // split's divider), as sides' points from its outer edge in: the cap's
  // (capPoints),
  // a cap `depth` across and `capLength` long, turned over when the outer edge is at the
  // far side (`flip`), each arc kept on the later point with its sweep as
  // drawn down the item (`down`)
  function _sideCap(cap, atStart, depth, capLength, flip) {
    const pts = root.capPoints({
      "cap": cap,
      "atStart": atStart,
      "depth": depth,
      "capLength": capLength,
      "radius": 0
    });
    // capPoints' sweeps: a tail's as drawn down it, a head's as drawn up
    const downOf = sweep => atStart ? 1 - sweep : sweep;
    const arcs = pts.map(q => q.arc ? {
        "r": q.arc.r,
        "down": downOf(q.arc.sweep)
      } : null);
    const out = pts.map((q, k) => ({
          "x": q.x,
          "y": flip ? depth - q.y : q.y,
          "arc": null
        }));
    if (!flip) {
      out.forEach((q, k) => q.arc = arcs[k]);
      return out;
    }
    // Reversed: the arc between k - 1 and k now leads into k - 1
    out.forEach((q, k) => q.arc = arcs[k + 1] ?? null);
    return out.reverse();
  }

  // A tab's two sides (BarOutlines.path with a `tab`), in outline spec
  // `outline`'s tab (BarShapes.outline), each from the outer edge in, as
  // { x in from its end, y down from the outer edge, arc into it }, and
  // a pen putting them in item coordinates: drawn as if the outer edge
  // were at the top, then flipped across when it's at the far side, and
  // swapped on a vertical bar (each a reflection, which flips the arcs).
  // The sides lie `inset` in, but the outer edge keeps none, nor an open
  // end (the spec's `startOpen`/`endOpen`). `grow` moves
  // the lines that far in from the shape's own while round corners keep
  // their centres (a double outline's lines, BarOutlines.offsetPath): the inner
  // corners' radius less it, a fillet's or a bound's curve's more or less.
  function sides(outline, inset, grow) {
    const length = outline.length, depth = outline.depth, vertical = outline.vertical, tab = outline.tab;
    const h = Math.max(0, depth - inset);
    const along0 = outline.startOpen ? 0 : inset;
    const along1 = outline.endOpen ? 0 : inset;
    const room = Math.max(0, length - along0 - along1);
    const r = Math.max(0, Math.min(tab.radius - grow, room / 2, h / 2));
    const flip = !tab.outerStart;
    const geometry = {
      "depth": h,
      "r": r,
      "grow": grow,
      "flip": flip,
      "room": room,
      "thickness": tab.thickness
    };
    const pt = uv => vertical ? `${uv[1]} ${uv[0]}` : `${uv[0]} ${uv[1]}`;
    const fillet = (cap, end) => cap === "tab" && !end.corner && end.fillet > 0;
    const alongAt = (q, atEnd) => atEnd ? length - along1 - q.x : along0 + q.x;
    const acrossAt = q => flip ? depth - q.y : q.y;
    const at = (q, atEnd) => pt([alongAt(q, atEnd), acrossAt(q)]);
    return {
      "head": root._side(geometry, outline.startCap, tab.start, true),
      "tail": root._side(geometry, outline.endCap, tab.end, false),
      // A side begins in a flared fillet (its first two points), and how
      // long the inner side is between the sides' insets
      "headFillet": fillet(outline.startCap, tab.start),
      "tailFillet": fillet(outline.endCap, tab.end),
      "room": room,
      "at": at,
      // A step to a point, along `arc` (the side's own, into it) drawn
      // the way the side runs (`inward`: from the outer edge in) at its
      // start or end: convex corners turn one way, fillets the other
      "lineTo": (q, atEnd, arc, inward) => {
        const xy = at(q, atEnd);
        if (!arc)
          return `L ${xy} `;
        // A cap's own arc (_sideCap) keeps its sweep as drawn
        // downwards in the item; the rest turn by their side, the start's
        // drawn in and the end's out alike (mirrored and reversed), the
        // other way round reversed
        const down = inward !== flip;
        let own = (!arc.convex !== flip) !== (inward === atEnd) ? 1 : 0;
        if (arc.down !== undefined)
          own = down ? arc.down : 1 - arc.down;
        return `A ${arc.r} ${arc.r} 0 0 ${own ^ (vertical ? 1 : 0)} ${xy} `;
      }
    };
  }

  // One side of a tab (sides') at the start (`atStart`) or the end, ending
  // in the cap `cap` and the tab's `end` ({ fillet, corner }): its points
  // from the outer edge in, in the geometry `g` sides works out ({ depth, r,
  // grow, flip, room, thickness })
  function _side(g, cap, end, atStart) {
    if (cap !== "tab")
      return root._sideCap(cap, atStart, g.depth, BarShapes.capLength(cap, g.thickness), g.flip);
    const p = root.capPoint;
    const out = [];
    const corner = end.corner;
    if (corner) {
      // The bound's curve: it runs from the outer edge, its radius in
      // from the bound, round to where it crosses this side (its centre
      // kept: `grow` takes its radius in, the gap stays)
      const R = Math.max(0, corner.radius - g.grow);
      const off = R - corner.gap;
      const along = Math.min(off, g.room / 2);
      const down = Math.min(g.depth - g.r, R - Math.sqrt(Math.max(0, R * R - off * off)));
      out.push(p(along, 0), p(0, down, {
        "r": R,
        "convex": true
      }));
    } else if (end.fillet > 0) {
      // A concave fillet: a quarter circle out into the outer edge, or
      // with `grow` its centre's circle that much wider, from where it
      // crosses that edge
      const f = Math.min(end.fillet, g.depth - g.r);
      const F = f + g.grow;
      out.push(p(-F + Math.sqrt(Math.max(0, F * F - f * f)), 0), p(0, f, {
        "r": F,
        "convex": false
      }));
    } else {
      out.push(p(0, 0));
    }
    if (g.r > 0)
      out.push(p(0, g.depth - g.r), p(g.r, g.depth, {
        "r": g.r,
        "convex": true
      }));
    else
      out.push(p(0, g.depth));
    return out;
  }

  /**
   * Where a tab (widgetShape tab) reaches out to across a bar, in from its
   * window's outer edge: the outer edge of what its widgets sit on, inside
   * any stroke there. A solid bar's is its window's edge (the screen edge,
   * or the bar outside it). A pill bar on the border reaches back over the
   * frame, its pills one with it, so its tabs run to the screen edge too.
   * Any other bar inside the border lies on a stroke (the border's, or a
   * bar's outside it): its tabs stop inside it. A floating bar's reach its
   * island's stroke. With the border off a transparent bar's run to the
   * screen edge. `barConfig`: an enriched bar (with BarStacks.placeStack's stripCover).
   */
  function tabEdge(barConfig, borderWidth) {
    if (barConfig.island)
      return barConfig.islandNear + borderWidth;
    if (barConfig.insideBorder && !(barConfig.stripCover > 0))
      return borderWidth;
    return 0;
  }
}
