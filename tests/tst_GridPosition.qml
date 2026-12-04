import QtQuick
import QtTest
import qs.components.methods.bar

TestCase {
  name: "GridPosition"

  function test_line() {
    compare(GridPosition.line({
      "activeId": 7,
      "base": 1,
      "columns": 5,
      "rows": 5,
      "vertical": false
    }), {
      "line": 1,
      "count": 5
    });
    compare(GridPosition.line({
      "activeId": 7,
      "base": 1,
      "columns": 5,
      "rows": 5,
      "vertical": true
    }), {
      "line": 1,
      "count": 5
    }, "the column of index 6");
    compare(GridPosition.line({
      "activeId": 40,
      "base": 1,
      "columns": 5,
      "rows": 5,
      "vertical": false
    }), {
      "line": 0,
      "count": 5
    }, "outside the grid");
    compare(GridPosition.line({
      "activeId": 12,
      "base": 11,
      "columns": 5,
      "rows": 2,
      "vertical": false
    }), {
      "line": 0,
      "count": 2
    }, "a second monitor's base");
  }

  function test_glyph() {
    const up = ["keyboard_double_arrow_up", "keyboard_arrow_up", "circle", "keyboard_arrow_down", "keyboard_double_arrow_down"];
    for (let i = 0; i < 5; i++)
      compare(GridPosition.glyph(i, 5, false), up[i]);
    compare(GridPosition.glyph(0, 5, true), "keyboard_double_arrow_left");
    compare(GridPosition.glyph(1, 4, false), "keyboard_arrow_up");
    compare(GridPosition.glyph(2, 4, false), "keyboard_arrow_down", "no middle dot with an even count");
  }

  function test_head_pips() {
    let h = GridPosition.head({
      "count": 5,
      "active": 1,
      "vertical": false,
      "thickness": 30,
      "fontSize": 14
    });
    compare(h.kind, "pips");
    compare(h.dot, 3);
    compare(h.gap, 1);
    compare(h.length, 19);
    h = GridPosition.head({
      "count": 5,
      "active": 1,
      "vertical": false,
      "thickness": 40,
      "fontSize": 14
    });
    compare(h.kind, "pips");
    compare(h.dot, 4);
    compare(h.gap, 2);
    compare(h.length, 28);
    h = GridPosition.head({
      "count": 2,
      "active": 0,
      "vertical": false,
      "thickness": 30,
      "fontSize": 14
    });
    compare(h.kind, "pips");
    compare(h.dot, 6);
    compare(h.gap, 3);
    compare(h.length, 15);
  }

  function test_head_arrow() {
    let h = GridPosition.head({
      "count": 10,
      "active": 3,
      "vertical": false,
      "thickness": 30,
      "fontSize": 14
    });
    compare(h.kind, "arrow");
    compare(h.glyph, "keyboard_arrow_up", "3 is before the middle, 4.5");
    h = GridPosition.head({
      "count": 5,
      "active": 0,
      "vertical": false,
      "thickness": 20,
      "fontSize": 12
    });
    compare(h.kind, "arrow");
    compare(h.glyph, "keyboard_double_arrow_up");
  }

  function test_head_none() {
    compare(GridPosition.head({
      "count": 1,
      "active": 0,
      "vertical": false,
      "thickness": 30,
      "fontSize": 14
    }).kind, "none", "a single line has no position");
  }
}
