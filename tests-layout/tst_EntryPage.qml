import QtQuick
import QtTest
import qs.config
import qs.services.ui
import qs.components.content.base
import qs.components.views.base

// EntryPage (the layout harness), an entry page's home↔detail flow: a tile
// opens a detail growing out of it, the home is not built once the detail has
// settled, Back builds the home again and the detail shrinks into its tile
// (the tile then has the keys), a switcher pick opens another entry, a page
// reopened with a detail open shows the detail with no home under it, and the
// detail closed from outside brings the home back. With `tabs` the page draws
// its own tab bar over the shown home's first line: one tab per body with
// its own state, a group's label going to its last option, a coming-soon tab
// showing only the bar and the note, an option on the page's own state opened
// from a coming-soon option, the bar never reparented and entering with the
// home.
TestCase {
  id: root

  name: "EntryPage"
  when: windowShown
  visible: true
  width: 800
  height: 600

  Harness {
    id: harness
  }

  Component {
    id: stateComp

    EntryPageState {}
  }

  Component {
    id: pageComp

    EntryPage {
      width: 700
      height: 500
    }
  }

  Component {
    id: homeComp

    EntryHome {
      objectName: "home"
      ids: ["a", "b"]
      total: 2
      entryAt: id => ({
            "id": id,
            "title": "Title " + id,
            "description": "",
            "marked": false,
            "dimmed": false
          })
    }
  }

  Component {
    id: tabDetailComp

    EntryDetail {
      title: "Detail"
      entryId: "a"
      siblings: [
        {
          "id": "a",
          "title": "A",
          "icon": "widgets"
        },
        {
          "id": "b",
          "title": "B",
          "icon": "widgets"
        }
      ]
    }
  }

  // Four more homes, so a switch of tab changes the Component (named by their
  // object names)
  Component {
    id: homeA2Comp

    EntryHome {
      objectName: "homeA2"
      searchPlaceholder: "Search A2"
      ids: ["a", "b"]
      total: 2
      entryAt: id => ({
            "id": id,
            "title": "Title " + id,
            "description": "",
            "marked": false,
            "dimmed": false
          })
    }
  }

  Component {
    id: homeB1Comp

    EntryHome {
      objectName: "homeB1"
      searchPlaceholder: "Search B1"
      ids: ["a"]
      total: 1
      dirty: true
      entryAt: id => ({
            "id": id,
            "title": "Title " + id,
            "description": "",
            "marked": false,
            "dimmed": false
          })
    }
  }

  // A home with all of the toolbar: search, sort, a filter chip, New and help
  Component {
    id: toolsHomeComp

    EntryHome {
      objectName: "home"
      searchPlaceholder: "Find"
      ids: ["a", "b"]
      total: 2
      filterChips: [
        {
          "group": "use",
          "value": "bar",
          "label": "Bar"
        }
      ]
      sortOptions: [
        {
          "value": "edited",
          "label": "Recently edited",
          "icon": "history"
        },
        {
          "value": "name",
          "label": "Name",
          "icon": "sort_by_alpha"
        }
      ]
      sortBy: "edited"
      addText: "New"
      helpTooltip: "Help"
      entryAt: id => ({
            "id": id,
            "title": "Title " + id,
            "description": "",
            "marked": false,
            "dimmed": false
          })
    }
  }

  Component {
    id: tabbedComp

    EntryPage {
      width: 700
      height: 500
    }
  }

  Component {
    id: detailComp

    EntryDetail {
      width: 600
      height: 400
      title: "Detail"
    }
  }

  Component {
    id: cardComp

    TitledCard {
      width: 300
      height: 200
      title: "Card"
    }
  }

  Component {
    id: extraComp

    Item {
      objectName: "extra"
      implicitWidth: 10
      implicitHeight: 10
    }
  }

  // The pages made by a test, destroyed before their state
  property var made: []

  function init() {
    harness.configure({});
  }

  function cleanup() {
    root.made.forEach(page => page.destroy());
    root.made = [];
    wait(0);
  }

  // A tab: `page` its own state (null: a coming-soon tab)
  function tab(id, label, page, home, detail, marked) {
    return page === null ? {
      "id": id,
      "label": label,
      "comingSoon": true
    } : {
      "id": id,
      "label": label,
      "page": page,
      "homeComponent": home,
      "detailComponent": detail,
      "homeLabel": id + " home",
      "detailLabel": id + " detail",
      "marked": marked === true
    };
  }

  // Two groups of two tabs and a coming-soon tab, each real tab its own state
  function makeTabbed(marked, entering) {
    const states = {
      "page": createTemporaryObject(stateComp, root),
      "a1": createTemporaryObject(stateComp, root),
      "a2": createTemporaryObject(stateComp, root),
      "b1": createTemporaryObject(stateComp, root)
    };
    const page = createTemporaryObject(tabbedComp, root, {
      "page": states.page,
      "tabs": [
        {
          "id": "a",
          "label": "Group A",
          "options": [tab("1", "A1", states.a1, homeComp, tabDetailComp, marked === "a1"), tab("2", "A2", states.a2, homeA2Comp, tabDetailComp)]
        },
        {
          "id": "b",
          "label": "Group B",
          "options": [tab("1", "B1", states.b1, homeB1Comp, tabDetailComp), tab("2", "B2", null)]
        },
        tab("soon", "Soon", null)]
    });
    root.made.push(page);
    if (entering !== true) {
      tryVerify(() => tabBarOf(page).visible);
      tryCompare(homeLoaderOf(page), "riseOffset", 0);
    }
    return {
      "page": page,
      "states": states
    };
  }

  // One real tab, its leaf's `page` the page's own state, and a coming-soon one
  function makeTwoTabs(state, marked) {
    const page = createTemporaryObject(tabbedComp, root, {
      "page": state,
      "tabs": [tab("mine", "My widgets", state, toolsHomeComp, tabDetailComp, marked === true), tab("community", "Community", null)]
    });
    root.made.push(page);
    return page;
  }

  function toolbarItems(home) {
    return [harness.findAll(home, it => it.placeholderText === "Find")[0], harness.findAll(home, it => it.options !== undefined && it.picked !== undefined)[0], harness.findAll(home, it => it.text === "Bar" && it.toggled !== undefined)[0], harness.findAll(home, it => it.text === "New" && it.kind === "primary")[0], harness.findAll(home, it => it.tooltipText === "Help")[0]];
  }

  function tabBarOf(page) {
    return harness.findAll(page, it => it.tabOptions !== undefined)[0];
  }

  function homeLoaderOf(page) {
    return harness.findAll(page, it => it.riseOffset !== undefined && it.rise === true)[0];
  }

  function optionNamed(bar, text) {
    return harness.findAll(bar, it => it.checked !== undefined && it.marked !== undefined && it.text === text)[0];
  }

  function make(state) {
    const page = createTemporaryObject(pageComp, root, {
      "page": state,
      "tabs": [tab("mine", "", state, homeComp, tabDetailComp)]
    });
    root.made.push(page);
    return page;
  }

  function test_a_tile_opens_a_detail_and_the_settled_home_is_not_built() {
    const state = createTemporaryObject(stateComp, root);
    const page = make(state);
    verify(page.home !== null);
    compare(page.detail, null);
    const rect = page.home.rectOf("a");
    state.openDetail("a", rect);
    tryVerify(() => page.detail !== null);
    compare(page.detail.from, rect);
    tryCompare(page.detail, "shown", true);
    tryCompare(page, "home", null);
  }

  function test_back_rebuilds_the_home_and_shrinks_into_the_tile() {
    const state = createTemporaryObject(stateComp, root);
    const page = make(state);
    state.openDetail("a", page.home.rectOf("a"));
    tryCompare(page, "home", null);
    page.detail.backRequested();
    tryVerify(() => page.home !== null);
    tryVerify(() => page.detail !== null && !page.detail.shown);
    tryCompare(state, "detailShown", false);
    tryCompare(page, "detail", null);
    let inside = false;
    for (let it = page.Window.activeFocusItem; it; it = it.parent)
      if (it.modelData === "a")
        inside = true;
    verify(inside, "the keys are in a's tile");
  }

  function test_a_switcher_pick_opens_another_entry() {
    const state = createTemporaryObject(stateComp, root);
    const page = make(state);
    state.openDetail("a", null);
    tryVerify(() => page.detail !== null);
    page.detail.openRequested("b");
    compare(state.detailId, "b");
    compare(state.detailShown, true);
    verify(page.detail !== null);
  }

  function test_a_page_made_with_a_detail_open_shows_it_with_no_home() {
    const state = createTemporaryObject(stateComp, root);
    state.openDetail("a", null);
    const page = make(state);
    tryCompare(page, "home", null);
    tryVerify(() => page.detail !== null);
    tryCompare(page.detail, "shown", true);
  }

  function test_the_detail_closed_from_outside_brings_the_home_back() {
    const state = createTemporaryObject(stateComp, root);
    const page = make(state);
    state.openDetail("a", null);
    tryCompare(page, "home", null);
    state.closeDetail();
    tryVerify(() => page.home !== null);
  }

  function test_a_detail_header_has_no_rule_and_holds_the_canvas_row() {
    const detail = createTemporaryObject(detailComp, root, {
      "count": 2,
      "help": "h",
      "titleExtras": [extraComp.createObject(null)]
    });
    verify(detail !== null);
    const header = harness.findAll(detail, it => it.extrasRoom !== undefined && it.leadingTools !== undefined)[0];
    verify(header !== undefined);
    verify(harness.findAll(header, it => it.text === "2" && it.truncated !== undefined).length > 0, "the count shows");
    verify(harness.findAll(header, it => it.objectName === "extra").length > 0, "the extra is in the header");
    compare(harness.findAll(detail, it => it.objectName === "headerRule")[0].visible, false);
    const card = createTemporaryObject(cardComp, root);
    compare(harness.findAll(card, it => it.objectName === "headerRule")[0].visible, true);
  }

  function test_only_the_shown_tabs_home_is_built_and_the_bar_stays() {
    const made = makeTabbed();
    const page = made.page;
    const bar = tabBarOf(page);
    verify(bar !== undefined);
    compare(page.home.objectName, "home");
    compare(harness.findAll(page, it => it.objectName === "homeA2").length, 0);
    const at = bar.mapToItem(null, 0, 0);
    // The frame a switch draws first: the bar is there, in its place
    const drawn = id => {
      made.states.page.selectHomeTab(id);
      verify(waitForPolish(page.Window.window));
      verify(bar.visible, "the bar shows after the switch to " + id);
      compare(bar.mapToItem(null, 0, 0).x, at.x);
      compare(bar.mapToItem(null, 0, 0).y, at.y);
    };
    drawn("a/2");
    drawn("b/2");
    drawn("a/1");
    tryVerify(() => page.home?.objectName === "home");
    mouseClick(optionNamed(bar, "A2"));
    tryVerify(() => page.home?.objectName === "homeA2");
    waitForRendering(page);
    compare(tabBarOf(page), bar);
    compare(bar.parent, page);
    compare(bar.mapToItem(null, 0, 0).x, at.x);
    compare(bar.mapToItem(null, 0, 0).y, at.y);
    wait(Appearance.animNormal + 50);
    compare(bar.mapToItem(null, 0, 0).x, at.x);
    compare(bar.mapToItem(null, 0, 0).y, at.y);
    compare(homeLoaderOf(page).opacity, 1);
    compare(homeLoaderOf(page).riseOffset, 0);
    // To the coming-soon tab and back: the same
    mouseClick(optionNamed(bar, "B2"));
    tryCompare(page, "home", null);
    verify(harness.findAll(page, it => it.objectName === "home" || it.objectName === "homeA2").length === 0);
    compare(bar.mapToItem(null, 0, 0).x, at.x);
    compare(bar.mapToItem(null, 0, 0).y, at.y);
    compare(homeLoaderOf(page).opacity, 1);
    compare(homeLoaderOf(page).riseOffset, 0);
    made.states.page.selectHomeTab("a/1");
    tryVerify(() => page.home !== null && bar.visible && bar.mapToItem(null, 0, 0).y === at.y);
  }

  function test_a_group_label_goes_to_the_last_option_shown_in_it() {
    const made = makeTabbed();
    const page = made.page;
    const state = made.states.page;
    state.selectHomeTab("b/1");
    state.selectHomeTab("a/2");
    tryVerify(() => page.home?.objectName === "homeA2");
    const label = harness.findAll(tabBarOf(page), it => it.text === "Group B" && it.truncated !== undefined)[0];
    verify(label !== undefined);
    tryVerify(() => tabBarOf(page).visible);
    const cell = label.parent.parent;
    mouseClick(cell, cell.width / 2, cell.height / 2);
    compare(state.homeTab, "b");
    tryVerify(() => page.home?.objectName === "homeB1");
    state.selectHomeTab("a/1");
    state.selectHomeTab("b");
    tryVerify(() => page.home?.objectName === "homeB1");
  }

  function test_tab_id_follows_the_shown_leaf() {
    const made = makeTabbed();
    compare(made.page.tabId, "a/1");
    made.states.page.selectHomeTab("b/1");
    tryCompare(made.page, "tabId", "b/1");
    made.states.page.selectHomeTab("a");
    tryCompare(made.page, "tabId", "a/1");
    made.states.page.selectHomeTab("b");
    tryCompare(made.page, "tabId", "b/1");
  }

  function test_a_group_never_shown_goes_to_its_first_option() {
    const made = makeTabbed();
    made.states.page.selectHomeTab("b");
    tryVerify(() => made.page.home?.objectName === "homeB1");
  }

  function test_a_coming_soon_tab_shows_the_bar_and_the_note_only() {
    const made = makeTabbed("a1");
    const page = made.page;
    made.states.page.selectHomeTab("soon");
    tryCompare(page, "home", null);
    tryVerify(() => harness.texts(page).map(it => it.text).includes("Coming soon"));
    const texts = harness.texts(page, true).map(it => it.text);
    verify(texts.includes("Soon") && texts.includes("A1"));
    verify(harness.findAll(page, it => it.objectName === "home" || (it.save !== undefined && it.reset !== undefined && it.visible)).length === 0, "no Save and Discard");
    for (const text of texts)
      verify(["Coming soon", "Soon", "Group A", "Group B", "A1", "A2", "B1", "B2"].includes(text), "unexpected text: " + text);
    verify(tabBarOf(page).visible);
    const note = harness.findAll(page, it => it.visible && it.anchors?.centerIn !== undefined && it.anchors.centerIn !== null && harness.texts(it).some(t => t.text === "Coming soon"))[0];
    verify(note !== undefined, "the note is found");
    const centre = note.mapToItem(null, note.width / 2, note.height / 2);
    const bar = tabBarOf(page);
    const bodyTop = bar.mapToItem(null, 0, bar.height).y + Style.cardGap;
    const bodyBottom = page.mapToItem(null, 0, page.height).y;
    verify(Math.abs(centre.x - page.mapToItem(null, page.width / 2, 0).x) <= 1, "centred across");
    verify(Math.abs(centre.y - (bodyTop + bodyBottom) / 2) <= 1, "centred down");
    verify(note.mapToItem(null, 0, 0).y >= bar.mapToItem(null, 0, bar.height).y, "below the bar");
  }

  function test_back_on_a_tab_its_toolbar_is_where_it_was() {
    const state = createTemporaryObject(stateComp, root);
    const page = makeTwoTabs(state);
    tryVerify(() => tabBarOf(page).visible);
    tryCompare(homeLoaderOf(page), "riseOffset", 0);
    const bar = tabBarOf(page);
    const items = toolbarItems(page.home);
    for (const item of items)
      verify(item !== undefined);
    const at = items.map(item => item.mapToItem(null, 0, 0));
    state.selectHomeTab("community");
    tryCompare(page, "home", null);
    state.selectHomeTab("mine");
    tryVerify(() => page.home !== null && bar.visible);
    tryCompare(homeLoaderOf(page), "riseOffset", 0);
    waitForRendering(page);
    const back = toolbarItems(page.home).map(item => item.mapToItem(null, 0, 0));
    for (let i = 0; i < at.length; i++) {
      compare(back[i].x, at[i].x);
      compare(back[i].y, at[i].y);
    }
    compare(page.home.leadSize, Qt.size(bar.implicitWidth, bar.implicitHeight));
  }

  function test_a_page_made_on_a_state_showing_a_tab_shows_that_tab() {
    const state = createTemporaryObject(stateComp, root);
    state.selectHomeTab("community");
    const first = makeTwoTabs(state);
    tryVerify(() => harness.texts(first).map(it => it.text).includes("Coming soon"));
    tryVerify(() => tabBarOf(first).visible);
    compare(first.home, null);
    compare(tabBarOf(first).currentIndex, 1);
    first.destroy();
    root.made = root.made.filter(it => it !== first);
    wait(0);
    state.selectHomeTab("mine");
    const second = makeTwoTabs(state);
    tryVerify(() => second.home !== null);
    tryVerify(() => tabBarOf(second).visible);
    compare(tabBarOf(second).currentIndex, 0);
  }

  function test_a_tab_picked_and_opened_from_the_coming_soon_tab_shows_the_detail() {
    const state = createTemporaryObject(stateComp, root);
    const page = makeTwoTabs(state);
    tryVerify(() => tabBarOf(page).visible);
    state.selectHomeTab("community");
    tryCompare(page, "home", null);
    tryVerify(() => harness.texts(page).map(it => it.text).includes("Coming soon"));
    state.selectHomeTab("mine");
    state.openDetail("a", null);
    tryVerify(() => page.detail !== null);
    tryCompare(page.detail, "shown", true);
    tryCompare(page, "home", null);
    compare(tabBarOf(page).visible, false);
    tryVerify(() => !harness.texts(page).map(it => it.text).includes("Coming soon"));
  }

  function test_a_marked_tab_shows_its_dot_while_another_shows() {
    const state = createTemporaryObject(stateComp, root);
    const page = makeTwoTabs(state, true);
    state.selectHomeTab("community");
    tryCompare(page, "home", null);
    tryVerify(() => tabBarOf(page).visible);
    const bar = tabBarOf(page);
    compare(optionNamed(bar, "My widgets").marked, true);
    compare(optionNamed(bar, "Community").marked, false);
    page.tabs = [tab("mine", "My widgets", state, toolsHomeComp, tabDetailComp, false), tab("community", "Community", null)];
    tryCompare(optionNamed(bar, "My widgets"), "marked", false);
  }

  function test_a_tile_to_detail_and_back_in_one_tab_leaves_the_other_alone() {
    const made = makeTabbed();
    const page = made.page;
    made.states.page.selectHomeTab("a/2");
    tryVerify(() => page.home?.objectName === "homeA2");
    made.states.a2.openDetail("a", page.home.rectOf("a"));
    tryCompare(page, "home", null);
    compare(made.states.a1.detailShown, false);
    page.detail.backRequested();
    tryVerify(() => page.home !== null);
    tryCompare(made.states.a2, "detailShown", false);
    compare(made.states.a1.detailShown, false);
  }

  function test_a_tab_selected_with_its_detail_open_shows_it_with_no_home() {
    const made = makeTabbed();
    const page = made.page;
    made.states.a2.openDetail("a", null);
    made.states.page.selectHomeTab("a/2");
    tryCompare(page, "home", null);
    tryVerify(() => page.detail !== null);
    tryCompare(page.detail, "shown", true);
    compare(tabBarOf(page).visible, false);
  }

  function test_a_tab_selected_and_its_detail_opened_at_once_shows_that_detail() {
    const made = makeTabbed();
    const page = made.page;
    made.states.page.selectHomeTab("b/1");
    made.states.b1.openDetail("a", null);
    tryCompare(page, "tabId", "b/1");
    tryVerify(() => page.detail !== null);
    tryCompare(page.detail, "shown", true);
    tryCompare(page, "home", null);
    compare(made.states.a1.detailShown, false);
    made.states.b1.closeDetail();
    tryVerify(() => page.home !== null);
    made.states.page.selectHomeTab("soon");
    tryCompare(page, "home", null);
    tryVerify(() => harness.texts(page).map(it => it.text).includes("Coming soon"));
    made.states.page.selectHomeTab("a/1");
    made.states.a1.openDetail("a", null);
    tryCompare(page, "tabId", "a/1");
    tryVerify(() => page.detail !== null);
    tryCompare(page.detail, "shown", true);
    tryCompare(page, "home", null);
    tryVerify(() => !harness.texts(page).map(it => it.text).includes("Coming soon"));
    compare(made.states.b1.detailShown, false);
  }

  function test_an_option_on_the_pages_own_state_selected_and_opened_from_a_coming_soon_option_shows_its_detail() {
    const own = createTemporaryObject(stateComp, root);
    const w = createTemporaryObject(stateComp, root);
    const page = createTemporaryObject(tabbedComp, root, {
      "page": own,
      "tabs": [
        {
          "id": "layouts",
          "label": "Layouts",
          "options": [tab("mine", "Mine", own, homeComp, tabDetailComp), tab("other", "Other configs", null)]
        },
        {
          "id": "widgets",
          "label": "Widgets",
          "options": [tab("mine", "Mine", w, homeB1Comp, tabDetailComp), tab("other", "Other configs", null), tab("community", "Community", null)]
        }
      ]
    });
    root.made.push(page);
    own.selectHomeTab("widgets/community");
    tryCompare(page, "tabId", "widgets/community");
    tryCompare(page, "home", null);
    tryVerify(() => harness.texts(page).map(it => it.text).includes("Coming soon"));
    own.selectHomeTab("layouts/mine");
    own.openDetail("a", null);
    tryCompare(page, "tabId", "layouts/mine");
    tryVerify(() => page.detail !== null);
    tryCompare(page.detail, "shown", true);
    tryCompare(page, "home", null);
    tryVerify(() => !harness.texts(page).map(it => it.text).includes("Coming soon"));
    own.selectHomeTab("widgets/mine");
    w.openDetail("a", null);
    tryCompare(page, "tabId", "widgets/mine");
    tryVerify(() => page.detail !== null);
    tryCompare(page.detail, "shown", true);
    tryCompare(page, "home", null);
    compare(own.detailShown, true);
    own.selectHomeTab("layouts/mine");
    tryCompare(page, "tabId", "layouts/mine");
    tryVerify(() => page.detail !== null);
    tryCompare(page.detail, "shown", true);
    tryCompare(page, "home", null);
  }

  function test_a_marked_flip_during_back_keeps_the_detail_shrinking() {
    const made = makeTabbed();
    const page = made.page;
    made.states.a1.openDetail("a", page.home.rectOf("a"));
    tryCompare(page, "home", null);
    page.detail.backRequested();
    tryVerify(() => page.home !== null);
    page.tabs = page.tabs.map(tab => tab.id === "a" ? Object.assign({}, tab, {
        "options": tab.options.map((option, i) => i === 0 ? Object.assign({}, option, {
            "marked": true
          }) : option)
      }) : tab);
    verify(page.home !== null, "the flip leaves Back's home built");
    verify(page.detail !== null);
    tryCompare(made.states.a1, "detailShown", false);
    tryCompare(page, "detail", null);
  }

  function test_the_bar_enters_with_the_home_on_first_build_and_after_back() {
    const made = makeTabbed(undefined, true);
    const page = made.page;
    const bar = tabBarOf(page);
    const loader = homeLoaderOf(page);
    const samples = [];
    const sample = () => bar.visible && samples.push({
        "opacity": loader.opacity,
        "rise": loader.riseOffset,
        "barOpacity": bar.opacity,
        "offset": bar.mapToItem(null, 0, 0).y - loader.item.mapToItem(null, loader.item.leadRect.x, loader.item.leadRect.y).y
      });
    // Right after the build: the first build is rising
    sample();
    for (let i = 0; i < 40 && loader.riseOffset !== 0; i++) {
      wait(16);
      sample();
    }
    sample();
    verify(samples.filter(s => s.rise > 0).length >= 2);
    compare(loader.riseOffset, 0);
    for (const s of samples) {
      compare(s.barOpacity, s.opacity);
      compare(s.offset, samples[0].offset);
    }
    // After a tile -> detail -> Back
    made.states.a1.openDetail("a", page.home.rectOf("a"));
    tryCompare(page, "home", null);
    page.detail.backRequested();
    tryVerify(() => page.home !== null);
    const again = [];
    const resample = () => bar.visible && again.push({
        "opacity": loader.opacity,
        "rise": loader.riseOffset,
        "barOpacity": bar.opacity,
        "offset": bar.mapToItem(null, 0, 0).y - loader.item.mapToItem(null, loader.item.leadRect.x, loader.item.leadRect.y).y
      });
    resample();
    for (let i = 0; i < 40 && loader.riseOffset !== 0; i++) {
      wait(16);
      resample();
    }
    resample();
    compare(loader.riseOffset, 0);
    verify(again.filter(s => s.rise > 0).length >= 2);
    for (const s of again) {
      compare(s.barOpacity, s.opacity);
      compare(s.offset, samples[0].offset);
    }
  }

  function test_the_bars_bottom_row_shares_the_searchs_centre() {
    const made = makeTabbed();
    const page = made.page;
    const bar = tabBarOf(page);
    const option = optionNamed(bar, "A1");
    const search = harness.findAll(page.home, it => it.activeFocusOnTab === true && it.placeholderText !== undefined)[0];
    verify(search !== undefined);
    const optionMid = option.mapToItem(null, 0, option.height / 2).y;
    const searchMid = search.mapToItem(null, 0, search.height / 2).y;
    verify(Math.abs(optionMid - searchMid) <= 1, optionMid + " vs " + searchMid);
  }

  function test_a_click_on_an_option_selects_it_and_no_home_item_takes_it() {
    const made = makeTabbed();
    const bar = tabBarOf(made.page);
    wait(Appearance.animNormal + 50);
    mouseClick(optionNamed(bar, "A2"));
    compare(made.states.page.homeTab, "a/2");
  }

  function test_left_and_right_walk_the_options_and_keep_the_focus() {
    const made = makeTabbed();
    const bar = tabBarOf(made.page);
    wait(Appearance.animNormal + 50);
    optionNamed(bar, "A1").forceActiveFocus();
    const forward = [["a/2", "A2"], ["b/1", "B1"], ["b/2", "B2"], ["soon", "Soon"]];
    for (const [id, label] of forward) {
      keyClick(Qt.Key_Right);
      tryCompare(made.states.page, "homeTab", id);
      tryVerify(() => optionNamed(bar, label).activeFocus, 1000, label + " has the focus");
      compare(tabBarOf(made.page), bar);
    }
    keyClick(Qt.Key_Right);
    compare(made.states.page.homeTab, "soon");
    const back = [["b/2", "B2"], ["b/1", "B1"], ["a/2", "A2"], ["a/1", "A1"]];
    for (const [id, label] of back) {
      keyClick(Qt.Key_Left);
      tryCompare(made.states.page, "homeTab", id);
      tryVerify(() => optionNamed(bar, label).activeFocus, 1000, label + " has the focus");
      compare(tabBarOf(made.page), bar);
    }
    tryVerify(() => made.page.home !== null);
  }

  function test_one_tab_shows_no_bar_and_no_lead() {
    const state = createTemporaryObject(stateComp, root);
    const page = make(state);
    compare(tabBarOf(page).visible, false);
    compare(page.home.leadSize, Qt.size(0, 0));
    compare(page.home.leadRect, Qt.rect(0, 0, 0, 0));
  }

  function test_tab_reaches_the_bars_current_option_before_the_search() {
    const made = makeTabbed();
    const page = made.page;
    const option = optionNamed(tabBarOf(page), "A1");
    const search = harness.findAll(page.home, it => it.activeFocusOnTab === true && it.placeholderText !== undefined)[0];
    verify(option !== undefined && search !== undefined);
    let optionAt = -1;
    let searchAt = -1;
    let it = page;
    for (let i = 0; i < 100 && (optionAt < 0 || searchAt < 0); i++) {
      it = it.nextItemInFocusChain(true);
      if (it === option && optionAt < 0)
        optionAt = i;
      if (it === search && searchAt < 0)
        searchAt = i;
    }
    verify(optionAt >= 0 && searchAt >= 0, "both are in the chain: " + optionAt + ", " + searchAt);
    verify(optionAt < searchAt, "the option " + optionAt + " before the search " + searchAt);
  }

  // The page in a host whose `visible` the test sets (an overlay's idle or current page, or a page window)
  function makeIn(host, state, tabs) {
    const page = createTemporaryObject(pageComp, host, {
      "page": state,
      "tabs": tabs ?? [tab("mine", "", state, homeComp, tabDetailComp)]
    });
    root.made.push(page);
    return page;
  }

  function hostComp() {
    return Qt.createQmlObject("import QtQuick; Item { width: 700; height: 500 }", root);
  }

  function holdsKeys(item) {
    for (let it = root.Window.window.activeFocusItem; it; it = it.parent)
      if (it === item)
        return true;
    return false;
  }

  function test_the_home_takes_the_keys_when_the_page_is_shown_after_it_is_built() {
    const host = hostComp();
    host.visible = false;
    const page = makeIn(host, createTemporaryObject(stateComp, root));
    tryVerify(() => page.home !== null);
    wait(50);
    verify(!holdsKeys(page.home), "a hidden page takes nothing");
    host.visible = true;
    tryVerify(() => holdsKeys(page.home), 1000, "the home has the keys once shown");
    host.destroy();
  }

  function test_the_home_built_while_the_page_is_shown_takes_the_keys() {
    const host = hostComp();
    const page = makeIn(host, createTemporaryObject(stateComp, root));
    tryVerify(() => page.home !== null);
    tryVerify(() => holdsKeys(page.home), 1000, "the home built under a shown page has the keys");
    host.destroy();
  }

  function test_a_shown_page_with_a_detail_open_leaves_the_detail_its_keys() {
    const host = hostComp();
    const state = createTemporaryObject(stateComp, root);
    state.openDetail("a", null);
    const page = makeIn(host, state);
    tryVerify(() => page.detail !== null);
    tryCompare(page.detail, "shown", true);
    host.visible = false;
    host.visible = true;
    wait(50);
    compare(page.home, null);
    verify(holdsKeys(page.detail), "the detail keeps the keys");
    host.destroy();
  }

  function test_the_bar_keeps_the_keys_after_an_arrow_picks_a_tab_whose_home_is_built() {
    const host = hostComp();
    const states = {
      "page": createTemporaryObject(stateComp, root),
      "a1": createTemporaryObject(stateComp, root),
      "a2": createTemporaryObject(stateComp, root)
    };
    const page = makeIn(host, states.page, [
      {
        "id": "a",
        "label": "Group A",
        "options": [tab("1", "A1", states.a1, homeComp, tabDetailComp), tab("2", "A2", states.a2, homeA2Comp, tabDetailComp)]
      },
      {
        "id": "b",
        "label": "Group B",
        "options": [tab("1", "B1", states.a1, homeB1Comp, tabDetailComp), tab("2", "B2", null)]
      }
    ]);
    const bar = tabBarOf(page);
    tryVerify(() => bar.visible);
    optionNamed(bar, "A1").forceActiveFocus();
    keyClick(Qt.Key_Right);
    tryCompare(states.page, "homeTab", "a/2");
    tryVerify(() => optionNamed(bar, "A2").activeFocus, 1000, "A2 has the keys");
    tryVerify(() => page.home?.objectName === "homeA2", 1000);
    wait(100);
    verify(optionNamed(bar, "A2").activeFocus, "the bar keeps the keys after the new home is built");
    verify(!holdsKeys(page.home));
    host.destroy();
  }
}
