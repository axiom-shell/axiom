pragma Singleton
import QtQuick

// Stand-in for qs.config Paths in the layout harness (the real one imports
// Quickshell): no path is ever read by a row. A test that loads a view by
// type sets `viewBase` to its own folder (`Qt.resolvedUrl(".")`): the stubs
// are copied into a temporary tree (scripts/qml_modules.py add_stubs), so a
// path relative to this file reaches nothing.
QtObject {
  id: root

  property string viewBase: ""

  function expandHome(p) {
    return p;
  }

  function viewUrl(type) {
    return root.viewBase + type + ".qml";
  }
}
