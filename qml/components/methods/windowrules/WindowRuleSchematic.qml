pragma Singleton
import QtQuick
import qs.components.methods

// What a window rule's tile draws (pure): which of the rule's effects are on
// (as the daemon's WindowEffects.has reads them), where the rule puts the
// window on the screen, each effect's icon, the tile's emblem (the one mark
// drawn large) and the tile's caption line. The
// tile's drawing (RuleSchematic) and the rule form's order (RuleInspector)
// read it. Rects are 0-1 of the screen; the caption line is translated
// through the translator the host passes.
QtObject {
  id: root

  // The effect keys in the order the form and the tile show them
  readonly property var windowKeys: ["float", "size", "center", "workspace", "follow", "special", "monitor", "fullscreen", "maximize", "pin", "opacity", "noBlur", "noFocus", "noScreenShare", "tearing"]
  readonly property var shellKeys: ["dnd", "keepAwake", "powerProfile", "hideFrom", "pauseBinds", "pauseOsd", "hideBar"]

  // The bars and gaps, drawn as a margin
  readonly property real workInset: 0.04
  // A floating window with no size set
  readonly property var unsetSize: ({
      "width": 0.5,
      "height": 0.5
    })
  // The smallest a set size is drawn
  readonly property real minShown: 0.08
  // The screen while the overlay's is unknown, px
  readonly property var fallbackScreen: ({
      "width": 1920,
      "height": 1080
    })

  // The keys `place` reads
  readonly property var _placementKeys: ["float", "size", "center", "fullscreen", "maximize"]

  readonly property var _icons: ({
      "float": "picture_in_picture",
      "size": "open_in_full",
      "center": "center_focus_weak",
      "workspace": "send",
      "follow": "move_item",
      "special": "star",
      "monitor": "monitor",
      "fullscreen": "fullscreen",
      "maximize": "fit_screen",
      "pin": "push_pin",
      "opacity": "opacity",
      "noBlur": "blur_off",
      "noFocus": "select_window_off",
      "noScreenShare": "stop_screen_share",
      "tearing": "sync_disabled",
      "dnd": "do_not_disturb_on",
      "keepAwake": "coffee",
      "hideFrom": "visibility_off",
      "pauseBinds": "keyboard_off",
      "pauseOsd": "pause_presentation",
      "hideBar": "web_asset_off"
    })

  // The short words of the effects whose schema title is no caption
  readonly property var _words: ({
      "pin": "On every workspace",
      "noFocus": "No focus",
      "noScreenShare": "Hidden from sharing",
      "keepAwake": "Caffeine",
      "hideFrom": "Hidden",
      "pauseOsd": "Pause OSDs",
      "hideBar": "Hide the bar"
    })

  // The effects `rule` sets, in windowKeys then shellKeys order, as
  // [{ group, key, value, applies }]. `definition` is the WindowRule schema
  // definition, `valueOf` answers a `/`-key (SchemaLayout.compositorAllows);
  // `applies` is whether the compositor can do it. A window key is on as
  // WindowEffects.has says; a shell key when its `enabled` is true
  function effectsOn(rule, definition, valueOf) {
    const window = rule?.window ?? ({});
    const shell = rule?.shell ?? ({});
    const out = [];
    for (const key of root.windowKeys) {
      const value = root._windowValue(window, key);
      if (value === undefined)
        continue;
      // special's gate sits on its id
      const path = key === "special" ? ["window", "special", "id"] : ["window", key];
      out.push({
        "group": "window",
        "key": key,
        "value": value,
        "applies": SchemaLayout.compositorAllows(definition, path, valueOf)
      });
    }
    for (const key of root.shellKeys) {
      if (shell[key]?.enabled !== true)
        continue;
      out.push({
        "group": "shell",
        "key": key,
        "value": key === "powerProfile" ? shell[key].profile : true,
        "applies": SchemaLayout.compositorAllows(definition, ["shell", key], valueOf)
      });
    }
    return out;
  }

  // The value of a window effect, or undefined while it isn't set
  // (WindowEffects.has, backend/internal/windowrules/model.go; both sides' tests tie the keys and the unset values to the schema)
  function _windowValue(window, key) {
    switch (key) {
    case "monitor":
    case "workspace":
      return (window[key] ?? "") !== "" ? window[key] : undefined;
    case "follow":
      return window.follow === true && (window.workspace ?? "") !== "" ? true : undefined;
    case "special":
      return (window.special?.id ?? "") !== "" ? window.special.id : undefined;
    case "size":
      return (window.size?.width ?? 0) !== 0 && (window.size?.height ?? 0) !== 0 ? {
        "width": window.size.width,
        "height": window.size.height
      } : undefined;
    case "opacity":
      return (window.opacity ?? 0) !== 0 ? window.opacity : undefined;
    default:
      return window[key] === true ? true : undefined;
    }
  }

  // Where the effects put the window on `screen` ({ width, height }, px, never
  // null): { mode: "fullscreen" | "maximized" | "floating" | "tiled", x, y,
  // width, height, sized, placed }, the rect 0-1 of the screen, `sized` and
  // `placed` whether the rule sets the size and the spot (else the drawing is
  // a stand-in). Only entries with `applies` count. Size and center count
  // only on a floating window
  function place(effects, screen) {
    const on = {};
    for (const effect of effects ?? []) {
      if (effect.applies)
        on[effect.key] = effect;
    }
    const mode = root._modeKey(effects);
    const m = root.workInset;
    const work = 1 - 2 * m;
    if (mode === "fullscreen") {
      return {
        "mode": "fullscreen",
        "x": 0,
        "y": 0,
        "width": 1,
        "height": 1,
        "sized": true,
        "placed": true
      };
    }
    if (mode === "maximize") {
      return {
        "mode": "maximized",
        "x": m,
        "y": m,
        "width": work,
        "height": work,
        "sized": true,
        "placed": true
      };
    }
    if (mode !== "float") {
      return {
        "mode": "tiled",
        "x": m,
        "y": m,
        "width": work,
        "height": work,
        "sized": false,
        "placed": false
      };
    }
    const width = on.size ? root._clamp(on.size.value.width / screen.width) : root.unsetSize.width;
    const height = on.size ? root._clamp(on.size.value.height / screen.height) : root.unsetSize.height;
    return {
      "mode": "floating",
      "x": (1 - width) / 2,
      "y": (1 - height) / 2,
      "width": width,
      "height": height,
      "sized": !!on.size,
      "placed": !!on.center
    };
  }

  // The key that decides where `place` puts the window: "fullscreen",
  // "maximize" or "float", the first of them with an entry that applies, else
  // "". Fullscreen is drawn over maximize over float: a drawing choice (a
  // rule with both fullscreen and maximize leaves the outcome to the
  // compositor); float is applied first, so either of the others beats it
  function _modeKey(effects) {
    const keys = (effects ?? []).filter(effect => effect.applies).map(effect => effect.key);
    return ["fullscreen", "maximize", "float"].find(key => keys.includes(key)) ?? "";
  }

  // A fraction of the screen kept between minShown and the work area
  function _clamp(fraction) {
    return Math.max(root.minShown, Math.min(fraction, 1 - 2 * root.workInset));
  }

  // The Material Symbol of an effectsOn entry (a power profile's by value)
  function effectIcon(effect) {
    if (effect?.key === "powerProfile")
      return effect.value === "powerSaver" ? "energy_savings_leaf" : "speed";
    return root._icons[effect?.key] ?? "";
  }

  // The tile's emblem, the one mark drawn large: { key, icon, text, applies }
  // or null. In: effectsOn's entries, the rule's raw `icon`, the WindowRule
  // `definition`, the translator. The first that holds: an applying entry
  // that isn't a placement key (the window's rect can't show it); the rule's
  // own icon when it isn't the schema's default (key ""); the entry whose
  // key decides `place`'s mode; the first entry (it may not apply); else
  // null. `text` is the value as its field shows it ("" for a true or a size)
  function emblem(effects, icon, definition, translationOf) {
    const entries = effects ?? [];
    const shown = entries.find(effect => effect.applies && !root._placementKeys.includes(effect.key));
    if (!shown && icon !== "" && icon !== definition.properties.icon.default)
      return {
        "key": "",
        "icon": icon,
        "text": "",
        "applies": true
      };
    const effect = shown ?? entries.find(entry => entry.applies && entry.key === root._modeKey(entries)) ?? entries[0];
    if (!effect)
      return null;
    const field = root._fieldSchemaOf(effect, definition);
    const value = effect.value;
    return {
      "key": effect.key,
      "icon": root.effectIcon(effect),
      "text": typeof value === "string" || typeof value === "number" ? SchemaLayout.valueText(field, value, SchemaLayout.optionLabels(field, translationOf), translationOf) : "",
      "applies": effect.applies
    };
  }

  // The schema of an effectsOn entry's own field: special's `id`,
  // powerProfile's `profile`, else the key's under its group
  function _fieldSchemaOf(effect, definition) {
    if (effect.key === "special")
      return definition.properties.window.properties.special.properties.id;
    if (effect.key === "powerProfile")
      return definition.properties.shell.properties.powerProfile.properties.profile;
    return definition.properties[effect.group].properties[effect.key];
  }

  // The tile's caption line: the effectsOn entries that apply, each as its
  // words, joined with " · "; "Nothing set yet" for no entries, "Doesn't
  // apply here" when none applies. `definition` is the WindowRule schema
  // definition (a title is the words of a key with no short word),
  // `translationOf` the translator (`I18n.tr`; passed so this stays pure).
  // Runtime keys: I18n.tr("{0} × {1}"), I18n.tr("Workspace {0}"),
  // I18n.tr("Special {0}"), I18n.tr("Monitor {0}"), I18n.tr("Opacity {0}"),
  // I18n.tr("On every workspace"), I18n.tr("No focus"),
  // I18n.tr("Hidden from sharing"), I18n.tr("Caffeine"), I18n.tr("Hidden"),
  // I18n.tr("Pause OSDs"), I18n.tr("Hide the bar"), I18n.tr("{0} · {1}"),
  // I18n.tr("Nothing set yet"), I18n.tr("Doesn't apply here")
  function captionText(effects, definition, translationOf) {
    if ((effects ?? []).length === 0)
      return translationOf("Nothing set yet");
    const shown = effects.filter(effect => effect.applies).map(effect => root._wordsOf(effect, definition, translationOf));
    if (shown.length === 0)
      return translationOf("Doesn't apply here");
    return shown.reduce((joined, part) => translationOf("{0} · {1}", joined, part));
  }

  // The words of one effectsOn entry
  function _wordsOf(effect, definition, translationOf) {
    const value = effect.value;
    switch (effect.key) {
    case "size":
      return translationOf("{0} × {1}", value.width, value.height);
    case "workspace":
      return translationOf("Workspace {0}", value);
    case "special":
      return translationOf("Special {0}", value);
    case "monitor":
      return translationOf("Monitor {0}", value);
    case "opacity":
      return translationOf("Opacity {0}", SchemaLayout.valueText(root._fieldSchemaOf(effect, definition), value, {}, translationOf));
    case "powerProfile":
      return SchemaLayout.optionLabels(root._fieldSchemaOf(effect, definition), translationOf)[value];
    default:
      return root._words[effect.key] !== undefined ? translationOf(root._words[effect.key]) : translationOf(root._fieldSchemaOf(effect, definition).title);
    }
  }
}
