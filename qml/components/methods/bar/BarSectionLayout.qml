pragma Singleton

import QtQuick

// Each section of a bar at rest, from its widgets' measures (pure): which
// boundaries join and whether a run carries across them, each widget's run
// place and insets, the widgets hidden for want of room, where each
// section lies along the bar and the most room it could have, and the room
// its widgets are allocated, the runs and marks they are drawn with
// (sectionsOf); a preview's lone section lies alone
// (previewSectionAlone).
// Calls BarSections, BarSizes and the kit BarRuns.
QtObject {
  id: root

  // A section's run flags from what its widgets have, never a size: true a
  // background, false shown without one, null nothing to show (a hole too)
  function _insetFlagsOf(list) {
    return list.map(measure => measure !== null && measure.hasContent ? measure.hasBackground : null);
  }

  // The frame a preview's lone section lies in, the same on any bar (from
  // `{ barConfig }`): `{ offset, maxLength, joins, rule }`, the section
  // starting at the bar's start with no bound on its length and joined to
  // nothing
  function previewSectionAlone(input) {
    return {
      "offset": 0,
      "maxLength": Infinity,
      "joins": {
        "start": false,
        "end": false,
        "startChain": false,
        "endChain": false
      },
      "rule": "previewSectionAlone"
    };
  }

  // The joins from the sections' measures by `index` (a hole `null`), their run `flags`,
  // the bar's `barConfig` and a preview's `frame` (previewSectionAlone, else
  // `null`): `{ boundaries, sections }`, the boundaries that join
  // (BarSections.sectionJoins, over the measures without their insets; none
  // in a frame) and each section's `{ start, end, startChain, endChain }`,
  // the run carrying on there when both widgets facing it have backgrounds
  function _joinsOf(input) {
    const {
      lists,
      flags,
      barConfig,
      frame
    } = input;
    if (frame !== null)
      return {
        "boundaries": null,
        "sections": lists.map(() => Object.assign({}, frame.joins))
      };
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

  // A preview's layout as `_slotsOf` answers it, from `{ frame, hidden, shown,
  // wanted }` (_slotsOf's, nothing hidden): each section in the `frame`
  // (previewSectionAlone), its room the frame's `maxLength`, its
  // `rules.offset` the frame's rule
  function _loneSlotsOf(input) {
    const {
      frame,
      hidden,
      shown,
      wanted
    } = input;
    return {
      "sections": wanted.map((wantedLength, s) => ({
            "hidden": hidden[s],
            "offset": frame.offset,
            "length": frame.maxLength,
            "room": frame.maxLength,
            "wantedLength": wantedLength,
            "rules": {
              "offset": frame.rule
            }
          })),
      "shown": shown,
      "weights": shown.map(() => undefined)
    };
  }

  // The bar's layout of its sections as `{ sections, shown, weights }`, from
  // their `measures` (_insetMeasuresOf), the bar's `barConfig`, `length` and
  // `margin` (endMargins), the joined `boundaries` and a preview's `frame`
  // (previewSectionAlone, else `null`: _loneSlotsOf): each section's
  // `{ hidden, offset, length, room, wantedLength, rules }`, the widgets
  // hidden for want of room (BarSections.overflowHidden), the sections laid
  // out and the most room each could have with the others as they are
  // (layoutSections, sectionRooms) and the length each wants with none
  // hidden; `shown` flags each widget with something to show and not hidden,
  // and `weights` are a locked center's spacers' room
  // (BarSizes.centerFillWeights of the split center's `leadShare` and
  // `trailShare`), `undefined` otherwise
  function _slotsOf(input) {
    const {
      measures,
      barConfig,
      length,
      margin,
      boundaries,
      frame
    } = input;
    const spacing = barConfig.groupSpacing;
    const lock = barConfig.lockCenter;
    const gaps = BarSections.boundaryGaps(boundaries, barConfig.widgetGap, spacing);
    const hidden = frame === null ? BarSections.overflowHidden(measures, length, margin, gaps, spacing, lock) : measures.map(() => []);
    const shown = measures.map((list, s) => list.map((m, i) => (m.pref > 0 || m.fill) && !hidden[s].includes(i)));
    const fills = measures.map(list => list.map(m => m.fill));
    const wanted = measures.map((list, s) => BarSizes.lengthOf(list.map(m => m.pref), spacing, fills[s]));
    if (frame !== null)
      return root._loneSlotsOf({
        "frame": frame,
        "hidden": hidden,
        "shown": shown,
        "wanted": wanted
      });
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
    return {
      "sections": slots.map((slot, s) => ({
            "hidden": hidden[s],
            "offset": slot.offset,
            "length": slot.length,
            "room": rooms[s],
            "wantedLength": wanted[s],
            "rules": s === 1 && locked !== null ? {
              "offset": locked
            } : {}
          })),
      "shown": shown,
      "weights": slots.map((slot, s) => s === 1 && slot.leadShare !== undefined ? BarSizes.centerFillWeights(measures[1], slot.leadShare, slot.trailShare) : undefined)
    };
  }

  // A section's run flags as drawn, from its `list` of measures by `index`
  // (a hole `null`) and its `allocation` (BarSizes.allocate): true a
  // background, false shown without one (a spacer given room too), null
  // nothing drawn (a hole, a hidden widget, a size of 0)
  function _drawnFlagsOf(input) {
    const {
      list,
      allocation
    } = input;
    return list.map((measure, i) => measure !== null && allocation.visible[i] && allocation.sizes[i] > 0 ? measure.hasBackground : null);
  }

  // Each section's `{ sizes, offsets, visible, usedLength, mainPos, hang,
  // crowdedOut, drawPlaces, runs, marks }`, from the sections' measures by
  // `index` (`lists`, a hole `null`) and as the layout reads them
  // (`measures`, _insetMeasuresOf), what the bar's layout gave them
  // (`slots`, _slotsOf), each section's `joins`, the bar's `barConfig` and a
  // preview's `frame` (previewSectionAlone, else `null`): the
  // widgets allocated their room in the slot (BarSizes.allocate), the
  // length they use, where the section starts (its slot's `offset` and
  // spare room by its align, 0, 1/2 or 1; in a frame its `offset`, the slot
  // having no end to align to), the dividers hanging past its
  // ends (BarSizes.edgeHang), the widgets with something to show that are
  // hidden, the run places and runs of the widgets as drawn
  // (_drawnFlagsOf; BarSizes.runPositions takes the joins' chain, BarSizes.runs)
  // and the separator marks (BarRuns.marks)
  function _allocationsOf(input) {
    const {
      lists,
      measures,
      slots,
      joins,
      barConfig,
      frame
    } = input;
    const spacing = barConfig.groupSpacing;
    return measures.map((list, s) => {
      const fills = list.map(m => m.fill);
      const slot = slots.sections[s];
      const allocation = BarSizes.allocate(list, slots.shown[s], slot.length, spacing, slots.weights[s]);
      const usedLength = BarSizes.lengthOf(allocation.sizes, spacing, fills);
      const flags = root._drawnFlagsOf({
        "list": lists[s],
        "allocation": allocation
      });
      const spare = frame === null ? (slot.length - usedLength) * s / 2 : 0;
      return Object.assign({
        "usedLength": usedLength,
        "mainPos": Math.round(slot.offset + spare),
        "hang": BarSizes.edgeHang(allocation.sizes, list.map(m => m.divides && !m.fill), spacing),
        "crowdedOut": list.map((m, i) => i).filter(i => list[i].pref > 0 && !allocation.visible[i]),
        "drawPlaces": BarSizes.runPositions(flags, joins[s].startChain, joins[s].endChain),
        "runs": BarSizes.runs(flags),
        "marks": BarRuns.marks(allocation.sizes, list.map(m => m.divides), fills, joins[s].end)
      }, allocation);
    });
  }

  // Each section's `fills`, `widgetIds`, `joins`, `places` (the run places,
  // BarSizes.runPlacesIgnoreSizes; a powerline carries them across a join),
  // `insets` ({ lead, trail }, BarSizes.insets), and what the layout of the
  // bar gives it (_slotsOf) and its widgets (_allocationsOf), by `index`
  // from the sections' measures by `index` (a hole `null`), the bar's
  // `barConfig`, `length` and `margin` (endMargins), and whether it is a
  // `preview`'s, its one section laid out alone (previewSectionAlone): a hole is `false`,
  // `""`, a `null` place, no inset and size 0. Its `rules` name what
  // decided what is hidden (BarSizes.lowestPriorityDrops, spacers never
  // dropped) and, on a locked center, where it lies (BarSections.centerLocked)
  function sectionsOf(input) {
    const {
      lists,
      barConfig,
      length,
      margin,
      preview
    } = input;
    const frame = preview ? root.previewSectionAlone({
      "barConfig": barConfig
    }) : null;
    const flags = lists.map(root._insetFlagsOf);
    const joins = root._joinsOf({
      "lists": lists,
      "flags": flags,
      "barConfig": barConfig,
      "frame": frame
    });
    const parts = root._insetPlacesOf({
      "lists": lists,
      "flags": flags,
      "joins": joins.sections,
      "barConfig": barConfig
    });
    const measures = lists.map((list, s) => root._insetMeasuresOf({
        "list": list,
        "insets": parts[s].insets
      }));
    const slots = root._slotsOf({
      "measures": measures,
      "barConfig": barConfig,
      "length": length,
      "margin": margin,
      "boundaries": joins.boundaries,
      "frame": frame
    });
    const allocated = root._allocationsOf({
      "lists": lists,
      "measures": measures,
      "slots": slots,
      "joins": joins.sections,
      "barConfig": barConfig,
      "frame": frame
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
      }, slots.sections[s], allocated[s], {
        "rules": Object.assign({
          "hidden": drops.rule
        }, slots.sections[s].rules)
      }));
  }
}
