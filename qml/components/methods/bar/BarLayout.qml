pragma Singleton

import QtQuick

// The bar's rest and drawn layout, composed from BarSections, BarSizes and
// BarPills (restLayoutOf, drawnLayoutOf). It holds `restLayoutOf`, which
// finds the request's bar and answers its sections from the widgets'
// measures, `sectionsOf`, which gives each section's `fills`, `widgetIds`,
// `joins`, run `places` and `insets` by `index`, and the one place the
// measures are put in order.
QtObject {
  id: root

  // Each section's measures by `index` (BarSections.sectionNames order), a
  // hole `null`, with a `duplicateIndex` problem for each measure that shares
  // an `index` with an earlier one, the later kept (the later `set` of the
  // owner's registry): `{ lists, problems }`
  function _measuresOf(request) {
    const problems = [];
    const lists = BarSections.sectionNames.map(section => {
      const list = [];
      request.measures.filter(measure => measure.section === section).forEach(measure => {
        if (list[measure.index] !== undefined)
          problems.push({
            "code": "duplicateIndex",
            "key": `${request.id}/${section}:${measure.index}`,
            "detail": "two measures share an index: the later one is kept"
          });
        list[measure.index] = measure;
      });
      return Array.from(list, measure => measure ?? null);
    });
    return {
      "lists": lists,
      "problems": problems
    };
  }

  // A section's run flags from what its widgets have, never a size: true a
  // background, false shown without one, null nothing to show (a hole too)
  function _insetFlagsOf(list) {
    return list.map(measure => measure !== null && measure.hasContent ? measure.hasBackground : null);
  }

  // Each section's `joins` `{ start, end, startChain, endChain }` from the
  // lists `_measuresOf` gives, their run `flags` and the bar's `barConfig`:
  // which boundaries join (BarSections.sectionJoins, over the measures
  // without their insets), and whether the run carries on there, both
  // widgets facing it having backgrounds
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
    return joins;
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

  // Each section's `fills`, `widgetIds`, `joins`, `places` (the run places,
  // BarSizes.runPlacesIgnoreSizes; a powerline carries them across a join)
  // and `insets` ({ lead, trail }, BarSizes.insets) by `index` from the lists
  // `_measuresOf` gives and the bar's `barConfig`: a hole is `false`, `""`,
  // a `null` place and no inset
  function sectionsOf(input) {
    const {
      lists,
      barConfig
    } = input;
    const flags = lists.map(root._insetFlagsOf);
    const joins = root._joinsOf({
      "lists": lists,
      "flags": flags,
      "barConfig": barConfig
    });
    const ctx = BarRuns.context(barConfig);
    const chained = barConfig.look.grouping === "powerline";
    return lists.map((list, s) => {
      const places = BarSizes.runPlacesIgnoreSizes({
        "flags": flags[s],
        "joinBefore": chained && joins[s].startChain,
        "joinAfter": chained && joins[s].endChain
      });
      const shown = list.map(measure => measure !== null && measure.hasContent);
      const section = {
        "first": shown.indexOf(true),
        "last": shown.lastIndexOf(true),
        "startJoined": joins[s].start,
        "endJoined": joins[s].end
      };
      return {
        "fills": list.map(measure => measure !== null && measure.fills),
        "widgetIds": list.map(measure => measure === null ? "" : measure.widgetId),
        "joins": joins[s],
        "places": places,
        "insets": root._sectionInsetsOf({
          "list": list,
          "places": places,
          "ctx": ctx,
          "section": section
        })
      };
    });
  }

  // The bar `request.id` names in `model.bars` laid out at rest: `{ sections,
  // problems }`; with no such bar, no sections and an `unknownBar` problem
  function restLayoutOf(input) {
    const {
      request,
      model
    } = input;
    const barConfig = model.bars.find(bar => bar.id === request.id);
    if (barConfig === undefined)
      return {
        "sections": [],
        "problems": [
          {
            "code": "unknownBar",
            "key": request.id,
            "detail": "no bar of that id in the model"
          }
        ]
      };
    const measures = root._measuresOf(request);
    return {
      "sections": root.sectionsOf({
        "lists": measures.lists,
        "barConfig": barConfig
      }),
      "problems": measures.problems
    };
  }
}
