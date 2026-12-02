pragma Singleton

import QtQuick

// Each section of a bar at rest, from its widgets' measures (pure): which
// boundaries join and whether a run carries across them, each widget's run
// place and insets, the widgets hidden for want of room, and where each
// section lies along the bar and the most room it could have (sectionsOf).
// Calls BarSections, BarSizes and the kit BarRuns.
QtObject {
  id: root

  // A section's run flags from what its widgets have, never a size: true a
  // background, false shown without one, null nothing to show (a hole too)
  function _insetFlagsOf(list) {
    return list.map(measure => measure !== null && measure.hasContent ? measure.hasBackground : null);
  }

  // The joins from the sections' measures by `index` (a hole `null`), their run `flags` and the
  // bar's `barConfig`: `{ boundaries, sections }`, the boundaries that join
  // (BarSections.sectionJoins, over the measures without their insets) and
  // each section's `{ start, end, startChain, endChain }`, the run carrying
  // on there when both widgets facing it have backgrounds
  function _joinsOf(input) {
    const {
      lists,
      flags,
      barConfig
    } = input;
    const found = BarSections.sectionJoins(lists.map(list => list.map(measure => ({
            "pref": measure?.preferred ?? 0,
            "divides": measure?.divides ?? false,
            "fill": measure?.fills ?? false
          }))), barConfig.lockCenter);
    const joins = lists.map(() => ({
          "start": false,
          "end": false,
          "startChain": false,
          "endChain": false
        }));
    const starts = s => flags[s].find(flag => flag !== null) === true;
    const ends = s => flags[s].slice().reverse().find(flag => flag !== null) === true;
    [[0, 1, found.leftCenter], [1, 2, found.centerRight], [0, 2, found.leftRight]].filter(pair => pair[2]).forEach(([before, after]) => {
      const chain = ends(before) && starts(after);
      joins[before].end = true;
      joins[before].endChain = chain;
      joins[after].start = true;
      joins[after].startChain = chain;
    });
    return {
      "boundaries": found,
      "sections": joins
    };
  }

  // The `{ lead, trail }` room each of a section's `list` of measures keeps
  // at its run's ends (BarSizes.insets) at its `places`, in the bar's run
  // `ctx` (BarRuns.context) and the `section`'s `{ first, last,
  // startJoined, endJoined }`; a hole keeps none
  function _sectionInsetsOf(input) {
    const {
      list,
      places,
      ctx,
      section
    } = input;
    return list.map((measure, i) => measure === null ? {
        "lead": 0,
        "trail": 0
      } : BarSizes.insets(ctx, places[i], {
        "background": measure.hasBackground,
        "segments": measure.segments,
        "fills": measure.fills,
        "contentAcross": measure.contentAcross
      }, i, section));
  }

  // Each section's inset places, its run `places`
  // (BarSizes.runPlacesIgnoreSizes; a powerline carries them across a join)
  // and the `insets` at them (_sectionInsetsOf) as `{ places, insets }`, from
  // `{ lists, flags, joins, barConfig }`: the sections' measures by `index`
  // (a hole `null`), their run flags, each section's joins
  function _insetPlacesOf(input) {
    const {
      lists,
      flags,
      joins,
      barConfig
    } = input;
    const ctx = BarRuns.context(barConfig);
    const chained = barConfig.look.grouping === "powerline";
    return lists.map((list, s) => {
      const places = BarSizes.runPlacesIgnoreSizes({
        "flags": flags[s],
        "joinBefore": chained && joins[s].startChain,
        "joinAfter": chained && joins[s].endChain
      });
      const shown = list.map(measure => measure !== null && measure.hasContent);
      return {
        "places": places,
        "insets": root._sectionInsetsOf({
          "list": list,
          "places": places,
          "ctx": ctx,
          "section": {
            "first": shown.indexOf(true),
            "last": shown.lastIndexOf(true),
            "startJoined": joins[s].start,
            "endJoined": joins[s].end
          }
        })
      };
    });
  }

  // A list's measures as the layout reads them (BarSizes' `{ pref, min,
  // priority, divides, fill }`), each with the room its `insets` keep
  // (rounded up, for a widget with something to show) added to its sizes; a
  // hole is 0
  function _insetMeasuresOf(input) {
    const {
      list,
      insets
    } = input;
    return list.map((measure, i) => {
      if (measure === null)
        return {
          "pref": 0,
          "min": 0,
          "priority": 0,
          "divides": false,
          "fill": false
        };
      const room = measure.hasContent ? Math.ceil(insets[i].lead + insets[i].trail) : 0;
      return {
        "pref": measure.preferred + room,
        "min": measure.minimum + room,
        "priority": measure.priority,
        "divides": measure.divides,
        "fill": measure.fills
      };
    });
  }

  // Each section's `{ hidden, offset, length, room, wantedLength }` from its
  // `measures` (_insetMeasuresOf), the bar's `barConfig`, `length` and
  // `margin` (endMargins) and the joined `boundaries`: the widgets hidden
  // for want of room (BarSections.overflowHidden), the sections laid out
  // and the most room each could have with the others as they are
  // (layoutSections, sectionRooms), and the length each wants with none
  // hidden
  function _slotsOf(input) {
    const {
      measures,
      barConfig,
      length,
      margin,
      boundaries
    } = input;
    const spacing = barConfig.groupSpacing;
    const lock = barConfig.lockCenter;
    const gaps = BarSections.boundaryGaps(boundaries, barConfig.widgetGap, spacing);
    const hidden = BarSections.overflowHidden(measures, length, margin, gaps, spacing, lock);
    const shown = measures.map((list, s) => list.map((m, i) => (m.pref > 0 || m.fill) && !hidden[s].includes(i)));
    const fills = measures.map(list => list.map(m => m.fill));
    const lengths = key => measures.map((list, s) => BarSizes.lengthOf(list.map((m, i) => shown[s][i] ? m[key] : 0), spacing, fills[s]));
    const pref = lengths("pref");
    const parts = BarSizes.centerParts(measures[1], shown[1], spacing, "pref");
    const hang = BarSizes.edgeHang(measures[1].map((m, i) => shown[1][i] ? m.pref : 0), measures[1].map(m => m.divides && !m.fill), spacing);
    const slots = BarSections.layoutSections(pref, lengths("min"), length, margin, gaps, lock, hang, fills.map(list => list.filter(fill => fill).length), parts);
    const rooms = BarSections.sectionRooms(pref, length, margin, gaps, lock, hang, parts);
    const locked = lock ? BarSections.centerLocked({
      "center": pref[1],
      "length": length,
      "margin": margin,
      "gap": gaps,
      "hang": hang,
      "centerParts": parts
    }).rule : null;
    return slots.map((slot, s) => ({
          "hidden": hidden[s],
          "offset": slot.offset,
          "length": slot.length,
          "room": rooms[s],
          "wantedLength": BarSizes.lengthOf(measures[s].map(m => m.pref), spacing, fills[s]),
          "rules": s === 1 && locked !== null ? {
            "offset": locked
          } : {}
        }));
  }

  // Each section's `fills`, `widgetIds`, `joins`, `places` (the run places,
  // BarSizes.runPlacesIgnoreSizes; a powerline carries them across a join),
  // `insets` ({ lead, trail }, BarSizes.insets), and what the layout of the
  // bar gives it (_slotsOf), by `index` from the sections' measures by `index` (a hole `null`),
  // the bar's `barConfig`, `length` and `margin` (endMargins): a hole is
  // `false`, `""`, a `null` place and no inset. Its `rules` name what
  // decided what is hidden (BarSizes.lowestPriorityDrops, spacers never
  // dropped) and, on a locked center, where it lies (BarSections.centerLocked)
  function sectionsOf(input) {
    const {
      lists,
      barConfig,
      length,
      margin
    } = input;
    const flags = lists.map(root._insetFlagsOf);
    const joins = root._joinsOf({
      "lists": lists,
      "flags": flags,
      "barConfig": barConfig
    });
    const parts = root._insetPlacesOf({
      "lists": lists,
      "flags": flags,
      "joins": joins.sections,
      "barConfig": barConfig
    });
    const slots = root._slotsOf({
      "measures": lists.map((list, s) => root._insetMeasuresOf({
          "list": list,
          "insets": parts[s].insets
        })),
      "barConfig": barConfig,
      "length": length,
      "margin": margin,
      "boundaries": joins.boundaries
    });
    const drops = BarSizes.lowestPriorityDrops({
      "sections": lists.map(list => list.map(measure => measure === null || measure.fills ? null : measure.priority))
    });
    return lists.map((list, s) => Object.assign({
        "fills": list.map(measure => measure !== null && measure.fills),
        "widgetIds": list.map(measure => measure === null ? "" : measure.widgetId),
        "joins": joins.sections[s],
        "places": parts[s].places,
        "insets": parts[s].insets
      }, slots[s], {
        "rules": Object.assign({
          "hidden": drops.rule
        }, slots[s].rules)
      }));
  }
}
