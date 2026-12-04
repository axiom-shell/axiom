import QtQuick
import QtTest
import qs.components.methods
import qs.components.methods.bar
import "bar/Fixtures.js" as Fixtures

// What BarPalette gives a bar widget or a cell: the look's colors resolved
// (`palette`), a widget's `state`, a field's color under the bar's text color or
// gradient, the editor's selection fill, fading, muting and mixing, and the pulse
// ladder. Exact rows for the small functions, on enriched bars (bar/Fixtures.js).
TestCase {
  id: root

  name: "BarPalette"

  function test_selection_fill_is_the_highlight_at_fifteen_percent() {
    const fill = Qt.color(BarPalette.selectionFill({
      highlight: "#ff0000"
    }));
    fuzzyCompare(fill.a, 0.15, 0.01, "tint");
    compare(fill.r, 1);
    compare(BarPalette.selectionStroke, 2);
  }

  function test_faded_keeps_a_clear_color_clear() {
    fuzzyCompare(Qt.color(BarPalette.faded("#80ff0000", 0.5)).a, 0.25, 0.01, "from its own alpha");
    compare(Qt.color(BarPalette.faded("transparent", 0.5)).a, 0, "clear stays clear");
  }

  // Muted: mixed mutedMix toward the first back, floored at mutedContrast
  function test_muted() {
    const backs = ["#202020"];
    const m = BarPalette.muted(backs, "#ffffff");
    Fixtures.close(root, m, Tone.mix("#ffffff", "#202020", 0.45), "mixed toward the back");
    verify(Tone.contrast("#202020", m) >= 3, "above the floor");
    // Where the mix falls short of the floor it is nudged up to it
    const low = BarPalette.muted(["#202020"], "#505050");
    verify(Tone.contrast("#202020", low) >= 3 && Tone.contrast("#202020", low) < 3.3, "floored: " + Tone.contrast("#202020", low));
  }

  function test_mix_colors_meets_in_between() {
    const bar = Fixtures.bar({});
    const rest = BarWidgetStyle.widgetColors(bar, "#fb4934", "#282828", {});
    const dim = BarWidgetStyle.widgetColors(bar, "#fb4934", "#282828", {
      "muted": true
    });
    compare(BarPalette.mixColors(rest, dim, 0), rest, "0 is the first");
    const mid = BarPalette.mixColors(rest, dim, 0.5);
    Fixtures.close(root, mid.fill, Tone.mix(rest.fill, dim.fill, 0.5), "fill");
    verify(Tone.contrast(mid.iconBack[0], mid.icon) >= 3, "the mid-point's icon reads");
  }

  function test_mix_colors_keys_match_the_full_mix() {
    const bar = Fixtures.bar({});
    const rest = BarWidgetStyle.widgetColors(bar, "#fb4934", "#282828", {});
    const dim = BarWidgetStyle.widgetColors(bar, "#fb4934", "#282828", {
      "muted": true
    });
    const full = BarPalette.mixColors(rest, dim, 0.4);
    const part = BarPalette.mixColors(rest, dim, 0.4, ["text", "textBack", "fill"]);
    compare(Object.keys(part).sort(), ["fill", "text", "textBack"], "only its keys");
    for (const key of ["fill", "text", "textBack"])
      compare(part[key], full[key], key);
  }

  function test_state() {
    const palette = {
      "gradientStops": ["#000000", "#ffffff"]
    };
    const s = BarPalette.state(palette, {
      "spot": 0.5,
      "auto": true,
      "muted": true
    });
    Fixtures.same(root, s.gradient, Qt.rgba(0.5, 0.5, 0.5, 1), "the gradient at its spot");
    compare([s.auto, s.muted, s.splits, s.hovered, s.pressed, s.run, s.group, s.solid, s.level, s.hover], [true, true, false, false, false, false, false, false, false, null]);
    compare(BarPalette.state(palette, {}).gradient, null, "no spot");
    compare(BarPalette.state({
      "gradientStops": null
    }, {
      "spot": 0.5
    }).gradient, null, "no gradient");
  }

  // The palette resolves every bar color once; a user's colors are as set
  function test_palette() {
    const resolve = Fixtures.resolverOf(Fixtures.theme);
    const p = Fixtures.bar({
      "gradient": true,
      "gradientFrom": "base08",
      "gradientVia": "",
      "gradientTo": "base0D",
      "widgetTextColor": "base0B",
      "separatorColor": "base0E",
      "accentLine": "inner",
      "accentLineColor": "base0A",
      "accentLineFade": "base0D",
      "groupColor": "base02",
      "groupStrokeColor": "base03"
    }).palette;
    Fixtures.same(root, p.barText, Fixtures.theme.foreground, "the bar's text");
    Fixtures.same(root, p.background, Fixtures.theme.background, "the background");
    [["override", "base0B"], ["group", "base02"], ["groupStroke", "base03"], ["separator", "base0E"]].forEach(([key, name]) => Fixtures.same(root, p[key], resolve(name), key));
    compare(p.gradientStops.length, 2, "stops");
    Fixtures.same(root, p.accentLine.startColor, resolve("base0A"), "accent line from");
    Fixtures.same(root, p.accentLine.endColor, resolve("base0D"), "accent line fades to");
    Fixtures.same(root, p.hoverOutline, Fixtures.theme.border, "hover outline");
    Fixtures.same(root, p.cellHover, Fixtures.theme.backgroundHighlight, "cell hover");
    Fixtures.same(root, p.highlight, Fixtures.theme.accent, "editor highlight");
    const plain = Fixtures.bar({}).palette;
    compare([plain.override, plain.gradientStops, plain.accentLine], [null, null, null], "Auto text, no gradient, no line");
    Fixtures.same(root, Fixtures.bar({
      "accentLine": "outer",
      "accentLineColor": "base0A"
    }).palette.accentLine.endColor, resolve("base0A"), "no fade: one color");
  }

  // A field's color: the gradient's where it gives way; under the bar's
  // text color an Auto one takes it unless it is a state color (warning, critical, rise, fall)
  function test_field_color() {
    const stops = {
      "override": null,
      "gradientStops": ["#000000", "#ffffff"]
    };
    Fixtures.same(root, BarPalette.fieldColor({
      "palette": stops,
      "spot": 0.5,
      "color": "#ff0000",
      "givesWay": true,
      "role": "accent"
    }), Qt.rgba(0.5, 0.5, 0.5, 1), "on the fade");
    Fixtures.same(root, BarPalette.fieldColor({
      "palette": stops,
      "spot": 0.5,
      "color": "#ff0000",
      "givesWay": false,
      "role": "accent"
    }), "#ff0000", "not giving way");
    Fixtures.same(root, BarPalette.fieldColor({
      "palette": stops,
      "spot": -1,
      "color": "#ff0000",
      "givesWay": true,
      "role": "accent"
    }), "#ff0000", "no place on the bar");
    Fixtures.same(root, BarPalette.fieldColor({
      "palette": {
        "override": null,
        "gradientStops": null
      },
      "spot": 0.5,
      "color": "#ff0000",
      "givesWay": true,
      "role": "accent"
    }), "#ff0000", "no gradient");
    const set = {
      "override": Qt.color("#00ff00"),
      "gradientStops": null
    };
    ["accent", "alt", "off", "neutral"].forEach(role => Fixtures.same(root, BarPalette.fieldColor({
        "palette": set,
        "spot": 0.5,
        "color": "#ff0000",
        "givesWay": true,
        "role": role
      }), "#00ff00", role + " takes the override"));
    ["warning", "critical", "rise", "fall", ""].forEach(role => Fixtures.same(root, BarPalette.fieldColor({
        "palette": set,
        "spot": 0.5,
        "color": "#ff0000",
        "givesWay": true,
        "role": role
      }), "#ff0000", (role || "a set colour") + " keeps its own"));
  }
  // -- Pulse ladder --

  // Whether `x` and `y` hold the same colours, arrays and fields
  function deepSame(x, y) {
    const isColor = v => (typeof v === "string" && /^(#[0-9a-fA-F]+|transparent)$/.test(v)) || (typeof v === "object" && v !== null && v.r !== undefined);
    if (isColor(x) && isColor(y))
      return Qt.colorEqual(x, y);
    if (Array.isArray(x) || Array.isArray(y))
      return Array.isArray(x) && Array.isArray(y) && x.length === y.length && x.every((v, i) => root.deepSame(v, y[i]));
    if (x !== null && typeof x === "object" && y !== null && typeof y === "object") {
      const keys = Object.keys(x);
      return keys.length === Object.keys(y).length && keys.every(k => k in y && root.deepSame(x[k], y[k]));
    }
    return x === y;
  }

  function ladderPair(look) {
    const bar = Fixtures.bar({
      "widgetStyle": look
    });
    return [BarWidgetStyle.widgetColors(bar, "#fb4934", "#282828", {}), BarWidgetStyle.widgetColors(bar, "#fb4934", "#282828", {
        "muted": true
      })];
  }

  function test_pulse_ladder() {
    for (const look of ["filled", "outline"]) {
      const [a, b] = root.ladderPair(look);
      const ladder = BarPalette.pulseLadder(a, b, 16, null);
      compare(ladder.length, 17, look + ": 17 entries");
      verify(ladder[0] === a, look + ": [0] is the first");
      verify(ladder[16] === b, look + ": [16] is the muted");
      for (let k = 1; k < 16; k++)
        verify(root.deepSame(ladder[k], BarPalette.mixColors(a, b, k / 16)), `${look}: step ${k}`);
    }
  }

  function test_pulse_ladder_keys() {
    const keys = ["content", "back"];
    const bar = Fixtures.bar({
      "widgetStyle": "filled"
    });
    const cell = muted => BarWidgetStyle.cell({
        "look": bar.look,
        "palette": bar.palette,
        "state": BarPalette.state(bar.palette, {
          "muted": muted
        }),
        "color": "#fb4934",
        "own": "#282828",
        "cellState": "urgent"
      });
    const a = cell(false), b = cell(true);
    const ladder = BarPalette.pulseLadder(a, b, 16, keys);
    compare(ladder.length, 17, "17 entries");
    verify(ladder[0] === a, "[0] is the first");
    verify(root.deepSame(ladder[16], Object.assign({}, a, b)), "[16] is the first with the muted's fields over it");
    for (let k = 1; k < 16; k++)
      verify(root.deepSame(ladder[k], Object.assign({}, a, BarPalette.mixColors(a, b, k / 16, keys))), `step ${k}`);
  }

  function test_pulse_steps() {
    compare(BarPalette.pulseSteps, 16);
  }
}
