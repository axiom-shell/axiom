pragma Singleton
import QtQuick
import qs.services.core
import qs.components.methods

// Reader for the CustomWidgets section: the custom JSON widgets
// (CustomWidget definitions: a script, its fields, its bar style and its
// module), edited on the Custom widgets page and drawn by the CustomWidget
// bar widget and module (CustomWidgetsManager runs them)
QtObject {
  id: root

  readonly property var _c: ConfigManager.live.CustomWidgets

  // Goes through a string so a config change leaving them unchanged doesn't
  // notify their readers
  readonly property string _itemsJson: JSON.stringify(_c.items)
  readonly property var items: JSON.parse(_itemsJson)

  // id -> definition
  readonly property var byId: items.reduce((map, item) => {
    map[item.id] = item;
    return map;
  }, {})

  // A definition by id, or null
  function definition(id) {
    return root.byId[id] ?? null;
  }

  // The element kinds a module is built from (the CustomElement oneOf:
  // components/content/parts/custom/elements/<Type>/schema.yaml), by
  // label: { type, label, icon, size ([w, h] sub-cells it's added at,
  // `x-defaultSize`), slots (its bindings, its own `x-slots`), actions (the
  // triggers it runs actions on, `x-actions`: keys of its `run`), options (its
  // look, a properties schema), optionsOrder, colors ([{ key, statesKey }]: its colour
  // settings and their "Color by state" rules, CustomWidgetData.colorFields),
  // lookOrder (optionsOrder without them), help (the Help section its "More
  // in Help" opens, `x-help`; "text" without one) }. Labels and titles are English: the editor
  // translates them
  readonly property var elementKinds: {
    const schema = ConfigManager.configSchema;
    const defs = (schema?.definitions?.CustomElement?.oneOf ?? []).map(option => schema.definitions[option.$ref.replace("#/definitions/", "")]);
    return defs.map(def => {
      const options = def.properties.options?.properties ?? ({});
      const order = def.properties.options?.["x-order"] ?? [];
      const colors = CustomWidgetData.colorFields(options, order);
      return {
        "type": def.properties.type.const,
        "label": def.properties.type.description,
        "icon": def["x-icon"] ?? "widgets",
        "size": def["x-defaultSize"] ?? [4, 4],
        "slots": def["x-slots"] ?? [],
        "actions": def["x-actions"] ?? [],
        "options": options,
        "optionsOrder": order,
        "colors": colors.colors,
        "lookOrder": colors.look,
        "help": def["x-help"] ?? "text"
      };
    }).sort((a, b) => a.label.localeCompare(b.label));
  }

  // An element kind (elementKinds), or null
  function elementKind(type) {
    return root.elementKinds.find(k => k.type === type) ?? null;
  }

  // The option keys "Copy look" copies onto an element of `type`: its colour
  // keys and their rules' keys, and align, valign and size where it has them
  // (CustomElementBase.yaml's place and size parts; the builder drops
  // `x-parts` (backend/internal/schema/yamlsrc/kinds.go), so no annotation
  // names them)
  function lookKeys(type) {
    const kind = root.elementKind(type);
    if (!kind)
      return [];
    const keys = [];
    for (const c of kind.colors) {
      keys.push(c.key);
      if (c.statesKey)
        keys.push(c.statesKey);
    }
    for (const key of ["align", "valign", "size"]) {
      if (key in kind.options)
        keys.push(key);
    }
    return keys;
  }

  // A new element of `type` at `place`, at its schema defaults
  function newElement(type, id, place) {
    return ConfigManager.withDefaults({
      "id": id,
      "type": type,
      "place": place
    }, "CustomElement");
  }

  // The elements drawn for a definition without any, and what "Start
  // from the default layout" copies (CustomWidgetData.defaultElements), at
  // their schema defaults
  function defaultElements(size, hasValue) {
    return CustomWidgetData.defaultElements(size, hasValue).map(e => ConfigManager.withDefaults(e, "CustomElement"));
  }

  // A library key as what it adds: the bar widget and module libraries
  // offer each custom widget as "CustomWidget:<id>", which adds a
  // CustomWidget with its definition; any other key is a type as is.
  // { type, properties (null for a plain type) }
  function splitKey(key) {
    const custom = /^CustomWidget:(.+)$/.exec(key ?? "");
    return custom ? {
      "type": "CustomWidget",
      "properties": {
        "definition": custom[1]
      }
    } : {
      "type": key,
      "properties": null
    };
  }

  // A module's library key: a custom widget's by its definition
  // ("CustomWidget:<id>"), so it's named, drawn and checked as that one;
  // any other module's is its type (splitKey's inverse)
  function libraryKey(module) {
    return module?.type === "CustomWidget" && module.properties?.definition ? "CustomWidget:" + module.properties.definition : (module?.type ?? "");
  }

  // The library entries for the custom widgets, built over `base` (the
  // CustomWidget type's own entry, null: none): its info with each
  // definition's key, name, icon and the Custom group
  function libraryEntries(base) {
    if (!base)
      return [];
    return root.items.map(def => Object.assign({}, base, {
        "type": "CustomWidget:" + def.id,
        "label": def.name || def.id,
        "icon": def.icon || base.icon,
        "group": "Custom",
        "definition": def.id
      }));
  }
}
