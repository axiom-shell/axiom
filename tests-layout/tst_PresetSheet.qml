import QtQuick
import QtTest
import qs.config
import qs.components.views.Keybinds

// Keybinds' preset sheet over the list side: a modal box centred on the list
// side, as wide as it less four paddings and four fifths as high, that closes
// on Escape and on a press outside it.
TestCase {
  id: root

  name: "PresetSheet"
  when: windowShown
  visible: true
  width: 800
  height: 600

  Harness {
    id: harness
  }

  // -- Host --

  // The list side Keybinds places the sheet over (Keybinds.qml, its sheet)
  Item {
    id: listSide
    x: 50
    y: 40
    width: 700
    height: 500
  }

  Component {
    id: sheetComp

    PresetSheet {
      parent: listSide
      width: listSide.width - Widget.padding * 4
      height: listSide.height * 0.8
      x: (listSide.width - width) / 2
      y: (listSide.height - height) / 2
    }
  }

  function makeSheet() {
    harness.configure({});
    return createTemporaryObject(sheetComp, listSide);
  }

  function show(sheet) {
    sheet.open();
  }

  // -- Cases --

  function test_sized_and_placed_over_the_list_side() {
    const sheet = makeSheet();
    show(sheet);
    tryVerify(() => sheet.opened);
    compare(sheet.width, listSide.width - Widget.padding * 4, "width");
    compare(sheet.height, listSide.height * 0.8, "height");
    compare(sheet.x, (listSide.width - sheet.width) / 2, "x");
    compare(sheet.y, (listSide.height - sheet.height) / 2, "y");
    sheet.close();
  }

  function test_escape_closes() {
    const sheet = makeSheet();
    show(sheet);
    tryVerify(() => sheet.opened);
    keyClick(Qt.Key_Escape);
    tryVerify(() => !sheet.visible);
  }

  function test_press_outside_closes() {
    const sheet = makeSheet();
    show(sheet);
    tryVerify(() => sheet.opened);
    mouseClick(root, 5, 5);
    tryVerify(() => !sheet.visible);
  }
}
