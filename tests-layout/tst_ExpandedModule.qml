import QtQuick
import QtTest
import qs.config
import qs.components.reusable
import qs.components.hosts.overlay

// ExpandedModule: a module's detail grown over its grid. Its box opens out of
// the rect the request gives to the grid less `inset` on every side, and
// collapse() shrinks it back, then `closed` drops the request once and the
// keyboard goes back to the item that had it.
TestCase {
  id: root

  name: "ExpandedModule"
  when: windowShown
  visible: true
  width: 600
  height: 400

  Harness {
    id: harness
  }

  Component {
    id: frameComp

    FocusScope {
      id: scope

      property alias detail: detail
      property alias before: before
      property int closedCount: 0

      width: 600
      height: 400

      Item {
        id: before
        objectName: "before"
        focus: true
      }

      ExpandedModule {
        id: detail
        anchors.fill: parent
        onClosed: scope.closedCount++
      }
    }
  }

  // The box: the descendant Surface that is solid and outlined
  function boxOf(item) {
    const walk = it => {
      if (it.solid === true && it.outlined === true && it.tone !== undefined)
        return it;
      for (const child of it.children) {
        const found = walk(child);
        if (found)
          return found;
      }
      return null;
    };
    return walk(item);
  }

  function open(from) {
    harness.configure({});
    const scope = createTemporaryObject(frameComp, root);
    verify(scope);
    scope.forceActiveFocus();
    verify(scope.before.activeFocus, "focus starts on the item before");
    scope.detail.request = {
      "type": "",
      "properties": {},
      "from": from
    };
    return scope;
  }

  function test_grows_from_the_tile_to_the_grid_less_inset() {
    const from = [100, 60, 120, 80];
    const scope = open(from);
    const box = boxOf(scope.detail);
    verify(box, "the box");
    compare(box.x, from[0], "starts at the tile: x");
    compare(box.y, from[1], "starts at the tile: y");
    compare(box.width, from[2], "starts at the tile: width");
    compare(box.height, from[3], "starts at the tile: height");
    let between = false;
    const settled = () => box.x === scope.detail.inset && box.y === scope.detail.inset && box.width === scope.detail.width - scope.detail.inset * 2 && box.height === scope.detail.height - scope.detail.inset * 2;
    for (let i = 0; i < 100 && !settled(); i++) {
      if (box.x > scope.detail.inset && box.x < from[0] && box.width > from[2] && box.width < scope.detail.width - scope.detail.inset * 2)
        between = true;
      wait(5);
    }
    verify(between, "some frame strictly between the tile and the grown box");
    tryCompare(box, "x", scope.detail.inset);
    tryCompare(box, "y", scope.detail.inset);
    tryCompare(box, "width", scope.detail.width - scope.detail.inset * 2);
    tryCompare(box, "height", scope.detail.height - scope.detail.inset * 2);
  }

  function test_collapse_closes_once_and_returns_focus() {
    const scope = open([100, 60, 120, 80]);
    const box = boxOf(scope.detail);
    tryCompare(scope.detail, "shown", true);
    tryCompare(box, "width", scope.detail.width - scope.detail.inset * 2);
    verify(scope.detail.activeFocus, "the detail takes the keyboard");
    scope.detail.collapse();
    tryCompare(scope, "closedCount", 1);
    wait(200);
    compare(scope.closedCount, 1, "closed once");
    compare(scope.detail._shownRequest, null, "the shown request is dropped");
    verify(scope.before.activeFocus, "focus is back on the item focused before");
  }
}
