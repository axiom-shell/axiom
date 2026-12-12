import QtQuick
import QtTest
import qs.config
import qs.services.core
import qs.services.ui
import qs.components.hosts.overlay
import qs.components.views.Settings

// Settings.qml's page (over the stub SettingsManager): the home's
// tile opens its category's detail, a search typed on the home opens the
// detail with the text kept and the keys in the detail's own search, the home's
// Changed chip lists the changed settings in the detail, whose chip carries
// the count and takes the set again on a click while it is on, a switcher pick
// or closing the detail clears the search, and Save and Discard show while
// the draft is dirty. The detail is built only once a tile opens it, and its
// jump strip lists the cards of a one-category fixture schema, while no search
// is set. A Tools tile shows only while its page link is available, marks
// that it leaves the page, and a click follows the link without opening a detail.
TestCase {
  id: root

  name: "SettingsHome"
  when: windowShown
  visible: true
  width: 800
  height: 600

  Harness {
    id: harness
  }

  // Two cards in the "Demo" category's one section
  readonly property var fixtureSchema: ({
      "properties": {
        "Demo": {
          "type": "object",
          "title": "Demo",
          "properties": {
            "first": {
              "type": "boolean",
              "title": "First",
              "default": false,
              "x-group": "Alpha"
            },
            "second": {
              "type": "boolean",
              "title": "Second",
              "default": false,
              "x-group": "Beta"
            }
          }
        }
      }
    })
  readonly property var fixtureCategories: [
    {
      "name": "Demo",
      "icon": "tune",
      "cards": [],
      "sections": ["Demo"],
      "links": [],
      "summary": []
    },
    {
      "name": "Other",
      "icon": "star",
      "cards": [],
      "sections": [],
      "links": [],
      "summary": []
    }
  ]

  OverlayGrid {
    id: testGrid

    fixedUnit: 200
    availableWidth: root.width
    availableHeight: root.height
  }

  Component {
    id: pageComp

    Settings {
      grid: testGrid
    }
  }

  property var made: []
  property var view: null

  function init() {
    harness.configure({});
    ConfigManager.configSchema = root.fixtureSchema;
    SettingsManager.categories = root.fixtureCategories;
    SettingsManager.nonDefaultPaths = [];
    SettingsManager.dirty = false;
    SettingsManager.calls = [];
    SettingsManager.tools = ["Layouts", "Keybinds", "Themes"];
    OverlayManager.availableLinks = [];
    OverlayManager.calls = [];
  }

  function cleanup() {
    root.made.forEach(page => page.destroy());
    root.made = [];
    SettingsManager.page.closeDetail();
    SettingsManager.clearSearch();
    SettingsManager.category = "";
    wait(0);
  }

  function make() {
    const view = createTemporaryObject(pageComp, root);
    root.made.push(view);
    const page = harness.findAll(view, it => it.tabs !== undefined && it.home !== undefined)[0];
    verify(page !== undefined, "Settings builds its entry page");
    root.view = view;
    tryVerify(() => page.home !== null);
    waitForRendering(view);
    return page;
  }

  function searchOf(item) {
    return harness.findAll(item, it => it.placeholderText === "Search settings" && it.cursorPosition !== undefined)[0];
  }

  function chipOf(item, text) {
    return harness.findAll(item, it => it.toggled !== undefined && it.text === text && it.visible)[0];
  }

  function clickTile(page, id) {
    const rect = page.home.rectOf(id);
    mouseClick(page.home, rect[0] + rect[2] / 2, rect[1] + rect[3] / 2);
  }

  function openDetail(page) {
    clickTile(page, "Demo");
    tryVerify(() => page.detail !== null);
    tryCompare(page.detail, "shown", true);
    tryCompare(page, "home", null);
    waitForRendering(page);
  }

  function test_a_tile_click_opens_the_categorys_detail() {
    const page = make();
    compare(SettingsManager.page.detailShown, false);
    clickTile(page, "Other");
    compare(SettingsManager.page.detailShown, true);
    compare(SettingsManager.category, "Other");
    tryVerify(() => page.detail !== null);
    compare(page.detail.entryId, "Other");
  }

  function test_a_home_search_opens_the_detail_with_the_query_kept() {
    const page = make();
    const input = searchOf(page.home);
    input.forceActiveFocus();
    keyClick(Qt.Key_A);
    compare(SettingsManager.query, "a");
    compare(SettingsManager.page.detailShown, true);
    compare(SettingsManager.category, "Demo");
    tryVerify(() => page.detail !== null);
    compare(SettingsManager.query, "a");
  }

  function test_after_a_home_search_the_keys_are_in_the_details_search() {
    const page = make();
    searchOf(page.home).forceActiveFocus();
    keyClick(Qt.Key_A);
    tryVerify(() => page.detail !== null);
    const input = searchOf(page.detail);
    verify(input !== undefined);
    tryVerify(() => page.Window.activeFocusItem === input);
    keyClick(Qt.Key_B);
    compare(SettingsManager.query, "ab");
  }

  function test_the_homes_chip_lists_the_changed_settings_in_the_detail() {
    const page = make();
    mouseClick(chipOf(page.home, "Changed from default"));
    compare(SettingsManager.calls.filter(call => call[0] === "showChanged").length, 1);
    compare(SettingsManager.changedOnly, true);
    compare(SettingsManager.page.detailShown, true);
    tryVerify(() => page.detail !== null);
    compare(SettingsManager.changedOnly, true);
  }

  function test_the_details_chip_carries_the_count_and_a_click_while_on_takes_the_set_again() {
    SettingsManager.nonDefaultPaths = ["Demo.first", "Demo.second", "Demo.third"];
    const page = make();
    openDetail(page);
    const text = I18n.tr("Changed from default ({0})", 3);
    const chip = chipOf(page.detail, text);
    verify(chip !== undefined, "the chip reads " + text);
    mouseClick(chip);
    compare(SettingsManager.changedOnly, true);
    compare(SettingsManager.calls.filter(call => call[0] === "showChanged").length, 1);
    mouseClick(chip);
    compare(SettingsManager.changedOnly, true);
    compare(SettingsManager.calls.filter(call => call[0] === "showChanged").length, 2);
  }

  function test_a_switcher_pick_clears_the_search() {
    const page = make();
    openDetail(page);
    SettingsManager.query = "abc";
    page.detail.openRequested("Other");
    compare(SettingsManager.query, "");
    compare(SettingsManager.changedOnly, false);
  }

  // Back closes the detail through Settings.qml's wiring (detailShown false); the clearing is the
  // the stub's copy of SettingsManager._pageWatch; the real rule is checked by reading the code and by the PR's LIVE line
  function test_closing_the_detail_clears_the_search() {
    const page = make();
    searchOf(page.home).forceActiveFocus();
    keyClick(Qt.Key_A);
    tryVerify(() => page.detail !== null);
    tryCompare(page.detail, "shown", true);
    page.detail.backRequested();
    tryCompare(SettingsManager.page, "detailShown", false);
    compare(SettingsManager.query, "");
  }

  function test_save_and_discard_show_on_the_home_while_dirty() {
    const page = make();
    verify(harness.findAll(page.home, it => it.text === "Save" && it.kind === "primary" && it.visible).length === 0, "no Save while clean");
    SettingsManager.dirty = true;
    tryVerify(() => harness.findAll(page.home, it => it.text === "Save" && it.kind === "primary" && it.visible).length > 0);
    waitForRendering(page);
    mouseClick(harness.findAll(page.home, it => it.text === "Save" && it.kind === "primary" && it.visible)[0]);
    compare(SettingsManager.calls.filter(call => call[0] === "saveChanges").length, 1);
    mouseClick(harness.findAll(page.home, it => it.text === "Discard" && it.visible)[0]);
    compare(SettingsManager.calls.filter(call => call[0] === "resetChanges").length, 1);
  }

  function test_the_detail_is_built_only_once_a_tile_opens_it() {
    const page = make();
    compare(harness.findAll(root.view, it => it.cardLinks !== undefined).length, 0);
    openDetail(page);
    compare(harness.findAll(root.view, it => it.cardLinks !== undefined).length, 1);
  }

  function test_the_jump_strip_lists_the_cards_and_a_click_jumps() {
    const page = make();
    openDetail(page);
    const strip = harness.findAll(page.detail, it => it.items !== undefined && it.jumpRequested !== undefined)[0];
    verify(strip !== undefined);
    tryCompare(strip.items, "length", 2);
    verify(strip.visible, "the strip shows");
    const button = harness.findAll(strip, it => it.text === "Alpha" && it.visible)[0];
    verify(button !== undefined);
    mouseClick(button);
    compare(SettingsManager.calls.filter(call => call[0] === "jumpTo").length, 1);
    compare(SettingsManager.calls.find(call => call[0] === "jumpTo")[1], strip.items[0].id);
    SettingsManager.query = "first";
    tryVerify(() => !strip.visible);
  }

  function toolTiles(page) {
    return harness.findAll(page.home, it => it.outward === true && it.title !== undefined && it.visible);
  }

  function test_a_tools_tile_shows_only_while_its_link_is_available() {
    const page = make();
    compare(root.toolTiles(page).length, 0);
    OverlayManager.availableLinks = ["Keybinds"];
    tryVerify(() => root.toolTiles(page).length === 1);
    verify(page.home.rectOf("tool:Keybinds") !== null);
    OverlayManager.availableLinks = [];
    tryVerify(() => root.toolTiles(page).length === 0);
  }

  function test_a_tools_tile_leaves_the_page_and_a_click_follows_its_link() {
    OverlayManager.availableLinks = ["Themes"];
    const page = make();
    tryVerify(() => root.toolTiles(page).length === 1);
    verify(root.toolTiles(page)[0].outward, "the tile marks that it leaves");
    clickTile(page, "tool:Themes");
    compare(OverlayManager.calls.filter(call => call[0] === "followPageLink").map(call => call[1]).join(), "Themes");
    compare(SettingsManager.page.detailShown, false);
  }
}
