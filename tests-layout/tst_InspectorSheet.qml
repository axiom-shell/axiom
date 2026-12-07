import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtTest
import qs.config
import qs.components.methods
import qs.components.reusable
import qs.components.views.base

// InspectorSheet, the in-page settings box: sits right of its `anchorRect` or
// flips left, kept inside the parent, its y the anchor's top clamped; as tall
// as its body up to `maxHeight`; one box that takes presses while the sheet
// outside it passes them on; Escape and close ask to close (unless
// `closable` is off, then Escape passes on), the pin asks to flip; docked it
// is the host's right column; a loader that isn't wanted leaves none built.
// Not `pinnable` (a popdown): no pin, under its anchor, a click outside closes it.
// A body that fits shows no scroll bar; one that overflows shows it.
TestCase {
  id: root

  name: "InspectorSheet"
  when: windowShown
  visible: true
  width: 800
  height: 600

  Harness {
    id: harness
  }

  // -- Host --

  Item {
    id: stage
    width: 600
    height: 400
  }

  // Wide enough for the element sheet's box (the stage is narrower)
  Item {
    id: wideStage
    width: 1000
    height: 400
  }

  Component {
    id: sheetComp

    InspectorSheet {
      id: sheet
      title: "Title"
      property real bodyHeight: 60

      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: sheet.bodyHeight
      }
    }
  }

  // The element sheet's body: two FieldGroups in a GroupColumns as wide as the box's body
  Component {
    id: columnsComp

    InspectorSheet {
      id: sheet
      title: "Title"
      maxWidth: FlowColumns.widthFor(2, Style.columnTarget, Style.columnMin, Style.cardGap) + Widget.padding * 2 + Widget.px(12)

      property alias cols: cols

      GroupColumns {
        id: cols
        Layout.fillWidth: true

        FieldGroup {
          Layout.fillWidth: true
          title: "One"
        }

        FieldGroup {
          Layout.fillWidth: true
          title: "Two"
        }
      }
    }
  }

  Component {
    id: loaderComp

    Loader {
      property bool shown: false
      anchors.fill: parent
      active: shown
      sourceComponent: InspectorSheet {}
    }
  }

  Component {
    id: hostComp

    Item {
      id: host
      property bool pinned: false
      property alias slot: inspectorSlot
      property alias canvas: canvasStandIn
      property alias sheetItem: inspectorLoader.item
      anchors.fill: parent

      RowLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle {
          id: canvasStandIn
          Layout.fillWidth: true
          Layout.fillHeight: true
        }

        Item {
          id: inspectorSlot
          visible: host.pinned
          Layout.preferredWidth: 200
          Layout.fillHeight: true
        }
      }

      Loader {
        id: inspectorLoader
        anchors.fill: parent
        sourceComponent: InspectorSheet {
          pinned: host.pinned
          dockedWidth: inspectorSlot.Layout.preferredWidth
        }
      }
    }
  }

  Component {
    id: escapeHostComp

    Item {
      property alias spy: escapeSpy
      property alias sheetItem: inner
      signal escaped
      anchors.fill: parent
      Keys.onEscapePressed: escaped()

      InspectorSheet {
        id: inner
      }

      SignalSpy {
        id: escapeSpy
        target: parent
        signalName: "escaped"
      }
    }
  }

  Component {
    id: behindComp

    Item {
      property alias area: behind
      anchors.fill: parent

      MouseArea {
        id: behind
        property int presses: 0
        anchors.fill: parent
        hoverEnabled: true
        onPressed: presses++
      }

      InspectorSheet {
        id: inner
        objectName: "inner"
        anchorRect: Qt.rect(100, 100, 40, 40)
      }
    }
  }

  SignalSpy {
    id: closeSpy
    signalName: "closeRequested"
  }

  SignalSpy {
    id: pinSpy
    signalName: "pinRequested"
  }

  function makeSheet(props) {
    harness.configure({});
    const sheet = createTemporaryObject(sheetComp, stage, props ?? {});
    closeSpy.clear();
    closeSpy.target = sheet;
    pinSpy.clear();
    pinSpy.target = sheet;
    verify(sheet);
    wait(50);
    return sheet;
  }

  function box(sheet) {
    return harness.cardOf(sheet);
  }

  function buttons(sheet) {
    return harness.findAll(sheet, it => it.iconText !== undefined && it.tooltipText !== undefined);
  }

  function buttonNamed(sheet, icon) {
    return root.buttons(sheet).filter(b => b.iconText === icon)[0];
  }

  // -- Cases --

  function test_sits_right_of_the_anchor() {
    const sheet = makeSheet({
      "anchorRect": Qt.rect(100, 50, 40, 40)
    });
    const b = root.box(sheet);
    compare(b.x, 140 + Widget.spacing, "x");
    compare(b.y, 50, "y is the anchor's top");
  }

  function test_flips_left_when_the_right_lacks_room() {
    const sheet = makeSheet({
      "anchorRect": Qt.rect(400, 50, 40, 40)
    });
    const b = root.box(sheet);
    compare(b.x, 400 - Widget.spacing - b.width);
  }

  function test_clamped_inside_the_parent() {
    const sheet = makeSheet({
      "anchorRect": Qt.rect(0, 50, 20, 40),
      "maxWidth": 580
    });
    const b = root.box(sheet);
    verify(b.x >= Widget.spacing, "left margin");
    verify(b.x + b.width <= 600 - Widget.spacing, "right margin");
  }

  function test_y_clamped_inside_the_parent() {
    const sheet = makeSheet({
      "anchorRect": Qt.rect(100, 390, 40, 40),
      "bodyHeight": 100
    });
    const b = root.box(sheet);
    compare(b.y, 400 - Widget.spacing - b.height, "pushed up");
    const top = makeSheet({
      "anchorRect": Qt.rect(100, -20, 40, 40)
    });
    compare(root.box(top).y, Widget.spacing, "pushed down");
  }

  function test_retarget_moves_it() {
    const sheet = makeSheet({
      "anchorRect": Qt.rect(100, 50, 40, 40)
    });
    sheet.anchorRect = Qt.rect(200, 120, 40, 40);
    const b = root.box(sheet);
    compare(b.x, 240 + Widget.spacing);
    compare(b.y, 120);
  }

  function test_height_follows_a_short_body_and_stops_at_max() {
    const sheet = makeSheet({
      "bodyHeight": 60
    });
    const b = root.box(sheet);
    const header = b.header[0];
    tryCompare(b, "height", Widget.padding * 2 + header.implicitHeight + Widget.spacing + b.scroll.contentHeight);
    verify(b.height < sheet.maxHeight, "short");
    sheet.bodyHeight = 2000;
    tryCompare(b, "height", sheet.maxHeight);
    verify(b.scroll.contentHeight > b.scroll.availableHeight, "scrolls");
  }

  function test_a_body_that_fits_shows_no_scroll_bar() {
    const sheet = makeSheet({
      "bodyHeight": 60
    });
    const scroll = harness.findAll(sheet, it => it.showScrollBar !== undefined)[0];
    verify(!scroll.ScrollBar.vertical.contentItem.visible, "fits: no handle");
    verify(!scroll.ScrollBar.vertical.background.visible, "fits: no track");
    sheet.bodyHeight = 2000;
    tryVerify(() => scroll.contentHeight > scroll.availableHeight);
    verify(scroll.ScrollBar.vertical.contentItem.visible, "overflows: handle");
    verify(scroll.ScrollBar.vertical.background.visible, "overflows: track");
  }

  function test_one_box_with_the_header_in_its_slot() {
    const sheet = makeSheet();
    const b = root.box(sheet);
    verify(b);
    let surfaces = 0;
    for (let p = b.parent; p && p !== sheet.parent; p = p.parent) {
      if (p.tone !== undefined)
        surfaces++;
    }
    compare(surfaces, 0, "no Surface above the card");
    verify(b.header.length > 0, "header row in its slot");
    compare(root.buttons(sheet).filter(b => b.visible).length, 2, "pin and close");
  }

  function test_press_on_the_box_does_not_reach_whats_under_it() {
    harness.configure({});
    const host = createTemporaryObject(behindComp, stage);
    const sheet = harness.findAll(host, it => it.objectName === "inner")[0];
    const b = root.box(sheet);
    const p = b.mapToItem(root, b.width - 3, 3);
    mouseClick(root, p.x, p.y);
    compare(host.area.presses, 0, "box padding");
    const out = host.mapToItem(root, 5, 5);
    mouseClick(root, out.x, out.y);
    compare(host.area.presses, 1, "outside the box");
  }

  function test_hover_on_the_box_does_not_reach_whats_under_it() {
    harness.configure({});
    const host = createTemporaryObject(behindComp, stage);
    const sheet = harness.findAll(host, it => it.objectName === "inner")[0];
    const b = root.box(sheet);
    const p = b.mapToItem(root, b.width - 3, 3);
    mouseMove(root, p.x, p.y);
    compare(host.area.containsMouse, false, "box padding");
    const out = host.mapToItem(root, 5, 5);
    mouseMove(root, out.x, out.y);
    compare(host.area.containsMouse, true, "outside the box");
  }

  function test_two_columns_fit_the_sheet_width() {
    harness.configure({});
    const sheet = createTemporaryObject(columnsComp, wideStage);
    verify(sheet);
    const b = root.box(sheet);
    tryCompare(b, "width", sheet.maxWidth);
    tryCompare(sheet.cols, "count", 2, 1000, "at maxWidth");
    sheet.maxWidth -= 1;
    tryCompare(b, "width", sheet.maxWidth);
    tryCompare(sheet.cols, "count", 1, 1000, "a pixel less");
  }

  function test_escape_and_close_ask_to_close() {
    const sheet = makeSheet();
    sheet.forceActiveFocus();
    keyClick(Qt.Key_Escape);
    compare(closeSpy.count, 1, "escape");
    const close = root.buttonNamed(sheet, "close");
    verify(close.visible);
    close.clicked();
    compare(closeSpy.count, 2, "close button");
  }

  function test_pin_asks_to_flip_and_names_its_state() {
    const sheet = makeSheet();
    const pin = root.buttonNamed(sheet, "push_pin");
    compare(pin.tooltipText, "Pin");
    compare(pin.kind, "tonal");
    pin.clicked();
    compare(pinSpy.count, 1);
    compare(pinSpy.signalArguments[0][0], true);
    sheet.pinned = true;
    compare(pin.tooltipText, "Unpin");
    compare(pin.kind, "primary");
    pin.clicked();
    compare(pinSpy.signalArguments[1][0], false);
  }

  function test_unpinnable_has_no_pin() {
    const sheet = makeSheet({
      "pinnable": false
    });
    compare(root.buttonNamed(sheet, "push_pin").visible, false, "no pin");
    compare(root.buttons(sheet).filter(b => b.visible).length, 1, "close only");
  }

  function test_unpinnable_sits_under_its_anchor() {
    const sheet = makeSheet({
      "pinnable": false,
      "anchorRect": Qt.rect(100, 50, 40, 40)
    });
    const b = root.box(sheet);
    compare(b.x, 100, "x is the anchor's left");
    compare(b.y, 50 + 40 + Widget.spacing, "y is the anchor's bottom and a gap");
  }

  function test_unpinnable_keeps_to_the_right_edge() {
    const sheet = makeSheet({
      "pinnable": false,
      "anchorRect": Qt.rect(500, 50, 40, 40)
    });
    const b = root.box(sheet);
    compare(b.x + b.width, 540, "right edges aligned");
    const edge = makeSheet({
      "pinnable": false,
      "anchorRect": Qt.rect(590, 50, 40, 40)
    });
    const e = root.box(edge);
    compare(e.x + e.width, 600 - Widget.spacing, "kept inside");
  }

  function test_click_outside_an_unpinnable_closes_it() {
    harness.configure({});
    const host = createTemporaryObject(behindComp, stage);
    const sheet = harness.findAll(host, it => it.objectName === "inner")[0];
    sheet.pinnable = false;
    closeSpy.clear();
    closeSpy.target = sheet;
    const b = root.box(sheet);
    const inside = b.mapToItem(root, b.width - 3, 3);
    mouseClick(root, inside.x, inside.y);
    compare(closeSpy.count, 0, "click on the box");
    const out = host.mapToItem(root, 5, 5);
    mouseClick(root, out.x, out.y);
    compare(closeSpy.count, 1, "click outside");
    compare(host.area.presses, 0, "taken");
  }

  function test_click_outside_an_unclosable_popdown_passes() {
    harness.configure({});
    const host = createTemporaryObject(behindComp, stage);
    const sheet = harness.findAll(host, it => it.objectName === "inner")[0];
    sheet.pinnable = false;
    sheet.closable = false;
    closeSpy.clear();
    closeSpy.target = sheet;
    const out = host.mapToItem(root, 5, 5);
    mouseClick(root, out.x, out.y);
    compare(closeSpy.count, 0, "no closeRequested");
    compare(host.area.presses, 1, "reaches what lies under the sheet");
  }

  function test_escape_closes_an_unpinnable() {
    const sheet = makeSheet({
      "pinnable": false
    });
    sheet.forceActiveFocus();
    keyClick(Qt.Key_Escape);
    compare(closeSpy.count, 1);
  }

  function test_built_and_shown_takes_no_focus() {
    const sheet = makeSheet();
    verify(!sheet.activeFocus);
  }

  function test_not_closable_has_no_close_and_escape_passes_on() {
    harness.configure({});
    const host = createTemporaryObject(escapeHostComp, stage);
    host.sheetItem.closable = false;
    closeSpy.clear();
    closeSpy.target = host.sheetItem;
    compare(root.buttonNamed(host.sheetItem, "close").visible, false, "no close button");
    host.sheetItem.forceActiveFocus();
    keyClick(Qt.Key_Escape);
    compare(closeSpy.count, 0, "no closeRequested");
    compare(host.spy.count, 1, "reaches the parent's Keys");
  }

  function test_not_built_while_not_wanted() {
    harness.configure({});
    const loader = createTemporaryObject(loaderComp, stage);
    compare(loader.item, null);
    loader.shown = true;
    tryVerify(() => loader.item !== null);
    loader.shown = false;
    compare(loader.item, null);
  }

  function test_docked_is_the_hosts_right_column() {
    harness.configure({});
    const host = createTemporaryObject(hostComp, stage);
    const b = root.box(host.sheetItem);
    verify(!host.slot.visible, "slot hidden");
    host.pinned = true;
    tryVerify(() => host.slot.visible);
    tryVerify(() => host.slot.mapToItem(host, 0, 0).x === b.x);
    const r = host.slot.mapToItem(host, 0, 0);
    compare(b.y, r.y, "y");
    compare(b.width, host.slot.width, "width");
    compare(b.height, host.slot.height, "height");
    host.pinned = false;
    verify(!host.slot.visible, "slot hidden again");
    tryCompare(host.canvas, "width", host.width);
  }
}
