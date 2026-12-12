import QtQuick
import QtTest
import qs.config
import qs.components.views.base

// JumpStrip: one button per item reading its label, a click asks for that item's jump;
// Tab walks the buttons in order and Space on one asks for its jump.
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
    compare(found[0].height, Widget.height);
    const at = found[1].mapToItem(root, found[1].width / 2, found[1].height / 2);
    mouseClick(root, at.x, at.y);
    compare(spy.count, 1);
    compare(spy.signalArguments[0][0], "b");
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
}
