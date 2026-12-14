import QtQuick
import QtTest
import qs.config
import qs.components.views.base

// JumpStrip: one button per item reading its label, each a pill at the small
// control height, a click asks for that item's jump; Tab walks the buttons in order
// and Space on one asks for its jump; a strip narrower than its buttons scrolls to
// keep the Tab-focused one in view.
TestCase {
  id: root

  name: "JumpStrip"
  when: windowShown
  visible: true
  width: 500
  height: 200

  Harness {
    id: harness
  }

  SignalSpy {
    id: spy
    signalName: "jumpRequested"
  }

  Component {
    id: stripComp

    JumpStrip {
      items: [
        {
          "id": "a",
          "label": "Alpha"
        },
        {
          "id": "b",
          "label": "Beta"
        }
      ]
    }
  }

  function buttons(strip) {
    return harness.findAll(strip, it => it.kind === "outlined" && it.text !== undefined);
  }

  function test_a_button_per_item_asks_for_its_jump() {
    const strip = createTemporaryObject(stripComp, root);
    spy.target = strip;
    spy.clear();
    waitForRendering(strip);
    const found = buttons(strip);
    compare(found.length, 2);
    compare(found[0].text, "Alpha");
    compare(found[1].text, "Beta");
    compare(found[0].height, Widget.smallHeight);
    const at = found[1].mapToItem(root, found[1].width / 2, found[1].height / 2);
    mouseClick(root, at.x, at.y);
    compare(spy.count, 1);
    compare(spy.signalArguments[0][0], "b");
  }

  function test_each_button_is_a_pill_at_the_small_height_data() {
    return [
      {
        "tag": "100%",
        "scale": 100
      },
      {
        "tag": "125%",
        "scale": 125
      },
      {
        "tag": "100% font 8",
        "scale": 100,
        "fontSize": 8
      },
      {
        "tag": "125% font 32",
        "scale": 125,
        "fontSize": 32
      }
    ];
  }

  function test_each_button_is_a_pill_at_the_small_height(data) {
    harness.configure(data);
    const strip = createTemporaryObject(stripComp, root);
    waitForRendering(strip);
    const found = buttons(strip);
    compare(found.length, 2);
    for (const button of found) {
      compare(button.height, Widget.smallHeight, data.tag);
      compare(button.borderRadius, button.height / 2, data.tag);
      compare(harness.containedProblems(button, true), [], data.tag);
    }
  }

  // Tab from before the strip walks its buttons in order; Space on one asks for its jump
  function test_tab_walks_the_buttons_and_space_asks_for_the_jump() {
    harness.configure({});
    const strip = createTemporaryObject(stripComp, root);
    spy.target = strip;
    spy.clear();
    waitForRendering(strip);
    const found = buttons(strip);
    compare(found.length, 2);
    // The Tab stop of a button is the Pressable inside it
    const stops = found.map(button => harness.findAll(button, it => it.activeFocusOnTab)[0]);
    verify(stops[0] && stops[1], "each button has a Tab stop");
    keyClick(Qt.Key_Tab);
    verify(stops[0].activeFocus, "the first Tab stop is the first button");
    keyClick(Qt.Key_Tab);
    verify(stops[1].activeFocus, "the next is the second");
    keyClick(Qt.Key_Space);
    compare(spy.count, 1);
    compare(spy.signalArguments[0][0], "b");
  }

  // A strip narrower than its content scrolls the Tab-focused button into its clip
  function test_tab_keeps_the_focused_button_in_view() {
    harness.configure({});
    const strip = createTemporaryObject(stripComp, root, {
      "items": [
        {
          "id": "a",
          "label": "Alpha"
        },
        {
          "id": "b",
          "label": "Beta"
        },
        {
          "id": "c",
          "label": "Gamma"
        },
        {
          "id": "d",
          "label": "Delta"
        }
      ]
    });
    waitForRendering(strip);
    const found = buttons(strip);
    compare(found.length, 4);
    strip.width = found[0].width;
    const stops = found.map(button => harness.findAll(button, it => it.activeFocusOnTab)[0]);
    for (let i = 0; i < 4; i++)
      keyClick(Qt.Key_Tab);
    verify(stops[3].activeFocus, "the fourth Tab stop is the last button");
    tryVerify(() => strip.contentX > 0);
    const left = found[3].mapToItem(strip.contentItem, 0, 0).x;
    tryVerify(() => left >= strip.contentX && left + found[3].width <= strip.contentX + strip.width);
  }

  // A strip whose width shrinks keeps the focused button in view
  function test_narrowing_keeps_the_focused_button_in_view() {
    harness.configure({});
    const strip = createTemporaryObject(stripComp, root, {
      "items": [
        {
          "id": "a",
          "label": "Alpha"
        },
        {
          "id": "b",
          "label": "Beta"
        },
        {
          "id": "c",
          "label": "Gamma"
        },
        {
          "id": "d",
          "label": "Delta"
        }
      ]
    });
    waitForRendering(strip);
    const found = buttons(strip);
    compare(found.length, 4);
    strip.width = strip.contentWidth;
    const stops = found.map(button => harness.findAll(button, it => it.activeFocusOnTab)[0]);
    for (let i = 0; i < 4; i++)
      keyClick(Qt.Key_Tab);
    verify(stops[3].activeFocus, "the fourth Tab stop is the last button");
    compare(strip.contentX, 0);
    strip.width = found[0].width;
    const left = found[3].mapToItem(strip.contentItem, 0, 0).x;
    tryVerify(() => left >= strip.contentX && left + found[3].width <= strip.contentX + strip.width);
  }
}
