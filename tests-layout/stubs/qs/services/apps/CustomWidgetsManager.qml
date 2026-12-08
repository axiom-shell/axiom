pragma Singleton
import QtQuick

// Stand-in for the shell's CustomWidgetsManager in the layout harness: an
// editor holding only what ScreenStrip and ActionLog read.
QtObject {
  property var fields: ({})
  property var history: ({})
  property var viewChoices: ({})
  property QtObject editor: QtObject {
    property string selectedId: ""
    property int selectedIndex: -1
    property var previewFields: null
    property var actionLog: []
    property int viewIndex: -1
    property var selected: ({})
    property bool focusScreenName: false

    function selectView(index) {
      viewIndex = index;
    }

    function addView(name) {
    }

    function placedSize(i) {
      return null;
    }
  }
}
