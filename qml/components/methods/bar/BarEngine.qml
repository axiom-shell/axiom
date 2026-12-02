pragma Singleton
import QtQuick

// Role: every bar of the shell, as the live shell, the bar editor
// and the palettes run them (pure). One stage, `model`, takes the bars of one
// screen (or the editor's draft, or a lone sample) and answers each as a
// record: its derived layout, look and palette, its place in its edge's stack,
// what each end meets, whether it reserves space, where its window maps.
// Enrichment of each bar (BarEnrich) and the step over the set (BarEnds) are
// one stage because a bar's place and ends read the other bars' extents and
// kinds, and those read the same env and gaps: nothing between the two steps
// is a value an owner could hold. Owners: ScreenEdgeManager (per screen, from
// its feeder `barEnv`), BarManager (the editor's draft and the samples) and
// WallpaperToneManager (palettes only, no gaps). The extras `dropOrder`,
// `fontSizeOf` and `islandGapsOf` answer the editor's drop badges, the style
// block's sample text and the feeder's island gaps.
//
// `env` is the feeder's: BarsConfig.enrichEnv plus the compositor's `gapsOut`
// and `islandGaps` (what an Automatic island gap keeps, decided by the feeder,
// BarEnrich.islandGapsFromMargin, and forwarded here). `state` is what the
// owner gathers each run: `hiddenOn` (screens a window rule hides bars on),
// `pinned` ({ [barId]: true }), `backdrops` ({ [barId]: the wallpaper under
// it }), `edgeAlpha` and `preview` (the editor's lone bar: no other bar meets
// it, so the step over the set is skipped: its record has no `zone`, `band`,
// `reserves`, `layerRank` or `attachId`, and its ends meet nothing,
// BarEnds.withEndsAlone).
//
// Stages: the style system's five layers (docs/dev/bar.md › The style system)
// meet the stage in one place. `model` runs, once per bar:
// - Look: whole (`bars.*.look`, BarLook.resolve).
// - Paint: the palette (`bars.*.palette`, BarPalette.palette) and the
//   widgets' Auto colours (`bars.*.widgets`' `autoColors`,
//   BarAutoColors.assign). Drawing: each part's colours for a state
//   (BarWidgetStyle, through BarColors and BarsConfig; WidgetLook and
//   CellLook ask BarPalette).
// - Shape: the per-bar sizes the look carries (`look.split.room`,
//   BarShapes.splitRoom; `look.shape.tabFillet`,
//   BarTabs.tabFillet). Drawing: each widget's caps, tabs, outlines and hit
//   tests.
// - Kit, Placement: drawing only (surfaces/bar/look/; BarContainer,
//   WidgetGroup, WidgetDecorations, BarWidgetHost, BarRuns).
// What a widget style is lives in BarLook's trait table alone (the `alone` row
// of the `bar` entry in scripts/engines.json); everything else reads the
// look's traits.
//
// Invariants of ends and corners, what each end meets and who wins a shared
// corner:
// - Solid bars are arranged first, then the border, then pill bars, then
//   `island` bars, then `islandPills`, then bars with no surface (`none`)
//   (BarStacks.stackRanks); between two of
//   a kind the bar on the screen's shorter edge first, so the longer bar gives
//   up its length.
// - A bar's end meets the frame, or the stroke of the bar on the perpendicular
//   edge it makes way for, or is held clear of it (BarEnds.endRows; every end
//   carries the id of its row as `rule`).
// - Stack order, corners and connected runs go by the configured reserve
//   alone, and zones by the effective one (`reserves`), so an auto-hiding bar
//   keeps its slot and pinning it never hands a corner over.
//
// Known gaps: no `solve` or `drawn` yet, so the bar's widgets are laid out in
// BarContainer from the record; the owner keeps some placement helpers
// (ScreenEdgeManager.edgesFor, stackOn, edgeOn, barStartOn).
QtObject {
  id: root

  // The API: each stage's input keys and, per output path, the function that
  // produces it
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

  // The bars of `config.bars` as records: `{ bars, islandGaps, problems }`,
  // `bars` in input order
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
