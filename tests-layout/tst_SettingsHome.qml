import QtQuick
import QtTest
import qs.config
import qs.services.compositor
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
// fact, and a click follows it without opening a detail. A category with a
// `detail` ("Own": tests-layout/DetailBody.qml) loads that body instead of the
// cards, with the page's grid and `settingsLinks`, its save model in the
// header, the toolbar's search kept and its strip, More in and Fold all
// hidden; a search shows SettingsContent and clearing it builds the body
// again, and a pending jump is handed to the body; the tile carries its dot
// while the body's draft is unsaved, and a listed group of it is a card of
// links.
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

  // Two cards in the "Demo" category's one section, one row in "Own"'s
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
        },
        "Own": {
          "type": "object",
          "title": "Own",
          "properties": {
            "x": {
              "type": "boolean",
              "title": "X",
              "default": false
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

  readonly property var ownCategory: ({
      "name": "Own",
      "icon": "extension",
      "heading": "Shell",
      "sample": "",
      "detail": "DetailBody",
      "cards": [],
      "sections": ["Own"],
      "links": []
    })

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

  function initTestCase() {
    Paths.viewBase = Qt.resolvedUrl(".");
  }

  function init() {
    harness.configure({});
    ConfigManager.configSchema = root.fixtureSchema;
    SettingsManager.categories = root.fixtureCategories;
    SettingsManager.dirty = false;
    SettingsManager.pendingJump = null;
    SettingsManager.located = ({});
    EditsManager.unsaved = [];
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

  function openDetail(page, id = "Demo") {
    clickTile(page, id);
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
    const chip = harness.findAll(page.detail, it => it.checked !== undefined && it.visible && String(it.text).startsWith("Changed from default"))[0];
    verify(chip !== undefined, "the Changed from default chip shows");
    compare(button.height, chip.height);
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

  // The Monitors tile's picture draws the saved profile's outputs, one box
  // each (the stub's one profile has two), and with no saved profile one stand-in
  function test_the_monitors_tile_draws_the_saved_arrangement() {
    SettingsManager.categories = [
      {
        "name": "Monitors",
        "icon": "monitor",
        "heading": "Shell",
        "sample": "Monitors",
        "cards": [],
        "sections": [],
        "links": []
      }
    ];
    const home = make().home;
    const samples = () => harness.findAll(home, it => it.source !== undefined && it.status !== undefined && String(it.source).endsWith("Sample.qml"));
    tryVerify(() => samples().length === 1);
    verify(String(samples()[0].source).endsWith("/MonitorsSample.qml"));
    tryCompare(samples()[0], "status", Loader.Ready);
    const maps = () => harness.findAll(samples()[0].item, it => it.rects !== undefined && it.delegate !== undefined);
    compare(maps().length, 1);
    compare(maps()[0].rects.length, 2);
    compare(harness.findAll(maps()[0], it => it.radius !== undefined && it.border !== undefined).length, 2);
    CompositorConfigManager.monitorProfile = "Nowhere";
    compare(maps()[0].rects.length, 2);
    // No detected profile ("") picks the first, not a profile named ""
    const desk = MonitorsConfig.profiles[0];
    MonitorsConfig.profiles = [desk,
      {
        "id": "p2",
        "name": "",
        "outputs": [desk.outputs[0]]
      }
    ];
    CompositorConfigManager.monitorProfile = "";
    compare(maps()[0].rects.length, 2);
    MonitorsConfig.profiles = [];
    compare(maps()[0].rects.length, 1);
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

  function bodyOf(page) {
    return harness.findAll(page.detail, it => it.takeJump !== undefined && it.settingsLinks !== undefined)[0] ?? null;
  }

  function contentCount(page) {
    return harness.findAll(page.detail, it => it.cardLinks !== undefined).length;
  }

  function saveButton(page) {
    return harness.findAll(page.detail, it => it.text === (root.bodyOf(page)?.saveLabel ?? "Save") && it.kind === "primary" && it.visible)[0];
  }

  function openOwn(page) {
    SettingsManager.categories = root.fixtureCategories.concat([root.ownCategory]);
    openDetail(page, "Own");
    tryVerify(() => root.bodyOf(page) !== null);
    return root.bodyOf(page);
  }

  function test_a_hand_built_category_loads_its_body_with_the_grid_and_no_cards() {
    SettingsManager.categories = root.fixtureCategories.concat([root.ownCategory]);
    const page = make();
    const body = root.openOwn(page);
    compare(body.settingsLinks, true);
    compare(body.grid, testGrid);
    compare(page.detail.shownDetail, "DetailBody");
    compare(root.contentCount(page), 0);
  }

  function test_a_hand_built_body_sits_at_the_top_of_the_pane_body() {
    SettingsManager.categories = root.fixtureCategories.concat([root.ownCategory]);
    const page = make();
    root.openOwn(page);
    const loader = harness.findAll(page.detail, it => it.label === "settings detail DetailBody")[0];
    verify(loader !== undefined);
    tryCompare(loader, "y", 0);
  }

  function test_switching_from_a_generated_category_loads_the_body() {
    SettingsManager.categories = root.fixtureCategories.concat([root.ownCategory]);
    const page = make();
    openDetail(page);
    compare(root.bodyOf(page), null);
    compare(root.contentCount(page), 1);
    page.detail.openRequested("Own");
    tryVerify(() => root.bodyOf(page) !== null);
    compare(root.contentCount(page), 0);
    compare(root.builds(), 1);
    page.detail.openRequested("Demo");
    tryCompare(page.detail, "shownDetail", "");
    tryVerify(() => root.bodyOf(page) === null);
    compare(root.contentCount(page), 1);
  }

  function test_a_hand_built_category_is_opened_once_its_box_has_settled() {
    const page = make();
    root.openOwn(page);
    compare(page.home, null);
  }

  function test_the_header_follows_the_bodys_save_model() {
    const page = make();
    const body = root.openOwn(page);
    compare(page.detail.title, "Own");
    compare(root.saveButton(page), undefined);
    body.dirty = true;
    tryVerify(() => root.saveButton(page) !== undefined);
    compare(root.saveButton(page).label, "Save");
    body.saveLabel = "Apply";
    tryCompare(root.saveButton(page), "label", "Apply");
    body.canSave = false;
    tryCompare(root.saveButton(page), "enabled", false);
    body.canSave = true;
    tryCompare(root.saveButton(page), "enabled", true);
    waitForRendering(page);
    mouseClick(root.saveButton(page));
    compare(body.saves, 1);
    compare(SettingsManager.calls.filter(call => call[0] === "saveChanges").length, 0);
    mouseClick(harness.findAll(page.detail, it => it.label === "Discard" && it.visible)[0]);
    compare(body.resets, 1);
    compare(SettingsManager.calls.filter(call => call[0] === "resetChanges").length, 0);
  }

  function test_the_toolbar_keeps_the_search_and_hides_the_strip_links_and_fold_all() {
    const page = make();
    root.openOwn(page);
    verify(root.searchOf(page.detail) !== undefined, "the search box shows");
    verify(root.searchOf(page.detail).visible);
    const strip = harness.findAll(page.detail, it => it.items !== undefined && it.jumpRequested !== undefined)[0];
    verify(strip !== undefined);
    verify(!strip.visible, "no strip");
    compare(harness.findAll(page.detail, it => it.text === "More in" && it.visible).length, 0);
    compare(harness.findAll(page.detail, it => (it.text === "Fold all" || it.text === "Unfold all") && it.visible).length, 0);
  }

  function builds() {
    return SettingsManager.calls.filter(call => call[0] === "bodyBuilt").length;
  }

  function test_a_query_lists_results_and_clearing_it_builds_the_body_again() {
    const page = make();
    const first = root.openOwn(page);
    first.dirty = true;
    SettingsManager.query = "abc";
    tryVerify(() => root.bodyOf(page) === null);
    tryCompare(page.detail, "shownDetail", "");
    tryVerify(() => root.contentCount(page) === 1);
    SettingsManager.query = "";
    tryVerify(() => root.bodyOf(page) !== null);
    compare(root.bodyOf(page).dirty, false);
    compare(root.bodyOf(page).settingsLinks, true);
    compare(root.contentCount(page), 0);
    wait(50);
    compare(root.builds(), 2);
  }

  function test_a_pending_jump_is_handed_to_the_body_once_it_loads() {
    SettingsManager.pendingJump = {
      "key": "x",
      "row": ["Own", "x"],
      "setting": ["Own", "x"]
    };
    const page = make();
    const body = root.openOwn(page);
    tryCompare(SettingsManager, "pendingJump", null);
    compare(body.jumps.length, 1);
    compare(body.jumps[0].row, ["Own", "x"]);
    compare(body.jumps[0].key, "x");
  }

  function test_a_jump_while_the_body_is_loaded_reaches_it_at_once() {
    const page = make();
    const body = root.openOwn(page);
    compare(body.jumps.length, 0);
    SettingsManager.pendingJump = {
      "key": "x",
      "row": ["Own", "x"],
      "setting": ["Own", "x"]
    };
    SettingsManager.jumpRequested("x", false);
    compare(body.jumps.length, 1);
    compare(SettingsManager.pendingJump, null);
  }

  function test_a_hand_built_tile_is_marked_while_its_draft_is_unsaved() {
    SettingsManager.categories = root.fixtureCategories.concat([root.ownCategory]);
    const page = make();
    compare(page.home.entryAt("Own").marked, false);
    EditsManager.unsaved = ["DetailBody"];
    compare(page.home.entryAt("Own").marked, true);
    compare(page.home.entryAt("Demo").marked, false);
  }

  function test_a_listed_group_of_a_hand_built_category_is_a_card_of_links() {
    SettingsManager.categories = root.fixtureCategories.concat([root.ownCategory]);
    SettingsManager.located = {
      "Own.x": {
        "title": "X",
        "category": "Own"
      }
    };
    const page = make();
    root.openOwn(page);
    SettingsManager.query = "x";
    tryVerify(() => root.contentCount(page) === 1);
    const cards = () => harness.findAll(page.detail, it => it.foldable === false && it.bodySpacing !== undefined && it.title === "Own");
    tryVerify(() => cards().length === 1);
    const links = harness.findAll(cards()[0], it => it.links !== undefined && it.shows !== undefined)[0];
    verify(links !== undefined, "the card holds a FieldLinks");
    tryCompare(links, "shows", true);
    compare(harness.findAll(links, it => it.setting === "Own.x").length, 1);
    compare(harness.findAll(page.detail, it => it.group !== undefined && it.showSection !== undefined && it.group.category === "Own").length, 0);
  }
}
