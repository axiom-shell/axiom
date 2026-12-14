pragma Singleton
import QtQuick

// What a surface remembers of its last answer, and what it does with it
// (pure): PlacementEngine.solve's sticky pass and `prevFor`'s body.
// `prevSeededOnOpen` answers `{ prev, rule }`: `prev` the answer a surface was
// opened with, kept while it yields or closes, null once it is released.
// `stickyResultOf` takes `solve`'s input as sent plus its `result` and answers
// the result with the stamps a scene change leaves: `ends.<end>.rule`
// `endsFollowScene` where an end differs from `prev`'s, `attach.rule`
// `stickyDropsGone` where the bar `prev` followed has left the scene. Values
// are always the fresh solve's: `prev` only stamps them, so an answer given its
// own as `prev` is itself. `keptRevealedCountsAsRevealed` answers `{ model,
// rule }`: the scene with the bars in `request.barsKeptRevealed` shown.
// Named from SurfaceRest and PlacementEngine only.
QtObject {
  id: root

  // The `prev` to keep after a claim's `outcome`: the answer at `open`, none
  // once `released`, else the one kept. `input`: outcome, prev, result
  function prevSeededOnOpen(input) {
    const {
      outcome,
      prev,
      result
    } = input;
    let kept = prev;
    if (outcome === "open")
      kept = result;
    else if (outcome === "released")
      kept = null;
    return {
      "prev": kept,
      "rule": "prevSeededOnOpen"
    };
  }

  // `result` with the stamps `prev` leaves, as sent (`result` unchanged
  // without `prev`). `input`: model, prev, result
  function stickyResultOf(input) {
    const {
      prev,
      result
    } = input;
    if (!prev)
      return result;
    return Object.assign({}, result, {
      "ends": root.endsFollowScene(input),
      "attach": root.stickyDropsGone(input)
    });
  }

  // The ends, each stamped `endsFollowScene` where it differs from `prev`'s
  // (compared without `rule` and `rules`, so a stamp lives one answer).
  // `input`: prev, result
  function endsFollowScene(input) {
    const {
      prev,
      result
    } = input;
    const same = (end, before) => !before || JSON.stringify(Object.assign({}, end, {
        "rule": null,
        "rules": null
      })) === JSON.stringify(Object.assign({}, before, {
        "rule": null,
        "rules": null
      }));
    const stamped = name => same(result.ends[name], prev.ends?.[name]) ? result.ends[name] : Object.assign({}, result.ends[name], {
        "rule": "endsFollowScene"
      });
    return result.ends && {
      "start": stamped("start"),
      "end": stamped("end")
    };
  }

  // The attach, its rule `stickyDropsGone` where `prev` followed a bar the
  // scene no longer has (none followed, none gone). `input`: model, prev, result
  function stickyDropsGone(input) {
    const {
      model,
      prev,
      result
    } = input;
    const barId = prev.attach?.barId ?? "";
    return barId !== "" && !model.barsById[barId] ? Object.assign({}, result.attach, {
      "rule": "stickyDropsGone"
    }) : result.attach;
  }

  // The scene with each band whose owner is in `input.request.barsKeptRevealed`
  // (absent: none) `shown`, and `rule` `keptRevealedCountsAsRevealed` where
  // that changed one, else null. `input`: request, model
  function keptRevealedCountsAsRevealed(input) {
    const {
      request,
      model
    } = input;
    const kept = request.barsKeptRevealed ?? [];
    const hidden = band => kept.includes(band.owner) && !band.shown;
    const edges = Object.values(model.edges);
    if (!edges.some(edge => edge.bands.some(hidden)))
      return {
        "model": model,
        "rule": null
      };
    const shown = Object.keys(model.edges).reduce((byName, name) => Object.assign(byName, {
        [name]: Object.assign({}, model.edges[name], {
          "bands": model.edges[name].bands.map(band => hidden(band) ? Object.assign({}, band, {
              "shown": true
            }) : band)
        })
      }), {});
    return {
      "model": Object.assign({}, model, {
        "edges": shown
      }),
      "rule": "keptRevealedCountsAsRevealed"
    };
  }
}
