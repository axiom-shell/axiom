import QtQuick
import QtTest
import qs.services.ui
import qs.components.content.base
import qs.components.views.base

// EntryPage (the layout harness), an entry page's home↔detail flow: a tile
// opens a detail growing out of it, the home is not built once the detail has
// settled, Back builds the home again and the detail shrinks into its tile
// (the tile then has the keys), a switcher pick opens another entry, a page
// reopened with a detail open shows the detail with no home under it, and the
// detail closed from outside brings the home back.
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
      homeComponent: EntryHome {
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
      detailComponent: EntryDetail {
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

  function make(state) {
    const page = createTemporaryObject(pageComp, root, {
      "page": state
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
}
