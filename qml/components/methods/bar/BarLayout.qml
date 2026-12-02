pragma Singleton

import QtQuick
import qs.components.methods

// The bar's rest and drawn layout, composed from BarSectionLayout,
// BarSections, BarSizes and BarPills (restLayoutOf, drawnLayoutOf). It holds
// `restLayoutOf`, which finds the request's bar and answers its sections
// (BarSectionLayout.sectionsOf) from the widgets' measures and the groups
// of widgets drawn in them (BarPills.groupSpans, groupsMergeWithin),
// `endMargins` and `islandLimits` (what the bar's ends keep clear), and the
// one place the measures are put in order.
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

  // Where windows start along the bar at `end` (its start with `atStart`)
  // for islands: held clear of a bar the end makes way for, else past the
  // frame as a window starts (BarEnds.windowInset), from `barConfig`, the
  // ends `options` (BarEnrich.endsOptions): `{ barConfig, end, atStart,
  // options }`
  function _islandInsetOf(input) {
    const {
      barConfig,
      end,
      atStart,
      options
    } = input;
    return end.held ? end.over + end.gap : BarEnds.windowInset(barConfig, end, atStart, options);
  }

  // A pill's depth from the stroke it hangs off (`pillReach`: the window's
  // outer edge, or past the frame a pill bar on the border reaches back
  // over, stripCover) and its fillets off the bar's outer edge and far
  // corners fitted to that depth (`radii`, SurfaceOutline.fitRadii: at a
  // high radius both don't fit, so they scale down by the same ratio until
  // they meet as one curve), from `{ barConfig, env }`
  function _pillRadiiOf(input) {
    const {
      barConfig,
      env
    } = input;
    const pillReach = Math.max(0, barConfig.pillDepth - barConfig.stripCover);
    return {
      "pillReach": pillReach,
      "radii": SurfaceOutline.fitRadii(pillReach - env.borderWidth, env.radius, Math.max(0, env.radius - env.borderWidth / 2))
    };
  }

  // The room kept clear at `end` of the bar (its start with `atStart`), from
  // the `env`'s border, radius and ends `options`: an island's widgets sit
  // inside its stroke and padding; a solid or pill bar, part of the frame,
  // has its widgets the screen margin in (BarEnds.endInset), a transparent
  // one's line up with the windows (BarEnds.windowInset); at an end held
  // clear of another bar a pill's free end and its fillet stay past the held
  // gap, and a plain bar's widgets at least its padding past that bar.
  // `{ barConfig, env, end, atStart, options }`
  function _endMarginOf(input) {
    const {
      barConfig,
      env,
      end,
      atStart,
      options
    } = input;
    if (barConfig.island)
      return root._islandInsetOf(input) + barConfig.islandGap;
    if (end.held && !barConfig.pills)
      return end.over + Math.max(end.gap, barConfig.edgePadding);
    if (end.held) {
      const fillet = env.screenBorder ? EdgeAttach.filletMargin(env.borderWidth, root._pillRadiiOf(input).radii.fillet) : 0;
      return end.over + end.gap + fillet + barConfig.pillGap;
    }
    if (barConfig.pills || barConfig.solid)
      return BarEnds.endInset(barConfig, end, options);
    return BarEnds.windowInset(barConfig, end, atStart, options);
  }

  // What each end of the bar keeps clear along it, `[start, end]`: `{
  // barConfig, env }`
  function endMargins(input) {
    const {
      barConfig,
      env
    } = input;
    const options = BarEnrich.endsOptions(env.gapsOut, env.islandGaps, env);
    return [true, false].map(atStart => root._endMarginOf({
        "barConfig": barConfig,
        "env": env,
        "end": atStart ? barConfig.ends.start : barConfig.ends.end,
        "atStart": atStart,
        "options": options
      }));
  }

  // Where islands may reach along a bar `length` long, from its start: `{
  // islandStart, islandEnd }`, from `{ barConfig, env, length }`
  function islandLimits(input) {
    const {
      barConfig,
      env,
      length
    } = input;
    const options = BarEnrich.endsOptions(env.gapsOut, env.islandGaps, env);
    const inset = (end, atStart) => root._islandInsetOf({
        "barConfig": barConfig,
        "end": end,
        "atStart": atStart,
        "options": options
      });
    return {
      "islandStart": inset(barConfig.ends.start, true),
      "islandEnd": length - inset(barConfig.ends.end, false)
    };
  }

  // The groups of widgets of `sections` (BarSectionLayout.sectionsOf) as
  // `{ start, end, section }` spans along a bar (BarPills.groupSpans) and
  // joined where they are at most `mergeGap` apart, `{ groupSpans, groups,
  // rules }`, from `{ sections, mergeGap }`
  function _groupsOf(input) {
    const {
      sections,
      mergeGap
    } = input;
    const spans = BarPills.groupSpans({
      "sections": sections,
      "gliding": {}
    });
    const merged = BarPills.groupsMergeWithin({
      "spans": spans,
      "mergeGap": mergeGap
    });
    return {
      "groupSpans": spans,
      "groups": merged.groups,
      "rules": {
        "groups": merged.rule
      }
    };
  }

  // The bar `request.id` names in `model.bars` laid out at rest: `{ sections,
  // groupSpans, groups, rules, endMargins, islandStart, islandEnd, problems
  // }`, the groups of widgets joined where they are at most the bar's
  // `mergeGap` apart (`rules.groups`); with no such bar, no sections or
  // groups and no rule for them (`rules.groups` null), nothing kept clear at
  // either end and an `unknownBar` problem
  function restLayoutOf(input) {
    const {
      request,
      model,
      env
    } = input;
    const barConfig = model.bars.find(bar => bar.id === request.id);
    if (barConfig === undefined)
      return {
        "sections": [],
        "groupSpans": [],
        "groups": [],
        "endMargins": [0, 0],
        "islandStart": 0,
        "islandEnd": request.length,
        "problems": [
          {
            "code": "unknownBar",
            "key": request.id,
            "detail": "no bar of that id in the model"
          }
        ],
        "rules": {
          "groups": null
        }
      };
    const measures = root._measuresOf(request);
    const margin = root.endMargins({
      "barConfig": barConfig,
      "env": env
    });
    const sections = BarSectionLayout.sectionsOf({
      "lists": measures.lists,
      "barConfig": barConfig,
      "length": request.length,
      "margin": margin
    });
    return Object.assign({
      "sections": sections,
      "endMargins": margin,
      "problems": measures.problems
    }, root._groupsOf({
      "sections": sections,
      "mergeGap": barConfig.mergeGap
    }), root.islandLimits({
      "barConfig": barConfig,
      "env": env,
      "length": request.length
    }));
  }
}
