pragma Singleton
import QtQuick

// Stand-in for the shell's CustomWidgetsManager in the layout harness: an
// editor holding only what ScreenStrip reads.
QtObject {
  property QtObject editor: QtObject {
    property int viewIndex: -1
    property var selected: ({})
    property bool focusScreenName: false

    function selectView(index) {
      viewIndex = index;
    }

    function addView(name) {
    }
  }
}
