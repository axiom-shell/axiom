import QtQuick
import QtTest
import qs.config
import qs.components.views.base

// EntryHome (the layout harness): rows from the ids at the width's column
// count, square tiles with their focus rings whole, an entry changed in place
// updating its tile, its toolbar (tabs, search, sort, add, help, chips and
// count), the coming-soon tab, the preview made in each tile, a tile's rect
// and focus read for an id scrolled out of view, sections (rows, folds, actions),
// the caption's origin and hidden marks, each entry's own right-click menu,
// a tile dragged to reorder within its section, keyed rows kept through a
// fold, a search and a drop, and keyed tiles sliding within their row, a card section's short tiles, the eye and grip shown
// under the pointer, the jump strip and the count while narrowed, a row an
// unfold adds landing under its header.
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
  // id -> keys merged over that id's entry (section, origin, hidden, menuItems, description…)
  property var entryKeys: ({})
  // Ids the entryAt below answers null for (read by a tile's binding, not by `ids`)
  property var gone: []

  SignalSpy {
    id: saveSpy
    signalName: "save"
  }

  SignalSpy {
    id: resetSpy
    signalName: "reset"
  }

  Component {
    id: emptySpyComp

    SignalSpy {
      signalName: "emptyTriggered"
    }
  }

  Component {
    id: homeComp

    EntryHome {
      id: home

      property var opened: []
      property var picked: []
      property var moves: []
      property var triggers: []
      property var toggles: []

      width: 700
      height: 300
      searchPlaceholder: "Find"
      filterChips: [
        {
          "group": "use",
          "value": "bar",
          "label": "Bar"
        },
        {
          "group": "use",
          "value": "unused",
          "label": "Unused"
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
      property var events: []
      onFilterToggled: (group, value) => events.push(["filter", group, value])
      onSortPicked: value => events.push(["sort", value])
      onAddRequested: events.push(["add"])
      onHelpRequested: events.push(["help"])
      ids: Array.from({
        "length": 20
      }, (_, i) => "w" + i)
      total: 20
      entryAt: id => Object.assign({
          "id": id,
          "title": root.titles[id] ?? "Title " + id,
          "description": "Text",
          "marked": false,
          "dimmed": false
        }, root.entryKeys[id] ?? {})
      menuItems: [
        {
          "id": "remove",
          "label": "Remove"
        }
      ]
      onOpenRequested: (id, from) => opened.push([id, from])
      onMenuTriggered: (entryId, itemId) => picked.push([entryId, itemId])
      onMoveRequested: (id, toIndex) => moves.push([id, toIndex])
    }
  }

  function init() {
    harness.configure({});
    root.titles = ({});
    root.entryKeys = ({});
    root.gone = [];
  }

  function tiles(home) {
    return harness.findAll(home, it => it.menus !== undefined && it.card !== undefined);
  }

  function expectedColumns(width) {
    return Math.max(1, Math.floor((width - 2 * Style.focusWidth) / Widget.textPx(200)));
  }

  function byText(home, text) {
    return harness.findAll(home, it => it.text === text && it.visible)[0] ?? null;
  }

  function centreY(item, home) {
    return item.mapToItem(home, 0, 0).y + item.height / 2;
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
      compare(home._rows.length, 1);
      compare(home._rows[0].ids.length, 20);
      const first = home.rectOf("w0");
      const at = n => tiles(home).find(it => it.title === "Title w" + n);
      compare(at(columns - 1).y, at(0).y);
      verify(at(columns).y > at(0).y, "the next tile wraps to a second row");
      compare(first[2], home.tileWidth);
      verify(first[0] + first[2] <= width - Style.focusWidth, "no tile past the right edge, and room for its ring");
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
          "description": "Text",
          "marked": id === "w0",
          "dimmed": false
        });
    tryCompare(before, "title", "Renamed");
    compare(before.marked, true);
    compare(tiles(home)[0], before, "same delegate object");
  }

  function test_a_coming_soon_tab_shows_its_tabs_and_description_only() {
    const home = createTemporaryObject(homeComp, root, {
      "width": 1100,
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
    waitForRendering(home);
    const search = () => harness.findAll(home, it => it.placeholderText === "Find" && it.visible)[0];
    verify(search(), "search on a normal tab");
    verify(byText(home, "New"), "add on a normal tab");
    compare(tiles(home).length > 0, true);
    home.tabIndex = 1;
    tryVerify(() => !search(), 1000, "no search on a coming-soon tab");
    compare(byText(home, "New"), null);
    compare(harness.findAll(home, it => it.tooltipText === "Help" && it.visible).length, 0, "no help");
    compare(harness.findAll(home, it => it.options !== undefined && it.picked !== undefined && it.visible).length, 0, "no sort");
    compare(harness.findAll(home, it => it.iconText !== undefined && it.toggled !== undefined && it.visible).length, 0, "no chips");
    verify(byText(home, "Mine") && byText(home, "Community"), "the tabs show");
    verify(byText(home, "Soon"), "the coming-soon tab's tag");
    verify(byText(home, "Soon here"), "its description shows");
    compare(tiles(home).filter(tile => tile.visible).length, 0);
  }

  function test_empty_shows_while_count_is_zero() {
    const home = createTemporaryObject(homeComp, root, {
      "ids": [],
      "emptyIcon": "widgets",
      "emptyText": "Nothing yet",
      "emptyHint": "Add one",
      "emptyActionText": "Learn",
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
    const spy = createTemporaryObject(emptySpyComp, root, {
      "target": home
    });
    waitForRendering(home);
    verify(byText(home, "Nothing yet"));
    verify(byText(home, "Add one"));
    const state = harness.findAll(home, it => it.text === "Nothing yet" && it.lineCount !== undefined)[0].parent;
    verify(Math.abs(state.y - Math.max(Style.space4, Math.round(state.parent.height / 3) - Style.iconXl)) <= 1, "a third down");
    verify(Math.abs(state.x + state.width / 2 - state.parent.width / 2) <= 1, "centred");
    mouseClick(byText(home, "Learn"));
    compare(spy.count, 1);
    home.tabIndex = 1;
    tryVerify(() => byText(home, "Soon here"), 1000, "the tab's description shows");
    compare(byText(home, "Learn"), null);
    home.tabIndex = 0;
    home.ids = ["w0"];
    tryVerify(() => !byText(home, "Nothing yet") && !byText(home, "Add one"));
  }

  function test_rect_and_focus_of_an_id_scrolled_out_of_view() {
    const home = createTemporaryObject(homeComp, root, {
      "width": 300,
      "height": 600,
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

  function test_tiles_are_square_and_their_rings_whole_at_two_widths() {
    for (const width of [900, 2200]) {
      const home = createTemporaryObject(homeComp, root, {
        "width": width,
        "height": 600,
        "entryAt": id => ({
              "id": id,
              "title": id === "w1" ? "A very long widget name that cannot fit in one line of the tile at all" : "Title " + id,
              "description": "Bar and module · used on 99",
              "marked": false,
              "dimmed": false
            })
      });
      waitForRendering(home);
      const built = tiles(home);
      verify(built.length > 1);
      for (const tile of built) {
        compare(tile.height, tile.width, "square");
        verify(tile.width >= home.minTileWidth - Style.cardGap, "no narrower than the minimum less a gap");
        compare(tile.width, home.tileWidth);
        const caption = harness.findAll(tile, it => it.text === "Bar and module · used on 99" && it.truncated !== undefined && it.visible)[0];
        compare(caption.truncated, false, "the meta line fits whole at " + width);
      }
      const long = built.find(tile => tile.title.startsWith("A very long"));
      const label = harness.findAll(long, it => it.text === long.title && it.truncated !== undefined && it.visible)[0];
      compare(label.truncated, true, "a long title elides");
      const at = label.mapToItem(long, 0, 0);
      verify(at.x >= 0 && at.x + label.width <= long.width, "its label stays inside the tile");
      const spotOf = id => {
        const tile = built.find(it => it.modelData === id);
        const spot = tile.mapToItem(home, 0, 0);
        return [spot.x, spot.y, tile.width, tile.height];
      };
      const first = spotOf("w0");
      const second = spotOf("w1");
      compare(second[0] - (first[0] + first[2]), Style.cardGap, "the gap between tiles");
      const below = spotOf("w" + home.columns);
      compare(below[1] - (first[1] + first[3]), Style.cardGap, "the gap between rows");
      home.focusEntry("w0");
      const list = harness.findAll(home, it => it.positionViewAtIndex !== undefined)[0];
      const tile = home.rectOf("w0");
      const corner = home.mapToItem(list, tile[0] - Style.focusWidth, tile[1] - Style.focusWidth);
      verify(corner.x >= 0 && corner.y >= 0, "the ring's top left is inside the list");
      verify(corner.x + tile[2] + 2 * Style.focusWidth <= list.width && corner.y + tile[3] + 2 * Style.focusWidth <= list.height, "its bottom right too");
    }
  }

  function test_the_toolbar_is_one_line_over_the_chips_row() {
    const home = createTemporaryObject(homeComp, root, {
      "width": 1100,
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
    waitForRendering(home);
    const tabs = harness.findAll(home, it => it.tabs !== undefined && it.currentIndex !== undefined)[0];
    const search = harness.findAll(home, it => it.placeholderText === "Find")[0];
    const add = harness.findAll(home, it => it.text === "New" && it.kind === "primary")[0];
    const help = harness.findAll(home, it => it.tooltipText === "Help")[0];
    const chip = harness.findAll(home, it => it.text === "Bar" && it.toggled !== undefined)[0];
    const count = harness.findAll(home, it => it.text === "20" && it.visible)[0];
    verify(Math.abs(centreY(tabs, home) - centreY(search, home)) <= 1, "tabs and search share a line");
    compare(search.width, Widget.textPx(240));
    const addAt = add.mapToItem(home, 0, 0);
    const helpAt = help.mapToItem(home, 0, 0);
    verify(Math.abs(addAt.x + add.width + Widget.spacing - helpAt.x) <= 1, "help follows add");
    verify(Math.abs(helpAt.x + help.width - home.width) <= 1, "help is the line's last");
    verify(chip.mapToItem(home, 0, 0).y > search.mapToItem(home, 0, 0).y + search.height, "the chips are under the line");
    const countAt = count.mapToItem(home, 0, 0);
    verify(Math.abs(countAt.x + count.width - home.width) <= 1, "the count ends the chips row");
    verify(Math.abs(centreY(count, home) - centreY(chip, home)) <= 2, "on the chips' line");
    // The tag of the coming-soon tab
    verify(byText(home, "Soon"), "the coming-soon tab is tagged");
    compare(byText(home, "Mine") !== null, true);
  }

  function test_the_toolbar_emits() {
    const home = createTemporaryObject(homeComp, root, {
      "width": 1100
    });
    waitForRendering(home);
    const chip = harness.findAll(home, it => it.text === "Unused" && it.toggled !== undefined)[0];
    const at = chip.mapToItem(home, chip.width / 2, chip.height / 2);
    mouseClick(home, at.x, at.y);
    compare(home.events, [["filter", "use", "unused"]]);
    const combo = harness.findAll(home, it => it.options !== undefined && it.picked !== undefined)[0];
    compare(combo.input.text, "Recently edited", "the combo shows sortBy's label");
    combo.pick("name");
    compare(home.events[1], ["sort", "name"]);
    const add = harness.findAll(home, it => it.text === "New" && it.kind === "primary")[0];
    add.clicked();
    compare(home.events[2], ["add"]);
    const addAt = add.mapToItem(home, 0, 0);
    compare(home.addRect.x, addAt.x);
    compare(home.addRect.y, addAt.y);
    compare(home.addRect.width, add.width);
    compare(home.addRect.height, add.height);
    harness.findAll(home, it => it.tooltipText === "Help")[0].clicked();
    compare(home.events[3], ["help"]);
  }

  function test_the_add_rect_follows_the_width() {
    const home = createTemporaryObject(homeComp, root, {
      "width": 1100
    });
    waitForRendering(home);
    const before = home.addRect.x;
    home.width = 1500;
    tryVerify(() => home.addRect.x > before, 1000, "the button moves right with the line");
    home.addText = "";
    tryCompare(home.addRect, "width", 0);
  }

  function test_preview_is_made_once_per_tile_in_a_box_that_fills_the_square() {
    const home = createTemporaryObject(homeComp, root, {
      "width": 900,
      "height": 600,
      "preview": probeComp
    });
    waitForRendering(home);
    const built = tiles(home);
    tryVerify(() => harness.findAll(home, it => it.objectName.startsWith("probe:")).length === built.length, 2000, "one per tile");
    const probes = harness.findAll(home, it => it.objectName.startsWith("probe:")).map(it => it.objectName).sort();
    compare(probes, built.map(tile => "probe:" + tile.modelData).sort());
    for (const tile of built) {
      const slot = harness.findAll(tile, it => it.label === "preview tile")[0];
      compare(slot.height, home.tileWidth - 2 * tile.inset - Widget.height - tile.captionRoom);
      compare(tile.inset, Style.space3);
    }
  }

  Component {
    id: probeComp

    Item {
      required property string entryId

      objectName: "probe:" + entryId
    }
  }

  Component {
    id: hoverPreviewComp

    Item {
      required property string entryId

      enabled: false

      MouseArea {
        objectName: "previewArea"
        anchors.fill: parent
        hoverEnabled: true
      }
    }
  }

  function test_hover_over_a_preview_keeps_the_tile_hovered() {
    const home = createTemporaryObject(homeComp, root, {
      "width": 900,
      "height": 600,
      "preview": hoverPreviewComp
    });
    waitForRendering(home);
    const tile = tiles(home)[0];
    tryVerify(() => harness.findAll(tile, it => it.objectName === "previewArea").length === 1, 2000);
    const area = harness.findAll(tile, it => it.objectName === "previewArea")[0];
    const layer = harness.findAll(tile, it => it.dragged !== undefined && it.hovered !== undefined && it.visible)[0];
    const spot = area.mapToItem(home, area.width / 2, area.height / 2);
    mouseMove(home, spot.x, spot.y);
    tryVerify(() => layer.hovered, 1000, "tile hovered over its preview");
    compare(area.containsMouse, false);
    mouseClick(home, spot.x, spot.y);
    compare(home.opened.length, 1);
    compare(home.opened[0][0], tile.modelData);
  }

  function test_tiles_frame_their_previews() {
    const home = createTemporaryObject(homeComp, root, {
      "width": 900,
      "height": 600,
      "preview": probeComp
    });
    waitForRendering(home);
    const built = tiles(home);
    verify(built.length > 0);
    for (const tile of built) {
      compare(tile.previewTone, "page");
      const frame = harness.findAll(tile, it => it.objectName === "previewFrame")[0];
      verify(frame.visible);
      compare(frame.height, home.tileWidth - 2 * tile.inset - Widget.height - tile.captionRoom);
    }
  }

  // An entry leaving the data before `ids` drops it: its tile keeps what it showed
  function test_an_entry_being_removed_keeps_its_tile() {
    failOnWarning(/Unable to assign|TypeError: Cannot read property '[a-z]+' of null/);
    const home = createTemporaryObject(homeComp, root, {
      "ids": ["w0", "w1"],
      "total": 2,
      "entryAt": id => root.gone.includes(id) ? null : ({
            "id": id,
            "title": "Title " + id,
            "description": "Text",
            "marked": false,
            "dimmed": false
          })
    });
    waitForRendering(home);
    compare(tiles(home).length, 2);
    compare(tiles(home)[1].title, "Title w1");
    root.gone = ["w1"];
    compare(tiles(home)[1].title, "Title w1", "kept until ids drops it");
    home.ids = ["w0"];
    tryCompare(home, "count", 1);
    tryVerify(() => tiles(home).length === 1);
  }

  // Save and Discard end the first line while the page has unsaved changes
  function test_unsaved_changes_show_save_and_discard() {
    const home = createTemporaryObject(homeComp, root, {
      "width": 1100,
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
    waitForRendering(home);
    saveSpy.target = home;
    resetSpy.target = home;
    saveSpy.clear();
    resetSpy.clear();
    const help = harness.findAll(home, it => it.tooltipText === "Help")[0];
    const search = harness.findAll(home, it => it.placeholderText === "Find")[0];
    const rightOf = item => item.mapToItem(home, 0, 0).x + item.width;
    compare(byText(home, "Save"), null, "no Save while clean");
    compare(byText(home, "Discard"), null, "no Discard while clean");
    verify(Math.abs(rightOf(help) - home.width) <= 1, "help is last while clean");
    home.dirty = true;
    tryVerify(() => byText(home, "Save") && byText(home, "Discard"), 1000, "both show while dirty");
    const save = harness.findAll(home, it => it.text === "Save" && it.kind === "primary" && it.visible)[0];
    const discard = byText(home, "Discard");
    verify(save, "Save is a primary button");
    waitForRendering(home);
    verify(Math.abs(centreY(save, home) - centreY(search, home)) <= 1, "Save on the first line");
    verify(Math.abs(centreY(discard, home) - centreY(search, home)) <= 1, "Discard on the first line");
    verify(Math.abs(rightOf(discard) - home.width) <= 1, "Discard is the line's last");
    verify(rightOf(help) <= save.mapToItem(home, 0, 0).x, "help is left of Save");
    mouseClick(save);
    compare(saveSpy.count, 1);
    compare(resetSpy.count, 0);
    mouseClick(discard);
    compare(resetSpy.count, 1);
    home.tabIndex = 1;
    tryVerify(() => !harness.findAll(home, it => it.placeholderText === "Find" && it.visible)[0], 1000, "no search on a coming-soon tab");
    verify(byText(home, "Save"), "Save still shows");
    home.dirty = false;
    home.tabIndex = 0;
    tryVerify(() => !byText(home, "Save") && !byText(home, "Discard"), 1000, "hidden once clean");
    tryVerify(() => Math.abs(rightOf(help) - home.width) <= 1, 1000, "help is last again");
  }

  // On a coming-soon tab the hidden search and tail take no first-line room:
  // Save and Discard stay beside the tabs
  function test_save_stays_on_the_first_line_of_a_coming_soon_tab() {
    const home = createTemporaryObject(homeComp, root, {
      "tabModel": ["Mine", "Community"],
      "tabIndex": 1,
      "dirty": true,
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
    waitForRendering(home);
    const save = harness.findAll(home, it => it.text === "Save" && it.kind === "primary" && it.visible)[0];
    const discard = byText(home, "Discard");
    const mine = byText(home, "Mine");
    verify(save && discard && mine, "Save, Discard and the tabs show");
    verify(Math.abs(centreY(save, home) - centreY(mine, home)) <= 1, `Save at ${centreY(save, home)}, the tabs at ${centreY(mine, home)}`);
    verify(Math.abs(centreY(discard, home) - centreY(mine, home)) <= 1, "Discard on the first line");
    verify(Math.abs(discard.mapToItem(home, 0, 0).x + discard.width - home.width) <= 1, "Discard is the line's last");
  }

  function sectionRows(home) {
    return harness.findAll(home, it => it.collapsible === true && it.toggled !== undefined);
  }

  function sectionedHome(extra) {
    root.entryKeys = {
      "a1": {
        "section": "a"
      },
      "a2": {
        "section": "a"
      },
      "b1": {
        "section": "b"
      },
      "b2": {
        "section": "b"
      }
    };
    return createTemporaryObject(homeComp, root, Object.assign({
      "height": 600,
      "ids": ["a1", "a2", "b1", "b2"],
      "sections": [
        {
          "id": "a",
          "title": "Alpha",
          "open": true,
          "reorderable": true
        },
        {
          "id": "b",
          "title": "Beta",
          "open": true,
          "reorderable": true
        }
      ]
    }, extra ?? {}));
  }

  function test_sections_put_a_row_before_their_tiles_in_order() {
    const home = sectionedHome();
    waitForRendering(home);
    tryCompare(sectionRows(home), "length", 2);
    const rows = sectionRows(home);
    compare(rows[0].title, "Alpha");
    compare(rows[0].count, 2);
    compare(rows[1].title, "Beta");
    const a1 = home.rectOf("a1");
    const b1 = home.rectOf("b1");
    verify(rows[0].mapToItem(home, 0, 0).y < a1[1], "Alpha's row above its tiles");
    verify(a1[1] < rows[1].mapToItem(home, 0, 0).y, "Beta's row under Alpha's tiles");
    verify(rows[1].mapToItem(home, 0, 0).y < b1[1], "Beta's row above its tiles");
  }

  function test_a_closed_section_keeps_its_row_and_no_tiles() {
    const home = sectionedHome();
    const toggles = [];
    home.sectionToggled.connect((id, open) => toggles.push([id, open]));
    home.sections = home.sections.map(section => Object.assign({}, section, {
        "open": section.id !== "b"
      }));
    waitForRendering(home);
    tryCompare(sectionRows(home), "length", 2);
    compare(tiles(home).length, 2);
    compare(home.rectOf("b1"), []);
    verify(home.rectOf("a1").length === 4);
    const row = sectionRows(home)[1];
    const at = row.mapToItem(home, row.width / 2, row.height / 2);
    mouseClick(home, at.x, at.y);
    compare(toggles, [["b", true]]);
    compare(sectionRows(home)[1].open, false, "the page keeps the state");
  }

  function test_unfolding_a_section_lands_its_rows_under_its_header() {
    const home = sectionedHome();
    waitForRendering(home);
    tryCompare(sectionRows(home), "length", 2);
    const list = harness.findAll(home, it => it.displaced !== undefined && it.contentItem !== undefined)[0];
    const fold = open => {
      home.sections = home.sections.map(section => Object.assign({}, section, {
          "open": section.id === "a" ? open : section.open
        }));
    };
    fold(false);
    wait(Appearance.animNormal + Appearance.animFast);
    fold(true);
    wait(Appearance.animNormal + Appearance.animFast);
    compare(list.count, 4, "Alpha, its tiles, Beta, its tiles");
    for (let i = 1; i < list.count; i++) {
      const above = list.itemAtIndex(i - 1);
      const row = list.itemAtIndex(i);
      verify(row.y >= above.y + above.height + list.spacing - 0.5, "row " + i + " at " + row.y + ", under row " + (i - 1) + " ending at " + (above.y + above.height));
    }
  }

  function test_a_drop_keeps_the_rows_it_changes() {
    const home = reorderHome(["p1", "p2", "p3", "p4", "p5"], 3);
    waitForRendering(home);
    const list = harness.findAll(home, it => it.displaced !== undefined && it.contentItem !== undefined)[0];
    wait(50);
    const first = list.itemAtIndex(1);
    home.ids = ["p4", "p1", "p2", "p3", "p5"];
    let minOpacity = 1;
    for (let n = 0; n < 30; n++) {
      for (const child of list.contentItem.children)
        if (child.modelData !== undefined)
          minOpacity = Math.min(minOpacity, child.opacity);
      wait(15);
    }
    wait(Appearance.animNormal);
    compare(list.itemAtIndex(1), first);
    compare(minOpacity, 1, "no row faded");
    compare(list.itemAtIndex(1).modelData.ids, ["p4", "p1", "p2", "p3", "p5"]);
  }

  function test_a_count_change_keeps_the_section_row() {
    const home = sectionedHome();
    waitForRendering(home);
    tryCompare(sectionRows(home), "length", 2);
    const held = sectionRows(home)[0];
    home.ids = ["a1", "b1", "b2"];
    wait(Appearance.animNormal + 50);
    compare(sectionRows(home)[0], held);
    compare(held.count, 1);
  }

  function test_folding_a_section_keeps_the_tiles_below() {
    const home = sectionedHome();
    waitForRendering(home);
    tryCompare(sectionRows(home), "length", 2);
    const b1 = tiles(home).find(t => t.modelData === "b1");
    const betaRow = sectionRows(home)[1];
    verify(b1, "b1's tile is built");
    home.sections = home.sections.map(section => Object.assign({}, section, {
        "open": section.id !== "a"
      }));
    tryVerify(() => tiles(home).length === 2);
    verify(tiles(home).find(t => t.modelData === "b1") === b1, "b1's tile is the same object");
    verify(sectionRows(home)[1] === betaRow, "Beta's row is the same object");
  }

  function test_a_search_keeps_the_tiles_it_still_shows() {
    const home = sectionedHome();
    waitForRendering(home);
    tryCompare(tiles(home), "length", 4);
    const b1 = tiles(home).find(t => t.modelData === "b1");
    const b2 = tiles(home).find(t => t.modelData === "b2");
    home.ids = ["b1", "b2"];
    tryVerify(() => tiles(home).length === 2);
    verify(tiles(home).find(t => t.modelData === "b1") === b1, "b1's tile is the same object");
    verify(tiles(home).find(t => t.modelData === "b2") === b2, "b2's tile is the same object");
  }

  function test_an_empty_section_has_no_row() {
    const home = sectionedHome({
      "ids": ["a1", "a2"]
    });
    waitForRendering(home);
    tryCompare(sectionRows(home), "length", 1);
    compare(sectionRows(home)[0].title, "Alpha");
  }

  function test_an_empty_section_keeps_its_row_while_nothing_is_narrowed() {
    const home = sectionedHome({
      "ids": ["a1", "a2"],
      "total": 2
    });
    waitForRendering(home);
    tryCompare(sectionRows(home), "length", 2);
    compare(sectionRows(home)[1].title, "Beta");
    compare(sectionRows(home)[1].count, 0);
    home.total = 4;
    tryVerify(() => sectionRows(home).length === 1);
  }

  function test_an_empty_section_says_so_under_its_title() {
    const home = sectionedHome({
      "ids": ["a1", "a2"],
      "total": 2
    });
    home.sections = home.sections.map(section => section.id !== "b" ? section : Object.assign({}, section, {
        "emptyText": "None yet"
      }));
    waitForRendering(home);
    tryVerify(() => harness.findAll(home, it => it.text === "None yet" && it.visible).length === 1);
    home.ids = ["a1", "a2", "b1"];
    tryVerify(() => harness.findAll(home, it => it.text === "None yet" && it.visible).length === 0);
  }

  function test_an_entry_tag_shows_on_its_tile() {
    const home = sectionedHome({
      "ids": ["a1", "a2"]
    });
    root.entryKeys = Object.assign({}, root.entryKeys, {
      "a1": {
        "section": "a",
        "tag": "T"
      }
    });
    waitForRendering(home);
    tryVerify(() => tiles(home).length === 2);
    const tagged = tiles(home).find(t => t.modelData === "a1");
    compare(tagged.tag, "T");
    verify(!tagged.card, "a tag makes no card");
    compare(tiles(home).find(t => t.modelData === "a2").tag, "");
  }

  function test_a_card_section_draws_short_card_tiles() {
    const home = sectionedHome({
      "ids": ["a1", "b1"]
    });
    root.entryKeys = Object.assign({}, root.entryKeys, {
      "b1": {
        "section": "b",
        "icon": "build",
        "origin": "builtin",
        "hidden": true
      }
    });
    home.sections = home.sections.map(section => section.id !== "b" ? section : Object.assign({}, section, {
        "look": "card"
      }));
    waitForRendering(home);
    tryVerify(() => tiles(home).length === 2);
    const square = tiles(home).find(t => t.modelData === "a1");
    const card = tiles(home).find(t => t.modelData === "b1");
    verify(!square.card, "a preview section's tile is no card");
    compare(square.height, home.tileWidth);
    verify(card.card, "a card section's tile is a card");
    compare(card.icon, "build");
    compare(card.description, "Built-in \u00b7 Text \u00b7 Hidden");
    compare(card.caption, "");
    compare(card.previewHeight, 0);
    compare(card.preview, null);
    compare(card.height, card.implicitHeight);
    verify(card.height < home.tileWidth, "shorter than a square");
  }

  function actionHome(items) {
    const home = sectionedHome();
    home.triggers = [];
    home.toggles = [];
    home.sectionTriggered.connect((id, item) => home.triggers.push([id, item]));
    home.sectionToggled.connect((id, open) => home.toggles.push([id, open]));
    home.sections = home.sections.map(section => section.id !== "b" ? section : Object.assign({}, section, {
        "actions": [Object.assign({
            "id": "add",
            "icon": "add",
            "tooltip": "Add"
          }, items ?? {})]
      }));
    waitForRendering(home);
    return home;
  }

  function actionButton(home) {
    tryVerify(() => harness.findAll(home, it => it.tooltipText === "Add" && it.visible).length === 1);
    return harness.findAll(home, it => it.tooltipText === "Add" && it.visible)[0];
  }

  function test_a_section_action_emits_section_triggered_without_folding() {
    const home = actionHome();
    const button = actionButton(home);
    const at = button.mapToItem(home, button.width / 2, button.height / 2);
    mouseClick(home, at.x, at.y);
    compare(home.triggers, [["b", "add"]]);
    compare(home.toggles, []);
  }

  function test_a_section_action_with_items_opens_the_menu() {
    const home = actionHome({
      "menuItems": [
        {
          "id": "edge",
          "text": "Edge"
        }
      ]
    });
    const button = actionButton(home);
    const at = button.mapToItem(home, button.width / 2, button.height / 2);
    mouseClick(home, at.x, at.y);
    const menu = home.data.find(it => it.objectName === "tileMenu");
    tryVerify(() => menu.visible);
    compare(menu.items.map(it => it.id), ["edge"]);
    menu.triggered("edge");
    compare(home.triggers, [["b", "edge"]]);
    compare(home.toggles, []);
    compare(home.picked, []);
  }

  function test_no_sections_keeps_the_tile_rows_only() {
    const home = createTemporaryObject(homeComp, root);
    waitForRendering(home);
    compare(sectionRows(home).length, 0);
    compare(tiles(home).length > 0, true);
    verify(home.rectOf("w1").length === 4);
  }

  function captionOf(entry) {
    root.entryKeys = {
      "w0": entry
    };
    const home = createTemporaryObject(homeComp, root, {
      "ids": ["w0"]
    });
    waitForRendering(home);
    const tile = tiles(home)[0];
    return [tile.caption, tile.dimmed];
  }

  function test_caption_joins_origin_description_and_hidden() {
    compare(captionOf({
      "origin": "builtin",
      "description": "x"
    }), ["Built-in · x", false]);
    compare(captionOf({
      "hidden": true,
      "description": "x"
    }), ["x · Hidden", true]);
    compare(captionOf({
      "origin": "builtin",
      "hidden": true,
      "description": "x"
    }), ["Built-in · x · Hidden", true]);
    compare(captionOf({
      "description": "x"
    }), ["x", false]);
    compare(captionOf({
      "origin": "builtin",
      "hidden": true,
      "description": ""
    }), ["Built-in · Hidden", true]);
    compare(captionOf({
      "description": ""
    }), ["", false]);
  }

  function test_an_entry_menu_replaces_the_homes_and_an_empty_one_takes_no_click() {
    root.entryKeys = {
      "w0": {
        "menuItems": [
          {
            "id": "own",
            "label": "Own"
          }
        ]
      },
      "w1": {
        "menuItems": []
      }
    };
    const home = createTemporaryObject(homeComp, root);
    waitForRendering(home);
    const byId = id => tiles(home).find(tile => tile.modelData === id);
    compare(byId("w0").menus, true);
    compare(byId("w1").menus, false);
    compare(byId("w2").menus, true);
    const rect = home.rectOf("w0");
    mouseClick(home, rect[0] + rect[2] / 2, rect[1] + rect[3] / 2, Qt.RightButton);
    const menu = home.data.find(it => it.objectName === "tileMenu");
    tryVerify(() => menu.visible);
    compare(menu.items.map(item => item.id), ["own"]);
    menu.triggered("own");
    compare(home.picked, [["w0", "own"]]);
  }

  // Press on `from`'s tile, move to (x, y) in the home in steps, release
  function dragTile(home, from, x, y) {
    const rect = home.rectOf(from);
    const sx = rect[0] + rect[2] / 2;
    const sy = rect[1] + rect[3] / 2;
    mousePress(home, sx, sy);
    for (let step = 1; step <= 6; step++)
      mouseMove(home, sx + (x - sx) * step / 6, sy + (y - sy) * step / 6, 0, Qt.LeftButton);
    mouseRelease(home, x, y);
  }

  // `ids` in one reorderable section, `columns` per row at the home's width
  function reorderHome(ids, columns, extra) {
    const entries = {};
    for (const id of ids)
      entries[id] = {
        "section": "a"
      };
    root.entryKeys = entries;
    return createTemporaryObject(homeComp, root, Object.assign({
      "width": 700,
      "height": 600,
      "reorderable": true,
      "ids": ids,
      "minTileWidth": 696 / (columns + 0.5),
      "sections": [
        {
          "id": "a",
          "title": "A",
          "open": true,
          "reorderable": true
        }
      ]
    }, extra ?? {}));
  }

  function test_a_tile_dragged_past_the_last_in_its_row_moves_to_the_end() {
    const home = reorderHome(["p1", "p2", "p3"], 3);
    waitForRendering(home);
    compare(home.columns, 3);
    const last = home.rectOf("p3");
    dragTile(home, "p1", last[0] + last[2] * 0.75, last[1] + last[3] / 2);
    compare(home.moves, [["p1", 3]]);
  }

  function test_a_tile_dragged_before_a_tile_on_another_row_takes_its_place() {
    const home = reorderHome(["p1", "p2", "p3"], 2);
    waitForRendering(home);
    compare(home.columns, 2);
    const third = home.rectOf("p3");
    dragTile(home, "p1", third[0] + third[2] * 0.25, third[1] + third[3] / 2);
    compare(home.moves, [["p1", 2]]);
  }

  function test_a_drop_on_another_sections_row_does_nothing() {
    const home = sectionedHome({
      "reorderable": true
    });
    waitForRendering(home);
    const other = home.rectOf("b1");
    dragTile(home, "a1", other[0] + other[2] / 2, other[1] + other[3] / 2);
    compare(home.moves, []);
    const row = sectionRows(home)[1];
    const at = row.mapToItem(home, row.width / 2, row.height / 2);
    dragTile(home, "a1", at.x, at.y);
    compare(home.moves, [], "a section header takes no drop");
  }

  function test_while_reorderable_a_click_opens_and_a_right_click_opens_the_menu() {
    const home = reorderHome(["p1", "p2", "p3"], 3);
    waitForRendering(home);
    const rect = home.rectOf("p2");
    mouseClick(home, rect[0] + rect[2] / 2, rect[1] + rect[3] / 2);
    compare(home.opened.length, 1);
    compare(home.opened[0][0], "p2");
    mouseClick(home, rect[0] + rect[2] / 2, rect[1] + rect[3] / 2, Qt.RightButton);
    const menu = home.data.find(it => it.objectName === "tileMenu");
    tryVerify(() => menu.visible);
    compare(menu.entryId, "p2");
    compare(home.moves, []);
  }

  function test_a_pressed_reorderable_tile_shows_pressed() {
    for (const extra of [
      {},
      {
        "reorderable": false
      }
    ]) {
      const home = reorderHome(["p1", "p2", "p3"], 3, extra);
      waitForRendering(home);
      const tile = tiles(home).find(it => it.title === "Title p2");
      const rect = home.rectOf("p2");
      const x = rect[0] + rect[2] / 2;
      const y = rect[1] + rect[3] / 2;
      mousePress(home, x, y);
      compare(harness.stateLayerOf(tile).pressed, true);
      mouseRelease(home, x, y);
      compare(harness.stateLayerOf(tile).pressed, false);
      compare(home.opened.map(o => o[0]), ["p2"]);
      home.destroy();
    }
  }

  function test_without_reorderable_nothing_drags_and_a_click_opens() {
    for (const off of [
      {
        "reorderable": false
      },
      {
        "sections": [
          {
            "id": "a",
            "title": "A",
            "open": true,
            "reorderable": false
          }
        ]
      }
    ]) {
      const home = reorderHome(["p1", "p2", "p3"], 3, off);
      waitForRendering(home);
      const last = home.rectOf("p3");
      dragTile(home, "p1", last[0] + last[2] * 0.75, last[1] + last[3] / 2);
      compare(home.moves, []);
      const rect = home.rectOf("p2");
      mouseClick(home, rect[0] + rect[2] / 2, rect[1] + rect[3] / 2);
      compare(home.opened.map(o => o[0]), ["p2"]);
      home.destroy();
    }
  }

  function test_a_drop_on_a_block_part_scrolled_out_of_view_does_nothing() {
    const home = reorderHome(["p1", "p2", "p3", "p4", "p5", "p6", "p7", "p8"], 2, {
      "width": 400,
      "minTileWidth": 180
    });
    waitForRendering(home);
    compare(home.columns, 2);
    const list = harness.findAll(home, it => it.contentY !== undefined && it.model !== undefined && it.cacheBuffer !== undefined)[0];
    const first = home.rectOf("p1");
    const rowStep = home.rectOf("p3")[1] - first[1];
    home.height += 2 * rowStep - list.height;
    waitForRendering(home);
    list.contentY = rowStep;
    waitForRendering(home);
    const top = list.mapToItem(home, 0, 0).y;
    dragTile(home, "p5", first[0] + first[2] / 2, top - 20);
    compare(home.moves, [], "the block's part above the list takes no drop");
    const scrolled = list.contentY;
    const third = home.rectOf("p3");
    compare(list.contentY, scrolled, "a tile in view keeps the scroll");
    dragTile(home, "p5", third[0] + third[2] / 4, third[1] + third[3] / 2);
    compare(home.moves, [["p5", 2]], "its part in view does");
  }

  function eyeOf(home, id) {
    return harness.findAll(tiles(home).find(t => t.modelData === id), it => it.iconText === "visibility" || it.iconText === "visibility_off")[0];
  }

  function gripOf(home, id) {
    return harness.findAll(tiles(home).find(t => t.modelData === id), it => it.text === "drag_indicator")[0];
  }

  function overTile(home, id) {
    const rect = home.rectOf(id);
    mouseMove(home, rect[0] + rect[2] / 2, rect[1] + rect[3] / 2);
  }

  function test_a_hideable_tile_shows_its_eye_under_the_pointer() {
    const home = sectionedHome({
      "hideTooltip": "Hide",
      "showTooltip": "Show"
    });
    home.sections = home.sections.map(section => section.id !== "a" ? section : Object.assign({}, section, {
        "hideable": true
      }));
    const hides = [];
    home.hiddenToggled.connect((id, hidden) => hides.push([id, hidden]));
    waitForRendering(home);
    tryVerify(() => tiles(home).length === 4);
    verify(!eyeOf(home, "a1").visible, "no eye before the pointer");
    overTile(home, "a1");
    tryVerify(() => eyeOf(home, "a1").visible);
    compare(eyeOf(home, "a1").iconText, "visibility");
    compare(eyeOf(home, "a1").tooltipText, "Hide");
    const at = eyeOf(home, "a1").mapToItem(home, eyeOf(home, "a1").width / 2, eyeOf(home, "a1").height / 2);
    mouseClick(home, at.x, at.y);
    compare(hides, [["a1", true]]);
    compare(home.opened, []);
    compare(home.moves, []);
    root.entryKeys = Object.assign({}, root.entryKeys, {
      "a1": {
        "section": "a",
        "hidden": true
      }
    });
    tryCompare(eyeOf(home, "a1"), "iconText", "visibility_off");
    compare(eyeOf(home, "a1").tooltipText, "Show");
    const again = eyeOf(home, "a1").mapToItem(home, eyeOf(home, "a1").width / 2, eyeOf(home, "a1").height / 2);
    mouseClick(home, again.x, again.y);
    compare(hides, [["a1", true], ["a1", false]]);
    overTile(home, "b1");
    tryVerify(() => !eyeOf(home, "a1").visible);
    verify(!eyeOf(home, "b1").visible, "a tile of a section that is not hideable has no eye");
  }

  function test_a_card_tile_that_drags_shows_its_grip_under_the_pointer() {
    const home = sectionedHome();
    home.reorderable = true;
    home.sections = home.sections.map(section => section.id !== "a" ? section : Object.assign({}, section, {
        "look": "card"
      }));
    waitForRendering(home);
    tryVerify(() => tiles(home).length === 4);
    verify(!gripOf(home, "a1").visible, "no grip before the pointer");
    overTile(home, "a1");
    tryVerify(() => gripOf(home, "a1").visible);
    verify(!gripOf(home, "b1").visible, "a preview section's tile has none");
    overTile(home, "b1");
    tryVerify(() => !gripOf(home, "a1").visible);
    verify(!gripOf(home, "b1").visible, "a preview tile under the pointer shows none");
    const rect = home.rectOf("a2");
    dragTile(home, "a1", rect[0] + rect[2] * 0.75, rect[1] + rect[3] / 2);
    compare(home.moves, [["a1", 2]]);
    home.reorderable = false;
    overTile(home, "a2");
    wait(50);
    verify(!gripOf(home, "a2").visible, "a section that cannot drag shows none");
  }

  function jumpButton(home, text) {
    return harness.findAll(home, it => it.kind === "outlined" && it.text === text && it.visible)[0] ?? null;
  }

  function test_a_jump_unfolds_and_scrolls_to_its_section() {
    const ids = Array.from({
      "length": 12
    }, (_, i) => "a" + i).concat(Array.from({
      "length": 6
    }, (_, i) => "b" + i), Array.from({
      "length": 6
    }, (_, i) => "c" + i));
    const keys = {};
    for (const id of ids)
      keys[id] = {
        "section": id[0]
      };
    root.entryKeys = keys;
    const home = createTemporaryObject(homeComp, root, {
      "height": 300,
      "ids": ids,
      "total": ids.length,
      "sections": [
        {
          "id": "a",
          "title": "Alpha",
          "open": true
        },
        {
          "id": "b",
          "title": "Beta",
          "open": false
        },
        {
          "id": "c",
          "title": "Gamma",
          "open": true
        }
      ]
    });
    const toggles = [];
    home.sectionToggled.connect((id, open) => toggles.push([id, open]));
    waitForRendering(home);
    const list = harness.findAll(home, it => it.contentY !== undefined && it.model !== undefined && it.cacheBuffer !== undefined)[0];
    const beta = jumpButton(home, "Beta");
    verify(beta, "the strip has Beta");
    const at = beta.mapToItem(home, beta.width / 2, beta.height / 2);
    mouseClick(home, at.x, at.y);
    compare(toggles, [["b", true]]);
    home.sections = home.sections.map(section => Object.assign({}, section, {
        "open": true
      }));
    tryVerify(() => sectionRows(home).length === 3);
    const betaRow = sectionRows(home).find(row => row.title === "Beta");
    // the row's own focus-ring margin sits above its header
    tryVerify(() => Math.abs(betaRow.mapToItem(list, 0, 0).y - Style.focusWidth) <= 1);
    const gamma = jumpButton(home, "Gamma");
    const gammaAt = gamma.mapToItem(home, gamma.width / 2, gamma.height / 2);
    mouseClick(home, gammaAt.x, gammaAt.y);
    compare(toggles, [["b", true]], "a jump to an open section asks for no fold");
  }

  function test_a_jump_to_a_section_a_search_emptied_does_nothing() {
    const home = sectionedHome({
      "ids": ["a1", "a2"],
      "total": 4,
      "sections": [
        {
          "id": "a",
          "title": "Alpha",
          "open": true
        },
        {
          "id": "b",
          "title": "Beta",
          "open": false
        }
      ]
    });
    const toggles = [];
    home.sectionToggled.connect((id, open) => toggles.push([id, open]));
    waitForRendering(home);
    const beta = jumpButton(home, "Beta");
    verify(beta, "the strip has Beta");
    const at = beta.mapToItem(home, beta.width / 2, beta.height / 2);
    mouseClick(home, at.x, at.y);
    compare(toggles, []);
  }

  function test_the_jump_strip_shows_with_sections_and_no_tabs() {
    const home = sectionedHome();
    waitForRendering(home);
    verify(jumpButton(home, "Alpha") && jumpButton(home, "Beta"), "sections and no tabs: shown");
    home.tabModel = ["One", "Two"];
    tryVerify(() => jumpButton(home, "Alpha") === null);
    home.tabModel = [];
    home.sections = [];
    tryVerify(() => jumpButton(home, "Alpha") === null);
  }

  function test_with_sections_the_count_shows_only_while_narrowed() {
    const home = sectionedHome({
      "total": 4
    });
    waitForRendering(home);
    tryCompare(sectionRows(home), "length", 2);
    verify(harness.findAll(home, it => it.text === "4" && it.visible).length === 0, "no count at rest");
    home.total = 8;
    tryVerify(() => harness.findAll(home, it => it.text === "4 of 8" && it.visible).length === 1);
    home.sections = [];
    home.total = 4;
    tryVerify(() => harness.findAll(home, it => it.text === "4" && it.visible).length === 1);
  }

  // The place of a tile in its home, sampled while it settles: the held tile, its first and last places, and whether one sample lay strictly between
  function slideOf(home, id, change) {
    const tile = home._tileOf(id);
    const from = tile.mapToItem(home, 0, 0);
    change();
    const seen = [];
    for (let n = 0; n < 30; n++) {
      seen.push(tile.mapToItem(home, 0, 0));
      wait(15);
    }
    wait(Appearance.animNormal);
    const to = home._tileOf(id).mapToItem(home, 0, 0);
    return {
      "tile": tile,
      "to": to,
      "between": seen.some(p => p.x !== from.x && p.x !== to.x),
      "last": seen[seen.length - 1]
    };
  }

  function test_a_reorder_in_a_row_keeps_and_slides_its_tiles() {
    const home = reorderHome(["p1", "p2", "p3"], 3);
    waitForRendering(home);
    wait(50);
    const slide = slideOf(home, "p3", () => home.ids = ["p3", "p1", "p2"]);
    compare(home._tileOf("p3"), slide.tile);
    verify(slide.between, "p3 passes between its places");
    compare(slide.last.x, slide.to.x);
  }

  function test_a_search_slides_the_tiles_after_the_one_it_takes() {
    const home = reorderHome(["p1", "p2", "p3"], 3);
    waitForRendering(home);
    wait(50);
    const slide = slideOf(home, "p3", () => home.ids = ["p1", "p3"]);
    compare(home._tileOf("p3"), slide.tile);
    verify(slide.between, "p3 passes between its places");
    compare(slide.last.x, slide.to.x);
  }

  function test_a_tile_moving_rows_keeps_its_delegate_and_slides() {
    const home = reorderHome(["p1", "p2", "p3", "p4", "p5"], 3);
    waitForRendering(home);
    wait(50);
    const slide = slideOf(home, "p3", () => home.ids = ["p4", "p1", "p2", "p3", "p5"]);
    compare(home._tileOf("p3"), slide.tile);
    verify(slide.between, "p3 passes between its places");
    compare(slide.last.x, slide.to.x);
  }

  function test_tiles_land_in_place_when_built() {
    const home = reorderHome(["p1", "p2", "p3"], 3, {
      "width": 0
    });
    home.width = 700;
    const tile = home._tileOf("p3");
    const first = tile.mapToItem(home, 0, 0).x;
    for (let n = 0; n < 20; n++) {
      wait(15);
      compare(tile.mapToItem(home, 0, 0).x, first);
    }
  }
}
