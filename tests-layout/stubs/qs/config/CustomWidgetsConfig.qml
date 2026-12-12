pragma Singleton
import QtQuick

// Stand-in for qs.config CustomWidgetsConfig in the layout harness: no
// custom widget definitions, and what CustomLayout reads of them.
QtObject {
  property var items: []

  function defaultElements(size, hasValue) {
    return [];
  }
}
