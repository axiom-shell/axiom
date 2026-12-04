pragma Singleton
import QtQuick
import qs.components.methods

// A bar's widgets' Auto color fields (pure): which fields each widget type
// has, from the schema, and the color each empty one takes on a bar, among
// its shown neighbours (BarAutoColors picks it). `env` is BarEnrich's.
QtObject {
  id: root

  // A bar's widgets (by section) with each Auto color field (`x-autoColor`,
  // left empty) set to the color BarAutoColors picks for it among its shown
  // neighbours, seen against the bar or, filled and merged, the run
  // (`look`'s autoContrast trait, BarLook), and those fields' roles as the
  // widget's `autoColors` ({ key: { role, gradient } })
  function withAutoColors(widgets, look, env, palette) {
    const shown = [].concat(...BarSections.sectionNames.map(section => (widgets?.[section] ?? []).map((widget, index) => ({
            "section": section,
            "index": index,
            "widget": widget
          })))).filter(entry => entry.widget.visible !== false);
    const fields = shown.map(entry => {
      const roles = env.autoColorFields[entry.widget.type] ?? {};
      const properties = entry.widget.properties ?? {};
      return {
        "roles": Object.keys(roles).reduce((byKey, key) => {
          byKey[key] = roles[key].role;
          return byKey;
        }, {}),
        "gradient": roles,
        "set": Object.keys(roles).filter(key => properties[key]).reduce((set, key) => {
          set[key] = env.resolve(properties[key]);
          return set;
        }, {})
      };
    });
    const seen = look.traits.autoContrast;
    const named = name => ({
          "name": name,
          "color": env.resolve(name)
        });
    const picks = BarAutoColors.assign(fields, {
      "accents": env.baseColorNames.slice(8).map(named),
      "neutrals": env.baseColorNames.slice(1, 5).map(named),
      "warning": named("warning"),
      "critical": named("error"),
      // A gain's and a loss's colors as Markets shows them (Red for gains swaps them)
      "rise": named(MarketMath.trendTone("up", env.redForGains)),
      "fall": named(MarketMath.trendTone("down", env.redForGains)),
      "backdrop": seen.onRun ? env.resolve(look.group.color) : palette?.backs?.[0] ?? env.background,
      // A fill need only show on the bar; otherwise the color is text or a stroke
      "minContrast": seen.minContrast
    });
    const result = Object.assign({}, widgets);
    shown.forEach((entry, n) => {
      if (Object.keys(picks[n]).length === 0)
        return;
      if (result[entry.section] === widgets[entry.section])
        result[entry.section] = widgets[entry.section].slice();
      result[entry.section][entry.index] = Object.assign({}, entry.widget, {
        "properties": Object.assign({}, entry.widget.properties, picks[n]),
        // Which of its fields are Auto ({ key: { role, gradient } }):
        // whether each gives way to the bar's gradient
        "autoColors": Object.keys(picks[n]).reduce((auto, key) => {
          auto[key] = {
            "role": fields[n].roles[key],
            "gradient": fields[n].gradient[key].gradient
          };
          return auto;
        }, {})
      });
    });
    return result;
  }

  // Each widget type's Auto color fields from the config schema (the
  // built config.schema.json): { type: { key: { role, gradient } } }: its
  // `x-autoColor` role, and whether it gives way to the bar's gradient
  // while Auto (an `accent` always, else `x-autoGradient`)
  function autoColorFields(schema) {
    return (schema?.definitions?.BarWidget?.oneOf ?? []).reduce((result, refObj) => {
      const def = schema.definitions[refObj.$ref.replace("#/definitions/", "")];
      const properties = def?.properties?.properties?.properties ?? {};
      result[def?.properties?.type?.const] = Object.keys(properties).filter(key => properties[key]["x-autoColor"]).reduce((roles, key) => {
        roles[key] = {
          "role": properties[key]["x-autoColor"],
          "gradient": properties[key]["x-autoColor"] === "accent" || properties[key]["x-autoGradient"] === true
        };
        return roles;
      }, {});
      return result;
    }, {});
  }
}
