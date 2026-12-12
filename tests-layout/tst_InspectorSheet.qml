import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtTest
import qs.config
import qs.components.methods
import qs.components.forms
import qs.components.reusable
import qs.components.views.base
import qs.services.core

// InspectorSheet, the in-page settings box: sits right of its `anchorRect` or
// flips left, kept inside the parent, its y the anchor's top clamped; as tall
// as its body up to `maxHeight`; one box that takes presses while the sheet
// outside it passes them on; Escape and close ask to close; a loader that
// isn't wanted leaves none built.
// It is placed beside its anchor once, when built (built in a parent not yet
// sized: once it has one), then stays (a new anchor
// leaves it) until dragged by its header row; kept inside its parent, pushed
// back in when the parent shrinks or the body grows, and back out when there
// is room again; a docked sheet does not drag.
// A `popdown`: under its anchor, a click outside closes it.
// A `docked` sheet fills its place, with no Close, and passes Escape on.
// A body that fits shows no scroll bar; one that overflows shows it.
// Tabs (`tabModel`) sit under the header row while there are some.
// Its height follows its body: a part switched off or a group whose rows all
// hide gives its room back, a tab switch that grows the body stops at `maxHeight`.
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

  function cleanup() {
    Appearance.compositorBlurs = false;
    unsizedStage.width = 0;
    unsizedStage.height = 0;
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

  // Tall enough that no sheet in it reaches its `maxHeight`
  Item {
    id: tallStage
    width: 600
    height: 1200
  }

  // Not laid out yet: a sheet built here is sized later
  Item {
    id: unsizedStage
    width: 0
    height: 0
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

  // A sheet whose body is a fitted library over a tall block
  Component {
    id: libraryComp

    InspectorSheet {
      title: "Title"

      TypeLibrary {
        Layout.fillWidth: true
        fitsContent: true
        types: [
          {
            "type": "a",
            "label": "A",
            "group": ""
          }
        ]
        delegate: Rectangle {
          required property var modelData
          width: 100
          height: 40
        }
      }

      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 2000
      }
    }
  }

  // A body of a fixed block, a part a StreamedLoader builds only while `partOn`, and a
  // group in a StreamedLoader whose one row shows only while `rowOn`
  Component {
    id: partsComp

    InspectorSheet {
      id: sheet
      title: "Title"
      property bool partOn: true
      property bool rowOn: true
      property real bodyHeight: 60

      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: sheet.bodyHeight
      }

      StreamedLoader {
        Layout.fillWidth: true
        stream: false
        wanted: sheet.partOn
        sourceComponent: Rectangle {
          implicitHeight: 150
        }
      }

      StreamedLoader {
        Layout.fillWidth: true
        stream: false
        sourceComponent: FieldGroup {
          FormRow {
            first: true
            shown: sheet.rowOn
            bodyHeight: Widget.height
          }

          // not a row: the group's whole height goes once its row hides
          Rectangle {
            Layout.fillWidth: true
            implicitHeight: 80
          }
        }
      }
    }
  }

  SignalSpy {
    id: tabSpy
    signalName: "tabClicked"
  }

  SignalSpy {
    id: closeSpy
    signalName: "closeRequested"
  }

  function makeSheet(props) {
    harness.configure({});
    const sheet = createTemporaryObject(sheetComp, stage, props ?? {});
    closeSpy.clear();
    closeSpy.target = sheet;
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

  // Press at (x, y) in `item`, then move in the stage's own pixels (the box
  // moves under the pointer, so `item`'s pixels would drift)
  function drag(item, x, y, dx, dy) {
    const p = item.mapToItem(stage, x, y);
    mouseDrag(stage, p.x, p.y, dx, dy);
  }

  function tabBar(sheet) {
    return harness.findAll(sheet, it => it.objectName === "sheetTabs")[0];
  }

  // -- Cases --

  function test_tabs_sit_under_the_header() {
    const plain = root.box(makeSheet({}));
    const plainHeight = plain.height;
    const sheet = makeSheet({
      "tabModel": ["A", "B"],
      "tabIndex": 1,
      "tabMarked": [0]
    });
    const bar = root.tabBar(sheet);
    verify(bar.visible, "tab bar shows");
    const close = root.buttonNamed(sheet, "close");
    verify(bar.mapToItem(sheet, 0, 0).y >= close.mapToItem(sheet, 0, close.height).y, "bar below the header row");
    compare(bar.currentIndex, 1);
    compare(bar.marked, [0]);
    verify(root.box(sheet).height > plainHeight, "taller than with no tabs");
    tabSpy.clear();
    tabSpy.target = sheet;
    const tabA = harness.findAll(bar, it => it.text === "A")[0];
    verify(tabA, "tab A found");
    mouseClick(tabA);
    compare(tabSpy.count, 1);
    compare(tabSpy.signalArguments[0][0], 0);
  }

  function test_no_tabs_no_tab_bar() {
    const sheet = makeSheet({
      "tabModel": []
    });
    verify(!root.tabBar(sheet).visible);
  }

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

  function test_a_new_anchor_after_it_is_placed_leaves_it_in_place() {
    const sheet = makeSheet({
      "anchorRect": Qt.rect(100, 50, 40, 40)
    });
    const b = root.box(sheet);
    compare(b.x, 140 + Widget.spacing);
    compare(b.y, 50);
    sheet.anchorRect = Qt.rect(200, 120, 40, 40);
    wait(50);
    compare(b.x, 140 + Widget.spacing);
    compare(b.y, 50);
    const pop = makeSheet({
      "popdown": true,
      "anchorRect": Qt.rect(100, 50, 40, 40)
    });
    const p = root.box(pop);
    const px = p.x;
    const py = p.y;
    pop.anchorRect = Qt.rect(200, 120, 40, 40);
    wait(50);
    compare(p.x, px);
    compare(p.y, py);
  }

  function test_an_anchor_set_in_the_tick_it_is_built_places_it() {
    harness.configure({});
    const sheet = createTemporaryObject(sheetComp, stage, {
      "anchorRect": Qt.rect(100, 50, 40, 40)
    });
    sheet.anchorRect = Qt.rect(200, 120, 40, 40);
    wait(50);
    const b = root.box(sheet);
    compare(b.x, 240 + Widget.spacing);
    compare(b.y, 120);
  }

  function test_a_parent_sized_after_it_is_built_places_it_beside_its_anchor() {
    harness.configure({});
    const sheet = createTemporaryObject(sheetComp, unsizedStage, {
      "anchorRect": Qt.rect(100, 50, 40, 40)
    });
    const pop = createTemporaryObject(sheetComp, unsizedStage, {
      "anchorRect": Qt.rect(100, 50, 40, 40),
      "popdown": true
    });
    wait(50);
    unsizedStage.width = 600;
    unsizedStage.height = 400;
    wait(50);
    compare(root.box(sheet).x, 140 + Widget.spacing);
    compare(root.box(sheet).y, 50);
    compare(root.box(pop).x, 100);
    compare(root.box(pop).y, 90 + Widget.spacing);
    sheet.anchorRect = Qt.rect(200, 120, 40, 40);
    wait(50);
    compare(root.box(sheet).x, 140 + Widget.spacing, "placed: a new anchor leaves it");
  }

  function test_dragging_the_header_moves_it() {
    const sheet = makeSheet({
      "anchorRect": Qt.rect(100, 50, 40, 40)
    });
    const b = root.box(sheet);
    const g = harness.headerDragOf(sheet);
    const x0 = b.x;
    const y0 = b.y;
    root.drag(g, 150, 25, 60, 40);
    compare(b.x, x0 + 60);
    compare(b.y, y0 + 40);
    root.drag(g, 150, 25, 2000, 2000);
    compare(b.x, 600 - Widget.spacing - b.width);
    compare(b.y, 400 - Widget.spacing - b.height);
  }

  function test_dragging_the_body_or_tabs_does_not_move_it() {
    const sheet = makeSheet({
      "anchorRect": Qt.rect(100, 50, 40, 40),
      "tabModel": ["A", "B"]
    });
    const b = root.box(sheet);
    const x0 = b.x;
    const y0 = b.y;
    const bar = root.tabBar(sheet);
    root.drag(bar, 5, bar.height / 2, 60, 40);
    compare(b.x, x0);
    compare(b.y, y0);
    root.drag(b.scroll, 20, 10, 60, 40);
    compare(b.x, x0);
    compare(b.y, y0);
  }

  function test_a_shrinking_parent_pushes_it_in_and_it_returns() {
    const sheet = makeSheet({
      "anchorRect": Qt.rect(300, 200, 40, 40)
    });
    const b = root.box(sheet);
    const x0 = b.x;
    const y0 = b.y;
    stage.width = 450;
    stage.height = 250;
    wait(50);
    verify(b.x >= Widget.spacing && b.x + b.width <= 450 - Widget.spacing, "inside in x");
    verify(b.y >= Widget.spacing && b.y + b.height <= 250 - Widget.spacing, "inside in y");
    stage.width = 600;
    stage.height = 400;
    wait(50);
    compare(b.x, x0);
    compare(b.y, y0);
  }

  function test_a_growing_body_keeps_it_inside() {
    const sheet = makeSheet({
      "anchorRect": Qt.rect(100, 330, 40, 40),
      "bodyHeight": 60
    });
    const b = root.box(sheet);
    sheet.bodyHeight = 300;
    wait(50);
    verify(b.y + b.height <= 400 - Widget.spacing, "bottom inside");
    verify(b.y >= Widget.spacing, "top inside");
  }

  function test_dragging_a_popdown_does_not_close_it() {
    const sheet = makeSheet({
      "popdown": true,
      "anchorRect": Qt.rect(100, 50, 40, 40)
    });
    const b = root.box(sheet);
    const g = harness.headerDragOf(sheet);
    const x0 = b.x;
    const y0 = b.y;
    root.drag(g, 150, 25, 60, 40);
    compare(b.x, x0 + 60);
    compare(b.y, y0 + 40);
    compare(closeSpy.count, 0, "drag does not close");
    const inside = b.mapToItem(stage, 20, 20);
    mouseClick(stage, inside.x, inside.y);
    compare(closeSpy.count, 0, "click in the new place");
    mouseClick(stage, x0 + 3, y0 + 3);
    compare(closeSpy.count, 1, "click where it was");
    const again = makeSheet({
      "popdown": true,
      "anchorRect": Qt.rect(100, 50, 40, 40)
    });
    root.drag(harness.headerDragOf(again), 150, 25, 60, 40);
    const close = root.buttonNamed(again, "close");
    const c = close.mapToItem(stage, close.width / 2, close.height / 2);
    mouseClick(stage, c.x, c.y);
    compare(closeSpy.count, 1, "Close after a drag");
  }

  function test_a_docked_sheet_does_not_drag() {
    const sheet = makeSheet({
      "docked": true
    });
    verify(!harness.headerDragOf(sheet).visible);
    const b = root.box(sheet);
    compare(b.x, 0);
    compare(b.y, 0);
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

  function test_height_follows_a_tab_switch_up_to_max() {
    const sheet = makeSheet({
      "tabModel": ["A", "B"],
      "bodyHeight": 60
    });
    const b = root.box(sheet);
    const small = b.height;
    sheet.bodyHeight = 200;
    tryVerify(() => b.height > small, 1000, "grows with the body");
    sheet.bodyHeight = 2000;
    tryCompare(b, "height", sheet.maxHeight);
  }

  function test_height_drops_a_part_switched_off() {
    harness.configure({});
    const sheet = createTemporaryObject(partsComp, tallStage);
    verify(sheet);
    const b = root.box(sheet);
    wait(100);
    const withPart = b.height;
    verify(withPart > 200, "the part is built: " + withPart);
    sheet.partOn = false;
    tryVerify(() => b.height <= withPart - 150, 1000, "the part's 150 px gone: " + b.height + " from " + withPart);
  }

  function test_height_drops_a_group_whose_rows_all_hide() {
    harness.configure({});
    const sheet = createTemporaryObject(partsComp, tallStage, {
      "partOn": false
    });
    verify(sheet);
    const b = root.box(sheet);
    wait(100);
    const withGroup = b.height;
    verify(withGroup > 150, "the group is built: " + withGroup);
    sheet.rowOn = false;
    tryVerify(() => b.height <= withGroup - 80 - Widget.height, 1000, "the group's room gone: " + b.height + " from " + withGroup);
  }

  function test_a_body_that_fits_shows_no_scroll_bar() {
    const sheet = makeSheet({
      "bodyHeight": 60
    });
    const scroll = harness.findAll(sheet, it => it.scrollBarShown !== undefined)[0];
    verify(!scroll.ScrollBar.vertical.contentItem.visible, "fits: no handle");
    verify(!scroll.ScrollBar.vertical.background.visible, "fits: no track");
    sheet.bodyHeight = 2000;
    tryVerify(() => scroll.contentHeight > scroll.availableHeight);
    verify(scroll.ScrollBar.vertical.contentItem.visible, "overflows: handle");
    verify(scroll.ScrollBar.vertical.background.visible, "overflows: track");
  }

  function test_the_box_is_opaque_over_a_translucent_surface_setting() {
    const sheet = makeSheet();
    const live = JSON.parse(JSON.stringify(ConfigManager.live));
    live.Appearance.surface.opacity = 80;
    ConfigManager.live = live;
    Appearance.compositorBlurs = true;
    compare(Appearance.surfaceAlpha, 0.8, "the setting is translucent");
    compare(root.box(sheet).color.a, 1, "the box stays opaque");
  }

  function test_wheel_over_a_fitted_library_scrolls_the_sheet() {
    harness.configure({});
    const sheet = createTemporaryObject(libraryComp, stage);
    verify(sheet);
    const b = root.box(sheet);
    const flick = b.scroll.flickable;
    tryVerify(() => b.scroll.contentHeight > b.scroll.availableHeight, 5000, "the body overflows");
    waitForRendering(sheet);
    const lib = harness.findAll(sheet, it => it.fitsContent === true)[0];
    const tiles = harness.findAll(lib, it => it.scrollBarShown !== undefined)[0];
    verify(tiles.height > 0, "the tiles show");
    verify(!tiles.contentItem.interactive, "the library's own view takes no drag");
    const p = tiles.mapToItem(root, tiles.width / 2, tiles.height / 2);
    mouseWheel(root, p.x, p.y, 0, -120);
    tryVerify(() => flick.contentY > 0, 5000, "the wheel scrolls the sheet");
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
    compare(root.buttons(sheet).filter(b => b.visible).length, 1, "close");
  }

  function test_press_on_the_box_does_not_reach_whats_under_it() {
    harness.configure({});
    const host = createTemporaryObject(behindComp, stage);
    const sheet = harness.findAll(host, it => it.objectName === "inner")[0];
    closeSpy.clear();
    closeSpy.target = sheet;
    const b = root.box(sheet);
    const p = b.mapToItem(root, b.width - 3, 3);
    mouseClick(root, p.x, p.y);
    compare(host.area.presses, 0, "box padding");
    const out = host.mapToItem(root, 5, 5);
    mouseClick(root, out.x, out.y);
    compare(host.area.presses, 1, "outside the box");
    compare(closeSpy.count, 0, "an outside click asks nothing");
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

  function test_popdown_sits_under_its_anchor() {
    const sheet = makeSheet({
      "popdown": true,
      "anchorRect": Qt.rect(100, 50, 40, 40)
    });
    const b = root.box(sheet);
    compare(b.x, 100, "x is the anchor's left");
    compare(b.y, 50 + 40 + Widget.spacing, "y is the anchor's bottom and a gap");
  }

  function test_popdown_keeps_to_the_right_edge() {
    const sheet = makeSheet({
      "popdown": true,
      "anchorRect": Qt.rect(500, 50, 40, 40)
    });
    const b = root.box(sheet);
    compare(b.x + b.width, 540, "right edges aligned");
    const edge = makeSheet({
      "popdown": true,
      "anchorRect": Qt.rect(590, 50, 40, 40)
    });
    const e = root.box(edge);
    compare(e.x + e.width, 600 - Widget.spacing, "kept inside");
  }

  function test_click_outside_a_popdown_closes_it() {
    harness.configure({});
    const host = createTemporaryObject(behindComp, stage);
    const sheet = harness.findAll(host, it => it.objectName === "inner")[0];
    sheet.popdown = true;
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

  function test_escape_closes_a_popdown() {
    const sheet = makeSheet({
      "popdown": true
    });
    sheet.forceActiveFocus();
    keyClick(Qt.Key_Escape);
    compare(closeSpy.count, 1);
  }

  function test_docked_fills_its_place() {
    const sheet = makeSheet({
      "docked": true,
      "anchorRect": Qt.rect(100, 100, 40, 40)
    });
    const b = root.box(sheet);
    compare(b.x, 0, "x");
    compare(b.y, 0, "y");
    compare(b.width, stage.width, "width");
    compare(b.height, stage.height, "height");
    verify(!b.solid, "not solid");
    verify(!b.shadowed, "no shadow");
    verify(!b.takesInput, "takes no input");
    compare(b.radius, Style.radius);
  }

  function test_floating_card_uses_the_in_window_radius() {
    const sheet = makeSheet({
      "anchorRect": Qt.rect(100, 100, 40, 40)
    });
    compare(root.box(sheet).radius, Style.radius);
  }

  function test_docked_has_no_close_and_passes_escape_on() {
    const sheet = makeSheet({
      "docked": true
    });
    verify(!root.buttonNamed(sheet, "close").visible, "no Close");
    sheet.forceActiveFocus();
    keyClick(Qt.Key_Escape);
    compare(closeSpy.count, 0, "Escape asks nothing");
  }

  function test_built_and_shown_takes_no_focus() {
    const sheet = makeSheet();
    verify(!sheet.activeFocus);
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
}
