import QtQuick
import QtQuick.Layouts
import QtTest
import qs.config
import qs.components.reusable
import qs.components.methods
import qs.services.apps
import qs.components.views.CustomWidgets

// The choice controls (the layout harness): a SegmentRow and a StyledToggle are
// one Tab stop that Left, Right and Space drive, the text buttons are Tab
// stops in order, a chip shows its check when on, the entry tabs are
// default-height buttons showing their label whole.
TestCase {
  id: root

  name: "Segments"
  when: windowShown
  visible: true
  width: 700
  height: 500

  Harness {
    id: harness
  }

  Component {
    id: toggleComp

    StyledToggle {
      options: ["a", "b", "c"]
      labels: ({
          "a": "A",
          "b": "B",
          "c": "C"
        })
      value: "a"
      onPicked: v => value = v
    }
  }

  Component {
    id: pairComp

    StyledToggle {
      options: ["a", "b"]
      labels: ({
          "a": "A",
          "b": "B"
        })
      value: "a"
      onPicked: v => value = v
    }
  }

  Component {
    id: rowComp

    SegmentRow {
      property string chosen: "x"

      SegmentButton {
        text: "X"
        active: parent.parent.chosen === "x"
        onClicked: parent.parent.chosen = "x"
      }
      SegmentButton {
        text: "Y"
        available: false
        active: parent.parent.chosen === "y"
        onClicked: parent.parent.chosen = "y"
      }
      SegmentButton {
        text: "Z"
        active: parent.parent.chosen === "z"
        onClicked: parent.parent.chosen = "z"
      }
    }
  }

  Component {
    id: buttonsComp

    RowLayout {
      property alias first: one
      property alias second: two
      property alias third: three

      StyledTextButton {
        id: one
        text: "One"
      }
      StyledTextButton {
        id: two
        text: "Two"
      }
      StyledTextButton {
        id: three
        text: "Three"
      }
    }
  }

  Component {
    id: chipComp

    ToggleChip {
      text: "chip"
      iconText: "star"
    }
  }

  Component {
    id: tabsComp

    SegmentTabs {
      count: 3
      labelAt: i => ["first", "second", "third"][i]
    }
  }

  Component {
    id: trailingTabsComp

    SegmentTabs {
      width: 600
      count: 3
      labelAt: i => ["first", "second", "third"][i]
      tipAt: i => i > 0 ? "tip " + i : ""

      Rectangle {
        objectName: "trailing"
        width: 20
        height: 20
      }
    }
  }

  // Items inside SegmentTabs follow the last tab in the same row, and tipAt
  // sets each tab's tooltip
  function test_tabs_trailing_and_tips() {
    harness.configure({});
    const tabs = createTemporaryObject(trailingTabsComp, root);
    waitForRendering(tabs);
    const buttons = findAll(tabs, it => it instanceof SegmentButton);
    compare(buttons.length, 3);
    const trailing = findAll(tabs, it => it.objectName === "trailing")[0];
    verify(trailing);
    const last = buttons[2];
    verify(trailing.x >= last.x + last.width, "right after the last tab: " + trailing.x + " vs " + (last.x + last.width));
    compare(trailing.y, last.y, "in the same row");
    compare(buttons[0].tooltipText, "");
    compare(buttons[1].tooltipText, "tip 1");
  }

  // Tab reaches the toggle once; Left and Right step, never past the ends
  function test_toggle_is_one_tab_stop_and_steps() {
    harness.configure({});
    const toggle = createTemporaryObject(toggleComp, root);
    waitForRendering(toggle);
    verify(toggle.activeFocusOnTab);
    keyClick(Qt.Key_Tab);
    verify(toggle.activeFocus, "Tab focuses the toggle");
    keyClick(Qt.Key_Right);
    compare(toggle.value, "b");
    keyClick(Qt.Key_Right);
    keyClick(Qt.Key_Right);
    compare(toggle.value, "c");
    keyClick(Qt.Key_Left);
    compare(toggle.value, "b");
    const buttons = findAll(toggle, it => it instanceof SegmentButton);
    compare(buttons.length, 3);
    for (const b of buttons)
      verify(!b.tabStop, "the segments are not stops of their own");
  }

  // Space flips two options, and does nothing for three
  function test_toggle_space_flips_two() {
    harness.configure({});
    const pair = createTemporaryObject(pairComp, root);
    waitForRendering(pair);
    keyClick(Qt.Key_Tab);
    keyClick(Qt.Key_Space);
    compare(pair.value, "b");
    keyClick(Qt.Key_Space);
    compare(pair.value, "a");
    const three = createTemporaryObject(toggleComp, root);
    waitForRendering(three);
    three.forceActiveFocus();
    keyClick(Qt.Key_Space);
    compare(three.value, "a");
  }

  // A segment row skips a button that can't be chosen
  function test_segment_row_skips_unavailable() {
    harness.configure({});
    const row = createTemporaryObject(rowComp, root);
    waitForRendering(row);
    row.forceActiveFocus();
    keyClick(Qt.Key_Right);
    compare(row.chosen, "z");
    keyClick(Qt.Key_Left);
    compare(row.chosen, "x");
  }

  // Text buttons are Tab stops in order, and Space and Enter click the focused one
  function test_text_buttons_tab_in_order() {
    harness.configure({});
    const row = createTemporaryObject(buttonsComp, root);
    waitForRendering(row);
    const clicks = [];
    row.second.clicked.connect(() => clicks.push("two"));
    keyClick(Qt.Key_Tab);
    const stops = [row.first, row.second, row.third];
    const focused = () => stops.findIndex(b => b.Window.window.activeFocusItem && b.Window.window.activeFocusItem.parent === b);
    compare(focused(), 0);
    keyClick(Qt.Key_Tab);
    compare(focused(), 1);
    keyClick(Qt.Key_Space);
    keyClick(Qt.Key_Return);
    compare(clicks.length, 2);
    keyClick(Qt.Key_Tab);
    compare(focused(), 2);
  }

  // The chip shows the check only while on, and its own icon either way
  function test_chip_check_when_on() {
    harness.configure({});
    const chip = createTemporaryObject(chipComp, root);
    waitForRendering(chip);
    const glyphs = () => findAll(chip, it => it.text !== undefined && it.visible && it.size !== undefined).map(it => it.text);
    compare(glyphs(), ["star"]);
    chip.checked = true;
    compare(glyphs(), ["check", "star"]);
    const toggles = [];
    chip.toggled.connect(() => toggles.push(1));
    keyClick(Qt.Key_Tab);
    keyClick(Qt.Key_Space);
    compare(toggles.length, 1);
  }

  // The entry tabs are segment buttons of the control height showing their label whole
  function test_entry_tabs_default_height() {
    const tabs = createTemporaryObject(tabsComp, root, {
      "width": 400
    });
    waitForRendering(tabs);
    const buttons = Array.prototype.filter.call(tabs.children, c => c instanceof SegmentButton);
    compare(buttons.length, 3);
    for (const b of buttons) {
      compare(b.height, Widget.height, `tab ${b.text}`);
    }
    for (const t of harness.texts(tabs))
      verify(!t.truncated, `"${t.text}" is elided`);
  }

  // With iconAfter every tab draws its icon past its label
  function test_tabs_icon_after_the_label() {
    const tabs = createTemporaryObject(tabsComp, root, {
      "width": 400,
      "iconAt": i => "star"
    });
    waitForRendering(tabs);
    const first = Array.prototype.filter.call(tabs.children, c => c instanceof SegmentButton)[0];
    const place = () => {
      const glyph = findAll(first, it => it.text === "star")[0];
      const label = findAll(first, it => it !== first && it.text === first.text)[0];
      verify(glyph && label);
      return glyph.mapToItem(first, 0, 0).x - label.mapToItem(first, 0, 0).x;
    };
    verify(place() < 0, "the icon is before the label");
    tabs.iconAfter = true;
    waitForRendering(tabs);
    verify(place() > 0, "the icon is past the label");
  }

  Component {
    id: stripComp

    ScreenStrip {}
  }

  // The screen chips scroll to the selected one (the popdown hangs under it)
  function test_screen_strip_keeps_the_selected_chip_in_view() {
    const screens = n => Array.from({
        "length": n
      }, (_, i) => ({
            "id": "s" + i,
            "name": "Screen " + i
          }));
    CustomWidgetsManager.editor.viewIndex = -1;
    const strip = createTemporaryObject(stripComp, root, {
      "width": Widget.px(320),
      "views": screens(8)
    });
    waitForRendering(strip);
    verify(strip.contentWidth > strip.width, "the chips overflow");
    const inView = () => {
      const x = strip.currentTab.mapToItem(strip, 0, 0).x;
      return x >= -0.5 && x + strip.currentTab.width <= strip.width + 0.5;
    };
    CustomWidgetsManager.editor.selectView(7);
    tryVerify(() => strip.currentTab !== null, 2000, "a screen chip is selected");
    verify(strip.currentTab.width <= strip.width, "a chip fits the strip");
    tryVerify(inView, 2000, "the last chip is scrolled into view");
    strip.views = screens(9);
    CustomWidgetsManager.editor.selectView(8);
    tryVerify(inView, 2000, "an added chip is scrolled into view");
    CustomWidgetsManager.editor.selectView(0);
    tryVerify(inView, 2000, "the first chip is scrolled back into view");
    CustomWidgetsManager.editor.viewIndex = -1;
  }

  function findAll(item, match) {
    const found = [];
    const walk = it => {
      if (match(it))
        found.push(it);
      for (const child of it.children)
        walk(child);
    };
    walk(item);
    return found;
  }
}
