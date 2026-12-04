pragma Singleton
import QtQuick

// The shapes bar widget backgrounds take (the look's shape: a name, and a
// slanted or arrow widget's or run's ends), alone or in runs (the look's
// grouping): which cap each end of a widget gets, how much room its
// content keeps clear of them, where a box lies past its item (boxRect),
// and whether a point lies in it, and where a bar's accent line starts
// across it (accentInset). Lengths run along the bar, `across` is the
// widget's thickness. Tabs are BarTabs, outlines as SVG paths
// BarOutlines, a widget's parts laid out as cells BarCells. Shape helpers
// read the look's resolved fields (look.shape, look.grouping, its traits),
// never its style's name.
//
// Caps: flat, round (the widget radius), capsule (half the thickness),
// arrowOut/arrowIn (a point or a notch), slant (a parallelogram's side),
// roundOut/roundIn (a half circle bulging out or in), curve (a shallow
// arc bulging out: split's divider), tab (a tab's side: BarTabs).
// Powerline segments
// overlap: each after the first reaches back under the one before it (or,
// when fills don't hide what's under them, meets its cap edge to edge).
// The content's extent across the bar is declared from config
// (`contentAcross`), never measured from the live item, so it can't feed
// back into the layout.
QtObject {
  id: root

  // How far a cap reaches in along the bar
  function depth(cap, across) {
    switch (cap) {
    case "arrowOut":
    case "arrowIn":
    case "roundOut":
    case "roundIn":
      return across / 2;
    case "slant":
      return across / 3;
    case "curve":
      return across / 4;
    default:
      return 0;
    }
  }

  // The cap a split widget's icon part ends in, where the label's part
  // starts (Bars[].splitDivider): match takes the shape's own (slanted,
  // an arrow), else straight
  function dividerCap(shape, divider) {
    switch (divider === "match" ? shape : divider) {
    case "slant":
      return "slant";
    case "arrow":
      return "arrowOut";
    case "curve":
      return "curve";
    default:
      return "flat";
    }
  }

  // The gap a split widget keeps between its icon part and its label:
  // joined, its padding either side of the divider (`cap`, dividerCap)
  // and the divider's depth; a badge (`icon` "badge") reaches `badgePad`
  // round the icon, then the usual `spacing`
  function splitRoom(icon, cap, across, padding, spacing, badgePad) {
    return icon === "badge" ? spacing + badgePad : padding * 2 + root.depth(cap, across);
  }

  // Whether an icon-and-label widget shows an icon part and a label part
  // apart. Only a widget showing an icon part and a label splits (one with
  // no icon doesn't): it has a `splitRoom` (>= 0, -1 for none) and both parts. The
  // icon part is the icon, or a lead graphic drawn before it; the label part
  // is the text, or a lead graphic drawn after the icon (`leadAfterIcon`:
  // ticker and stacked text). `leadRoom` is the lead graphic's room (0 for
  // none).
  function iconTextSplit(hasIcon, hasText, leadRoom, leadAfterIcon, splitRoom) {
    const hasIconPart = hasIcon || (leadRoom > 0 && !leadAfterIcon);
    const hasLabelPart = hasText || (leadRoom > 0 && leadAfterIcon);
    return splitRoom >= 0 && hasLabelPart && hasIconPart;
  }

  // A split widget's icon part, `head` long from `start` along it, and
  // the gap of `room` after it: { at: the gap's middle along the bar,
  // part: what the icon part holds, `size` across round `middle` }, in the
  // widget's coordinates (BarWidgetHost.split)
  function splitPart(vertical, start, head, room, middle, size) {
    return {
      "at": start + head + room / 2,
      "part": vertical ? Qt.rect(middle - size / 2, start, size, head) : Qt.rect(start, middle - size / 2, head, size)
    };
  }

  // The cap a box starting where one ended in `cap` (a split divider)
  // starts with: an arrow's point is notched, the others fit the same
  function followingCap(cap) {
    return cap === "arrowOut" ? "arrowIn" : cap;
  }

  // A run's own ends by `shape` (the look's: its name, and a slant's or
  // arrow's `ends`: shaped, pointed (an arrow's alone), rounded), [start,
  // end] (a lone widget's in separate)
  function _ends(shape) {
    const ends = shape.ends;
    if (ends === "rounded" && (shape.name === "slant" || shape.name === "arrow"))
      return ["round", "round"];
    switch (shape.name) {
    case "capsule":
      return ["capsule", "capsule"];
    case "slant":
      return ["slant", "slant"];
    case "arrow":
      return ends === "pointed" ? ["arrowOut", "arrowOut"] : ["arrowIn", "arrowOut"];
    case "tab":
      return ["tab", "tab"];
    default:
      return ["round", "round"];
    }
  }

  // Where powerline segments meet: [the earlier one's end, the later one's
  // start when it meets that edge to edge]
  function _joins(shape) {
    switch (shape) {
    case "slant":
      return ["slant", "slant"];
    case "arrow":
      return ["arrowOut", "arrowIn"];
    default:
      return ["roundOut", "roundIn"];
    }
  }

  // How far in from its edge an outline's stroke reaches (`outline`:
  // look.outline's { width, stroke }, or null for none): one line (an Ends
  // only mark's is the end's line, its arms along the sides), a double's
  // three (two lines a line apart)
  function strokeBand(outline) {
    if (!outline)
      return 0;
    return outline.stroke === "double" ? outline.width * 3 : outline.width;
  }

  // The stroke band a widget's box room keeps clear of, in the look's
  // `shape` (look.shape): its outline's strokeBand, 0 where no box is
  // drawn (`capped` false: an unboxed style) or it has no outline
  function boxBand(shape) {
    return shape?.capped ? strokeBand(shape.outline ?? null) : 0;
  }

  // Room content `content` high across, centred, keeps clear of a run's
  // end `cap` on a widget `across` thick (round caps of `radius`): how far
  // in from the end the inner edge of what's drawn there lies (the cap,
  // inset by an outline's `band`, strokeBand) at the content's edges
  // across, where it reaches furthest into the content's rows. In whole
  // pixels, so content inset by it stays on whole pixels.
  function _clearOf(cap, across, radius, band, content) {
    return Math.ceil(root._innerEdge(cap, across, radius, band, content) - 1e-6);
  }

  // _clearOf's inner edge, unrounded. A slant's or arrow's inset side
  // lies `band` square to it, further along the bar.
  function _innerEdge(cap, across, radius, band, content) {
    const half = across / 2;
    // From the middle out to the content's edge
    const off = Math.min(across, Math.max(0, content)) / 2;
    const d = root.depth(cap, across);
    switch (cap) {
    case "round":
    case "tab":
    case "capsule":
      {
        // Its corner's centre `r` in from the end and the side, the
        // stroke's inner edge `r - band` round it (BarOutlines.offsetPath)
        const r = cap === "capsule" ? half : Math.min(Math.max(0, radius ?? 0), half);
        const past = off - (half - r);
        if (past <= 0)
          return band;
        const inner = r - band;
        return past < inner ? r - Math.sqrt(inner * inner - past * past) : r;
      }
    case "slant":
      return d * (half + off) / across + band * Math.hypot(across, d) / across;
    case "arrowOut":
      return d * off / half + band * Math.hypot(half, d) / half;
    case "arrowIn":
      return d + band * Math.hypot(half, d) / half;
    default:
      return band;
    }
  }

  // Widget `index` of a run of `count`, `across` thick, its content
  // `content` high across (the tallest it shows, from the bar's sizes,
  // never measured: the whole thickness left out), in a look's `shape`
  // (look.shape: { name, ends, radius (its round caps'), outline
  // (look.outline: the stroke its run's ends draw, or null), capped
  // (false: no box is drawn at its ends, so its content keeps no room
  // there) }; a radius or outline it leaves out is none, a `capped`
  // true), `grouping` (look.grouping) and `opaque` (its `opaque` trait):
  // { startCap, endCap, shownStart, levelStartCap, levelEndCap, back,
  // lead, trail, startSeam, endSeam }. `back` is how far its background
  // reaches back under the one before; `lead`/`trail` the room its
  // content keeps at each end: at the run's ends clear of its cap and
  // stroke at the content's edges (_clearOf). In a merged run only the
  // run's ends have caps (the run is one background). `opaque`: the fill hides
  // what's under it, so a powerline segment can start square beneath the
  // one before instead of fitting against it. `startSeam`/`endSeam`: that end meets a
  // neighbour's edge to edge, so an outline there is drawn on the seam
  // (see path). `shownStart`: the start as it shows, where the cap before
  // covers a square start: the shape it's outlined and hit-tested in.
  // `levelStartCap`/`levelEndCap`: the caps a level (the pill style) is
  // drawn in: the widget's own, but in a merged run the ones it would have
  // alone, so a pill looks the same merged as separate.
  //
  // A powerline segment shows from the cap before it, which reaches into
  // its first `join` px, to its own end cap: on average half a join
  // earlier than its box at each joined end. Its content keeps that much
  // more room at the end, so it sits centred on what shows.
  function segment(shape, grouping, opaque, index, count, across, content) {
    const ends = root._ends(shape);
    const joins = root._joins(shape.name);
    const alone = grouping === "separate";
    const first = alone || index === 0;
    const last = alone || index === count - 1;
    const powerline = grouping === "powerline";
    const join = root.depth(joins[0], across);
    let shift = 0;
    if (powerline && !first)
      shift += join / 2;
    if (powerline && !last)
      shift += join / 2;
    let startCap = "flat", shownStart = "flat", endCap = "flat";
    if (first) {
      startCap = ends[0];
      shownStart = ends[0];
    } else if (powerline) {
      shownStart = joins[1];
      if (!opaque)
        startCap = joins[1];
    }
    if (last)
      endCap = ends[1];
    else if (powerline)
      endCap = joins[0];
    const mergedLook = grouping === "merged";
    const band = root.strokeBand(shape.outline ?? null);
    const clear = cap => shape.capped === false ? 0 : root._clearOf(cap, across, shape.radius, band, content ?? across);
    return {
      "startCap": startCap,
      "shownStart": shownStart,
      "endCap": endCap,
      "levelStartCap": mergedLook ? ends[0] : startCap,
      "levelEndCap": mergedLook ? ends[1] : endCap,
      "back": !first && powerline ? join : 0,
      "lead": first ? clear(ends[0]) : 0,
      "trail": (last ? clear(ends[1]) : 0) + shift,
      "startSeam": !first && powerline && !opaque,
      "endSeam": !last && powerline && !opaque
    };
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
  // a horizontal bar) on the way into the point, for a cap `across` across and `depth` deep
  // with round corners of `radius`. A slant is the one cap that differs
  // at the start: a parallelogram leans the same way at both.
  function capPoints(cap, atStart, across, depth, radius) {
    const p = root.capPoint;
    switch (cap) {
    case "round":
      if (radius <= 0)
        return [p(0, 0), p(0, across)];
      return [p(radius, 0), p(0, radius, {
          "r": radius,
          "sweep": 1
        }), p(0, across - radius), p(radius, across, {
          "r": radius,
          "sweep": 1
        })];
    case "capsule":
      return [p(across / 2, 0), p(across / 2, across, {
          "r": across / 2,
          "sweep": 1
        })];
    case "arrowOut":
      return [p(depth, 0), p(0, across / 2), p(depth, across)];
    case "arrowIn":
      return [p(0, 0), p(depth, across / 2), p(0, across)];
    case "slant":
      return atStart ? [p(depth, 0), p(0, across)] : [p(0, 0), p(depth, across)];
    case "roundOut":
      return [p(depth, 0), p(depth, across, {
          "r": across / 2,
          "sweep": 1
        })];
    case "roundIn":
      return [p(0, 0), p(0, across, {
          "r": across / 2,
          "sweep": 0
        })];
    case "curve":
      // An arc through both corners bulging `depth` out at the middle
      return [p(depth, 0), p(depth, across, {
          "r": depth > 0 ? (across * across / 4 + depth * depth) / (2 * depth) : across,
          "sweep": 1
        })];
    default:
      return [p(0, 0), p(0, across)];
    }
  }

  // An outline spec (what BarOutlines draws and BarTabs' sides lie in):
  // a background `length` along the bar and `across` it (on a vertical bar
  // the length runs down), round caps of `radius`, its `startCap` and
  // `endCap`; `startSeam`/`endSeam`: that end meets a powerline
  // neighbour edge to edge (segment's); `tab`: a tab's shape (BarTabs.tab)
  // or null; `startOpen`/`endOpen`: a merged run carries on past that end
  // into the next section's, drawn apart. What `options` leaves out is 0, false
  // or null.
  function outline(options) {
    return {
      "length": options.length ?? 0,
      "across": options.across ?? 0,
      "radius": options.radius ?? 0,
      "startCap": options.startCap ?? "flat",
      "endCap": options.endCap ?? "flat",
      "vertical": options.vertical === true,
      "startSeam": options.startSeam === true,
      "endSeam": options.endSeam === true,
      "tab": options.tab ?? null,
      "startOpen": options.startOpen === true,
      "endOpen": options.endOpen === true
    };
  }

  // Where a box drawn for an item at `rect` ({ x, y, width, height }, in
  // the coordinates it's placed in) lies: `back` further back along the
  // bar (under a powerline neighbour), `onward` further on past its end
  // (a merged run carrying on into the next section's), and across out
  // `reachNear` before its near side and `reachFar` past its far one (a
  // tab's reach to its edge): { x, y, width, height }. A widget's or run's
  // background, a widget's hit area and its parts' clip, and a cell's box
  // as a segment are each this rect.
  function boxRect(rect, back, reachNear, reachFar, vertical, onward) {
    const on = onward ?? 0;
    return {
      "x": rect.x - (vertical ? reachNear : back),
      "y": rect.y - (vertical ? back : reachNear),
      "width": rect.width + (vertical ? reachNear + reachFar : back + on),
      "height": rect.height + (vertical ? back + on : reachNear + reachFar)
    };
  }

  // How far in from its end a cap's edge lies at `acrossAt` across (0 to `across`)
  function _reach(cap, atStart, acrossAt, across) {
    const d = root.depth(cap, across);
    const r = across / 2;
    const off = Math.abs(acrossAt - r);
    const chord = Math.sqrt(Math.max(0, r * r - off * off));
    switch (cap) {
    case "slant":
      return atStart ? d * (1 - acrossAt / across) : d * acrossAt / across;
    case "arrowOut":
      return d * off / r;
    case "arrowIn":
      return d * (1 - off / r);
    case "roundOut":
    case "capsule":
      return r - chord;
    case "roundIn":
      return chord;
    case "curve":
      {
        const R = d > 0 ? (r * r + d * d) / (2 * d) : 0;
        return d > 0 ? R - Math.sqrt(Math.max(0, R * R - off * off)) : 0;
      }
    default:
      return 0;
    }
  }

  // Whether a point `along` along and `acrossAt` across a background `length` by
  // `across` lies inside its caps (corners of round caps count as inside)
  function contains(along, acrossAt, length, across, startCap, endCap) {
    if (acrossAt < 0 || acrossAt > across || along < 0 || along > length)
      return false;
    return along >= root._reach(startCap, true, acrossAt, across) && along <= length - root._reach(endCap, false, acrossAt, across);
  }

  // How far a divider drawn between a section's widgets (WidgetGroup's
  // SeparatorMark) reaches across the bar
  function dividerLength(style, thickness) {
    return thickness * (style === "chevron" ? 0.6 : 0.5);
  }

  // The gap between a section's widgets with such a divider in each: the
  // room it takes along the bar (a slash leans 20°; a chevron's glyph is
  // about 0.3 of its size), with `margin` to the widget either side.
  // `stroke` is the divider's own thickness, `thickness` the bar's.
  function dividerGap(style, stroke, thickness, margin) {
    const length = root.dividerLength(style, thickness);
    const lean = 20 * Math.PI / 180;
    const along = {
      "line": stroke,
      "dot": stroke * 2,
      "slash": length * Math.sin(lean) + stroke * Math.cos(lean),
      "chevron": length * 0.3
    }[style] ?? 0;
    return Math.ceil(along) + 2 * margin;
  }

  /**
   * How far in from a bar's window's outer edge its accent line (its
   * look's accentLine: { side, width }, or null) starts across it, inside
   * whatever stroke is there. Along the outer edge: a floating bar's
   * inside its island's stroke; a pill bar's past the frame it reaches
   * back over (stripCover) and the stroke it overlaps; a bar inside the
   * border inside the border's stroke; else at the edge. Along the inner
   * edge, its width back from it: a pill bar's from its pills' far stroke
   * (pillDepth), a solid or floating bar's from its own stroke there, a
   * transparent bar's from its extent. `barConfig`: an enriched bar (with
   * BarStacks.placeStack's stripCover).
   */
  function accentInset(barConfig, borderWidth) {
    const line = barConfig.look.accentLine;
    const width = line?.width ?? 0;
    if (line?.side === "outer") {
      if (barConfig.island)
        return barConfig.islandNear + borderWidth;
      if (barConfig.pills)
        return barConfig.stripCover + barConfig.overlap;
      return barConfig.insideBorder ? borderWidth : 0;
    }
    if (barConfig.pills)
      return barConfig.pillDepth - borderWidth - width;
    return barConfig.depth - width - (barConfig.solid || barConfig.island ? borderWidth : 0);
  }
}
