pragma Singleton
import QtQuick

// Role: every bar of the shell, as the live shell, the bar editor and the
// palettes run them (pure). Owners: ScreenEdgeManager (`model` per screen),
// BarManager (draft, samples, previews), WallpaperToneManager (palettes).
//
// Stages: `model` answers one screen's bars (or the draft, or a lone sample)
// as records: layout, look, palette, stack place, ends, reserve, window; one
// stage, as a bar's place and ends read the other bars' kinds and depths.
// `solve` lays one bar out at rest, `drawn` as this frame draws it. Style
// layers (docs/dev/bar.md › The style system): `model` runs Look whole
// (BarLook.resolve), Paint's palette and Auto colours (BarPalette.palette,
// BarAutoColors.assign) and Shape's per-bar sizes (BarShapes.splitRoom,
// BarTabs.tabFillet); per-state colours, caps, tabs, outlines and Kit are
// drawing; Placement is `model` (stacks, ends, zones), `solve` (sections,
// groups, pills, runs, tabs, a lone preview section), `drawn` (a frame's).
// What a widget style is: BarLook's trait table alone (engines.json `alone`).
//
// Invariants: solid bars first, then the border, pill, island, islandPills
// and unbacked ones (BarStacks.stackRanks); of one kind, the shorter edge's
// first. An end meets the frame, the stroke of the bar it makes way for, or
// is held clear (BarEnds.endRows; each carries its `rule`). Stacks, corners
// and runs go by the configured reserve, zones by the effective one.
//
// Known gaps: no owner runs `solve` or `drawn` yet, so BarContainer lays the
// widgets out; requests are pushed (BarContainer.setRequest); the owner keeps
// placement helpers (ScreenEdgeManager.edgesFor, stackOn, edgeOn, barStartOn).
QtObject {
  id: root

  // The API: each stage's input keys and each output path's producer
  readonly property var api: ({
      "model": {
        "in": ["config", "env", "state", "tuning"],
        "out": {
          "bars": "BarEnds.withEnds",
          "islandGaps": "BarEnrich.islandGapsFromMargin",
          "bars.*.kind": "BarEnrich.kindOf",
          "bars.*.edgeName": "BarEnrich.enrich",
          "bars.*.look": "BarLook.resolve",
          "bars.*.palette": "BarPalette.palette",
          "bars.*.layerNamespace": "BarEnrich.layerNamespaceOf",
          "bars.*.zone": "BarStacks.placeStack",
          "bars.*.band": "BarStacks.placeStack",
          "bars.*.reserves": "BarStacks.reservesOf",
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
          "islands": "BarPills.islandRects",
          "shapes": "BarPills.restShapes",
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
          "groupPills": "BarPills.pillRects",
          "pillRects": "BarPills.endReaches",
          "startStraight": "BarPills.endReaches",
          "endStraight": "BarPills.endReaches",
          "pillShapes": "BarPills.stretchIslands",
          "stretches": "BarPills.shownStretches",
          "pills": "BarPills.drawnShapes",
          "islands": "BarPills.drawnShapes",
          "tabs": "BarEnds.tabBounds",
          "openings": "BarDrawnLayout.drawnLayoutOf",
          "sectionReaches": "BarDrawnLayout.sectionReaches",
          "covered": "BarDrawnLayout.drawnLayoutOf",
          "accentSpans": "BarDrawnLayout.accentSpans",
          "givingWay": "BarDrawnLayout.coveredGivesWay",
          "rules.pills": "BarDrawnLayout.drawnLayoutOf",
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
  // The bar engine has no product constants of its own yet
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
      "islandGaps": env.islandGaps,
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
