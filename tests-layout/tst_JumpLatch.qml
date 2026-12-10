import QtQuick
import QtTest
import qs.components.hosts.popout

// JumpLatch: over the real ScreenEdgeManager (the layout tree's stubs, no
// outputs: the away trigger is not driven). An active, occupied host jumps at
// a fullscreen change (`jumping` rises with it, `snapping` pulses, `jumping`
// drops a tick later); a closing one keeps its old latch; a closed one follows
// at once.
TestCase {
  id: root

  name: "JumpLatch"
  when: windowShown

  property bool fullscreenNow: false
  property var log: []

  Harness {
    id: harness
  }

  Component {
    id: jumpComp

    JumpLatch {
      id: jump

      fullscreenNow: root.fullscreenNow
      onJumpingChanged: root.log = root.log.concat(["jumping " + jump.jumping])
      onSnappingChanged: root.log = root.log.concat(["snapping " + jump.snapping])

      // As a host's `_fromEdge` is
      property ClosedLatch latch: ClosedLatch {
        source: root.fullscreenNow
        closed: !jump.occupied || jump.snapping
      }

      // As a free menu's `_slideFrom` is: closed on `!shown || snapping`
      property bool shown: false
      property ClosedLatch shownLatch: ClosedLatch {
        source: root.fullscreenNow
        closed: !jump.shown || jump.snapping
      }
    }
  }

  function initTestCase() {
    harness.configure({});
  }

  function init() {
    root.fullscreenNow = false;
    root.log = [];
  }

  function test_a_occupied_and_active() {
    const jump = createTemporaryObject(jumpComp, root, {
      "occupied": true,
      "active": true
    });
    compare(jump.fullscreen, false);
    compare(jump.latch.value ?? false, false);
    root.fullscreenNow = true;
    compare(root.log, ["jumping true"]);
    compare(jump.latch.value ?? false, false);
    tryCompare(jump, "jumping", false);
    compare(root.log, ["jumping true", "snapping true", "snapping false", "jumping false"]);
    compare(jump.fullscreen, true);
    compare(jump.latch.value, true);
  }

  function test_b_occupied_not_active() {
    const jump = createTemporaryObject(jumpComp, root, {
      "occupied": true,
      "active": false
    });
    root.fullscreenNow = true;
    wait(50);
    compare(root.log, []);
    compare(jump.fullscreen, false);
  }

  function test_c_not_occupied() {
    const jump = createTemporaryObject(jumpComp, root, {
      "occupied": false,
      "active": false
    });
    root.fullscreenNow = true;
    compare(jump.fullscreen, true);
    wait(50);
    compare(root.log, []);
  }

  function test_d_free_menu_shaped() {
    const jump = createTemporaryObject(jumpComp, root, {
      "occupied": true,
      "active": true,
      "shown": true
    });
    compare(jump.shownLatch.value ?? false, false);
    root.fullscreenNow = true;
    compare(jump.shownLatch.value ?? false, false);
    tryCompare(jump, "jumping", false);
    compare(jump.shownLatch.value, true);
  }
}
