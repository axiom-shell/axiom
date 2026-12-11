import QtQuick
import qs.config
import qs.components.methods
import qs.services.core

// What the layout tests share: the real Widget, Appearance and Style load over
// the stubbed ConfigManager and ThemeManager (tests-layout/stubs), fed the
// schema's defaults and a bundled theme read from the repo like tests/Shared
// does. `configure` sets one row's scale, density and font and re-assigns the
// whole config, so every reader binding re-runs.
QtObject {
  id: root

  property var _schema: null

  function text(path) {
    const xhr = new XMLHttpRequest();
    xhr.open("GET", Qt.resolvedUrl("../" + path), false);
    xhr.send();
    if (xhr.responseText === "")
      throw new Error("empty or unreadable: " + path);
    return xhr.responseText;
  }

  function json(path) {
    return JSON.parse(root.text(path));
  }

  // `row`: { scale (%), density, fontSize, theme (a themes/ file name) }
  function configure(row) {
    if (!root._schema)
      root._schema = root.json("qml/config/json/config.schema.json");
    const live = SchemaValidation.applyDefaults({}, root._schema);
    live.Interface.contentSize = row.scale ?? 100;
    live.Interface.density = row.density ?? "normal";
    live.Appearance.font.size = row.fontSize ?? 14;
    live.Appearance.font.family = "DejaVu Sans Mono";
    ConfigManager.live = live;
    ThemeManager.defaults = root.json("qml/config/json/theme-defaults.json");
    ThemeManager.currentTheme = root.json("qml/config/themes/" + (row.theme ?? "catppuccin-mocha") + ".json");
  }

  // Every item under `item`, itself included, that `pred` accepts, in tree order
  function findAll(item, pred) {
    const out = [];
    const walk = it => {
      if (pred(it))
        out.push(it);
      for (const child of it.children)
        walk(child);
    };
    walk(item);
    return out;
  }

  // The frame's box under `item`: the first item, itself included, that is a
  // solid, outlined, toned Surface (ExpandFrame's), or null
  function boxOf(item) {
    return root.findAll(item, it => it.solid === true && it.outlined === true && it.tone !== undefined)[0] ?? null;
  }

  // The tint layer under `item`: the first visible item, itself included, that
  // is a StateLayer (has `dragged` and `hovered`), or null
  function stateLayerOf(item) {
    return root.findAll(item, it => it.dragged !== undefined && it.hovered !== undefined && it.visible)[0] ?? null;
  }

  // Every visible text-like item under `item` (a Text: advanceWidth-bearing, with painted sizes);
  // `skipIcons` leaves out the icons (the harness has no icon font: a glyph's name draws as text)
  function texts(item, skipIcons) {
    return root.findAll(item, it => it.visible && it.paintedWidth !== undefined && it.lineCount !== undefined && !(skipIcons === true && it.font.family === Appearance.iconFamily));
  }

  // A piece holds its texts: every visible one's painted rect inside the
  // piece within half a pixel; a one-line text has one line, a wrapping one at
  // most `maxLines`
  function containedProblems(piece, skipIcons) {
    const problems = [];
    for (const t of root.texts(piece, skipIcons)) {
      if (t.text === "")
        continue;
      const at = t.mapToItem(piece, 0, 0);
      if (at.x < -0.5 || at.y < -0.5 || at.x + t.paintedWidth > piece.width + 0.5 || at.y + t.paintedHeight > piece.height + 0.5)
        problems.push(`"${t.text}" painted ${at.x},${at.y} ${t.paintedWidth}x${t.paintedHeight} outside ${piece.width}x${piece.height}`);
      if (t.maximumLineCount < 100 && t.lineCount > t.maximumLineCount)
        problems.push(`"${t.text}" has ${t.lineCount} lines, the cap is ${t.maximumLineCount}`);
    }
    return problems;
  }

  // The InspectorCard under `item`: the first item, itself included, with a
  // `scroll` and a `header`, or null
  function cardOf(item) {
    return root.findAll(item, it => it.scroll !== undefined && it.header !== undefined)[0] ?? null;
  }

  // The sheet's header drag under `item`: the first item, itself included,
  // named "sheetHeaderDrag" (InspectorSheet's `headerDrag`), or null
  function headerDragOf(item) {
    return root.findAll(item, it => it.objectName === "sheetHeaderDrag")[0] ?? null;
  }
}
