pragma Singleton

import QtQuick

// A section's widgets along the bar (pure): each widget's size from its
// measure, the center's split and fill weights, the runs and their
// positions (runPlacesIgnoreSizes: the places a run's room follows, which
// no size decides), and the room each widget keeps at its run's ends
// (insets). A widget's measure is { pref, min, priority, divides, fill }. A
// `fill` widget (a Spacer) takes the free room on its side of the bar,
// shared with the other spacers there, and keeps at least its `pref` (its
// minimum gap) when crowded; in the center it pushes the groups outside the
// one kept centered out to the sides (centerSplit).
QtObject {
  id: root

  // Length of the given sizes laid end to end, `spacing` between them.
  // Zero sizes (hidden widgets, or ones with nothing to show) take no
  // spacing, as they take no room when laid out. A fill (`fills[i]`, a
  // spacer) takes its size and no spacing of its own: between two widgets
  // it lies in their gap, so a collapsed one leaves one gap.
  function lengthOf(sizes, spacing, fills) {
    let total = 0, widgets = 0;
    sizes.forEach((size, i) => {
      if (fills?.[i]) {
        total += Math.max(0, size);
      } else if (size > 0) {
        total += size;
        widgets++;
      }
    });
    return total + Math.max(0, widgets - 1) * spacing;
  }

  // How far a section's dividers at its ends (`edge` flags: Separator
  // widgets) reach in from them, as { lead, trail }: their sizes and the
  // spacing on their inner side. Such a divider stands in the gap between
  // sections rather than in its own, so it neither moves the center
  // section off center nor widens a pill. Zero sizes are passed over; a
  // section of nothing but dividers has none (they're its content).
  function edgeHang(sizes, edge, spacing) {
    const shown = sizes.map((size, i) => ({
          "size": size,
          "edge": edge[i] ?? false
        })).filter(w => w.size > 0);
    if (shown.every(w => w.edge))
      return {
        "lead": 0,
        "trail": 0
      };
    const reach = list => {
      let sum = 0;
      for (const w of list) {
        if (!w.edge)
          break;
        sum += w.size + spacing;
      }
      return sum;
    };
    return {
      "lead": reach(shown),
      "trail": reach(shown.slice().reverse())
    };
  }

  // How a center section's spacers split it, from its measures ([{ fill
  // }], every widget it has): its groups between spacers, and the one
  // pinned at the middle. With two spacers or more, what lies between the
  // first and the last (inner spacers keeping their minimum gaps); with
  // one, the group with more widgets (the first on a tie): from the
  // config alone, so it never changes as widgets change width. The
  // groups outside it are pushed out to the sides by the spacers between.
  // -> { start, end } (the pinned indices, inclusive; start > end when
  // empty), leadFills and trailFills (the spacers before and after it)
  function centerSplit(measures) {
    const spacers = (measures ?? []).map((m, i) => !!m?.fill ? i : -1).filter(i => i >= 0);
    const n = (measures ?? []).length;
    if (spacers.length === 0)
      return {
        "start": 0,
        "end": n - 1,
        "leadFills": 0,
        "trailFills": 0
      };
    if (spacers.length >= 2)
      return {
        "start": spacers[0] + 1,
        "end": spacers[spacers.length - 1] - 1,
        "leadFills": 1,
        "trailFills": 1
      };
    const s = spacers[0];
    const pinFirst = s >= n - 1 - s;
    return pinFirst ? {
      "start": 0,
      "end": s - 1,
      "leadFills": 0,
      "trailFills": 1
    } : {
      "start": s + 1,
      "end": n - 1,
      "leadFills": 1,
      "trailFills": 0
    };
  }

  // A center section's parts along it, laid out at `key` ("pref" or
  // "min") with its spacers at their minimum gaps (`shown` as allocate
  // takes it, `spacing` between widgets): the length before its pinned
  // group (centerSplit), the group's, and the length after it. ->
  // { lead, core, trail, leadFills, trailFills }
  function centerParts(measures, shown, spacing, key) {
    const split = root.centerSplit(measures);
    const sized = (measures ?? []).map(m => Object.assign({}, m, {
        "pref": m[key ?? "pref"]
      }));
    const laid = root.allocate({
      "measures": sized,
      "shown": shown,
      "maxLength": Infinity,
      "spacing": spacing
    });
    const total = root.lengthOf(laid.sizes, spacing, sized.map(m => !!m.fill));
    const inCore = laid.sizes.map((size, i) => i >= split.start && i <= split.end && size > 0 ? i : -1).filter(i => i >= 0);
    let start, end;
    if (inCore.length > 0) {
      start = laid.offsets[inCore[0]];
      end = laid.offsets[inCore[inCore.length - 1]] + laid.sizes[inCore[inCore.length - 1]];
    } else {
      // Nothing pinned: the point between the spacers either side
      const before = split.start - 1;
      start = end = before >= 0 ? laid.offsets[before] + laid.sizes[before] : 0;
    }
    return {
      "lead": start,
      "core": end - start,
      "trail": Math.max(0, total - end),
      "leadFills": split.leadFills,
      "trailFills": split.trailFills
    };
  }

  // Per widget of a center section, its spacers' weights in allocate: the
  // room before its pinned group (`leadShare`, layoutSections) shared by
  // the spacers there, the room after it (`trailShare`) by those after,
  // none to the spacers inside it
  function centerFillWeights(measures, leadShare, trailShare) {
    const split = root.centerSplit(measures);
    return (measures ?? []).map((m, i) => {
      if (!m?.fill)
        return 0;
      if (i < split.start)
        return leadShare / split.leadFills;
      if (i > split.end)
        return trailShare / split.trailFills;
      return 0;
    });
  }

  // The runs of true flags, as { start, count, members }: the widgets that
  // share a background (merged) or a powerline chain. A false flag (a
  // widget shown without a background) ends a run; a null one (a widget
  // showing nothing) is passed over, so `members` lists the indices in it.
  function runs(flags) {
    const out = [];
    let open = false;
    flags.forEach((on, i) => {
      if (on === null || on === undefined)
        return;
      if (!on) {
        open = false;
        return;
      }
      if (open) {
        const last = out[out.length - 1];
        last.count++;
        last.members.push(i);
      } else {
        out.push({
          "start": i,
          "count": 1,
          "members": [i]
        });
        open = true;
      }
    });
    return out;
  }

  // Each index's place in its run, { run, index, count }, or null off them.
  // With `joinBefore` / `joinAfter` (the section's end joins the next
  // section's run, sectionJoins), a run reaching that end goes on past it:
  // it counts one more member there, so its widget takes a middle place.
  function runPositions(flags, joinBefore, joinAfter) {
    const places = flags.map(() => null);
    const shown = flags.map((on, i) => on === null || on === undefined ? -1 : i).filter(i => i >= 0);
    const all = root.runs(flags);
    for (let r = 0; r < all.length; r++) {
      const run = all[r];
      const before = joinBefore && run.members[0] === shown[0] ? 1 : 0;
      const after = joinAfter && run.members[run.count - 1] === shown[shown.length - 1] ? 1 : 0;
      run.members.forEach((member, k) => {
        places[member] = {
          "run": r,
          "index": k + before,
          "count": run.count + before + after
        };
      });
    }
    return places;
  }

  // The run places of a section's `flags` (runs') with its `joinBefore` /
  // `joinAfter` (runPositions'), each one carrying its `rule`. The flags
  // come from what the widgets show and have, never from a size: a widget
  // whose run place gives its parts room grows, and its place stays, so the
  // place and the size don't chase each other (the bar's one intake)
  function runPlacesIgnoreSizes(input) {
    const {
      flags,
      joinBefore,
      joinAfter
    } = input;
    return root.runPositions(flags, joinBefore, joinAfter).map(place => place === null ? null : Object.assign({
        "rule": "runPlacesIgnoreSizes"
      }, place));
  }

  // Where each of a section's `sizes` starts, `spacing` between widgets
  // (`fills` marks the spacers, `visible` the widgets shown)
  function _offsetsOf(sizes, fills, visible, spacing) {
    const offsets = [];
    let pos = 0;
    // A widget placed, owed a gap before the next one; a spacer between
    // two takes that gap before it
    let owed = false;
    const widgetAfter = i => sizes.some((size, k) => k > i && !fills[k] && size > 0);
    sizes.forEach((size, i) => {
      if (fills[i]) {
        if (visible[i] && owed && widgetAfter(i)) {
          pos += spacing;
          owed = false;
        }
        offsets.push(pos);
        pos += size;
        return;
      }
      if (size > 0 && owed)
        pos += spacing;
      // (a hidden one where the next would go)
      offsets.push(size > 0 || !owed ? pos : pos + spacing);
      if (size > 0) {
        pos += size;
        owed = true;
      }
    });
    return offsets;
  }

  // One section's widgets within `maxLength`: measures [{pref, min,
  // priority, fill}] and shown [bool] -> { sizes, offsets, visible }.
  // Should even the minimum sizes not fit, the lowest-priority widgets (the
  // last listed on a tie) are hidden, never a spacer (`fill`); then elastic
  // widgets shrink towards their minimum sizes in proportion to how much
  // they can give. Room past the preferred sizes goes to the spacers,
  // shared equally (the remainder to the last), or by `weights` (per
  // widget, a center's: centerFillWeights) when given. A spacer lies in
  // the gap between the widgets either side of it (span), at a section's
  // end flush against its widgets.
  function allocate(input) {
    const {
      measures,
      shown,
      maxLength,
      spacing,
      weights
    } = input;
    const visible = shown.slice();
    const fills = measures.map(m => !!m.fill);
    const total = key => root.lengthOf(measures.map((m, i) => visible[i] ? m[key] : 0), spacing, fills);

    // Half a pixel of slack, so fractional text widths don't hide a widget
    const room = maxLength + 0.5;
    while (total("min") > room) {
      let drop = -1;
      measures.forEach((m, i) => {
        if (visible[i] && !fills[i] && (drop < 0 || m.priority <= measures[drop].priority))
          drop = i;
      });
      if (drop < 0)
        break;
      visible[drop] = false;
    }

    const pref = total("pref");
    const min = total("min");
    const squeeze = pref > room && pref > min ? Math.min(1, (pref - maxLength) / (pref - min)) : 0;

    const sizes = measures.map((m, i) => visible[i] ? Math.floor(m.pref - (m.pref - m.min) * squeeze) : 0);
    // The spacers share what's left
    const spacers = sizes.map((size, i) => i).filter(i => fills[i] && visible[i]);
    const extra = squeeze === 0 && isFinite(maxLength) ? Math.max(0, Math.floor(maxLength - pref)) : 0;
    const weightOf = i => weights ? Math.max(0, weights[i] ?? 0) : 1;
    const weighed = spacers.filter(i => weightOf(i) > 0);
    const totalWeight = weighed.reduce((sum, i) => sum + weightOf(i), 0);
    if (weighed.length > 0 && extra > 0 && totalWeight > 0) {
      let given = 0;
      weighed.forEach((i, k) => {
        const share = k === weighed.length - 1 ? extra - given : Math.floor(extra * weightOf(i) / totalWeight);
        sizes[i] += share;
        given += share;
      });
    }
    const offsets = root._offsetsOf(sizes, fills, visible, spacing);
    return {
      "sizes": sizes,
      "offsets": offsets,
      "visible": visible
    };
  }

  // The room widget `index` of a section keeps along the bar at its start
  // and end ({ lead, trail }), at `place` in its run (from what it shows):
  // `host` { background (it has one), segments (it lays its parts out as
  // the run's segments, which keep their own), fills (a spacer),
  // contentDepth (its content's extent across the bar, px:
  // BarWidgetHost.contentDepth; the bar's thickness when left out) };
  // `section` { first,
  // last (its first and last widgets with something to show), startJoined,
  // endJoined (its ends join the next sections) }. With a background, the
  // room its caps keep (BarRuns.segmentAt); without, the loose gap from a
  // neighbour (none at the section's ends, unless joined there)
  function insets(input) {
    const {
      runLook,
      place,
      host,
      index,
      section
    } = input;
    if (host.segments)
      return {
        "lead": 0,
        "trail": 0
      };
    if (host.background) {
      const s = BarRuns.segmentAt(runLook, place, host.contentDepth);
      return {
        "lead": s.lead,
        "trail": s.trail
      };
    }
    return {
      "lead": (index > section.first || section.startJoined) && !host.fills ? runLook.looseGap : 0,
      "trail": (index < section.last || section.endJoined) && !host.fills ? runLook.looseGap : 0
    };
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
}
