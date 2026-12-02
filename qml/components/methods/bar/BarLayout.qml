pragma Singleton

import QtQuick

// The bar's rest and drawn layout, composed from BarSections, BarSizes and
// BarPills (restLayoutOf, drawnLayoutOf). It holds `restLayoutOf`, which
// finds the request's bar and answers its sections from the widgets'
// measures, `sectionsOf`, which gives each section's `fills` and `widgetIds`
// by `index`, and the one place the measures are put in order.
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

  // Each section's `fills` and `widgetIds` by `index` from the lists
  // `_measuresOf` gives: a hole is `false` and `""`
  function sectionsOf(lists) {
    return lists.map(list => ({
          "fills": list.map(measure => measure !== null && measure.fills),
          "widgetIds": list.map(measure => measure === null ? "" : measure.widgetId)
        }));
  }

  // The bar `request.id` names in `model.bars` laid out at rest: `{ sections,
  // problems }`; with no such bar, no sections and an `unknownBar` problem
  function restLayoutOf(input) {
    const {
      request,
      model
    } = input;
    if (!model.bars.some(bar => bar.id === request.id))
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
      "sections": root.sectionsOf(measures.lists),
      "problems": measures.problems
    };
  }
}
