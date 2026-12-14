import QtQuick
import QtTest
import qs.config
import qs.components.views.base

// ToolBar's count caption: the bare number, or "count of total" while a
// search or chips narrow the list under its `total`; a fixed `searchWidth`
// (the search at the row's right, a wrapped tail at the right beside it) and
// `countWithFilters` (the count at the filters row's end).
TestCase {
  id: root

  name: "ToolBar"
  when: windowShown
  visible: true
  width: 800
  height: 200

  Harness {
    id: harness
  }

  Component {
    id: barComp

    ToolBar {
      width: 700
    }
  }

  function initTestCase() {
    harness.configure({});
  }

  function captions(bar) {
    return harness.texts(bar, false).map(t => t.text);
  }

  function test_count_caption() {
    const bar = createTemporaryObject(barComp, root, {
      "count": 3
    });
    verify(root.captions(bar).includes("3"), "no total: the bare count");
    bar.total = 10;
    verify(root.captions(bar).includes("3 of 10"), "narrowed: count of total");
    bar.count = 10;
    verify(root.captions(bar).includes("10"), "nothing hidden: the bare count");
  }

  function test_search_width_puts_the_search_at_the_right() {
    const bar = createTemporaryObject(barComp, root, {
      "searchable": true,
      "searchPlaceholder": "Find",
      "searchWidth": 240
    });
    const tail = Qt.createQmlObject("import QtQuick; Rectangle { objectName: 'tailItem'; implicitWidth: 50; implicitHeight: 20 }", bar);
    bar.trailing.push(tail);
    waitForRendering(bar);
    const search = harness.findAll(bar, it => it.placeholderText === "Find")[0];
    compare(search.width, 240);
    const end = tail.mapToItem(bar, 0, 0).x;
    verify(Math.abs(search.mapToItem(bar, 0, 0).x + search.width + Widget.spacing - end) <= 1, "the search meets the tail");
    verify(Math.abs(end + tail.width - bar.width) <= 1, "the tail is at the row's end");
    bar.searchWidth = 0;
    tryVerify(() => search.width > 240);
  }

  function test_search_width_wraps_the_tail_to_the_right() {
    const bar = createTemporaryObject(barComp, root, {
      "searchable": true,
      "searchPlaceholder": "Find",
      "searchWidth": 240,
      "wrapAt": 2000
    });
    const tail = Qt.createQmlObject("import QtQuick; Rectangle { objectName: 'tailItem'; implicitWidth: 50; implicitHeight: 20 }", bar);
    bar.trailing.push(tail);
    waitForRendering(bar);
    const search = harness.findAll(bar, it => it.placeholderText === "Find")[0];
    verify(bar.wrapped, "wrapped");
    verify(tail.mapToItem(bar, 0, 0).y >= search.mapToItem(bar, 0, 0).y + search.height, "the tail is on the second line");
    verify(Math.abs(tail.mapToItem(bar, 0, 0).x + tail.width - bar.width) <= 1, "the tail is at the right");
    bar.searchWidth = 0;
    tryVerify(() => Math.abs(tail.mapToItem(bar, 0, 0).x) <= 1);
  }

  function test_count_with_filters_ends_the_filters_row() {
    const bar = createTemporaryObject(barComp, root, {
      "count": 3,
      "countWithFilters": true
    });
    const chip = Qt.createQmlObject("import QtQuick; Rectangle { implicitWidth: 40; implicitHeight: 20 }", bar);
    bar.filters.push(chip);
    waitForRendering(bar);
    const count = harness.findAll(bar, it => it.text === "3" && it.visible)[0];
    const countAt = count.mapToItem(bar, 0, 0);
    const chipAt = chip.mapToItem(bar, 0, 0);
    verify(Math.abs(countAt.x + count.width - bar.width) <= 1, "the count is at the filters row's right end");
    verify(Math.abs((countAt.y + count.height / 2) - (chipAt.y + chip.height / 2)) <= 2, "on the chips' line");
    verify(countAt.y >= chipAt.y - 2, "none on the first line");
    bar.countWithFilters = false;
    tryVerify(() => count.mapToItem(bar, 0, 0).y < chipAt.y);
  }

  function test_search_input_takes_the_keys_and_types_into_the_search() {
    const bar = createTemporaryObject(barComp, root, {
      "searchable": true
    });
    waitForRendering(bar);
    verify(!bar.searchInput.activeFocus);
    bar.searchInput.forceActiveFocus();
    verify(bar.searchInput.activeFocus, "the search field has the keys");
    keyClick(Qt.Key_A);
    compare(bar.searchText, "a");
  }

  function test_search_centred_data() {
    return [
      {
        "tag": "empty tail",
        "leading": 0,
        "trailing": 0
      },
      {
        "tag": "a 100 px trailing control (Save and Discard)",
        "leading": 0,
        "trailing": 100
      },
      {
        "tag": "leading wider than the tail",
        "leading": 200,
        "trailing": 50
      }
    ];
  }

  function test_search_centred(data) {
    const bar = createTemporaryObject(barComp, root, {
      "width": 800,
      "searchable": true,
      "searchPlaceholder": "Find",
      "searchWidth": 200,
      "searchCentered": true
    });
    const item = (width, name) => Qt.createQmlObject("import QtQuick; Rectangle { objectName: '" + name + "'; implicitWidth: " + width + "; implicitHeight: 20 }", bar);
    if (data.leading > 0)
      bar.leading.push(item(data.leading, "leadItem"));
    if (data.trailing > 0)
      bar.trailing.push(item(data.trailing, "tailItem"));
    waitForRendering(bar);
    const search = harness.findAll(bar, it => it.placeholderText === "Find")[0];
    const centre = () => search.mapToItem(bar, 0, 0).x + search.width / 2;
    verify(Math.abs(centre() - bar.width / 2) <= 1, "centred on the line: " + centre());
    const x = search.mapToItem(bar, 0, 0).x;
    bar.trailing.push(item(100, "moreTail"));
    waitForRendering(bar);
    compare(search.mapToItem(bar, 0, 0).x, x, "a trailing control moves it by 0");
    const tail = harness.findAll(bar, it => it.objectName === "moreTail")[0];
    verify(Math.abs(tail.mapToItem(bar, 0, 0).x + tail.width - bar.width) <= 1, "the tail still ends the row");
    bar.searchCentered = false;
    tryVerify(() => search.mapToItem(bar, 0, 0).x > x + 20, 1000, "uncentred, it goes to the tail");
  }
}
