pragma Singleton
import QtQuick

// Role: every bar, as the shell, bar editor and palettes run them (pure).
// Owners: ScreenEdgeManager (`model` per screen, `solve` per bar), BarManager
// (draft, samples, previews), WallpaperToneManager (palettes).
//
// Stages: `model` answers a screen's bars (or a draft or sample) as records in
// one stage, as a bar's place and ends read the other bars' kinds and depths.
// `solve` lays a bar out at rest, `drawn` as drawn. Style layers
// (docs/dev/bar.md): `model` runs Look whole (BarLook.resolve), the palette and
// Auto colours (BarPalette.palette, BarAutoColors.assign), sizes
// (BarShapes.splitRoom, BarTabs.tabFillet); state colours, caps, tabs,
// outlines, Kit are drawing. Placement: `model` (stacks, ends, zones), `solve`
// (sections, groups, pills, runs, tabs, a lone preview section), `drawn` (frames).
// What a widget style is: BarLook and its trait tables (BarLookFlags,
// BarLookPaints) alone (engines.json `alone`).
//
// Invariants: solid bars first, then pill, island, islandPills and unbacked
// ones (BarStacks.stackRanks); of one kind, the shorter edge's first. An end
// meets the frame, the stroke of the bar it makes way for, or is held clear
// (BarEnds.endRows; each carries its `rule`). A look's traits carry the ids of
// their rows (`traits.rules`). Stacks, corners and runs go by the configured
// reserve, zones by the effective one.
//
// Known gaps: `drawn`'s requests are publishers' transitional `{ stretch,
// openings, endReaches }` (BarContainer.publishers); the owner keeps
// placement helpers (ScreenEdgeManager.innerBarsOn, stackOn, edgeOn, barStartOn).
QtObject {
  id: root

  // The API: each stage's input keys and each output path's producer
  readonly property var api: ({
      "model": {
        "in": ["config", "env", "state", "tuning"],
        "out": {
          "bars": "BarEnds.withEnds",
          "bars.*.kind": "BarEnrich.kindOf",
          "bars.*.edgeName": "BarEnrich.enrich",
          "bars.*.look": "BarLook.resolve",
          "bars.*.look.traits.rules": "BarLook.traitsOf",
          "bars.*.look.solidTraits.rules": "BarLook.traitsOf",
          "bars.*.palette": "BarPalette.palette",
          "bars.*.layerNamespace": "BarEnrich.layerNamespaceOf",
          "bars.*.zone": "BarStacks.placeStack",
          "bars.*.band": "BarStacks.placeStack",
          "bars.*.reserves": "BarStacks.reservesOf",
          "bars.*.pillsClosed": "BarStacks.innerPillsCloseOutside",
          "bars.*.rules.reserves": "BarStacks.reservesOf",
          "bars.*.ends": "BarEnds.endsOf",
          "bars.*.ends.*.rule": "BarEnds.endRows",
          "bars.*.layerRank": "BarStacks.layerRankOf",
          "bars.*.attachId": "BarStacks.joinedFrom"
        }
      },
      "solve": {
        "in": ["request", "model", "env", "tuning"],
        "out": {
          "sections": "BarSectionLayout.sectionsOf",
          "sections.*.rules": "BarSectionLayout.sectionsOf",
          "sections.*.places": "BarSizes.runPlacesIgnoreSizes",
          "groupSpans": "BarPills.groupSpans",
          "groups": "BarPills.groupsMergeWithin",
          "rules.groups": "BarPills.groupsMergeWithin",
          "pills": "BarPills.restPills",
          "shapes": "BarPills.shapesOf",
          "tabs": "BarEnds.tabBounds",
          "endMargins": "BarLayout.endMargins",
          "islandStart": "BarLayout.islandLimits",
          "islandEnd": "BarLayout.islandLimits",
          "drawnInputs": "BarLayout.restLayoutOf",
          "problems": "BarLayout.restLayoutOf"
        }
      },
      "drawn": {
        "in": ["result", "motion", "state", "tuning"],
        "out": {
          "groupRects": "BarPills.pillRects",
          "pillRects": "BarPills.endReaches",
          "startStraight": "BarPills.endReaches",
          "endStraight": "BarPills.endReaches",
          "stretchedRects": "BarPills.stretchIslands",
          "stretches": "BarPills.shownStretches",
          "stretches.*.rule": "BarPills.stretchFromRestStart",
          "shapes": "BarPills.shapesOf",
          "tabs": "BarEnds.tabBounds",
          "openings": "BarDrawnLayout.drawnLayoutOf",
          "sectionReaches": "BarDrawnLayout.sectionReaches",
          "covered": "BarDrawnLayout.drawnLayoutOf",
          "accentSpans": "BarDrawnLayout.accentSpans",
          "givingWay": "BarDrawnLayout.coveredGivesWay",
          "rules.pills": "BarDrawnLayout.drawnLayoutOf",
          "rules.stretches": "BarPills.publishersAllApply",
          "rules.givingWay": "BarDrawnLayout.coveredGivesWay"
        }
      },
      "dropOrder": {
        "in": ["sections"],
        "out": {
          "": "BarSizes.lowestPriorityDrops"
        },
        "extra": true
      },
      "fontSizeOf": {
        "in": ["baseFontSize", "thickness", "textScale"],
        "out": {
          "": "BarEnrich.fontScalesWithThickness"
        },
        "extra": true
      },
      "islandGapsOf": {
        "in": ["gapsOut", "gapsKnown", "screenMargin"],
        "out": {
          "": "BarEnrich.islandGapsFromMargin"
        },
        "extra": true
      }
    })
  // No stage reads a tuning value: the bar's constants are written in the functions that use them
  readonly property var tuning: ({})

  // The bars of `config.bars` as records, in input order
  function model(input) {
    const {
      config,
      env,
      state,
      tuning = root.tuning
    } = input;
    // A missing color resolver is a problem, not a throw: a stand-in reaches
    // every bar's palette
    const {
      resolve,
      problems
    } = BarEnrich.resolverOf(env);
    const runEnv = Object.assign({}, env, {
      "resolve": resolve
    });
    const options = BarEnrich.endsOptions(runEnv.gapsOut, runEnv.islandGaps, runEnv);
    const enriched = config.bars.map(barConfig => BarEnrich.enrichWithState({
        "barConfig": barConfig,
        "env": runEnv,
        "state": state
      }));
    return {
      "bars": state.preview === true ? BarEnds.withEndsAlone(enriched, options) : BarEnds.withEnds(enriched, options),
      "problems": problems
    };
  }

  // One bar laid out at rest from its widgets' measures
  function solve(input) {
    const {
      request,
      model,
      env,
      tuning
    } = input;
    return BarLayout.restLayoutOf(input);
  }

  // The bar `solve` laid out, as drawn this frame
  function drawn(input) {
    const {
      result,
      motion,
      state,
      tuning
    } = input;
    return BarDrawnLayout.drawnLayoutOf(input);
  }

  // The order a crowded bar drops its widgets in, per section: `{ orders, rule }`
  function dropOrder(input) {
    const {
      sections
    } = input;
    return BarSizes.lowestPriorityDrops(input);
  }

  // A bar's text size: `{ size, rule }`
  function fontSizeOf(input) {
    const {
      baseFontSize,
      thickness,
      textScale
    } = input;
    return BarEnrich.fontScalesWithThickness(input);
  }

  // The gaps an Automatic island gap keeps: `{ top, right, bottom, left, rule }`
  function islandGapsOf(input) {
    const {
      gapsOut,
      gapsKnown,
      screenMargin
    } = input;
    return BarEnrich.islandGapsFromMargin(input);
  }
}
