import QtQuick
import QtTest
import qs.config
import qs.components.reusable
import qs.components.views.base

// PageSheet, the in-page box: it opens while shown, asks to close once on
// Escape and once on a press outside it, is capped by its parent's size, and
// placed under its `anchorRect` when it has one (kept inside the parent), a loader that isn't wanted leaves none built.
TestCase {
  id: root

  name: "PageSheet"
  when: windowShown
  visible: true
  width: 800
  height: 600

  Harness {
    id: harness
  }

  // -- Host --

  Item {
    id: pageSide
    x: 50
    y: 40
    width: 400
    height: 300
  }

  Component {
    id: sheetComp

    PageSheet {
      parent: pageSide
      title: "Title"
      sheetWidth: 900
      sheetHeight: 200
    }
  }

  Item {
    id: wideSide
    width: 1200
    height: 700
  }

  Component {
    id: anchoredComp

    PageSheet {
      parent: wideSide
      sheetWidth: 560
      sheetHeight: 600
    }
  }

  Component {
    id: loaderComp

    Loader {
      property bool shown: false
      parent: pageSide
      active: shown
      sourceComponent: PageSheet {
        sheetWidth: 100
        sheetHeight: 100
      }
    }
  }

  // -- Cases --

  SignalSpy {
    id: closeSpy
    signalName: "closeRequested"
  }

  function makeSheet() {
    harness.configure({});
    const sheet = createTemporaryObject(sheetComp, pageSide);
    closeSpy.clear();
    closeSpy.target = sheet;
    tryVerify(() => sheet.opened);
    return sheet;
  }

  function test_escape_asks_to_close_once() {
    const sheet = makeSheet();
    keyClick(Qt.Key_Escape);
    tryVerify(() => !sheet.visible);
    compare(closeSpy.count, 1);
  }

  function test_press_outside_asks_to_close_once() {
    const sheet = makeSheet();
    mouseClick(root, 5, 5);
    tryVerify(() => !sheet.visible);
    compare(closeSpy.count, 1);
  }

  function test_shown_off_closes_without_asking() {
    const sheet = makeSheet();
    sheet.shown = false;
    tryVerify(() => !sheet.visible);
    compare(closeSpy.count, 0);
  }

  function test_capped_by_the_parent_and_centred() {
    const sheet = makeSheet();
    compare(sheet.width, pageSide.width, "width capped");
    compare(sheet.height, 200, "height as asked");
    compare(sheet.x, 0, "x");
    compare(sheet.y, (pageSide.height - 200) / 2, "y");
    sheet.close();
  }

  function test_not_built_while_not_wanted() {
    harness.configure({});
    const loader = createTemporaryObject(loaderComp, pageSide);
    compare(loader.item, null);
    loader.shown = true;
    tryVerify(() => loader.item !== null && loader.item.opened);
    loader.shown = false;
    compare(loader.item, null);
  }

  function anchored(rect, w, h) {
    harness.configure({});
    const sheet = createTemporaryObject(anchoredComp, wideSide, {
      "anchorRect": rect,
      "sheetWidth": w,
      "sheetHeight": h
    });
    tryVerify(() => sheet.opened);
    return sheet;
  }

  function test_anchored_sits_under_the_rect_right_aligned_at_the_edge() {
    const tall = anchored(Qt.rect(1000, 40, 120, 32), 560, 600);
    compare(tall.x + tall.width, 1120, "right edges");
    compare(tall.y, Math.min(72 + Widget.spacing, 700 - Widget.spacing - 600), "y kept inside");
    const short = anchored(Qt.rect(1000, 40, 120, 32), 560, 300);
    compare(short.y, 72 + Widget.spacing, "y under the rect");
  }

  function test_anchored_left_aligned_when_it_fits() {
    const sheet = anchored(Qt.rect(20, 40, 120, 32), 560, 300);
    compare(sheet.x, 20);
  }

  function test_anchored_wider_than_the_parent_is_capped_inside() {
    const sheet = anchored(Qt.rect(1000, 40, 120, 32), 1300, 300);
    compare(sheet.width, 1200 - 2 * Widget.spacing);
    compare(sheet.x, Widget.spacing);
  }
}
