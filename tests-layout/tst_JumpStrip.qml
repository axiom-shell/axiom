import QtQuick
import QtTest
import qs.config
import qs.components.views.base

// JumpStrip: one button per item reading its label, a click asks for that item's jump.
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
}
