import QtQuick
import QtTest
import qs.config
import qs.components.views.base

// EntryHome (the layout harness): rows from the ids at the width's column
// count, an entry changed in place updating its tile, the coming-soon tab,
// and a tile's rect and focus read for an id scrolled out of view.
TestCase {
  id: root

  name: "EntryHome"
  when: windowShown
  visible: true
  width: 800
  height: 400

  Harness {
    id: harness
  }

  property var titles: ({})

  Component {
    id: homeComp

    EntryHome {
      id: home

      property var opened: []
      property var picked: []

      width: 700
      height: 300
      ids: Array.from({
        "length": 20
      }, (_, i) => "w" + i)
      total: 20
      entryAt: id => ({
            "id": id,
            "title": root.titles[id] ?? "Title " + id,
            "icon": "star",
            "description": "Text",
            "tag": "",
            "marked": false,
            "dimmed": false
          })
      menuItems: [
        {
          "id": "remove",
          "label": "Remove"
        }
      ]
      onOpenRequested: (id, from) => opened.push([id, from])
      onMenuTriggered: (entryId, itemId) => picked.push([entryId, itemId])
    }
  }

  function init() {
    harness.configure({});
    root.titles = ({});
  }

  function findAll(item, pred) {
    const out = [];
    const walk = it => {
      if (pred(it))
        out.push(it);
      for (const child of it.children)
        walk(child);
    };
    walk(item);
    return out;
  }

  function tiles(home) {
    return findAll(home, it => it.menus !== undefined && it.card !== undefined);
  }

  function expectedColumns(width) {
    return Math.max(1, Math.floor(width / (Appearance.fontSize * 14)));
  }

  function test_rows_come_from_ids_and_columns() {
    for (const width of [300, 700]) {
      const home = createTemporaryObject(homeComp, root, {
        "width": width
      });
      waitForRendering(home);
      const columns = expectedColumns(width);
      compare(home.columns, columns);
      compare(home.count, 20);
      compare(home.total, 20);
      compare(home._rows.length, Math.ceil(20 / columns));
      compare(home._rows[0].length, columns);
      const first = home.rectOf("w0");
      compare(first[2], home.tileWidth);
      verify(first[0] + first[2] <= width, "no tile past the right edge");
    }
  }

  function test_total_is_kept_as_given() {
    const home = createTemporaryObject(homeComp, root, {
      "ids": ["w0"],
      "total": 5
    });
    compare(home.count, 1);
    compare(home.total, 5);
  }

  function test_a_changed_entry_updates_its_tile_in_place() {
    const home = createTemporaryObject(homeComp, root);
    waitForRendering(home);
    const before = tiles(home)[0];
    compare(before.title, "Title w0");
    root.titles = {
      "w0": "Renamed"
    };
    home.entryAt = id => ({
          "id": id,
          "title": root.titles[id] ?? "Title " + id,
          "icon": "star",
          "description": "Text",
          "tag": "",
          "marked": id === "w0",
          "dimmed": false
        });
    tryCompare(before, "title", "Renamed");
    compare(before.marked, true);
    compare(tiles(home)[0], before, "same delegate object");
  }

  function test_a_coming_soon_tab_shows_its_description_and_no_toolbar() {
    const home = createTemporaryObject(homeComp, root, {
      "tabModel": ["Mine", "Community"],
      "tabInfo": [
        {
          "comingSoon": false,
          "description": ""
        },
        {
          "comingSoon": true,
          "description": "Soon here"
        }
      ]
    });
    const bar = Qt.createQmlObject("import QtQuick; Rectangle { implicitHeight: 10; implicitWidth: 10 }", home);
    home.toolbar.push(bar);
    waitForRendering(home);
    verify(bar.visible, "toolbar on a normal tab");
    compare(tiles(home).length > 0, true);
    home.tabIndex = 1;
    tryVerify(() => !bar.visible, 1000, "no toolbar on a coming-soon tab");
    verify(findAll(home, it => it.text === "Soon here" && it.visible).length > 0, "its description shows");
    compare(tiles(home).filter(tile => tile.visible).length, 0);
  }

  function test_empty_shows_while_count_is_zero() {
    const home = createTemporaryObject(homeComp, root, {
      "ids": []
    });
    const note = Qt.createQmlObject("import QtQuick; Rectangle { implicitHeight: 10; implicitWidth: 10 }", home);
    home.empty.push(note);
    waitForRendering(home);
    verify(note.visible);
    home.ids = ["w0"];
    tryVerify(() => !note.visible);
  }

  function test_rect_and_focus_of_an_id_scrolled_out_of_view() {
    const home = createTemporaryObject(homeComp, root, {
      "width": 300,
      "ids": Array.from({
        "length": 60
      }, (_, i) => "w" + i)
    });
    waitForRendering(home);
    const rect = home.rectOf("w59");
    compare(rect.length, 4);
    verify(rect[1] >= 0 && rect[1] + rect[3] <= home.height + 1, "inside the view: " + rect);
    home.rectOf("w0");
    home.focusEntry("w59");
    let item = home.Window.activeFocusItem;
    let inside = false;
    for (let it = item; it; it = it.parent)
      if (it.modelData === "w59")
        inside = true;
    verify(inside, "the keys are in w59's tile");
  }

  function test_a_click_opens_with_the_tiles_rect() {
    const home = createTemporaryObject(homeComp, root);
    waitForRendering(home);
    const rect = home.rectOf("w1");
    mouseClick(home, rect[0] + rect[2] / 2, rect[1] + rect[3] / 2);
    compare(home.opened.length, 1);
    compare(home.opened[0][0], "w1");
    compare(home.opened[0][1], home.rectOf("w1"));
  }

  function test_a_right_click_and_pick_emits_the_menu_item() {
    const home = createTemporaryObject(homeComp, root);
    waitForRendering(home);
    const rect = home.rectOf("w2");
    mouseClick(home, rect[0] + rect[2] / 2, rect[1] + rect[3] / 2, Qt.RightButton);
    const menu = home.data.find(it => it.objectName === "tileMenu");
    verify(menu, "the menu exists");
    tryVerify(() => menu.visible);
    menu.triggered("remove");
    compare(home.picked, [["w2", "remove"]]);
  }
}
