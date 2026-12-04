import QtQuick
import QtTest
import qs.components.methods.bar
import "bar/Fixtures.js" as Fixtures

// BarAutoFields' pure rules: a type's Auto color fields from the schema,
// and the Auto colors picked into a bar's widgets. Bars come from the
// real schema's defaults (bar/Fixtures.js).
TestCase {
  name: "BarAutoFields"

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
    const out = BarAutoFields.withAutoColors(widgets(), bar.look, Fixtures.env({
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
    const picked = over => BarAutoFields.withAutoColors(raw, Fixtures.bar({}).look, Fixtures.env(Object.assign({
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
    const out = BarAutoFields.withAutoColors(raw, Fixtures.bar({}).look, Fixtures.env({
      "autoColorFields": fields
    }));
    compare(out.left[1], raw.left[1], "a hidden widget is left as it was");
    compare(out.center, raw.center, "a type with no Auto fields too");
    compare(out.right, raw.right, "and an empty section");
  }

  function test_with_auto_colors_keeps_a_set_color() {
    const raw = widgets();
    raw.left[0].properties.stateColor = "base0B";
    const out = BarAutoFields.withAutoColors(raw, Fixtures.bar({}).look, Fixtures.env({
      "autoColorFields": fields
    }));
    compare(out.left[0].properties.stateColor, "base0B", "as set");
    compare(Object.keys(out.left[0].autoColors), ["offColor"], "only the empty one is Auto");
  }

  // The schema's own: Battery's charging color gives way to the gradient,
  // its warning color does not
  function test_auto_color_fields_reads_the_schema() {
    const all = BarAutoFields.autoColorFields(Fixtures.schema());
    compare(all.Battery.chargingColor, {
      "role": "alt",
      "gradient": true
    });
    compare(all.Battery.lowColor.gradient, false, "x-autoColor without x-autoGradient");
    compare(all.Battery.lowColor.role, "warning");
    compare(BarAutoFields.autoColorFields(null), {}, "no schema");
    compare(BarAutoFields.autoColorFields({}), {}, "no definitions");
  }
}
