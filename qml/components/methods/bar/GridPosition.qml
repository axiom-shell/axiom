pragma Singleton
import QtQuick

// Where the workspace grid's switcher shows the bar to be: the row (column
// on a vertical bar) of the active workspace, its glyph, and the head that
// shows it as dots or an arrow. The grid strip and its position head both
// read these. No file access, processes or services.
QtObject {
  id: root

  // `{ line, count }` for workspace `activeId` in a `columns` × `rows`
  // grid starting at `base`: the column (vertical bar) or row it's in
  // (the first when it's outside the grid), and how many there are
  function line(input) {
    const {
      activeId,
      base,
      columns,
      rows,
      vertical
    } = input;
    const place = activeId - base;
    const index = place >= 0 && place < columns * rows ? place : 0;
    return {
      "line": vertical ? index % columns : Math.floor(index / columns),
      "count": vertical ? columns : rows
    };
  }

  // The icon for line `position` of `count`: double arrows at the ends,
  // single ones between, a dot in the middle
  function glyph(position, count, vertical) {
    const middle = (count - 1) / 2;
    if (position === middle)
      return "circle";
    if (position === 0)
      return vertical ? "keyboard_double_arrow_left" : "keyboard_double_arrow_up";
    if (position === count - 1)
      return vertical ? "keyboard_double_arrow_right" : "keyboard_double_arrow_down";
    if (position < middle)
      return vertical ? "keyboard_arrow_left" : "keyboard_arrow_up";
    return vertical ? "keyboard_arrow_right" : "keyboard_arrow_down";
  }

  // The head for line `active` of `count`, across a bar `thickness` px thick
  // with text `fontSize`: `{ kind: "none" | "pips" | "arrow", dot, gap,
  // length, glyph }`. Pips are the biggest whole-pixel dots (3 px or more)
  // that fit with a margin; none fit: the arrow's glyph. A single line
  // has no position to show.
  function head(input) {
    const {
      count,
      active,
      vertical,
      thickness,
      fontSize
    } = input;
    if (count < 2)
      return {
        "kind": "none"
      };
    const room = thickness - 2 * Math.max(2, Math.round(thickness * 0.1));
    const maxDot = Math.max(3, Math.round(fontSize * 0.4));
    for (let dot = maxDot; dot >= 3; dot--) {
      const gap = Math.max(1, Math.floor(dot / 2));
      const length = count * dot + (count - 1) * gap;
      if (length <= room)
        return {
          "kind": "pips",
          "dot": dot,
          "gap": gap,
          "length": length
        };
    }
    return {
      "kind": "arrow",
      "glyph": glyph(active, count, vertical)
    };
  }
}
