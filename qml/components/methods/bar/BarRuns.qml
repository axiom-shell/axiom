pragma Singleton
import QtQuick

// Where a bar section's widget backgrounds, run backgrounds and separator
// marks go, from its runs (BarSizes.runs, runPositions) and the bar's look:
// what WidgetGroup and WidgetDecorations place. A section's `ctx` (context)
// is what of the bar they read. No file access, processes or services. Across
// a joined section boundary (BarSections.sectionJoins) the run carries on
// where both widgets facing it have backgrounds: a merged background has no
// cap there and runs on over the gap, its outline open at that end and at the
// next section's run's start, so the two sections' runs read as one with no
// divider at the join in any stroke; a powerline segment ends in its join cap
// and the next section's first segment reaches back under it. Sections stack
// left over center over right, so the earlier segment draws on top.
QtObject {
  id: root

  // What of an enriched `barConfig` a section's runs read: its look's
  // shape and grouping, its `opaque` trait (a powerline segment may start
  // square beneath the one before), its thickness and the loose gap (a
  // widget with no background keeps it from its neighbours in a powerline:
  // the bar's widget gap, else none)
  function context(barConfig) {
    const look = barConfig.look;
    return {
      "shape": look.shape,
      "grouping": look.grouping,
      "opaque": look.traits.opaque,
      "across": barConfig.thickness,
      "looseGap": look.grouping === "powerline" ? barConfig.widgetGap : 0
    };
  }

  // The caps and room at `place` in a run (BarSizes.runPositions' { index,
  // count }, null alone): BarShapes.segment's, for content `content` px
  // across the bar (its widget's contentAcross; left out, the bar's whole
  // thickness)
  function segmentAt(ctx, place, content) {
    return BarShapes.segment(ctx.shape, ctx.grouping, ctx.opaque, place?.index ?? 0, place?.count ?? 1, ctx.across, content ?? ctx.across);
  }

  // Run flags (true: a background; false: shown without one; null: showing
  // nothing) as a string and back: a key that changes only when a flag
  // does, so what's built from the places isn't rebuilt on every new size
  function flagsKey(flags) {
    return flags.map(f => f === null ? "-" : f ? "1" : "0").join("");
  }
  function flagsOf(key) {
    return key.split("").map(c => c === "-" ? null : c === "1");
  }

  // How far a run's last widget at `place` carries on past it into the
  // next section's run, which it joins (`endChain`) `endJoinReach` on, else 0
  function reachOn(place, endChain, endJoinReach) {
    return place !== null && place.index < place.count - 1 && endChain ? endJoinReach : 0;
  }

  // A merged run's background, `run` (BarSizes.runs') at `places` (the
  // section's runPositions as drawn), its widgets at `offsets` and `sizes`
  // along the section (as laid out): { first, last (its first and last
  // members), startCap, endCap (its first's start cap and its last's
  // end), startOpen, endOpen (carried on from the section before, and on
  // into the next: its stroke left open there, so no divider shows at the
  // join), reach (on past its end into the next section's run, reachOn),
  // from, to (along the section, for the bar's gradient: one strip of it
  // from the run's start to its end, the reach included) }
  function runBackground(ctx, run, places, offsets, sizes, endChain, endJoinReach) {
    const first = run.members[0], last = run.members[run.count - 1];
    const firstPlace = places[first] ?? null, lastPlace = places[last] ?? null;
    const reach = root.reachOn(lastPlace, endChain, endJoinReach);
    return {
      "first": first,
      "last": last,
      "startCap": root.segmentAt(ctx, firstPlace).startCap,
      "endCap": root.segmentAt(ctx, lastPlace).endCap,
      "startOpen": (firstPlace?.index ?? 0) > 0,
      "endOpen": lastPlace !== null && lastPlace.index < lastPlace.count - 1,
      "reach": reach,
      "from": offsets[first] ?? 0,
      "to": (offsets[last] ?? 0) + (sizes[last] ?? 0) + reach
    };
  }

  // The separator marks of a section whose widgets are `sizes` long as
  // allocated, `divides` (a divider of their own: the Separator), `fills`
  // (spacers), its end joining the next section (`endJoined`): one per
  // widget, { shown, joined }. A mark follows a shown widget, in the gap
  // to the next shown one or, after the last
  // widget (not a spacer) where the section joins the next, in the gap
  // between them (`joined`); never beside a divider.
  function marks(sizes, divides, fills, endJoined) {
    let last = -1;
    for (let i = sizes.length - 1; i >= 0; i--) {
      if (sizes[i] > 0 && !fills[i]) {
        last = i;
        break;
      }
    }
    return sizes.map((size, i) => {
      let next = -1;
      for (let k = i + 1; k < sizes.length; k++) {
        if (sizes[k] > 0) {
          next = k;
          break;
        }
      }
      const joined = next < 0 && i === last && endJoined;
      const between = size > 0 && (next >= 0 || joined);
      return {
        "shown": between && !(divides[i] ?? false) && !(divides[next] ?? false),
        "joined": joined
      };
    });
  }
}
