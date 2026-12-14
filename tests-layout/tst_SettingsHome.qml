import QtQuick
import QtTest
import qs.config
import qs.services.core
import qs.services.ui
import qs.components.hosts.overlay
import qs.components.views.Settings

// Settings.qml's page (over the stub SettingsManager): the home's
// tile opens its category's detail, a search typed on the home opens the
// detail with the text kept and the keys in the detail's own search, a
// switcher pick or closing the detail clears the search, and Save and Discard show while
// the draft is dirty. The detail is built only once a tile opens it, and its
// jump strip lists the cards of a one-category fixture schema, while no search
// is set. The footer holds a link per tool page that is available, with its
// fact, and a click follows it without opening a detail.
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
      "heading": "Shell",
      "sample": "",
      "cards": [],
      "sections": ["Demo"],
      "links": []
    },
    {
      "name": "Other",
      "icon": "star",
      "heading": "Look",
      "sample": "Look",
      "cards": [],
      "sections": [],
      "links": []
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
    SettingsManager.dirty = false;
    SettingsManager.calls = [];
    SettingsManager.categoryHeadings = ["Look", "Shell"];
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

  function test_a_switcher_pick_clears_the_search() {
    const page = make();
    openDetail(page);
    SettingsManager.query = "abc";
    page.detail.openRequested("Other");
    compare(SettingsManager.query, "");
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

  // One section per heading, in the schema's order, each holding its
  // categories (the tools are the footer's, not a section)
  function test_a_section_per_heading_holds_its_categories() {
    const home = make().home;
    compare(home.sections.map(s => s.id), ["settings:Look", "settings:Shell"]);
    compare(home.sections.map(s => s.title), ["Look", "Shell"]);
    compare(home.entryAt("Demo").section, "settings:Shell");
    compare(home.entryAt("Other").section, "settings:Look");
    compare(home.ids, ["Demo", "Other"]);
  }

  // A category with a `sample` shows its picture (a Loader of the
  // <sample>Sample.qml, built) and no large icon; one without shows a large
  // icon and no picture
  function test_a_tile_shows_its_sample_or_a_large_icon() {
    const home = make().home;
    const samples = () => harness.findAll(home, it => it.source !== undefined && it.status !== undefined && String(it.source).endsWith("Sample.qml"));
    tryVerify(() => samples().length === 1);
    verify(String(samples()[0].source).endsWith("/LookSample.qml"));
    tryCompare(samples()[0], "status", Loader.Ready);
    const icons = () => harness.findAll(home, it => it.size === "xl" && it.visible && it.text !== undefined).map(icon => icon.text);
    tryVerify(() => icons().length === 1);
    compare(icons(), ["tune"]);
  }

  function test_a_tile_has_no_description_and_no_tag() {
    const home = make().home;
    for (const id of ["Demo", "Other"]) {
      compare(home.entryAt(id).description, undefined);
      compare(home.entryAt(id).tag, undefined);
    }
  }

  function footerLinks(page) {
    return harness.findAll(page.home, it => it.page !== undefined && it.followed !== undefined && it.visible);
  }

  function test_the_footer_holds_a_link_per_available_tool_with_its_fact() {
    OverlayManager.availableLinks = ["Keybinds", "Themes"];
    const page = make();
    tryVerify(() => root.footerLinks(page).length === 2);
    compare(root.footerLinks(page).map(link => link.label), ["label of Keybinds \u00b7 fact of Keybinds", "label of Themes \u00b7 fact of Themes"]);
    compare(harness.findAll(root.footerLinks(page)[0], it => it.text === "arrow_outward" && it.visible).length, 1);
  }

  function test_a_footer_built_with_no_tools_shows_them_once_they_are_available() {
    const page = make();
    wait(50);
    compare(root.footerLinks(page).length, 0);
    OverlayManager.availableLinks = ["Keybinds", "Themes"];
    tryVerify(() => root.footerLinks(page).length === 2);
  }

  function test_a_footer_click_follows_its_link_without_opening_a_detail() {
    OverlayManager.availableLinks = ["Themes"];
    const page = make();
    tryVerify(() => root.footerLinks(page).length === 1);
    mouseClick(root.footerLinks(page)[0]);
    compare(OverlayManager.calls.filter(call => call[0] === "followPageLink").map(call => call[1]).join(), "Themes");
    compare(SettingsManager.page.detailShown, false);
  }

  function test_a_letter_typed_on_the_home_opens_the_results_and_the_next_one_follows() {
    const page = make();
    page.home.forceActiveFocus();
    keyClick(Qt.Key_A);
    compare(SettingsManager.query, "a");
    compare(SettingsManager.page.detailShown, true);
    tryVerify(() => page.detail !== null);
    const input = searchOf(page.detail);
    tryVerify(() => page.Window.activeFocusItem === input);
    keyClick(Qt.Key_B);
    compare(SettingsManager.query, "ab");
  }
}
