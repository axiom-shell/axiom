import QtQuick
import QtTest
import qs.config
import qs.services.compositor
import qs.components.views.Keybinds

// Keybinds' preset sheet over the list side: a modal box centred on the list
// side, as wide as it less four paddings and four fifths as high, that closes
// on Escape and on a press outside it, and keeps its choices across opens.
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
      sheetWidth: listSide.width - Widget.padding * 4
      sheetHeight: listSide.height * 0.8
    }
  }

  function makeSheet() {
    harness.configure({});
    return createTemporaryObject(sheetComp, listSide);
  }

  function show(sheet) {
    sheet.shown = true;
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

  // The chosen preset, a folded group and Replace/Merge outlive the sheet; a
  // half-typed name does not
  function test_choices_kept_across_opens() {
    KeybindManager.page.presetId = "";
    KeybindManager.page.presetMode = "replace";
    KeybindManager.page.presetBuiltInFolded = false;
    KeybindManager.page.presetSavedFolded = false;
    const sheet = makeSheet();
    show(sheet);
    tryVerify(() => sheet.opened);
    compare(sheet.preset.id, "a");
    sheet.choose("s");
    const section = title => harness.findAll(sheet.contentItem, it => it.title === title && it.toggled !== undefined)[0];
    section("Built-in").toggled();
    harness.findAll(sheet.contentItem, it => it.options !== undefined && it.picked !== undefined && it.options[1] === "merge")[0].picked("merge");
    const entries = () => harness.findAll(sheet.contentItem, it => it.placeholderText === "Preset name" && it.visible);
    entries().find(it => it.text === "").input.text = "Half";
    sheet.close();
    tryVerify(() => !sheet.visible);
    sheet.destroy();
    const again = makeSheet();
    show(again);
    tryVerify(() => again.opened);
    compare(again.preset.id, "s");
    compare(again.merging, true);
    verify(harness.findAll(again.contentItem, it => it.title === "Built-in" && it.toggled !== undefined)[0].collapsed, "Built-in stays folded");
    const fields = harness.findAll(again.contentItem, it => it.placeholderText === "Preset name" && it.visible);
    verify(!fields.some(it => it.text === "Half"), "the half-typed name is gone");
    verify(fields.some(it => it.text === "Mine"), "the rename field holds the name");
  }

  function test_gone_choice_falls_back_to_the_first_built_in() {
    KeybindManager.page.presetId = "gone";
    const sheet = makeSheet();
    show(sheet);
    tryVerify(() => sheet.opened);
    verify(sheet.preset !== null, "a kept id that names nothing falls back");
    compare(sheet.preset.id, "a");
    sheet.close();
    tryVerify(() => !sheet.visible);
    sheet.destroy();
  }
}
