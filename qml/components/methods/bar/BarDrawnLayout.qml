pragma Singleton

import QtQuick

// A bar as drawn this frame (pure): its rest layout (solve's result) with its
// sections and widgets where they glide, its pills stretched for the surfaces
// open on them, its tabs, the accent lines' spans (accentSpans), and what
// gives way where a surface covers the bar (coveredGivesWay).
// Holds drawnLayoutOf, which picks where the pills' groups come from
// (restPillsOnly while nothing glides, pillGlidesWithSection otherwise) and
// answers how far each joined section reaches (sectionReaches) over them.
// Calls BarPills, BarEnds and BarSections.
QtObject {
  id: root

  // The drawn pills' spans and groups at rest, unmoved: the rest layout's
  // own (`result.groupSpans`, `result.groups`), `{ result }`
  function restPillsOnly(input) {
    const {
      result
    } = input;
    return {
      "spans": result.groupSpans,
      "groups": result.groups,
      "rule": "restPillsOnly"
    };
  }

  // The drawn pills' spans and groups while a section or widget glides: the
  // group spans at `gliding` (BarPills.groupSpans) joined within the bar's
  // `mergeGap` (BarPills.mergeGroups), `{ result, gliding }`
  function pillGlidesWithSection(input) {
    const {
      result,
      gliding
    } = input;
    const spans = BarPills.groupSpans({
      "sections": result.sections,
      "gliding": gliding
    });
    return {
      "spans": spans,
      "groups": BarPills.mergeGroups(spans, result.drawnInputs.mergeGap),
      "rule": "pillGlidesWithSection"
    };
  }

  // Whether every `section:<name>` and `widget:<id>` entry of `gliding` the
  // bar's sections have is absent or where it lies at rest (a section at
  // `mainPos` for `usedLength`, a widget at its offset for its size), from
  // `{ result, gliding }`
  function _atRest(input) {
    const {
      result,
      gliding
    } = input;
    const lies = (glide, start, length) => glide === undefined || glide.start === start && glide.length === length;
    return result.sections.every((section, s) => lies(gliding[`section:${BarSections.sectionNames[s]}`], section.mainPos, section.usedLength) && section.widgetIds.every((id, i) => lies(gliding[`widget:${id}`], section.offsets[i], section.sizes[i] ?? 0)));
  }

  // Per section, how far past its last group the one it joins after it
  // starts, as drawn, from the section joins (`result.sections[s].joins`)
  // and the drawn group spans: `{ sections, spans }`
  function sectionReaches(input) {
    const {
      sections,
      spans
    } = input;
    return sections.map((section, a) => {
      const b = sections.findIndex((other, i) => i > a && other.joins.start);
      if (!section.joins.end || b < 0)
        return 0;
      const before = spans.filter(span => span.section === a).pop();
      const after = spans.find(span => span.section === b);
      return before && after ? Math.max(0, after.start - before.end) : 0;
    });
  }

  // The drawn pill chain over `groups` (the picked rule's), each step from the one before:
  // the pills of the groups (BarPills.pillRects), the pills as drawn (an
  // island bar's islandRects, a pill bar's end reaches' rects, else none),
  // the stretches on them (BarPills.onPills, the end reaches' on a pill bar)
  // as shown (BarPills.shownStretches) and the shapes they make
  // (BarPills.stretchIslands), from the bar's `result.drawnInputs`:
  // `{ groupPills, pillRects, startStraight, endStraight, stretches,
  // pillShapes, pills, islands, tabs }` (the shapes the bar's kind draws,
  // BarPills.drawnShapes, and its tabs over its islands, BarEnds.tabBounds,
  // on the tab look), from `{ result, groups, spans, requests }` (`requests`
  // the `drawn` state's)
  function _drawnPillsOf(input) {
    const {
      result,
      groups,
      spans,
      requests
    } = input;
    const inputs = result.drawnInputs;
    const groupPills = inputs.pills ? BarPills.pillRects({
      "groups": groups,
      "gap": inputs.pillGap,
      "apart": 2 * inputs.connectorGap,
      "reach": inputs.joinReach,
      "length": inputs.length,
      "joinable": inputs.joinable
    }) : [];
    const reach = BarPills.endReaches({
      "rects": groupPills,
      "requests": requests.endReaches,
      "length": inputs.length,
      "merge": inputs.mergeGap,
      "stub": inputs.connectorGap
    });
    let pillRects = [];
    if (inputs.islands)
      pillRects = BarPills.islandRects({
        "groups": groups,
        "gap": inputs.islandGap,
        "limitStart": result.islandStart,
        "limitEnd": result.islandEnd,
        "whole": !inputs.islandPills
      });
    else if (inputs.pills)
      pillRects = reach.rects;
    const wanted = BarPills.onPills(pillRects, requests.stretches).concat(inputs.pills ? reach.stretches : []);
    const stretches = BarPills.shownStretches(pillRects, wanted, inputs.length);
    const pillShapes = BarPills.stretchIslands(pillRects, stretches, inputs.mergeGap);
    const islandShapes = inputs.islands ? pillShapes : [];
    const shaped = BarPills.drawnShapes({
      "rects": pillShapes,
      "groups": groups,
      "spans": spans,
      "inputs": inputs
    });
    return {
      "groupPills": groupPills,
      "pillRects": pillRects,
      "startStraight": reach.startStraight,
      "endStraight": reach.endStraight,
      "stretches": stretches,
      "pillShapes": pillShapes,
      "pills": shaped.pills,
      "islands": shaped.islands,
      "tabs": inputs.tabs ? BarEnds.tabBounds(inputs.barConfig, inputs.length, islandShapes, inputs.tabOpts) : []
    };
  }

  // The accent lines' spans, `{ start, end }` in container px: none without
  // an accent line; one per pill rect on a pill or island bar, clear of its
  // rounded corners at an unjoined end (an island's `radius`, an inner pill
  // line's `corner`); else one along the bar, clear of the border and the
  // ends held clear (`endMargins`): from `{ barConfig, pillRects, endMargins,
  // length, pills, islands, radius, corner }`
  function accentSpans(input) {
    const {
      barConfig,
      pillRects,
      endMargins,
      length,
      pills,
      islands,
      radius,
      corner
    } = input;
    const line = barConfig.look.accentLine;
    if (line === null)
      return [];
    if (!pills && !islands) {
      const kept = (side, margin) => barConfig.insideBorder || barConfig.ends[side].held ? margin : 0;
      return [
        {
          "start": kept("start", endMargins[0]),
          "end": length - kept("end", endMargins[1])
        }
      ];
    }
    let trim = 0;
    if (islands)
      trim = radius;
    else if (line.side === "inner")
      trim = corner;
    const unjoined = joined => joined ? 0 : trim;
    return pillRects.map(rect => {
      const lead = unjoined(rect.startJoined);
      const trail = unjoined(rect.endJoined);
      return {
        "start": rect.start + lead,
        "end": rect.start + lead + Math.max(0, rect.length - lead - trail)
      };
    });
  }

  // The indices of the `sections` spans, drawn `islands` and accent `lines`
  // (none on a `pills` bar) a `covered` span overlaps, all in container px:
  // from `{ sections, islands, lines, pills, covered }`
  function coveredGivesWay(input) {
    const {
      sections,
      islands,
      lines,
      pills,
      covered
    } = input;
    const overlaps = span => covered.some(c => c.start < span.end && c.end > span.start);
    const overlapping = spans => spans.map((span, i) => i).filter(i => overlaps(spans[i]));
    return {
      "sections": overlapping(sections),
      "islands": overlapping(islands.map(island => ({
            "start": island.start,
            "end": island.start + island.length
          }))),
      "lines": pills ? [] : overlapping(lines),
      "rule": "coveredGivesWay"
    };
  }

  // What gives way where `covered` (screen px) lies over the bar: `covered`
  // moved into the bar's container frame, the accent spans, and which
  // sections (as drawn at `gliding`), island shapes (an island bar's
  // `pillShapes`) and accent spans it overlaps (coveredGivesWay): `{ covered,
  // accentSpans, givingWay, rule }`, from `{ result, gliding, pillRects,
  // pillShapes, covered }`
  function _givingWayOf(input) {
    const {
      result,
      gliding,
      pillRects,
      pillShapes,
      covered
    } = input;
    const inputs = result.drawnInputs;
    const spans = root.accentSpans({
      "barConfig": inputs.barConfig,
      "pillRects": pillRects,
      "endMargins": result.endMargins,
      "length": inputs.length,
      "pills": inputs.pills,
      "islands": inputs.islands,
      "radius": inputs.tabOpts.radius,
      "corner": inputs.radii.corner
    });
    const inFrame = covered.map(c => ({
          "start": c.start - inputs.start,
          "end": c.end - inputs.start
        }));
    const giving = root.coveredGivesWay({
      "sections": BarPills.sectionSpans({
        "sections": result.sections,
        "gliding": gliding
      }),
      "islands": inputs.islands ? pillShapes : [],
      "lines": spans,
      "pills": inputs.pills,
      "covered": inFrame
    });
    return {
      "covered": inFrame,
      "accentSpans": spans,
      "givingWay": {
        "sections": giving.sections,
        "islands": giving.islands,
        "lines": giving.lines
      },
      "rule": giving.rule
    };
  }

  // What a bar draws when it has nothing to draw from (an `unknownBar`
  // result, `drawnInputs` null): every output empty and no rule for the
  // pills or the giving way
  function _nothingDrawnOf() {
    return {
      "groupPills": [],
      "pillRects": [],
      "startStraight": false,
      "endStraight": false,
      "stretches": [],
      "pillShapes": [],
      "pills": [],
      "islands": [],
      "tabs": [],
      "openings": [],
      "sectionReaches": [],
      "covered": [],
      "accentSpans": [],
      "givingWay": {
        "sections": [],
        "islands": [],
        "lines": []
      },
      "rules": {
        "pills": null,
        "givingWay": null
      }
    };
  }

  // The bar `result` (BarEngine.solve's answer) names as drawn this frame:
  // `{ groupPills, pillRects, startStraight, endStraight, stretches,
  // pillShapes, pills, islands, tabs, openings, sectionReaches, covered,
  // accentSpans, givingWay, rules }`, the pills' groups from the rule that
  // fits `motion.gliding` (`rules.pills`), what gives way where
  // `state.covered` lies over the bar (`givingWay`, `rules.givingWay`); a
  // result with no `drawnInputs` (no bar) draws nothing and decides nothing
  // (null rules): from `{ result, motion, state }`
  function drawnLayoutOf(input) {
    const {
      result,
      motion,
      state
    } = input;
    if (result.drawnInputs === null)
      return root._nothingDrawnOf();
    const gliding = motion.gliding;
    const picked = root._atRest({
      "result": result,
      "gliding": gliding
    }) ? root.restPillsOnly({
      "result": result
    }) : root.pillGlidesWithSection({
      "result": result,
      "gliding": gliding
    });
    const drawn = root._drawnPillsOf({
      "result": result,
      "groups": picked.groups,
      "spans": picked.spans,
      "requests": state.requests
    });
    const giving = root._givingWayOf({
      "result": result,
      "gliding": gliding,
      "pillRects": drawn.pillRects,
      "pillShapes": drawn.pillShapes,
      "covered": state.covered
    });
    return Object.assign(drawn, {
      "openings": state.requests.openings,
      "sectionReaches": root.sectionReaches({
        "sections": result.sections,
        "spans": picked.spans
      }),
      "covered": giving.covered,
      "accentSpans": giving.accentSpans,
      "givingWay": giving.givingWay,
      "rules": {
        "pills": picked.rule,
        "givingWay": giving.rule
      }
    });
  }
}
