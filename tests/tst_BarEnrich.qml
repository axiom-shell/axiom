import QtQuick
import QtTest
import qs.components.methods.bar
import "bar/Fixtures.js" as Fixtures

// BarEnrich's pure rules: a type's Auto color fields from the schema, the
// Auto colors picked into a bar's widgets, a bar's kind and what it
// reserves. Bars come from the real schema's defaults (bar/Fixtures.js).
TestCase {
  name: "BarEnrich"

  readonly property var fields: ({
      "Alpha": {
        "stateColor": {
          "role": "accent",
          "gradient": true
        },
        "offColor": {
          "role": "off",
          "gradient": false
        }
      }
    })

  // Alpha: a visible, a hidden, and one of a type with no Auto fields
  function widgets(over) {
    return {
      "left": [
        {
          "type": "Alpha",
          "properties": {}
        },
        {
          "type": "Alpha",
          "visible": false,
          "properties": {}
        }
      ],
      "center": [
        {
          "type": "Plain",
          "properties": {}
        }
      ],
      "right": []
    };
  }

  function test_with_auto_colors_picks_each_empty_field_with_its_role_and_gradient() {
    const bar = Fixtures.bar({});
    const out = BarEnrich.withAutoColors(widgets(), bar.look, Fixtures.env({
      "autoColorFields": fields
    }));
    const first = out.left[0];
    compare(Object.keys(first.autoColors).sort(), ["offColor", "stateColor"]);
    compare(first.autoColors.stateColor, {
      "role": "accent",
      "gradient": true
    });
    compare(first.autoColors.offColor, {
      "role": "off",
      "gradient": false
    });
    verify(first.properties.stateColor !== "" && first.properties.offColor !== "", "colors picked");
  }

  // A trend's Auto colors are success and error, swapped under Red for gains
  function test_with_auto_colors_gives_rise_and_fall_their_colors() {
    const raw = {
      "left": [
        {
          "type": "Markets",
          "properties": {}
        }
      ]
    };
    const fields = {
      "Markets": {
        "upColor": {
          "role": "rise",
          "gradient": false
        },
        "downColor": {
          "role": "fall",
          "gradient": false
        }
      }
    };
    const picked = over => BarEnrich.withAutoColors(raw, Fixtures.bar({}).look, Fixtures.env(Object.assign({
        "autoColorFields": fields
      }, over))).left[0].properties;
    compare([picked({}).upColor, picked({}).downColor], ["success", "error"]);
    compare([picked({
        "redForGains": true
      }).upColor, picked({
        "redForGains": true
      }).downColor], ["error", "success"]);
  }

  function test_with_auto_colors_skips_hidden_widgets_and_unknown_types() {
    const raw = widgets();
    const out = BarEnrich.withAutoColors(raw, Fixtures.bar({}).look, Fixtures.env({
      "autoColorFields": fields
    }));
    compare(out.left[1], raw.left[1], "a hidden widget is left as it was");
    compare(out.center, raw.center, "a type with no Auto fields too");
    compare(out.right, raw.right, "and an empty section");
  }

  function test_with_auto_colors_keeps_a_set_color() {
    const raw = widgets();
    raw.left[0].properties.stateColor = "base0B";
    const out = BarEnrich.withAutoColors(raw, Fixtures.bar({}).look, Fixtures.env({
      "autoColorFields": fields
    }));
    compare(out.left[0].properties.stateColor, "base0B", "as set");
    compare(Object.keys(out.left[0].autoColors), ["offColor"], "only the empty one is Auto");
  }

  // The schema's own: Battery's charging color gives way to the gradient,
  // its warning color does not
  function test_auto_color_fields_reads_the_schema() {
    const all = BarEnrich.autoColorFields(Fixtures.schema());
    compare(all.Battery.chargingColor, {
      "role": "alt",
      "gradient": true
    });
    compare(all.Battery.lowColor.gradient, false, "x-autoColor without x-autoGradient");
    compare(all.Battery.lowColor.role, "warning");
    compare(BarEnrich.autoColorFields(null), {}, "no schema");
    compare(BarEnrich.autoColorFields({}), {}, "no definitions");
  }

  // A bar built with the real fields has its widgets' Auto colors picked
  function test_enrich_picks_auto_colors_of_its_widgets() {
    const bar = Fixtures.bar({
      "widgets": {
        "left": [
          {
            "type": "Battery",
            "properties": {}
          }
        ],
        "center": [],
        "right": []
      }
    });
    const battery = bar.widgets.left[0];
    verify(battery.autoColors !== undefined && battery.autoColors.chargingColor.gradient, "Battery's charging color is Auto and gives way");
    verify(battery.properties.chargingColor !== "", "and picked");
  }

  // A window rule hides the bar (hiddenByRule): enriched as an always-
  // auto-hiding one, whatever it is configured as
  function test_enrich_hidden_by_rule() {
    const hidden = Fixtures.bar({
      "autoHide": "never",
      "reserveSpace": true,
      "revealOnWorkspace": true,
      "revealOnActivity": true,
      "surface": "solid",
      "shadow": {
        "enabled": true
      },
      "hiddenByRule": true
    }, {
      "screenBorder": true
    });
    compare(hidden.autoHide, "always");
    verify(hidden.autoHiding);
    verify(!hidden.reserveSpace);
    verify(!hidden.revealOnWorkspace);
    verify(!hidden.revealOnActivity);
    verify(hidden.hiddenByRule);
    const kept = Fixtures.bar({
      "autoHide": "never",
      "reserveSpace": true,
      "surface": "solid",
      "shadow": {
        "enabled": true
      }
    }, {
      "screenBorder": true
    });
    verify(!kept.hiddenByRule);
    compare(kept.autoHide, "never");
    verify(kept.reserveSpace);
    // Under the border a reserving solid bar leaves its shadow to it;
    // hidden, it casts its own
    compare(kept.shadow, false);
    verify(hidden.look.values.shadow);
    verify(hidden.shadow);
    compare(Fixtures.bar({
      "autoHide": "whenCovered",
      "hiddenByRule": true
    }).autoHide, "always");
  }

  function test_kind_of() {
    const kind = (surface, floating) => BarEnrich.kindOf({
        "surface": surface,
        "floating": floating
      });
    compare(kind("none", true), "transparent", "no surface never floats");
    compare(kind("none", false), "transparent");
    compare(kind("pills", false), "pills");
    compare(kind("pills", true), "floatingPills");
    compare(kind("bar", false), "solid");
    compare(kind("bar", true), "floating");
  }

  function test_reserve_trim() {
    const bar = (kind, side) => ({
          "kind": kind,
          "look": {
            "accentLine": side ? {
              "side": side
            } : null
          }
        });
    compare(BarEnrich.reserveTrim(bar("transparent", ""), 10), 10, "transparent: its gaps_out");
    compare(BarEnrich.reserveTrim(bar("transparent", "outer"), 10), 10, "an outer line is no inner edge");
    compare(BarEnrich.reserveTrim(bar("transparent", "inner"), 10), 0, "an inner line is the edge");
    compare(BarEnrich.reserveTrim(bar("solid", ""), 10), 0, "a surface reserves its extent");
  }

  function test_icon_gap_is_one_and_a_half_inner_gaps() {
    const plain = Fixtures.bar({});
    compare(plain.iconGap, plain.innerGap * 1.5);
    const tall = Fixtures.bar({
      "thickness": 40
    });
    verify(tall.innerGap > plain.innerGap, "a taller bar scales its gap");
    compare(tall.iconGap, tall.innerGap * 1.5);
  }

  function test_font_size_scales_with_thickness_and_text_scale() {
    compare(BarEnrich.fontSize(14, 26, 100), 14, "the reference thickness at 100%");
    compare(BarEnrich.fontSize(14, 52, 100), 28, "twice as thick");
    compare(BarEnrich.fontSize(14, 26, 150), 21, "a text scale of 150%");
    compare(BarEnrich.fontSize(14, 40, 120), 26, "rounded: 14 × 40/26 × 120%");
    const bar = Fixtures.bar({
      "thickness": 40,
      "textScale": 120
    });
    compare(bar.fontSize, BarEnrich.fontSize(Fixtures.env({}).baseFontSize, 40, 120), "enrich takes the same size");
  }

  function test_font_scales_with_thickness_names_its_rule() {
    compare(BarEnrich.fontScalesWithThickness({
      "baseFontSize": 14,
      "thickness": 40,
      "textScale": 120
    }), {
      "size": 26,
      "rule": "fontScalesWithThickness"
    });
  }

  // The islands' gaps are the compositor's when a backend answered them
  // (BarEngine.model's feeder passes them on whole), else the screen margin
  function test_island_gaps_from_margin_keeps_known_gaps() {
    const gapsOut = {
      "top": 10,
      "right": 10,
      "bottom": 10,
      "left": 10
    };
    compare(BarEnrich.islandGapsFromMargin({
      "gapsOut": gapsOut,
      "gapsKnown": true,
      "screenMargin": 8
    }), {
      "top": 10,
      "right": 10,
      "bottom": 10,
      "left": 10,
      "rule": "islandGapsFromMargin"
    });
    compare(BarEnrich.islandGapsFromMargin({
      "gapsOut": {},
      "gapsKnown": false,
      "screenMargin": 8
    }), {
      "top": 8,
      "right": 8,
      "bottom": 8,
      "left": 8,
      "rule": "islandGapsFromMargin"
    });
  }

  // No wallpaper backdrop (an opaque bar, or one not asked): today's object,
  // with none of the backdrop's keys
  function test_without_a_backdrop_no_backs_or_scrim_keys() {
    for (const surface of ["none", "solid", "pills"]) {
      const bar = Fixtures.bar({
        "surface": surface
      });
      verify(!("backs" in bar.palette), surface + ": no backs");
      verify(!("scrim" in bar.palette), surface + ": no palette scrim");
      verify(!("scrim" in bar), surface + ": no scrim");
      verify(!("scrimReach" in bar), surface + ": no scrimReach");
    }
    const same = Fixtures.bar({
      "surface": "none"
    }, {
      "backdrop": null
    });
    verify(!("backs" in same.palette), "a null backdrop is none");
  }

  // A transparent bar given a backdrop reserves its shade's fade room
  function test_a_transparent_bar_reserves_the_fade_room() {
    const env = {
      "backdrop": {
        "mean": 128,
        "low": 0,
        "high": 255
      },
      "edgeAlpha": 1,
      "margin": 0.05
    };
    const bar = Fixtures.bar({
      "surface": "none"
    }, env);
    compare(bar.scrimReach, Math.ceil(bar.extent / 2));
    verify(bar.scrim > 0, "a checker wallpaper is shaded");
    const solid = Fixtures.bar({
      "surface": "solid"
    }, env);
    verify(!("scrimReach" in solid), "a bar with a fill reserves none");
    compare(solid.palette.scrim, 0);
  }
}
