import QtQuick
import QtQuick.Layouts
import QtTest
import qs.config
import qs.services.ui
import qs.components.reusable
import qs.components.views.Layouts

// GridCanvas: a host that took the focus away (an inspector sheet) hands the
// canvas its keys back with takeFocus(); its header row holds the screen
// chips beside the title (they scroll in the room left) and the tools at the
// right, every button whole on one line; what blocks saving (`issues`) is a
// line under the row, with or without modules to edit; two fixed status lines
// hold the well still.
TestCase {
  id: root

  name: "GridCanvas"
  when: windowShown
  visible: true
  width: 400
  height: 300

  Harness {
    id: harness
  }

  // The canvas in a real drag layer, with an item standing in for the sheet
  Component {
    id: canvasComp

    GridDragLayer {
      id: layer

      property alias canvas: canvas
      property alias outside: outside

      width: 400
      height: 300
      editor: editor

      GridEditor {
        id: editor
      }

      GridCanvas {
        id: canvas

        anchors.fill: parent
        dragLayer: layer
        modules: []
      }

      Item {
        id: outside

        focus: true
      }
    }
  }

  // The canvas's header row as the Module tab builds it: a chips stand-in
  // (a Flickable holding SegmentTabs and "+", as ScreenStrip) in `extras`,
  // two tools
  Component {
    id: rowComp

    GridDragLayer {
      id: layer

      property alias canvas: canvas

      width: 1600
      height: 300
      editor: editor

      GridEditor {
        id: editor
      }

      GridCanvas {
        id: canvas

        anchors.fill: parent
        dragLayer: layer
        modules: []
        title: "Module"
        icon: "widgets"

        extras: RowLayout {
          id: screenRow

          spacing: Widget.spacing / 2
          Layout.fillWidth: false
          Layout.preferredWidth: Math.min(screenRow.implicitWidth, canvas.extrasRoom)

          Flickable {
            id: chipsStandIn

            objectName: "chips"
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: contentWidth
            Layout.maximumWidth: contentWidth
            implicitHeight: 30
            contentWidth: 600
            contentHeight: 30
            clip: true

            SegmentTabs {
              count: 2
              current: 1
              labelAt: i => ["Base", "front"][i]

              SegmentButton {
                iconText: "add"
              }
            }
          }
        }

        tools: [
          FlatIconButton {
            iconText: "settings"
            size: Widget.height
          },
          StyledTextButton {
            text: "Add element"
            iconText: "add"
            implicitHeight: Widget.height
          }
        ]
      }
    }
  }

  function initTestCase() {
    harness.configure({});
  }

  function test_take_focus_gives_the_canvas_its_keys() {
    const layer = createTemporaryObject(canvasComp, root);
    verify(layer);
    layer.editor.select(0);
    layer.outside.forceActiveFocus();
    verify(layer.outside.activeFocus);
    layer.canvas.takeFocus();
    keyClick(Qt.Key_Escape);
    compare(layer.editor.selected, -1);
  }

  // The row never lays wider than the header: the chips take what is left,
  // and below the row's fixed width only the title gives way
  function test_header_row_keeps_its_tools_on_one_line() {
    const layer = createTemporaryObject(rowComp, root);
    verify(layer);
    const header = harness.findAll(layer, it => it.extrasRoom !== undefined && it.leadingTools !== undefined)[0];
    const title = harness.findAll(header, it => it.text === "Module" && it.truncated !== undefined)[0];
    const chips = harness.findAll(layer, it => it.objectName === "chips")[0];
    const buttons = harness.findAll(header, it => it.iconText !== undefined && it.tooltipText !== undefined && (it.iconText === "settings" || it.text === "Add element"));
    verify(header && title && chips);
    compare(buttons.length, 2, "the row's buttons");
    const chrome = layer.width - header.width;
    const fixed = header.width - header.extrasRoom;
    const place = (b, key) => b.mapToItem(header, 0, 0)[key];
    const holds = hostWidth => {
      layer.width = hostWidth + chrome;
      waitForRendering(layer);
    };
    // wide: the chips take their whole content, right after the title
    holds(fixed + 600 + Widget.px(40));
    compare(chips.width, 600, "chips as wide as their content");
    verify(place(chips, "x") >= place(title, "x") + title.width - 0.5, "chips after the title");
    const firstTool = buttons.find(b => b.iconText === "settings");
    verify(place(chips, "x") < place(firstTool, "x"), "chips before the tools");
    const last = buttons.find(b => b.text === "Add element");
    verify(Math.abs(place(last, "x") + last.width - header.width) <= 1, `last tool at the right end ${place(last, "x") + last.width} of ${header.width}`);
    compare(header.extrasRoom, header.width - fixed, "extrasRoom at the wide host");
    // narrow: one 60 px chip left, every button whole and apart
    holds(fixed + 60);
    compare(header.extrasRoom, header.width - fixed, "extrasRoom at the narrow host");
    verify(chips.width < chips.contentWidth, "chips scroll");
    verify(chips.width >= 59, `chips ${chips.width}`);
    const rects = buttons.map(b => ({
          "x": place(b, "x"),
          "right": place(b, "x") + b.width,
          "b": b
        })).sort((a, b) => a.x - b.x);
    for (const [i, r] of rects.entries()) {
      verify(r.x >= -0.5 && r.right <= header.width + 0.5, `inside ${r.b.iconText}`);
      compare(r.b.width, r.b.implicitWidth, `whole ${r.b.iconText}`);
      if (i > 0)
        verify(r.x >= rects[i - 1].right - 0.5, `no overlap ${r.b.iconText}`);
    }
    verify(title.width >= Math.ceil(title.implicitWidth), "title whole");
    // 40 px under the row's fixed width: the chips are 0 wide, the title gives way
    holds(fixed - 40);
    compare(chips.width, 0, "chips gone");
    for (const b of buttons)
      compare(b.width, b.implicitWidth, `whole ${b.iconText}`);
    verify(title.width < title.implicitWidth, "title gave way");
  }

  // Every control of the row (each chip, the "+", the settings and Add
  // element buttons) is one control height and centred on the title
  function test_header_row_controls_share_one_height() {
    const layer = createTemporaryObject(rowComp, root);
    verify(layer);
    waitForRendering(layer);
    const header = harness.findAll(layer, it => it.extrasRoom !== undefined && it.leadingTools !== undefined)[0];
    const title = harness.findAll(header, it => it.text === "Module" && it.truncated !== undefined)[0];
    const chips = harness.findAll(layer, it => it.objectName === "chips")[0];
    verify(header && title && chips);
    const segments = harness.findAll(chips, it => it instanceof SegmentButton);
    compare(segments.length, 3, "two chips and the plus");
    const tools = harness.findAll(header, it => it.tooltipText !== undefined && (it.iconText === "settings" || it.text === "Add element"));
    compare(tools.length, 2, "the tools");
    const centre = b => b.mapToItem(header, 0, b.height / 2).y;
    const titleCentre = title.mapToItem(header, 0, title.height / 2).y;
    for (const b of segments.concat(tools)) {
      compare(b.height, Widget.height, `${b.text || b.iconText} height`);
      verify(Math.abs(centre(b) - titleCentre) <= 0.5, `${b.text || b.iconText} centre ${centre(b)} against the title's ${titleCentre}`);
    }
  }

  // What blocks saving lists under the header row, on a canvas with nothing to edit too
  function test_issues_show_under_the_header() {
    const layer = createTemporaryObject(canvasComp, root);
    verify(layer);
    layer.canvas.modules = null;
    layer.canvas.issues = [
      {
        "level": "error",
        "text": "x"
      }
    ];
    waitForRendering(layer);
    const header = harness.findAll(layer, it => it.extrasRoom !== undefined && it.leadingTools !== undefined)[0];
    const list = harness.findAll(layer, it => it instanceof IssueList)[0];
    const line = harness.findAll(list, it => it.text === "x")[0];
    verify(header && list && line);
    verify(list.visible && line.visible, "the issue shows");
    verify(list.mapToItem(layer, 0, 0).y >= header.mapToItem(layer, 0, header.height).y - 0.5, "below the header row");
    layer.canvas.issues = [];
    waitForRendering(layer);
    verify(!list.visible, "none without issues");
  }

  // One fixed status line: the first issue while there is one, else the fit
  // line; the well never moves
  function test_one_status_line_holds_the_well_still() {
    const layer = createTemporaryObject(canvasComp, root);
    verify(layer);
    layer.canvas.statusLines = 1;
    layer.canvas.fitText = "312 px along its edge";
    waitForRendering(layer);
    const well = harness.findAll(layer, it => it.tone === "sunken")[0];
    const fit = harness.findAll(layer, it => it.text === "312 px along its edge" && it.truncated !== undefined)[0];
    verify(well && fit);
    let room = fit.parent;
    while (room && room.clip !== true)
      room = room.parent;
    verify(room, "the status room");
    const idleY = well.y;
    const idleHeight = well.height;
    const idleFitY = fit.mapToItem(room, 0, 0).y;
    const holds = state => {
      if (fit.visible) {
        verify(fit.mapToItem(room, 0, fit.height).y <= room.height + 0.5, `${state}: fit line ${fit.mapToItem(room, 0, fit.height).y} inside ${room.height}`);
        compare(fit.mapToItem(room, 0, 0).y, idleFitY, `${state}: the fit line's y`);
      }
      compare(well.y, idleY, `${state}: the well's y`);
      compare(well.height, idleHeight, `${state}: the well's height`);
    };
    holds("idle");
    layer.canvas.issues = [
      {
        "level": "error",
        "text": "A long reason saving is blocked, ".repeat(10)
      },
      {
        "level": "error",
        "text": "second"
      }
    ];
    waitForRendering(layer);
    verify(!fit.visible, "an issue: the fit line gives its line away");
    const first = harness.findAll(layer, it => it.text !== undefined && it.text.startsWith("A long reason") && it.lineCount !== undefined)[0];
    verify(first && first.visible, "the first issue shows");
    compare(first.lineCount, 1, "one line");
    compare(harness.findAll(layer, it => it.text === "second").length, 0, "only the first");
    verify(first.mapToItem(room, 0, first.height).y <= room.height + 0.5, "the issue sits inside the room");
    holds("an issue");
    layer.canvas.issues = [];
    waitForRendering(layer);
    verify(fit.visible, "no issue: the fit line is back");
    compare(fit.mapToItem(room, 0, 0).y, idleFitY, "the fit line's y");
    layer.editor.select(0);
    waitForRendering(layer);
    holds("selected");
    layer.editor.clearSelection();
    waitForRendering(layer);
    holds("idle again");
  }

  // The unit under the area point (x, y), as the canvas draws it now
  function unitAt(canvas, x, y) {
    return Qt.point((x - canvas.fit.originX) / canvas.fit.step, (y - canvas.fit.originY) / canvas.fit.step);
  }

  // The canvas's area origin in the layer (it sits under the header): the
  // canvas's own coordinates of a place's rect, less the rect in the area
  function areaOrigin(layer) {
    const place = {
      "x": 0,
      "y": 0,
      "w": 1,
      "h": 1
    };
    layer.canvas.modules = [
      {
        "type": "Clock",
        "place": place
      }
    ];
    const r = layer.canvas.tileRect(0);
    const at = layer.canvas.rectFor(place);
    layer.canvas.modules = [];
    return layer.canvas.mapToItem(layer, r.x - at.x, r.y - at.y);
  }

  // One wheel notch zooms by 1.1 and keeps the unit under the pointer there
  function test_wheel_zooms_at_the_pointer() {
    const layer = createTemporaryObject(canvasComp, root);
    verify(layer);
    const o = root.areaOrigin(layer);
    const x = Math.round(o.x) + 150;
    const y = Math.round(o.y) + 100;
    const before = root.unitAt(layer.canvas, 150, 100);
    mouseWheel(layer, x, y, 0, 120);
    fuzzyCompare(layer.editor.viewZoom, 1.1, 0.0001);
    const after = root.unitAt(layer.canvas, 150, 100);
    fuzzyCompare(after.x, before.x, 0.0001);
    fuzzyCompare(after.y, before.y, 0.0001);
  }

  // The middle button drags the view: the content follows the pointer
  function test_middle_drag_pans() {
    const layer = createTemporaryObject(canvasComp, root);
    verify(layer);
    const step = layer.canvas.fit.step;
    mousePress(layer, 200, 100, Qt.MiddleButton);
    mouseMove(layer, 260, 130, 10, Qt.MiddleButton);
    mouseRelease(layer, 260, 130, Qt.MiddleButton);
    fuzzyCompare(layer.editor.viewPan.x, -60 / step, 0.0001);
    fuzzyCompare(layer.editor.viewPan.y, -30 / step, 0.0001);
  }

  // Space held, a left drag pans, and neither the selection nor the marquee moves
  function test_space_left_drag_pans_and_selects_nothing() {
    const layer = createTemporaryObject(canvasComp, root);
    verify(layer);
    layer.editor.select(3);
    layer.canvas.takeFocus();
    const step = layer.canvas.fit.step;
    keyPress(Qt.Key_Space);
    verify(layer.canvas.spaceHeld);
    mousePress(layer, 200, 100, Qt.LeftButton);
    mouseMove(layer, 250, 100, 10, Qt.LeftButton);
    mouseRelease(layer, 250, 100, Qt.LeftButton);
    keyRelease(Qt.Key_Space);
    verify(!layer.canvas.spaceHeld);
    fuzzyCompare(layer.editor.viewPan.x, -50 / step, 0.0001);
    compare(layer.editor.selected, 3);
    compare(layer.editor.group.length, 0);
  }

  // Ctrl+0 puts the view back on the frame; Ctrl+1 without a real grid changes nothing
  function test_ctrl_0_fits_and_ctrl_1_needs_a_real_grid() {
    const layer = createTemporaryObject(canvasComp, root);
    verify(layer);
    layer.editor.placeView({
      "x": 3,
      "y": 2
    }, 1.5);
    layer.canvas.takeFocus();
    keyClick(Qt.Key_1, Qt.ControlModifier);
    compare(layer.editor.viewZoom, 1.5);
    compare(layer.editor.viewPan.x, 3);
    keyClick(Qt.Key_0, Qt.ControlModifier);
    compare(layer.editor.viewZoom, 1);
    compare(layer.editor.viewPan.x, 0);
    compare(layer.editor.viewPan.y, 0);
  }
}
