pragma Singleton

import QtQuick
import qs.components.methods.chrome

// The bar's rest layout, composed from BarSectionLayout, BarSections,
// BarSizes and BarPills (restLayoutOf). It holds `restLayoutOf`, which finds
// the request's bar and answers its sections (BarSectionLayout.sectionsOf)
// from the widgets' measures and the groups of widgets drawn in them
// (BarPills.groupSpans, groupsMergeWithin), the
// pills (an island bar's islands too), shapes and tabs they make (restPills, shapesOf,
// BarEnds.tabBounds) with what drawing them needs (`drawnInputs`),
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

  // An attach-side fillet and the far corner beyond it, both scaled by the
  // same ratio when together they're deeper than `room` (the most fillet
  // + corner a fixed-depth box such as a pill fits: SurfaceOutline.withBoxStart's room),
  // so the two arcs meet as one S-curve rather than the corner being cut
  // down to what the fillet leaves. -> { fillet, corner }
  function fitRadii(room, fillet, corner) {
    const total = fillet + corner;
    if (!(total > room) || total <= 0)
      return {
        "fillet": fillet,
        "corner": corner
      };
    const k = Math.max(0, room) / total;
    return {
      "fillet": fillet * k,
      "corner": corner * k
    };
  }

  // A pill's depth from the stroke it hangs off (`pillReach`: the window's
  // outer edge, or past the frame a pill bar on the border reaches back
  // over, stripCover) and its fillets off the bar's outer edge and far
  // corners fitted to that depth (`radii`, BarLayout.fitRadii: at a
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
      "radii": root.fitRadii(pillReach - env.borderWidth, env.radius, Math.max(0, env.radius - env.borderWidth / 2))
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
      const fillet = env.screenBorder ? ChromeEngine.filletMargin({
        "strokeWidth": env.borderWidth,
        "radius": root._pillRadiiOf(input).radii.fillet
      }).margin : 0;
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
  // `{ start, end, section, id }` spans along a bar (BarPills.groupSpans) and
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

  // What the bar's pills, islands and tabs are drawn from, decided once:
  // `{ barConfig, start, length, pills, island, hasTabs, connectorGap,
  // mergeGap, pillGap, joinReach, joinable, islandGap, islandPills, tabOpts,
  // radii, pillReach }`. `start` is where the bar starts along its edge in
  // screen px; a pill whose end comes within `joinReach` of an unheld end
  // runs on to it (its widgets' margin there less the pill gap, and at least
  // the overlap, past half a pixel); `tabOpts` are BarEnds.tabBounds'; from
  // `{ barConfig, request, env, margin }` (`margin` the end margins)
  function _drawnInputsOf(input) {
    const {
      barConfig,
      request,
      env,
      margin
    } = input;
    const ends = [barConfig.ends.start, barConfig.ends.end];
    return Object.assign({
      "barConfig": barConfig,
      "start": request.start,
      "length": request.length,
      "pills": barConfig.pills,
      "island": barConfig.island,
      "hasTabs": barConfig.look.shape.name === "tab",
      "connectorGap": env.connectorGap,
      "mergeGap": barConfig.mergeGap,
      "pillGap": barConfig.pillGap,
      "joinReach": Math.max(barConfig.overlap, ...ends.map((end, i) => end.held ? 0 : margin[i] - barConfig.pillGap)) + 0.5,
      "joinable": ends.map(end => end.joinable),
      "islandGap": barConfig.islandGap,
      "islandPills": barConfig.islandPills,
      "tabOpts": {
        "border": env.screenBorder,
        "borderWidth": env.borderWidth,
        "radius": env.radius
      }
    }, root._pillRadiiOf(input));
  }

  // A bar's `drawnInputs` and its pills (an island bar's islands, `island`
  // true), their shapes and tabs at rest over its groups (BarPills.pillRects
  // on a pill bar, islandRects on a floating one, none elsewhere; the shapes
  // as drawn, stretchIslands with no stretch), with where islands may reach
  // (islandLimits): `{ drawnInputs, pills, shapes, tabs, islandStart,
  // islandEnd }`, from `{
  // barConfig, request, env, margin, grouped (_groupsOf) }`
  function _pillsOf(input) {
    const {
      barConfig,
      request,
      env,
      grouped
    } = input;
    const inputs = root._drawnInputsOf(input);
    const limits = root.islandLimits({
      "barConfig": barConfig,
      "env": env,
      "length": request.length
    });
    let rects = [];
    if (inputs.island)
      rects = BarPills.islandRects({
        "groups": grouped.groups,
        "gap": inputs.islandGap,
        "limitStart": limits.islandStart,
        "limitEnd": limits.islandEnd,
        "whole": !inputs.islandPills
      });
    else if (inputs.pills)
      rects = BarPills.pillRects({
        "groups": grouped.groups,
        "gap": inputs.pillGap,
        "apart": 2 * inputs.connectorGap,
        "reach": inputs.joinReach,
        "length": inputs.length,
        "joinable": inputs.joinable
      });
    const drawn = BarPills.stretchIslands(rects, [], inputs.mergeGap);
    const bounded = inputs.island ? drawn : [];
    const shared = {
      "groups": grouped.groups,
      "spans": grouped.groupSpans
    };
    return {
      "drawnInputs": inputs,
      "pills": BarPills.restPills(Object.assign({
        "rects": rects,
        "start": inputs.start,
        "island": inputs.island
      }, shared)),
      "shapes": BarPills.shapesOf(Object.assign({
        "rects": drawn,
        "inputs": inputs
      }, shared)),
      "tabs": inputs.hasTabs ? BarEnds.tabBounds(inputs.barConfig, inputs.length, bounded, inputs.tabOpts) : [],
      "islandStart": limits.islandStart,
      "islandEnd": limits.islandEnd
    };
  }

  // What a bar draws when it draws nothing: no pills, shapes or
  // tabs, nothing decided to draw them with (`drawnInputs` null) and islands
  // free to reach the whole `request.length`, as `_pillsOf` answers (a
  // preview, whose record has no `band`, and a bar the model lacks)
  function _noPillsOf(request) {
    return {
      "drawnInputs": null,
      "pills": [],
      "shapes": [],
      "tabs": [],
      "islandStart": 0,
      "islandEnd": request.length
    };
  }

  // A request that names no bar of the model laid out: no sections, groups,
  // pills or `drawnInputs`, nothing kept clear at either end and an
  // `unknownBar` problem (`restLayoutOf`'s answer, from the `request`)
  function _unknownBarOf(request) {
    return Object.assign({
      "sections": [],
      "groupSpans": [],
      "groups": [],
      "endMargins": [0, 0],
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
    }, root._noPillsOf(request));
  }

  // The bar `request.id` names in `model.bars` laid out at rest: `{ sections,
  // groupSpans, groups, rules, pills, shapes, tabs, drawnInputs,
  // endMargins, islandStart, islandEnd, problems }`, the groups of widgets
  // joined where they are at most the bar's `mergeGap` apart (`rules.groups`)
  // and the pills (or islands, `island` true) they make in screen px; with
  // no such bar, no sections, groups, pills or `drawnInputs` (null) and no
  // rule for them (`rules.groups` null), nothing kept clear at either end and an
  // `unknownBar` problem; a `request.preview` lays out one section alone
  // (BarSectionLayout.previewSectionAlone), with no pills, shapes or
  // tabs and nothing kept clear at either end
  function restLayoutOf(input) {
    const {
      request,
      model,
      env
    } = input;
    const barConfig = model.bars.find(bar => bar.id === request.id);
    if (barConfig === undefined)
      return root._unknownBarOf(request);
    const preview = request.preview === true;
    const measures = root._measuresOf(request);
    const margin = preview ? [0, 0] : root.endMargins({
      "barConfig": barConfig,
      "env": env
    });
    const sections = BarSectionLayout.sectionsOf({
      "lists": measures.lists,
      "barConfig": barConfig,
      "length": request.length,
      "margin": margin,
      "preview": preview
    });
    const grouped = root._groupsOf({
      "sections": sections,
      "mergeGap": barConfig.mergeGap
    });
    const pills = preview ? root._noPillsOf(request) : root._pillsOf({
      "barConfig": barConfig,
      "request": request,
      "env": env,
      "margin": margin,
      "grouped": grouped
    });
    return Object.assign({
      "sections": sections,
      "endMargins": margin,
      "problems": measures.problems
    }, grouped, pills);
  }
}
