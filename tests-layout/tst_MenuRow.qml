import QtQuick
import QtTest
import qs.config
import qs.components.reusable

// MenuRow: its states read their colours from Style (current, lit, danger,
// disabled), its text inherits the ink of the Surface it sits on, a click
// emits `activated`.
TestCase {
  id: root

  name: "MenuRow"
  when: windowShown
  visible: true
  width: 400
  height: 300

  Harness {
    id: harness
  }

  Component {
    id: rowComp

    MenuRow {
      width: 300
      text: "Open file"
      icon: "folder"
    }
  }

  Component {
    id: surfaceComp

    Surface {
      id: surface

      property alias row: inner

      tone: "raised"
      width: 300
      height: 60

      MenuRow {
        id: inner

        width: 300
        text: "Open file"
        icon: "folder"
      }
    }
  }

  function initTestCase() {
    harness.configure({});
  }

  function sameColor(actual, expected) {
    // within a quantisation step: a Text keeps its colour in 16 bits
    const near = (a, b) => Math.abs(a - b) < 0.004;
    verify(near(actual.r, expected.r) && near(actual.g, expected.g) && near(actual.b, expected.b) && near(actual.a, expected.a), `${actual} is not ${expected}`);
  }

  function textOf(row) {
    return harness.texts(row).find(t => t.text === row.text);
  }

  function iconOf(row) {
    return harness.texts(row).find(t => t.text === row.icon);
  }

  function test_plain_row() {
    const row = createTemporaryObject(rowComp, root);
    compare(row.implicitHeight, Widget.height);
    sameColor(textOf(row).color, Style.text);
    sameColor(iconOf(row).color, Style.textMuted);
  }

  function test_current_reads_the_container_ink() {
    const row = createTemporaryObject(rowComp, root, {
      "current": true
    });
    sameColor(textOf(row).color, Style.inkAccentContainer.text);
    sameColor(iconOf(row).color, Style.inkAccentContainer.text);
  }

  function test_danger_and_disabled() {
    const danger = createTemporaryObject(rowComp, root, {
      "danger": true
    });
    sameColor(textOf(danger).color, Style.errorText);
    const off = createTemporaryObject(rowComp, root, {
      "enabled": false
    });
    sameColor(textOf(off).color, Style.textDisabled);
    sameColor(iconOf(off).color, Style.textDisabled);
  }

  function test_inherits_the_surface_ink() {
    const surface = createTemporaryObject(surfaceComp, root);
    sameColor(textOf(surface.row).color, surface.ink.text);
    sameColor(iconOf(surface.row).color, surface.ink.muted);
    surface.row.current = true;
    sameColor(textOf(surface.row).color, Style.inkAccentContainer.text);
    surface.row.current = false;
    sameColor(textOf(surface.row).color, surface.ink.text);
  }

  function test_lit_and_hovered_tint_the_layer() {
    const row = createTemporaryObject(rowComp, root);
    const layer = row.children.find(c => c.bleed !== undefined);
    sameColor(layer.color, Style.stateRest);
    row.lit = true;
    tryVerify(() => Math.abs(layer.color.a - Style.stateHover.a) < 0.004);
  }

  function test_click_activates() {
    const row = createTemporaryObject(rowComp, root);
    const spy = createTemporaryObject(spyComp, root, {
      "target": row
    });
    mouseClick(row);
    compare(spy.count, 1);
    row.enabled = false;
    mouseClick(row);
    compare(spy.count, 1);
  }

  // A row with a chevron and a leading item: none, one that isn't shown (the tray's
  // indicator on a plain item), or a shown one
  Component {
    id: chevronRowComp

    MenuRow {
      property bool shown: false
      property bool withLeading: false

      width: 300
      text: "Open file"
      chevron: true

      Rectangle {
        visible: shown
        width: withLeading ? 12 : 0
        height: 12
      }
    }
  }

  // The same row with nothing in its default slot
  Component {
    id: bareRowComp

    MenuRow {
      width: 300
      text: "Open file"
      chevron: true
    }
  }

  Component {
    id: widthSpyComp

    SignalSpy {
      signalName: "implicitWidthChanged"
    }
  }

  function chevronOf(row) {
    return harness.texts(row).find(t => t.text === "chevron_left" || t.text === "chevron_right");
  }

  // A row's width less the shown chevron's own (the harness draws a glyph's
  // name as text: in the shell both glyphs are one advance)
  function widthWithoutChevron(row) {
    return row.implicitWidth - Math.ceil(chevronOf(row).implicitWidth);
  }

  function test_left_chevron_keeps_the_width() {
    for (const [name, comp, withLeading, shown] of [["i", bareRowComp, false, false], ["ii", chevronRowComp, true, false], ["iii", chevronRowComp, true, true]]) {
      const row = createTemporaryObject(comp, root, comp === bareRowComp ? {} : {
        "withLeading": withLeading,
        "shown": shown
      });
      const rightWidth = widthWithoutChevron(row);
      verify(chevronOf(row).text === "chevron_right", "case " + name);
      verify(chevronOf(row).x > textOf(row).x, "case " + name);
      const spy = createTemporaryObject(widthSpyComp, root, {
        "target": row
      });
      row.openToLeft = true;
      wait(50);
      verify(chevronOf(row).text === "chevron_left", "case " + name);
      verify(chevronOf(row).x < textOf(row).x, "case " + name);
      compare(widthWithoutChevron(row), rightWidth, "case " + name);
      verify(spy.count <= 1, "case " + name);
    }
    // A row that never sets openToLeft: its visible items and one spacing
    // between each, the hidden leading chevron counted nowhere
    const plain = createTemporaryObject(bareRowComp, root);
    const label = textOf(plain);
    compare(plain.implicitWidth, 2 * plain._pad + Math.ceil(label.implicitWidth) + Widget.spacing + Math.ceil(chevronOf(plain).implicitWidth));
  }

  Component {
    id: spyComp

    SignalSpy {
      signalName: "activated"
    }
  }
}
