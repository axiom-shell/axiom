import QtQuick
import QtQuick.Layouts
import QtTest
import qs.config
import qs.services.ui
import qs.components.views.Layouts

// MenuOpening: one button, "Show other menus", that toggles to "Hide other
// menus" (Show on screen is the canvas row's tool), and no caption about Show
// on screen (its tooltip says it).
TestCase {
  id: root

  name: "MenuOpening"
  when: windowShown
  visible: true
  width: 900
  height: 400

  Harness {
    id: harness
  }

  Component {
    id: hostComp

    Item {
      property alias opening: inner

      height: 300

      ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right

        MenuOpening {
          id: inner

          menu: ({
              "id": "left"
            })
        }
      }
    }
  }

  function initTestCase() {
    harness.configure({});
  }

  // The stub is a singleton shared by the cases
  function init() {
    OverlayManager.menus.showingOthers = false;
  }

  function buttons(item, out) {
    if (item.iconText !== undefined && item.kind !== undefined && item.text !== undefined)
      out.push(item);
    for (const child of item.children)
      root.buttons(child, out);
    return out;
  }

  function test_one_button_shows_other_menus() {
    const host = createTemporaryObject(hostComp, root, {
      "width": 700
    });
    waitForRendering(host);
    const found = () => root.buttons(host.opening, []);
    compare(found().filter(b => b.iconText === "visibility" || b.iconText === "visibility_off").length, 0, "no Show on screen here");
    compare(found().filter(b => b.iconText === "layers").length, 1);
    const button = found().find(b => b.iconText === "layers");
    compare(button.text, "Show other menus");
    compare(button.kind, "tonal");
    button.clicked();
    compare(button.text, "Hide other menus");
    compare(button.kind, "primary");
    button.clicked();
    compare(button.text, "Show other menus");
    compare(button.kind, "tonal");
  }

  function test_show_on_screen_has_no_caption_here() {
    const host = createTemporaryObject(hostComp, root, {
      "width": 700
    });
    waitForRendering(host);
    const captions = item => {
      const out = [];
      if (typeof item.text === "string" && (item.text.startsWith("Holds") || item.text === "Enable the menu to show it."))
        out.push(item);
      for (const child of item.children)
        out.push(...captions(child));
      return out;
    };
    compare(captions(host.opening).length, 0, "no caption under Show other menus");
  }
}
