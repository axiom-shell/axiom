import QtQuick
import QtTest
import qs.services.ui
import qs.components.views.Layouts

// GridCanvas: a host that took the focus away (an inspector sheet) hands the
// canvas its keys back with takeFocus().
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
}
