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

  // The frame a preview's lone section lies in, the same on any bar:
  // `{ offset, maxLength, joins, rule }`, the section
  // starting at the bar's start with no bound on its length and joined to
  // nothing
  function previewSectionAlone() {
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

  // Which section boundaries join, from the sections' measures (left,
  // center, right: [{ pref, fill, divides }], a widget's own size without
  // its insets, which follow the joins): where a spacer pushed a widget
  // against the next section, a side's (a side with spacers reaches the
  // center, BarSections.layoutSections) or the center's (pushing its outer
  // groups out to the sides, BarSizes.centerSplit). Its widget there then
  // runs on into the next section's: one merged background, one powerline
  // chain, a separator mark between them. A boundary no spacer pushes to
  // never joins, however close it's crowded; nor does one with a spacer or
  // a divider (a Separator) facing it. Widgets hidden for want of room
  // count as shown: what's hidden follows the gaps a join sets. A join is
  // decided from the config's shape and what each widget shows, never from
  // where things land. Unlocked (`lockCenter` false), a spacer anywhere
  // packs the sections end to end (BarSections.layoutSections), so every
  // boundary joins. -> { leftCenter, centerRight, leftRight } (leftRight:
  // no center)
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

  // The joins from the sections' measures by `index` (a hole `null`), their run `flags`,
  // the bar's `barConfig` and a preview's `frame` (previewSectionAlone, else
  // `null`): `{ boundaries, sections }`, the boundaries that join
  // (sectionJoins, over the measures without their insets; none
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
    const found = root.sectionJoins(lists.map(list => list.map(measure => ({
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
  // `runLook` (BarRuns.runLookOf) and the `section`'s `{ first, last,
  // startJoined, endJoined }`; a hole keeps none
  function _sectionInsetsOf(input) {
    const {
      list,
      places,
      runLook,
      section
    } = input;
    return list.map((measure, i) => measure === null ? {
        "lead": 0,
        "trail": 0
      } : BarSizes.insets({
        "runLook": runLook,
        "place": places[i],
        "host": {
          "background": measure.hasBackground,
          "segments": measure.segments,
          "fills": measure.fills,
          "contentDepth": measure.contentDepth
        },
        "index": i,
        "section": section
      }));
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
    const runLook = BarRuns.runLookOf(barConfig);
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
          "runLook": runLook,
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
  // (previewSectionAlone: _loneSlotsOf; else `null`: _barSlotsOf): each
  // section's `{ hidden, offset, length, room, wantedLength, rules }`, the
  // widgets hidden for want of room (BarSections.overflowHidden), the
  // sections laid out and the most room each could have with the others as
  // they are (layoutSections, sectionRooms) and the length each wants with
  // none hidden; `shown` flags each widget with something to show and not
  // hidden, and `weights` are a locked center's spacers' room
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
    const hidden = frame === null ? BarSections.overflowHidden({
      "measures": measures,
      "length": length,
      "margin": margin,
      "gap": gaps,
      "spacing": spacing,
      "lockCenter": lock
    }) : measures.map(() => []);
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
    return root._barSlotsOf(Object.assign({
      "gaps": gaps,
      "hidden": hidden,
      "shown": shown,
      "fills": fills,
      "wanted": wanted
    }, input));
  }

  // The bar's layout as `_slotsOf` answers it with no `frame`, from
  // _slotsOf's input and its `gaps`, `hidden`, `shown`, `fills` and
  // `wanted`: the sections laid out and the most room each could have
  // (BarSections.layoutSections and sectionRooms, which take the same
  // `inputs`), a locked center's rule (BarSections.centerLocked) and its
  // spacers' room
  function _barSlotsOf(input) {
    const {
      measures,
      barConfig,
      length,
      margin,
      gaps,
      hidden,
      shown,
      fills,
      wanted
    } = input;
    const spacing = barConfig.groupSpacing;
    const lock = barConfig.lockCenter;
    const lengths = key => measures.map((list, s) => BarSizes.lengthOf(list.map((m, i) => shown[s][i] ? m[key] : 0), spacing, fills[s]));
    const pref = lengths("pref");
    const parts = BarSizes.centerParts(measures[1], shown[1], spacing, "pref");
    const hang = BarSizes.edgeHang(measures[1].map((m, i) => shown[1][i] ? m.pref : 0), measures[1].map(m => m.divides && !m.fill), spacing);
    const inputs = {
      "pref": pref,
      "length": length,
      "margin": margin,
      "gap": gaps,
      "lockCenter": lock,
      "centerHang": hang,
      "centerParts": parts
    };
    const slots = BarSections.layoutSections(Object.assign({
      "min": lengths("min"),
      "fills": fills.map(list => list.filter(fill => fill).length)
    }, inputs));
    const rooms = BarSections.sectionRooms(inputs);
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
      const allocation = BarSizes.allocate({
        "measures": list,
        "shown": slots.shown[s],
        "maxLength": slot.length,
        "spacing": spacing,
        "weights": slots.weights[s]
      });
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
    const frame = preview ? root.previewSectionAlone() : null;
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
