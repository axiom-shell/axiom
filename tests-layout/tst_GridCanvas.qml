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
// right, every button whole on one line.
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
  // (a Flickable, as ScreenStrip) and two buttons in `extras`, two tools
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
          // a preferred width under the parts' minimums would leave the buttons running over the tools: the row holds them
          Layout.minimumWidth: (screenButton.visible ? screenButton.implicitWidth + screenRow.spacing : 0) + (whenButton.visible ? whenButton.implicitWidth + screenRow.spacing : 0)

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
          }
          StyledTextButton {
            id: screenButton

            text: "Screen"
            iconText: "arrow_drop_down"
            iconAfter: true
          }
          StyledTextButton {
            id: whenButton

            text: "Show when"
            iconText: "arrow_drop_down"
            iconAfter: true
          }
        }

        tools: [
          FlatIconButton {
            iconText: "settings"
          },
          StyledTextButton {
            text: "Add element"
            iconText: "add"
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
    const buttons = harness.findAll(header, it => it.iconText !== undefined && it.tooltipText !== undefined && ["arrow_drop_down", "settings", "add"].includes(it.iconText));
    verify(header && title && chips);
    compare(buttons.length, 4, "the row's buttons");
    const extrasButtons = buttons.filter(b => b.iconText === "arrow_drop_down");
    const chrome = layer.width - header.width;
    const fixed = header.width - header.extrasRoom;
    const rowButtons = extrasButtons.reduce((sum, b) => sum + b.implicitWidth, 0) + 2 * Widget.spacing / 2;
    const place = (b, key) => b.mapToItem(header, 0, 0)[key];
    const holds = hostWidth => {
      layer.width = hostWidth + chrome;
      waitForRendering(layer);
    };
    // wide: the chips take their whole content, right after the title
    holds(fixed + rowButtons + 600 + Widget.px(40));
    compare(chips.width, 600, "chips as wide as their content");
    verify(place(chips, "x") >= place(title, "x") + title.width - 0.5, "chips after the title");
    const firstTool = buttons.find(b => b.iconText === "settings");
    verify(place(chips, "x") < place(firstTool, "x"), "chips before the tools");
    const last = buttons.find(b => b.iconText === "add");
    verify(Math.abs(place(last, "x") + last.width - header.width) <= 1, `last tool at the right end ${place(last, "x") + last.width} of ${header.width}`);
    compare(header.extrasRoom, header.width - fixed, "extrasRoom at the wide host");
    // narrow: one 60 px chip left, every button whole and apart
    holds(fixed + rowButtons + 60);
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
    holds(fixed + rowButtons - 40);
    compare(chips.width, 0, "chips gone");
    for (const b of buttons)
      compare(b.width, b.implicitWidth, `whole ${b.iconText}`);
    verify(title.width < title.implicitWidth, "title gave way");
  }
}
