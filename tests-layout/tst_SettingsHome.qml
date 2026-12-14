import QtQuick
import QtTest
import qs.config
import qs.services.core
import qs.services.ui
import qs.components.hosts.overlay
import qs.components.reusable
import qs.components.views.Settings

// Settings.qml's page (over the stub SettingsManager): the home's
// tile opens its category's detail, a search typed on the home opens the
// detail with the text kept and the keys in the detail's own search, the home's
// Changed chip lists the changed settings in the detail, whose chip carries
// the count and takes the set again on a click while it is on, a switcher pick
// or closing the detail clears the search, and Save and Discard show while
// the draft is dirty. The detail is built only once a tile opens it, and its
// jump strip lists the cards of a one-category fixture schema, while no search
// is set. A category with a `detail` ("Own": tests-layout/DetailBody.qml)
// loads that body instead of the cards, with the page's grid and
// `settingsLinks`, its save model in the header, the toolbar's search and
// chip kept and its strip, More in and Fold all hidden; a search or the
// changed list shows SettingsContent and clearing it builds the body again,
// and a pending jump is handed to the body; the tile carries its dot while
// the body's draft is unsaved, and a listed group of it is a card of links.
// The Changed chip hides while a hand-built body shows; a body with a
// `searchPlaceholder` takes the toolbar's search (its `searchText`, never the
// settings' query, and the bar's text follows whichever owns it across a body
// swap) and its `toolbarTrailing` shows in the toolbar. A Tools tile shows only while its page link is available, marks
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

  readonly property var ownCategory: ({
      "name": "Own",
      "icon": "extension",
      "detail": "DetailBody",
      "cards": [],
      "sections": ["Own"],
      "links": [],
      "summary": []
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
    SettingsManager.nonDefaultPaths = [];
    SettingsManager.dirty = false;
    SettingsManager.pendingJump = null;
    SettingsManager.located = ({});
    EditsManager.unsaved = [];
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
    const chip = harness.findAll(page.detail, it => it.checked !== undefined && it.visible && String(it.text).startsWith("Changed from default"))[0];
    verify(chip !== undefined, "the Changed from default chip shows");
    compare(button.height, chip.height);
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

  function test_the_toolbar_keeps_the_search_and_hides_the_chip_strip_links_and_fold_all() {
    SettingsManager.nonDefaultPaths = ["Own.x"];
    const page = make();
    root.openOwn(page);
    verify(root.searchOf(page.detail) !== undefined, "the search box shows");
    verify(root.searchOf(page.detail).visible);
    verify(root.chipOf(page.detail, I18n.tr("Changed from default ({0})", 1)) === undefined, "no Changed chip");
    const strip = harness.findAll(page.detail, it => it.items !== undefined && it.jumpRequested !== undefined)[0];
    verify(strip !== undefined);
    verify(!strip.visible, "no strip");
    compare(harness.findAll(page.detail, it => it.text === "More in" && it.visible).length, 0);
    compare(harness.findAll(page.detail, it => (it.text === "Fold all" || it.text === "Unfold all") && it.visible).length, 0);
  }

  function placeholderSearch(page, text) {
    return harness.findAll(page.detail, it => it.placeholderText === text && it.cursorPosition !== undefined)[0];
  }

  function test_a_body_with_a_placeholder_takes_the_search() {
    const page = make();
    const body = root.openOwn(page);
    body.searchPlaceholder = "Search rules";
    const input = root.placeholderSearch(page, "Search rules");
    verify(input !== undefined && input.visible, "the bar shows the body's placeholder");
    compare(root.searchOf(page.detail), undefined);
    input.forceActiveFocus();
    keyClick(Qt.Key_F);
    keyClick(Qt.Key_I);
    compare(body.searchText, "fi");
    compare(SettingsManager.query, "");
    wait(50);
    compare(root.bodyOf(page), body);
    compare(root.builds(), 1);
  }

  function test_the_bar_text_follows_the_search_owner() {
    SettingsManager.categories = root.fixtureCategories.concat([root.ownCategory]);
    const page = make();
    const body = root.openOwn(page);
    body.searchPlaceholder = "Search rules";
    const input = root.placeholderSearch(page, "Search rules");
    input.forceActiveFocus();
    for (const key of [Qt.Key_F, Qt.Key_I, Qt.Key_R, Qt.Key_E])
      keyClick(key);
    compare(body.searchText, "fire");
    compare(input.text, "fire");
    body.searchText = "x";
    tryCompare(input, "text", "x");
    body.searchText = "fire";
    page.detail.openRequested("Demo");
    tryCompare(page.detail, "shownDetail", "");
    tryVerify(() => root.bodyOf(page) === null);
    tryVerify(() => root.searchOf(page.detail) !== undefined);
    compare(root.searchOf(page.detail).text, "");
    page.detail.openRequested("Own");
    tryVerify(() => root.bodyOf(page) !== null);
    root.bodyOf(page).searchPlaceholder = "Search rules";
    compare(root.placeholderSearch(page, "Search rules").text, "");
  }

  function test_a_body_toolbar_trailing_shows_in_the_toolbar() {
    const page = make();
    const body = root.openOwn(page);
    compare(harness.findAll(page.detail, it => it.text === "Extra" && it.visible).length, 0);
    body.toolbarTrailing = extraComp;
    tryVerify(() => harness.findAll(page.detail, it => it.text === "Extra" && it.visible && it.clicked !== undefined).length === 1);
  }

  Component {
    id: extraComp

    StyledTextButton {
      text: "Extra"
    }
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

  function test_the_changed_list_shows_the_results_and_leaving_it_builds_the_body_again() {
    const page = make();
    root.openOwn(page);
    SettingsManager.changedOnly = true;
    tryVerify(() => root.bodyOf(page) === null);
    compare(root.contentCount(page), 1);
    SettingsManager.changedOnly = false;
    tryVerify(() => root.bodyOf(page) !== null);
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
