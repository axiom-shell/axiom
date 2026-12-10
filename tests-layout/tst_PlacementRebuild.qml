import QtQuick
import QtTest
import qs.components.methods
import qs.services.ui

// A rebuilt bar: the registry ScreenEdgeManager keeps of bar windows
// (setBarWindow/dropBarWindow, as BarWindow calls them) finds the new window of
// the same id, in either order of the rebuild's set and drop, and the old one
// leaves. The binding is EdgePlacement's `barOn(…)` and its `?.container`.
TestCase {
  id: root

  name: "PlacementRebuild"

  Harness {
    id: harness
  }

  readonly property var screen: ({
      "name": "DP-1"
    })

  // Stand-in for a BarWindow: what barOn reads
  Component {
    id: windowComp

    QtObject {
      property var barConfig: ({
          "id": "b1",
          "enabled": true,
          "edgeName": "top"
        })
      property var screen: root.screen
      property bool inPlace: true
      property var container: ({})
    }
  }

  // EdgePlacement's lookup and its container read (`EdgePlacement.qml:102,110`)
  Component {
    id: followComp

    QtObject {
      readonly property var barWindow: ScreenEdgeManager.barOn(root.screen, ScreenEdge.Top, "b1")
      readonly property var container: barWindow?.container ?? null
    }
  }

  function _window() {
    return createTemporaryObject(windowComp, root);
  }

  function initTestCase() {
    harness.configure({});
  }

  function init() {
    ScreenEdgeManager._barWindows.entries.map(e => e.owner).forEach(o => ScreenEdgeManager.dropBarWindow(o));
  }

  function test_found() {
    const follow = createTemporaryObject(followComp, root);
    compare(follow.barWindow, null);
    const w = _window();
    ScreenEdgeManager.setBarWindow(w, w);
    compare(follow.barWindow, w);
    compare(follow.container, w.container);
    ScreenEdgeManager.dropBarWindow(w);
    compare(follow.barWindow, null);
  }

  function test_rebuilt_set_then_drop() {
    const follow = createTemporaryObject(followComp, root);
    const old = _window();
    ScreenEdgeManager.setBarWindow(old, old);
    compare(follow.barWindow, old);
    const next = _window();
    ScreenEdgeManager.setBarWindow(next, next);
    compare(follow.barWindow, old);
    ScreenEdgeManager.dropBarWindow(old);
    compare(follow.barWindow, next);
    compare(follow.container, next.container);
    compare(ScreenEdgeManager._barWindows.values, [next]);
  }

  function test_rebuilt_drop_then_set() {
    const follow = createTemporaryObject(followComp, root);
    const old = _window();
    ScreenEdgeManager.setBarWindow(old, old);
    ScreenEdgeManager.dropBarWindow(old);
    compare(follow.barWindow, null);
    const next = _window();
    ScreenEdgeManager.setBarWindow(next, next);
    compare(follow.barWindow, next);
    compare(follow.container, next.container);
    compare(ScreenEdgeManager._barWindows.values, [next]);
  }
}
