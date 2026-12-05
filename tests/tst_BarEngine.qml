import QtQuick
import QtTest
import qs.components.methods.bar
import "bar/Rows.js" as Rows
import "bar/Fixtures.js" as Fixtures
import "bar/BarMatrix.js" as Matrix

// The bar engine's contract (BarEngine): the rows of tests/bar/Rows.js, and
// the checks a row can't hold: the model's records against the recorded layout
// golden, the wallpaper backdrop, the preview, the palettes, the layer
// namespaces and the api's paths.
TestCase {
  id: root
  name: "BarEngine"
  when: windowShown

  EngineRows {
    id: rows
    testCase: root
    facade: BarEngine
    fixtures: Fixtures.modelInputs
    rows: Rows.rows
  }

  function test_rows_data() {
    return rows.data();
  }

  function test_rows(data) {
    rows.run(data);
  }

  // The set a golden key names (`<set>/<barId>`) and its bar's screen
  function _setOf(key) {
    const [name, id] = key.split("/");
    const set = Fixtures[name]();
    return {
      "set": set,
      "id": id,
      "monitor": set.bars.find(entry => entry.id === id).monitor
    };
  }

  // The record `model` gives the bar a golden key names, run on its screen
  function _recordOf(key) {
    const found = root._setOf(key);
    return BarEngine.model(Fixtures.modelInput(found.set, found.monitor)).bars.find(bar => bar.id === found.id);
  }

  // Colours (and lists of them) as strings, so two runs compare
  function _strings(value) {
    return JSON.stringify(Array.isArray(value) ? value.map(String) : String(value));
  }

  // A palette's every key as strings
  function _paletteOf(palette) {
    return Object.keys(palette).map(key => [key, root._strings(palette[key])]);
  }

  // `model` places every bar as the layout golden recorded it, per screen
  function test_model_matches_the_layout_golden() {
    const keys = Object.keys(Matrix.expected.withEnds);
    compare(keys.length, 13);
    keys.forEach(key => compare(Fixtures.withEndsValue(root._recordOf(key)), Matrix.expected.withEnds[key], key));
  }

  // One run over every screen's bars (WallpaperToneManager's palettes) keeps their order and places each among its own screen's bars, as the per-screen runs do
  function test_one_run_over_two_screens() {
    const input = Fixtures.modelInputs.twoScreens();
    input.config.bars = Fixtures.twoScreens().bars;
    const run = BarEngine.model(input).bars;
    compare(run.map(b => b.id), input.config.bars.map(b => b.id), "BAR-11 one run");
    run.forEach(record => {
      compare(Fixtures.withEndsValue(record), Matrix.expected.withEnds["twoScreens/" + record.id], "BAR-11 one run");
      const alone = BarEngine.model(Fixtures.modelInput(Fixtures.twoScreens(), record.screenName)).bars.find(b => b.id === record.id);
      compare(root._paletteOf(record.palette), root._paletteOf(alone.palette), "BAR-11 one run");
    });
  }

  // A floating bar and a floating pill bar on one edge share a namespace: the floating bar maps first (BAR-13)
  function test_layer_ranks_of_floating_bars() {
    const input = Fixtures.modelInputs.topIslandPills();
    input.config.bars.push(Object.assign({}, Fixtures.topIsland().bars[0], {
      "id": "island"
    }));
    compare(BarEngine.model(input).bars.map(b => b.layerRank), [1, 0], "BAR-13 layer ranks");
  }

  // A bar over the wallpaper reads it as the enrichment alone does
  function test_backdrop_matches_enrich() {
    const region = {
      "mean": 128,
      "low": 0,
      "high": 255
    };
    const screens = [
      {
        "name": "DP-1",
        "width": 2560,
        "height": 1440
      }
    ];
    [["topSolid",
        {
          "id": "top",
          "surface": "bar"
        },
        true], ["topTransparentBorder",
        {
          "id": "top",
          "surface": "none",
          "style": {
            "widgetShape": "tab"
          }
        },
        true]].forEach(([name, raw, border]) => {
      const set = Fixtures[name]();
      set.env = Object.assign({}, set.env, {
        "margin": 0.05
      });
      const input = Fixtures.modelInput(set, "DP-1");
      input.state.backdrops = {
        "top": region
      };
      input.state.edgeAlpha = 1;
      const got = BarEngine.model(input).bars[0];
      const want = Fixtures.bar(Object.assign({
        "monitor": "DP-1"
      }, raw), {
        "screenBorder": border,
        "outputs": screens,
        "backdrop": region,
        "edgeAlpha": 1,
        "margin": 0.05
      });
      compare(root._strings(got.palette.backs), root._strings(want.palette.backs), name + " backs");
      compare(root._strings(got.palette.scrim), root._strings(want.palette.scrim), name + " palette scrim");
      compare(got.scrim, want.scrim, name + " scrim");
      compare(got.scrimReach, want.scrimReach, name + " scrimReach");
    });
  }

  // A preview is the enriched bar, with the ends it stands alone by
  function test_preview_is_the_enriched_bar() {
    const input = Fixtures.modelInputs.lonePreview();
    const got = BarEngine.model(input).bars[0];
    ["ends", "outerReach", "stripCover", "rules"].forEach(key => delete got[key]);
    const want = BarEnrich.enrich({
      "barConfig": input.config.bars[0],
      "gapsOut": input.env.gapsOut,
      "islandGaps": input.env.islandGaps,
      "env": input.env
    });
    compare(JSON.stringify(got), JSON.stringify(want), "BAR-03");
  }

  // The palette doesn't depend on the gaps: with none, with the set's, and
  // through the enrichment alone it is the same
  function test_palette_without_gaps() {
    const noGaps = BarEngine.model(Fixtures.modelInputs.topSolidNoGaps()).bars[0];
    const gapped = BarEngine.model(Fixtures.modelInputs.topSolid()).bars[0];
    const enriched = Fixtures.bar({
      "id": "top",
      "surface": "bar",
      "monitor": "DP-1"
    }, {
      "screenBorder": true,
      "outputs": [
        {
          "name": "DP-1",
          "width": 2560,
          "height": 1440
        }
      ]
    });
    compare(root._paletteOf(noGaps.palette), root._paletteOf(gapped.palette), "BAR-06 with gaps");
    compare(root._paletteOf(noGaps.palette), root._paletteOf(enriched.palette), "BAR-06 enriched");
  }

  // With no color resolver the palette falls back: a name starting with
  // `background` gives the background, any other the foreground
  function test_missing_resolve_palette() {
    const input = Fixtures.modelInputs.topSolidNoResolve();
    const palette = BarEngine.model(input).bars[0].palette;
    const background = String(input.env.background);
    const foreground = String(input.env.foreground);
    // background (passed through), cellHover ("backgroundHighlight",
    // BarPalette.palette), group (groupColor's default backgroundAlt,
    // BarStyle.yaml)
    ["background", "cellHover", "group"].forEach(key => compare(String(palette[key]), background, "BAR-12 " + key));
    // barText (passed through), groupStroke (groupStrokeColor's default
    // accent), separator (separatorColor's default base03), hoverOutline
    // ("border"), highlight ("accent")
    ["barText", "groupStroke", "separator", "hoverOutline", "highlight"].forEach(key => compare(String(palette[key]), foreground, "BAR-12 " + key));
  }

  // Whether `path` ("bars.*.ends.*.rule": `*` is every element or key) is
  // present on `value`
  function _present(value, path) {
    if (path.length === 0)
      return value !== undefined;
    const [head, ...rest] = path;
    if (value === undefined || value === null)
      return false;
    if (head === "*")
      return Object.values(value).every(item => root._present(item, rest));
    return root._present(value[head], rest);
  }

  // Every path the api declares is on its stage's output for every input
  // but the preview (an input with a request is solve's, one with a result
  // drawn's, any other model's), each end of a model's bar says which rule
  // decided it and a drawn bar says which rule picked its pills and which
  // gives way
  function test_api_paths_present() {
    Object.keys(Fixtures.modelInputs).filter(name => name !== "lonePreview").forEach(name => {
      const input = Fixtures.modelInputs[name]();
      let stage = "model";
      if (input.request !== undefined)
        stage = "solve";
      if (input.result !== undefined)
        stage = "drawn";
      const out = BarEngine[stage](input);
      Object.keys(BarEngine.api[stage].out).forEach(path => verify(root._present(out, path.split(".").filter(part => part !== "")), `BAR-14 ${name}: ${path} is present`));
      if (stage === "drawn")
        ["pills", "givingWay"].forEach(rule => verify(typeof out.rules[rule] === "string", `BAR-35 ${name}: rules.${rule} is a string`));
      if (stage === "model")
        out.bars.forEach(bar => ["start", "end"].forEach(side => verify(typeof bar.ends[side].rule === "string", `BAR-14 ${name}/${bar.id}: ends.${side}.rule is a string`)));
    });
  }

  // The pills a bar draws ignore the stretches asked of them: two `drawn`
  // calls differing only in a publisher's `stretch` give the same `pillRects`
  // and `groupRects` (the container's readers wait on them), the shown
  // stretches alone differ
  // An island bar's one island (its stretchedRects, 11 to 2551 px from the
  // bar's start 0) gives way to a covered span lying over its middle
  function test_drawn_island_gives_way_to_covered() {
    const input = Fixtures.drawnInput(Fixtures.topIsland(), "topIsland/top", Fixtures.chainWidgets());
    input.state.covered = [
      {
        "start": 1000,
        "end": 1100
      }
    ];
    compare(JSON.stringify(BarEngine.drawn(input).givingWay.islands), "[0]");
  }

  function test_drawn_pill_rects_ignore_stretches() {
    const plain = Fixtures.modelInputs.twoTopChainAtRest();
    const stretched = Fixtures.modelInputs.twoTopChainAtRest();
    stretched.state.requests = [
      {
        "stretch": {
          "barId": "inner",
          "pillId": "left:0",
          "start": 0,
          "end": 900
        },
        "openings": [],
        "endReaches": []
      }
    ];
    const a = BarEngine.drawn(plain);
    const b = BarEngine.drawn(stretched);
    compare(JSON.stringify(b.pillRects), JSON.stringify(a.pillRects));
    compare(JSON.stringify(b.groupRects), JSON.stringify(a.groupRects));
    verify(a.pillRects.length > 0, "the chain has pills");
    verify(JSON.stringify(b.stretches) !== JSON.stringify(a.stretches), "the stretch shows");
  }

  // While sections and widgets glide, `drawn`'s pills, group rects and
  // section reaches are today's: the group spans the container draws (the
  // literals below, from its code run over the rest result and these glides),
  // merged within the bar's mergeGap, then BarPills.pillRects (an island bar's
  // islandRects) and end reaches. The pill bar's chain widgets, the island
  // bar's, and the pill bar's chainEdge widgets (a spacer given room splits
  // the left group; the right section's divider faces the centre and hangs
  // 12 px); the chainEdge case also with a pill asked to reach the bar's end
  function test_drawn_glides_as_today() {
    const cases = [
      {
        "name": "twoTop/inner chain",
        "set": Fixtures.twoTop(),
        "bar": "twoTop/inner",
        "widgets": Fixtures.chainWidgets(),
        // the left section drawn 12 px before its rest start (1) and its
        // second widget 5 px later and 10 px shorter than at rest (126, 216)
        "gliding": {
          "section:left": {
            "start": -11,
            "length": 342
          },
          "widget:left:1": {
            "start": 131,
            "length": 206
          }
        },
        // the left group runs -11 to 326; the centre's and the right's lie at rest
        "spans": [
          {
            "start": -11,
            "end": 326,
            "section": 0
          },
          {
            "start": 1199,
            "end": 1363,
            "section": 1
          },
          {
            "start": 2405,
            "end": 2561,
            "section": 2
          }
        ],
        "reaches": [0, 0, 0],
        "requests": []
      },
      {
        "name": "topIsland/top chain",
        "set": Fixtures.topIsland(),
        "bar": "topIsland/top",
        "widgets": Fixtures.chainWidgets(),
        // the same glides, from the left section's rest start of 16
        "gliding": {
          "section:left": {
            "start": 4,
            "length": 342
          },
          "widget:left:1": {
            "start": 131,
            "length": 206
          }
        },
        "spans": [
          {
            "start": 4,
            "end": 341,
            "section": 0
          },
          {
            "start": 1199,
            "end": 1363,
            "section": 1
          },
          {
            "start": 2390,
            "end": 2546,
            "section": 2
          }
        ],
        "reaches": [0, 0, 0],
        "requests": []
      },
      {
        "name": "twoTop/inner chainEdge",
        "set": Fixtures.twoTop(),
        "bar": "twoTop/inner",
        "widgets": Fixtures.chainEdgeWidgets(),
        // the right section drawn 12 px before its rest start (2385), and the
        // left's spacer-split second group 5 px after its rest start (614)
        "gliding": {
          "section:right": {
            "start": 2373,
            "length": 176
          },
          "widget:left:2": {
            "start": 619,
            "length": 92
          }
        },
        // the left section's two groups, the centre's, and the right's, which
        // starts its hang (12) after the section's glided start
        "spans": [
          {
            "start": 1,
            "end": 123,
            "section": 0
          },
          {
            "start": 620,
            "end": 712,
            "section": 0
          },
          {
            "start": 1199,
            "end": 1363,
            "section": 1
          },
          {
            "start": 2385,
            "end": 2549,
            "section": 2
          }
        ],
        "reaches": [0, 0, 0],
        // a surface 2 px in from the bar's end, past the right pill's reach
        // within the merge gap, so a stub grows there
        "requests": [
          {
            "atStart": false,
            "to": 2560,
            "straight": false
          }
        ]
      },
      {
        "name": "twoTop/inner joined",
        "set": Fixtures.twoTop(),
        "bar": "twoTop/inner",
        // chainEdge's left (its spacer given room pushes its last widget
        // against the centre) before chain's centre (a widget first), so the
        // left joins the centre
        "widgets": Object.assign(Fixtures.chainEdgeWidgets(), {
          "center": Fixtures.chainWidgets().center
        }),
        // the left section drawn 12 px before its rest start (1) and its last
        // widget 5 px after its rest offset (1102)
        "gliding": {
          "section:left": {
            "start": -11,
            "length": 1194
          },
          "widget:left:2": {
            "start": 1107,
            "length": 92
          }
        },
        "spans": [
          {
            "start": -11,
            "end": 111,
            "section": 0
          },
          {
            "start": 1096,
            "end": 1188,
            "section": 0
          },
          {
            "start": 1199,
            "end": 1363,
            "section": 1
          },
          {
            "start": 2397,
            "end": 2561,
            "section": 2
          }
        ],
        // the centre starts 11 px past the left's last group (4 at rest: the
        // 12 px glide less the widget's 5)
        "reaches": [11, 0, 0],
        "requests": []
      }
    ];
    cases.forEach(c => {
      const input = Fixtures.drawnInput(c.set, c.bar, c.widgets);
      input.motion.gliding = c.gliding;
      input.state.requests = [
        {
          "stretch": null,
          "openings": [],
          "endReaches": c.requests
        }
      ];
      const drawn = BarEngine.drawn(input);
      // the bars' mergeGap 4 and pillGap 5 (islandGap 5 on the island bar),
      // Fixtures.env()'s connectorGap 24, the join reach 1.5 (tst_BarMatrix's
      // pillRectsCases: drawnInputs.joinReach), the island bar's
      // islandStart and islandEnd 11 and 2551
      const length = Fixtures.chainLengths()[c.bar];
      const merged = BarPills.mergeGroups(c.spans, 4);
      const groupRects = c.bar === "topIsland/top" ? [] : BarPills.pillRects({
        "groups": merged,
        "gap": 5,
        "apart": 2 * 24,
        "reach": 1.5,
        "length": length,
        "joinable": [true, true]
      });
      const pillRects = c.bar === "topIsland/top" ? BarPills.islandRects({
        "groups": merged,
        "gap": 5,
        "limitStart": 11,
        "limitEnd": 2551,
        "whole": true
      }) : BarPills.endReaches({
        "rects": groupRects,
        "requests": c.requests,
        "length": length,
        "merge": 4,
        "stub": 24
      }).rects;
      compare(JSON.stringify(drawn.groupRects), JSON.stringify(groupRects), `${c.name}: groupRects`);
      compare(JSON.stringify(drawn.pillRects), JSON.stringify(pillRects), `${c.name}: pillRects`);
      compare(drawn.sectionReaches, c.reaches, `${c.name}: sectionReaches`);
      verify(pillRects.length > 0, `${c.name}: has pills`);
      verify(c.requests.length === 0 || pillRects.length > groupRects.length, `${c.name}: the request grows a stub`);
    });
  }

  // The accent lines' spans `drawn` gives are the accent line's own: the
  // literals below come from its code run over the same inputs (the plain
  // line from the end margins and the bar's insideBorder and held ends, a pill
  // or island line from its rect trimmed by a corner at an unjoined end), with
  // the fixture env's radius 12 and border width 1 where that code reads
  // Appearance's, as the live bar env does. A pill's corner is
  // BarLayout.fitRadii's over its 35 px depth (11.5 on the inner side,
  // none on the outer), an island's the radius.
  function test_accent_spans_as_today() {
    // [name, set, bar, accent side, [start, end] per line]
    const cases = [
      // not inside the border, no end held: the whole bar
      ["topSolid/top plain line", Fixtures.topSolid(), "topSolid/top", "inner", [[0, 2560]]],
      // inside the border: clear of the end margins (11, 11)
      ["topTransparentBorder/top plain line", Fixtures.topTransparentBorder(), "topTransparentBorder/top", "inner", [[11, 2551]]],
      // the joined ends keep their length, the free ones lose the corner
      ["twoTop/inner pills, inner side", Fixtures.twoTop(), "twoTop/inner", "inner", [[0, 336.5], [1205.5, 1356.5], [2411.5, 2562]]],
      // no trim: the pills' own rects
      ["twoTop/inner pills, outer side", Fixtures.twoTop(), "twoTop/inner", "outer", [[0, 348], [1194, 1368], [2400, 2562]]],
      // the one island (11 to 2551) less the radius at each end
      ["topIsland/top island", Fixtures.topIsland(), "topIsland/top", "inner", [[23, 2539]]]];
    cases.forEach(([name, set, bar, side, spans]) => {
      const input = Fixtures.drawnInput(set, bar, Fixtures.chainWidgets());
      input.result.drawnInputs.barConfig.look.accentLine = {
        "side": side,
        "color": "accent",
        "fade": "none",
        "width": 2
      };
      compare(BarEngine.drawn(input).accentSpans.map(span => [span.start, span.end]), spans, name);
    });
  }

  // Each bar's window namespace, as the shell keys its window by: today's
  // by kind, with -long past the screen's shorter edge (from the golden's
  // solid, island, kind and shortEdge)
  readonly property var layerNamespaces: ({
      "autoHidePinned/top": "axiom-bar-long",
      "leftPillsTopTransparent/left": "axiom-bar-pill",
      "leftPillsTopTransparent/top": "axiom-bar-transparent-long",
      "topIsland/top": "axiom-bar-floating-long",
      "topIslandPills/top": "axiom-bar-floating-long",
      "topSlidingCenter/top": "axiom-bar-long",
      "topSolid/top": "axiom-bar-long",
      "topSolidHidden/top": "axiom-bar-long",
      "topTransparentBorder/top": "axiom-bar-transparent-long",
      "twoScreens/all@DP-1": "axiom-bar-long",
      "twoScreens/all@HDMI-1": "axiom-bar",
      "twoTop/inner": "axiom-bar-pill-long",
      "twoTop/outer": "axiom-bar-long"
    })

  function test_layer_namespaces() {
    const keys = Object.keys(Matrix.expected.withEnds);
    compare(Object.keys(root.layerNamespaces).join(","), keys.join(","));
    keys.forEach(key => compare(root._recordOf(key).layerNamespace, root.layerNamespaces[key], "A11 " + key));
  }

  // A segmented widget's size follows its run's cell room, the room follows
  // its run place and the place comes from the solve it sizes: the loop
  // breaks where the host's positioner sets its size, at polish, after the
  // solve's write is done. The rig is the owner's binding (a registry of
  // measures, a KeptList over one solve per change) and a stand-in host
  // (the widget's measure sent when it changes); `boundStraight` takes the
  // width from the room without the positioner
  Component {
    id: rigComponent
    Item {
      id: rig

      required property var measures
      required property var keptResults
      property bool boundStraight: false
      // The segmented widget, its measure's width left to the host, second
      // in its run after a widget of the chain's
      readonly property var widget: Fixtures.chainEdgeWidgets().right[2]
      readonly property var set: {
        const set = Fixtures.topSolid();
        set.bars[0].style = {
          "widgetStyle": "filled",
          "widgetShape": "arrow",
          "widgetGrouping": "powerline"
        };
        return set;
      }
      readonly property var barConfig: Fixtures.withEndsOf(rig.set)[0]
      readonly property var input: {
        const base = Fixtures.solveInput(rig.set, "topSolid/top", {
          "left": [Fixtures.chainWidgets().left[0], rig.widget]
        });
        base.request.measures = base.request.measures.slice(0, 1).concat(rig.measures.values);
        return base;
      }
      readonly property var _freshResults: [Object.assign({
          "id": "top"
        }, BarEngine.solve(rig.input))]
      readonly property var solvedSection: rig.keptResults.items.length > 0 ? rig.keptResults.items[0].sections[0] : null
      // The place as the host passes it, a string key
      readonly property string _runKey: JSON.stringify({
        "sized": rig.solvedSection?.places[1] ?? null
      })
      readonly property var room: BarCells.cellRoom({
        "barConfig": rig.barConfig,
        "run": JSON.parse(rig._runKey),
        "boxed": true,
        "cell": 0,
        "cells": 1,
        "content": 14
      })
      readonly property real cellLength: 40 + rig.room.lead + rig.room.trail
      // What the result sizes the widget to
      readonly property real mainSize: rig.solvedSection?.sizes[1] ?? 0
      readonly property var layoutMeasure: Object.assign({
        "screenName": "DP-1",
        "barId": "top",
        "widgetId": "left:1",
        "section": "left",
        "index": 1
      }, rig.widget, {
        "preferred": rig.boundStraight ? rig.cellLength : cells.implicitWidth,
        "minimum": rig.boundStraight ? rig.cellLength : cells.implicitWidth
      })

      Binding {
        target: rig.keptResults
        property: "fresh"
        value: rig._freshResults
      }
      Grid {
        id: cells
        Item {
          width: rig.cellLength
          height: 10
        }
      }
      onLayoutMeasureChanged: rig.measures.set(rig, rig.layoutMeasure)
      Component.onCompleted: rig.measures.set(rig, rig.layoutMeasure)
    }
  }

  // The rig over a registry and a list kept, both loaded from their files
  function _rig(boundStraight) {
    const load = (file, props) => {
      const component = Qt.createComponent(Qt.resolvedUrl("../qml/services/core/" + file));
      compare(component.status, Component.Ready, component.errorString());
      return createTemporaryObject(component, root, props);
    };
    return createTemporaryObject(rigComponent, root, {
      "measures": load("OwnerRegistry.qml"),
      "keptResults": load("KeptList.qml", {
        "idOf": r => r.id
      }),
      "boundStraight": boundStraight
    });
  }

  // The widget's size in the result settles at its measure (whole px, as
  // sizes are) with the cell room its place gives, with no binding loop
  // (its size grows at the positioner's polish, the place stays)
  function test_run_place_settles_at_polish() {
    failOnWarning(/Binding loop/);
    const rig = root._rig(false);
    verify(rig.room.lead + rig.room.trail > 0, "the place gives room");
    tryCompare(rig, "mainSize", Math.floor(40 + rig.room.lead + rig.room.trail));
  }

  // The same with the width bound straight to the room: the loop the
  // positioner breaks is there
  function test_run_place_bound_straight_loops() {
    ignoreWarning(/Binding loop detected/);
    root._rig(true);
    wait(50);
  }
}
