import QtQuick
import QtTest
import qs.config
import qs.components.reusable

// ExpandFrame: open(from) puts its box on `from`, grows it to the frame less
// `inset` and says `settled` once; collapse() shrinks it back into `from`,
// `closed` fires once and the keyboard goes back to the item that had it. A
// click around the box collapses it, and the cursor over the box is an
// arrow. A child of the frame sits at the grown place whatever the box's.
TestCase {
  id: root

  name: "ExpandFrame"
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

      property alias frame: frame
      property alias before: before
      property alias probe: probe
      property int closedCount: 0
      property int settledCount: 0

      width: 600
      height: 400

      Item {
        id: before
        focus: true
      }

      ExpandFrame {
        id: frame
        anchors.fill: parent
        onClosed: scope.closedCount++
        onSettled: scope.settledCount++

        Item {
          id: probe
          objectName: "probe"
          anchors.fill: parent
        }
      }
    }
  }

  function make() {
    harness.configure({});
    const scope = createTemporaryObject(frameComp, root);
    verify(scope);
    scope.forceActiveFocus();
    verify(scope.before.activeFocus, "focus starts on the item before");
    return scope;
  }

  function test_opens_at_the_rect_then_grows_and_settles_once() {
    const scope = make();
    const from = [100, 60, 120, 80];
    const box = harness.boxOf(scope.frame);
    verify(box, "the box");
    scope.frame.open(from);
    compare(box.x, from[0], "starts at the rect: x");
    compare(box.width, from[2], "starts at the rect: width");
    tryCompare(scope.frame, "shown", true);
    tryCompare(box, "x", scope.frame.inset);
    tryCompare(box, "y", scope.frame.inset);
    tryCompare(box, "width", scope.frame.width - scope.frame.inset * 2);
    tryCompare(box, "height", scope.frame.height - scope.frame.inset * 2);
    tryCompare(scope, "settledCount", 1);
    wait(200);
    compare(scope.settledCount, 1, "settled once");
  }

  function test_children_sit_at_the_grown_place_from_the_first_frame() {
    const scope = make();
    const frame = scope.frame;
    const box = harness.boxOf(frame);
    const checkProbe = when => {
      const at = scope.probe.mapToItem(frame, 0, 0);
      compare(at.x, frame.inset, "child x " + when);
      compare(at.y, frame.inset, "child y " + when);
      compare(scope.probe.width, frame.width - 2 * frame.inset, "child width " + when);
      compare(scope.probe.height, frame.height - 2 * frame.inset, "child height " + when);
    };
    frame.open([40, 30, 100, 80]);
    compare(box.x, 40, "the box is still at the rect");
    checkProbe("while the box is at the rect");
    tryCompare(scope, "settledCount", 1);
    checkProbe("once settled");
  }

  function test_null_opens_from_the_whole_frame() {
    const scope = make();
    const box = harness.boxOf(scope.frame);
    scope.frame.open(null);
    compare(box.x, 0);
    compare(box.y, 0);
    compare(box.width, scope.frame.width);
    compare(box.height, scope.frame.height);
    tryCompare(scope, "settledCount", 1);
  }

  function test_collapse_shrinks_into_from_closes_once_and_returns_focus() {
    const scope = make();
    const from = [100, 60, 120, 80];
    const box = harness.boxOf(scope.frame);
    scope.frame.open(from);
    tryCompare(scope, "settledCount", 1);
    verify(scope.frame.activeFocus, "the frame takes the keyboard");
    scope.frame.collapse();
    tryCompare(box, "x", from[0]);
    tryCompare(box, "width", from[2]);
    tryCompare(scope, "closedCount", 1);
    wait(200);
    compare(scope.closedCount, 1, "closed once");
    compare(scope.frame.visible, false, "hidden once shrunk");
    verify(scope.before.activeFocus, "focus is back on the item focused before");
  }

  function test_a_click_outside_collapses_it() {
    const scope = make();
    scope.frame.open(null);
    tryCompare(scope, "settledCount", 1);
    scope.frame.inset = 40;
    tryCompare(harness.boxOf(scope.frame), "x", 40);
    mouseClick(scope, 10, 10);
    tryCompare(scope, "closedCount", 1);
  }

  function test_a_click_inside_does_not() {
    const scope = make();
    scope.frame.open(null);
    tryCompare(scope, "settledCount", 1);
    mouseClick(scope, 300, 200);
    wait(300);
    compare(scope.closedCount, 0);
    compare(scope.frame.shown, true);
  }

  function test_the_inside_sink_shows_an_arrow() {
    const scope = make();
    const box = harness.boxOf(scope.frame);
    const sink = box.children.find(child => child.objectName === "insideSink");
    verify(sink, "the inside sink");
    compare(sink.cursorShape, Qt.ArrowCursor);
  }

  Component {
    id: holderComp

    FocusScope {
      id: scope

      property alias frame: frame
      property alias before: before
      property alias holder: holder

      width: 600
      height: 400

      Item {
        id: before
        focus: true
      }

      ExpandFrame {
        id: frame
        anchors.fill: parent
        focusHolder: holder

        Item {
          id: holder
          anchors.fill: parent
          focus: false
        }
      }
    }
  }

  Component {
    id: loneComp

    FocusScope {
      id: scope

      property alias frame: frame

      width: 600
      height: 400

      ExpandFrame {
        id: frame
        anchors.fill: parent
      }
    }
  }

  function test_collapse_gives_the_keys_to_the_scope_it_sits_in() {
    harness.configure({});
    const scope = createTemporaryObject(loneComp, root);
    verify(scope);
    scope.forceActiveFocus();
    scope.frame.open(null);
    tryVerify(() => scope.frame.activeFocus);
    scope.frame.collapse();
    verify(scope.activeFocus);
    verify(!scope.frame.activeFocus);
  }

  function test_focus_holder_takes_the_keys_on_open_and_collapse_returns_them() {
    harness.configure({});
    const scope = createTemporaryObject(holderComp, root);
    scope.forceActiveFocus();
    verify(scope.before.activeFocus, "focus starts on the item before");
    scope.frame.open(null);
    tryVerify(() => scope.holder.activeFocus, 1000, "the holder has the keys after the tick");
    tryCompare(scope.frame, "shown", true);
    scope.frame.collapse();
    verify(scope.before.activeFocus, "the item before has them back");
  }
}
