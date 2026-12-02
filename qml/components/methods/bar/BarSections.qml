pragma Singleton

import QtQuick

// The sections on the bar (pure): where left, center and right lie, the gaps
// and joins at their boundaries, each section's room, and which widgets hide
// when the bar overflows. Calls BarSizes, never back. A joined boundary
// (sectionJoins) keeps the gap between a section's widgets (`groupSpacing`:
// none in a powerline, a separator mark's room with marks on) instead of the
// gap between sections (boundaryGaps), so the two sections' runs read as
// one. A join is decided from the config's shape and what each widget shows,
// never from where things land, and never moves the center's centered group
// under `lockCenter`.
QtObject {
  id: root

  // Where the center section starts so that its content, without the
  // dividers at its ends (`hang`, from edgeHang), sits centered, kept
  // between `lo` and `hi`
  function _centerStart(c, length, lo, hi, hang) {
    const skew = ((hang?.trail ?? 0) - (hang?.lead ?? 0)) / 2;
    return Math.max(lo, Math.min((length - c) / 2 + skew, hi));
  }

  // A bar with `lockCenter` as layoutSections, sectionRooms and
  // overflowHidden all see it: what's centered and the room beside it.
  // The center (`center`: its preferred length) at its full size (at most
  // the room between the margins), dead center but for its dividers
  // (`hang`), kept inside the margins; with spacers (`centerParts`),
  // its pinned group is what's centered, its outer groups
  // (`lead`, `trail`) at full size on the halves beside it. `g` is the
  // gaps as _gaps gives them. -> { split, start, length (what's
  // centered), lead, trail, halves: [left, right] (from the bar's end to
  // what's centered), gaps: [left, right] (a side's gap to the section
  // beside it) }
  function _lockedCenter(center, length, m0, m1, g, hang, centerParts) {
    const split = center > 0 && !!centerParts && centerParts.leadFills + centerParts.trailFills > 0;
    const c = Math.min(split ? centerParts.core : center, Math.max(0, length - m0 - m1));
    const start = root._centerStart(c, length, m0, length - m1 - c, split ? null : hang);
    return {
      "split": split,
      "start": start,
      "length": c,
      "lead": split ? centerParts.lead : 0,
      "trail": split ? centerParts.trail : 0,
      "halves": [start - m0, length - m1 - start - c],
      "gaps": center > 0 ? [g.lc, g.cr] : [g.lr, g.lr]
    };
  }

  // A margin as [start, end]: one number for both ends, or a pair
  function _margins(margin) {
    return Array.isArray(margin) ? margin : [margin, margin];
  }

  // A gap between sections as { lc, cr, lr } (left|center, center|right,
  // left|right with no center): one number for all, or boundaryGaps'
  function _gaps(gap) {
    return typeof gap === "number" ? {
      "lc": gap,
      "cr": gap,
      "lr": gap
    } : gap;
  }

  // The sum of `values`
  function _sum(values) {
    return values.reduce((a, b) => a + b, 0);
  }

  // A side's gap (`side` 0 or 2) to the section beside it, from the
  // sections' sizes: the center's when there is one, else the other side's
  function _sideGap(sizes, g, side) {
    if (sizes[1] > 0)
      return side === 0 ? g.lc : g.cr;
    return g.lr;
  }

  // The gaps of the sides with something in them (sizes beside the center
  // are > 0), each to the section beside it
  function _sideGapsTotal(sizes, g) {
    return root._sum([0, 2].filter(s => sizes[s] > 0).map(s => root._sideGap(sizes, g, s)));
  }

  // Sizes `p` if they fit `room`, else squeezed towards the minimums `m`,
  // else the minimums scaled down to whatever room there is
  function _fit(p, m, room) {
    room = Math.max(0, room);
    const sumPref = root._sum(p);
    const sumMin = root._sum(m);
    if (sumPref <= room)
      return p.slice();
    if (sumMin <= room) {
      const squeeze = (sumPref - room) / (sumPref - sumMin);
      return p.map((v, i) => v - (v - m[i]) * squeeze);
    }
    return m.map(v => sumMin > 0 ? v * room / sumMin : 0);
  }

  // Which section boundaries join (sectionJoins): `joinedGap` there, the
  // sections' own `gap` elsewhere. -> { lc, cr, lr }
  function boundaryGaps(joins, gap, joinedGap) {
    return {
      "lc": joins?.leftCenter ? joinedGap : gap,
      "cr": joins?.centerRight ? joinedGap : gap,
      "lr": joins?.leftRight ? joinedGap : gap
    };
  }

  // Which section boundaries join, from the sections' measures (left,
  // center, right: [{ pref, fill, divides }], a widget's own size without
  // its insets, which follow the joins): where a spacer pushed a widget
  // against the next section, a side's (a side with spacers reaches the
  // center, layoutSections) or the center's (pushing its outer groups out
  // to the sides, centerSplit). Its widget there then runs on into the
  // next section's: one merged background, one powerline chain, a
  // separator mark between them. A boundary no spacer pushes to never
  // joins, however close it's crowded; nor does one with a spacer or a
  // divider (a Separator) facing it. Widgets hidden for want of room count
  // as shown: what's hidden follows the gaps a join sets. Unlocked
  // (`lockCenter` false), a spacer anywhere packs the sections end to end
  // (layoutSections), so every boundary joins. -> { leftCenter,
  // centerRight, leftRight } (leftRight: no center)
  function sectionJoins(measures, lockCenter) {
    const shown = s => (measures?.[s] ?? []).filter(m => m.pref > 0 || !!m.fill);
    const sides = [0, 1, 2].map(s => shown(s));
    const filled = s => sides[s].some(m => !!m.fill);
    const widget = m => !!m && !m.fill && !m.divides;
    const first = s => sides[s][0], last = s => sides[s][sides[s].length - 1];
    const hasCenter = sides[1].some(m => m.pref > 0);
    const center = BarSizes.centerSplit(measures?.[1] ?? []);
    const packed = lockCenter === false && [0, 1, 2].some(filled);
    return {
      "leftCenter": hasCenter && (packed || filled(0) || center.leadFills > 0) && widget(last(0)) && widget(first(1)),
      "centerRight": hasCenter && (packed || filled(2) || center.trailFills > 0) && widget(last(1)) && widget(first(2)),
      "leftRight": !hasCenter && (filled(0) || filled(2)) && widget(last(0)) && widget(first(2))
    };
  }

  // Returns [{offset, length}] for each section (left, center, right)
  // along the main axis, from their preferred and minimum lengths. `margin`
  // is kept clear at the ends (one number for both, or [start, end]: a
  // bar's ends may meet different things, BarEnds) and `gap` between
  // adjacent non-empty sections (one number, or per boundary:
  // boundaryGaps). With `lockCenter`, the center section
  // always sits dead center at its full size and each side fits itself
  // into the room left on its own half; otherwise the center slides
  // towards the roomier side when crowded. `centerHang` (edgeHang) is left
  // out of what's centered. `fills` counts each section's spacers: a side
  // with any then stretches to the center's edge (or with no center, the
  // free room is shared between the sides by their spacer counts), its
  // spacers taking the room (allocate). They're laid out at their minimum
  // gaps first, so they never move the center.
  //
  // A center with spacers (`centerParts`) pushes its outer groups
  // out towards the sides and keeps its pinned group centered (dead
  // center with `lockCenter`); its section then also gets `leadShare` and
  // `trailShare`: the room its spacers before and after the pinned group
  // take (centerFillWeights).
  function layoutSections(pref, min, length, margin, gap, lockCenter, centerHang, fills, centerParts) {
    const [m0, m1] = root._margins(margin);
    const g = root._gaps(gap);
    const frame = lockCenter ? root._lockedCenter(pref[1], length, m0, m1, g, centerHang, centerParts) : null;
    const input = {
      "pref": pref,
      "min": min,
      "length": length,
      "m0": m0,
      "m1": m1,
      "g": g,
      "fills": fills,
      "centerHang": centerHang,
      "centerParts": centerParts,
      "frame": frame
    };
    const fitsWhole = root._sum(pref) + root._sideGapsTotal(pref, g) <= length - m0 - m1;
    if (!lockCenter && pref[1] > 0 && fitsWhole && root._sum([0, 1, 2].map(s => fills?.[s] ?? 0)) > 0)
      return root._packedSections(input);
    if (frame?.split)
      return root._splitSections(input);
    return root._centeredSections(input);
  }

  // layoutSections unlocked, with spacers anywhere: nothing is centered.
  // Every spacer on the bar takes an equal share of its free room and the
  // sections pack end to end (the center's spacers share its extent
  // equally, allocate's default).
  function _packedSections(input) {
    const {
      pref,
      length,
      m0,
      m1,
      g,
      fills
    } = input;
    const fl = fills?.[0] ?? 0, fc = fills?.[1] ?? 0, fr = fills?.[2] ?? 0;
    const each = (length - m0 - m1 - root._sum(pref) - root._sideGapsTotal(pref, g)) / (fl + fc + fr);
    const leftExtent = pref[0] + fl * each;
    const centerOffset = m0 + leftExtent + (pref[0] > 0 ? g.lc : 0);
    const centerExtent = pref[1] + fc * each;
    const rightOffset = centerOffset + centerExtent + (pref[2] > 0 ? g.cr : 0);
    return [
      {
        "offset": m0,
        "length": leftExtent
      },
      {
        "offset": centerOffset,
        "length": centerExtent
      },
      {
        "offset": rightOffset,
        "length": length - m1 - rightOffset
      }
    ];
  }

  // layoutSections locked, a center with spacers (centerParts): its pinned
  // part is what's centered, and each half of the bar, from its end to that
  // part, is shared out between the spacers in it, the side's and the
  // center's alike, equally.
  function _splitSections(input) {
    const {
      pref,
      min,
      length,
      m0,
      m1,
      fills,
      centerParts,
      frame
    } = input;
    // One half (`k`: 0 left, 1 right): the side and the center's part
    // beside it, its spacers (`sideFills`, `partFills`) sharing what's
    // free. -> { side: the side's extent, part: the center spacers'
    // share }
    const half = (k, part, partFills) => {
      const i = 2 * k, sideFills = fills?.[i] ?? 0, room = frame.halves[k];
      const gapThere = pref[i] > 0 ? frame.gaps[k] : 0;
      const free = room - pref[i] - gapThere - part;
      if (free < 0)
        return {
          "side": root._fit([pref[i]], [min[i]], room - gapThere - part)[0],
          "part": 0
        };
      const each = sideFills + partFills > 0 ? free / (sideFills + partFills) : 0;
      return {
        "side": pref[i] + sideFills * each,
        "part": partFills * each
      };
    };
    const left = half(0, centerParts.lead, centerParts.leadFills);
    const right = half(1, centerParts.trail, centerParts.trailFills);
    const centerOffset = frame.start - centerParts.lead - left.part;
    return [
      {
        "offset": m0,
        "length": left.side
      },
      {
        "offset": centerOffset,
        "length": centerParts.lead + left.part + frame.length + right.part + centerParts.trail,
        "leadShare": left.part,
        "trailShare": right.part
      },
      {
        "offset": length - m1 - right.side,
        "length": right.side
      }
    ];
  }

  // layoutSections for the rest: the sections beside their gaps, the
  // center dead center when locked (`frame`), else kept clear of the sides
  function _centeredSections(input) {
    const {
      pref,
      min,
      length,
      m0,
      m1,
      g,
      fills,
      centerHang,
      frame
    } = input;
    const fl = fills?.[0] ?? 0, fr = fills?.[2] ?? 0;
    let l, c, r, centerStart;
    if (frame) {
      c = frame.length;
      centerStart = frame.start;
      // Each side alone on its half, a gap short of the center
      const side = k => pref[2 * k] > 0 ? frame.gaps[k] : 0;
      l = root._fit([pref[0]], [min[0]], frame.halves[0] - side(0))[0];
      r = root._fit([pref[2]], [min[2]], frame.halves[1] - side(1))[0];
    } else {
      [l, c, r] = root._fit(pref, min, length - m0 - m1 - root._sideGapsTotal(pref, g));
      const lo = m0 + (l > 0 ? l + root._sideGap(pref, g, 0) : 0);
      const hi = length - m1 - (r > 0 ? r + root._sideGap(pref, g, 2) : 0) - c;
      centerStart = root._centerStart(c, length, lo, hi, centerHang);
    }

    let leftEnd = m0 + l, rightStart = length - m1 - r;
    if (c > 0) {
      // A side with spacers reaches the center's edge
      if (fl > 0)
        leftEnd = Math.max(leftEnd, centerStart - (pref[0] > 0 ? g.lc : 0));
      if (fr > 0)
        rightStart = Math.min(rightStart, centerStart + c + (pref[2] > 0 ? g.cr : 0));
    } else if (fl + fr > 0) {
      // No center: the room between the sides, shared by spacer count
      const free = Math.max(0, rightStart - leftEnd - (l > 0 && r > 0 ? g.lr : 0));
      const toLeft = free * fl / (fl + fr);
      leftEnd += toLeft;
      rightStart -= free - toLeft;
    }

    return [
      {
        "offset": m0,
        "length": leftEnd - m0
      },
      {
        "offset": centerStart,
        "length": c
      },
      {
        "offset": rightStart,
        "length": length - m1 - rightStart
      }
    ];
  }

  // The most room each section (left, center, right) could have along a
  // bar, the others at their preferred lengths (`pref`), as layoutSections
  // would give it (for the bar editor's fit meter): with `lockCenter`, a
  // side its half beside the full-size center (`centerHang` left out of
  // what's centered; a center with spacers, `centerParts`: its
  // pinned group centered and its outer groups beside it on the halves),
  // the center the whole bar; otherwise what the others and the gaps leave.
  function sectionRooms(pref, length, margin, gap, lockCenter, centerHang, centerParts) {
    const [m0, m1] = root._margins(margin);
    const g = root._gaps(gap);
    const room = Math.max(0, length - m0 - m1);
    if (lockCenter) {
      const frame = root._lockedCenter(pref[1], length, m0, m1, g, centerHang, centerParts);
      return [Math.max(0, frame.halves[0] - frame.gaps[0] - frame.lead), room, Math.max(0, frame.halves[1] - frame.gaps[1] - frame.trail)];
    }
    const others = i => pref.reduce((sum, p, j) => sum + (j === i ? 0 : p), 0);
    const gaps = i => root._sum([0, 2].filter(s => s === i || pref[s] > 0).map(s => root._sideGap(pref, g, s)));
    return [0, 1, 2].map(i => Math.max(0, room - others(i) - gaps(i)));
  }

  // The widget overflowHidden drops next, { section, index, priority }, or
  // null: the lowest priority still shown in `order`'s sections (section
  // indices), the one listed last on a tie
  function _nextDrop(measures, hidden, order) {
    let drop = null;
    order.forEach(s => {
      for (let i = measures[s].length - 1; i >= 0; i--) {
        const m = measures[s][i];
        if (m.pref > 0 && !m.fill && !hidden[s].includes(i) && (!drop || m.priority < drop.priority))
          drop = {
            "section": s,
            "index": i,
            "priority": m.priority
          };
      }
    });
    return drop;
  }

  // measures: per section (left, center, right), [{pref, min, priority,
  // divides, fill}]. Returns, per section, the widget indices to hide so
  // that every section's minimum length, plus margins and gaps as in
  // layoutSections, fits the bar; `spacing` is the spacing between widgets
  // within a section. The lowest priority goes first. Ties go to the
  // right section first, then the left, the center last (dropTieOrder,
  // as the editor's drop order badges read it: dropOrder), and within a
  // section to the widget listed last. Spacers (`fill`) are never hidden:
  // they keep their minimum gaps. With `lockCenter`, each half of the bar
  // must fit beside the full-size center on its own, and only the
  // overflowing half loses widgets, the center's too where a center
  // spacer pushes its outer group onto that half (centerParts); otherwise
  // the center is only touched if it can't fit the bar alone. The
  // center's dividers (`divides`) are left
  // out of what's centered, as in layoutSections. `gap` is one number or
  // per boundary (boundaryGaps).
  function overflowHidden(measures, length, margin, gap, spacing, lockCenter) {
    const [m0, m1] = root._margins(margin);
    const hidden = measures.map(() => []);
    const kept = s => measures[s].map((m, i) => !hidden[s].includes(i) && (m.pref > 0 || !!m.fill));
    const spanOf = (s, key) => {
      const shown = kept(s);
      return BarSizes.lengthOf(measures[s].map((m, i) => shown[i] ? m[key] : 0), spacing, measures[s].map(m => !!m.fill));
    };
    const minSpan = s => spanOf(s, "min");
    const room = length - m0 - m1 + 0.5;
    const g = root._gaps(gap);

    // The sections to drop from (in tie order), or null when it all fits
    const overflowing = () => {
      if (!lockCenter) {
        const spans = measures.map((m, s) => minSpan(s));
        const needed = root._sum(spans) + root._sideGapsTotal(spans, g);
        return needed > room ? root.dropTieOrder : null;
      }
      if (minSpan(1) > room)
        return [1];
      const shown = kept(1);
      // A center with spacers: its pinned group is centered, its outer
      // groups take room on the halves at full size, as the center is
      // never squeezed (layoutSections)
      const centerParts = BarSizes.centerParts(measures[1], shown, spacing, "pref");
      const hang = BarSizes.edgeHang(measures[1].map((m, i) => shown[i] ? m.pref : 0), measures[1].map(m => !!m.divides && !m.fill), spacing);
      const frame = root._lockedCenter(spanOf(1, "pref"), length, m0, m1, g, hang, centerParts);
      // A side at its minimum and the center's outer group beside it
      const need = k => {
        const len = minSpan(2 * k);
        const toSection = len > 0 ? len + frame.gaps[k] : 0;
        return toSection + (k === 0 ? frame.lead : frame.trail);
      };
      if (need(0) > frame.halves[0] + 0.5)
        return frame.split ? [0, 1] : [0];
      if (need(1) > frame.halves[1] + 0.5)
        return frame.split ? [2, 1] : [2];
      return null;
    };

    const dropped = [];
    let order;
    while (length > 0 && (order = overflowing())) {
      const drop = root._nextDrop(measures, hidden, order);
      if (!drop)
        break;
      hidden[drop.section].push(drop.index);
      dropped.push(drop);
    }
    // Hiding a big widget can free more room than was missing; bring back
    // whatever still fits, most important (last dropped) first
    for (let d = dropped.length - 1; d >= 0; d--) {
      const list = hidden[dropped[d].section];
      list.splice(list.indexOf(dropped[d].index), 1);
      if (overflowing())
        list.push(dropped[d].index);
    }
    return hidden;
  }

  // Which section a crowded bar drops from first when priorities tie, of
  // [left, center, right]: the right, then the left, then the center
  readonly property var dropTieOrder: [2, 0, 1]

  // The order a crowded bar drops its widgets in (overflowHidden's pick):
  // per section, each widget's place in it, 1 going first, or 0 for one
  // that's never dropped (a null priority: a spacer). The lowest priority
  // first; ties by section (`tieOrder`, section indices, the first going
  // first: dropTieOrder by default), then the widget listed last first.
  function dropOrder(priorities, tieOrder) {
    const ties = tieOrder ?? root.dropTieOrder;
    const rank = s => {
      const at = ties.indexOf(s);
      return at < 0 ? ties.length + s : at;
    };
    const entries = [];
    priorities.forEach((section, s) => (section ?? []).forEach((priority, i) => {
        if (priority !== null && priority !== undefined)
          entries.push({
            "section": s,
            "index": i,
            "priority": priority
          });
      }));
    entries.sort((a, b) => a.priority - b.priority || rank(a.section) - rank(b.section) || b.index - a.index);
    const out = priorities.map(section => (section ?? []).map(() => 0));
    entries.forEach((e, n) => {
      out[e.section][e.index] = n + 1;
    });
    return out;
  }

  // dropOrder over `sections` (each section's priorities) with the rule that
  // says the lowest priority goes first: `{ orders, rule }`
  function lowestPriorityDrops(input) {
    const {
      sections
    } = input;
    return {
      "orders": root.dropOrder(sections),
      "rule": "lowestPriorityDrops"
    };
  }

  // The bar's sections, start to end
  readonly property var sectionNames: ["left", "center", "right"]
}
