import QtQuick
import QtTest
import qs.components.methods

TestCase {
  name: "BuildOrder"

  QtObject {
    id: heldPage
    property bool buildHeld: true
  }

  QtObject {
    id: probe
    property var queue: []
    readonly property int pending: BuildOrder.runnable(probe.queue)
  }

  function labels(queue) {
    return queue.map(entry => entry.label);
  }

  function queued(entries) {
    return entries.slice();
  }

  // The visible owner's job goes first, else the head
  function test_next_prefers_visible() {
    const queue = queued([
      {
        "label": "hidden",
        "owner": {
          "visible": false
        }
      },
      {
        "label": "shown",
        "owner": {
          "visible": true
        }
      }
    ]);
    compare(BuildOrder.next(queue).label, "shown");
    compare(BuildOrder.next([queue[0]]).label, "hidden");
  }

  // A held entry (its holder's `buildHeld`) is skipped, wherever it stands
  function test_next_skips_held() {
    const held = {
      "buildHeld": true
    };
    const queue = queued([
      {
        "label": "held",
        "holder": held
      },
      {
        "label": "free",
        "holder": {
          "buildHeld": false
        }
      },
      {
        "label": "none"
      }
    ]);
    compare(BuildOrder.next(queue).label, "free");
    held.buildHeld = false;
    compare(BuildOrder.next(queue).label, "held");
  }

  // Every entry held: nothing to run
  function test_next_null_when_all_held() {
    const held = {
      "buildHeld": true
    };
    const queue = queued([
      {
        "label": "a",
        "holder": held
      },
      {
        "label": "b",
        "holder": held
      }
    ]);
    compare(BuildOrder.next(queue), null);
    compare(BuildOrder.next([]), null);
  }

  // `runnable` counts the entries that aren't held
  function test_runnable_counts_unheld() {
    const held = {
      "buildHeld": true
    };
    const queue = queued([
      {
        "label": "a",
        "holder": held
      },
      {
        "label": "b"
      },
      {
        "label": "c",
        "holder": {
          "buildHeld": false
        }
      }
    ]);
    compare(BuildOrder.runnable(queue), 2);
    compare(BuildOrder.runnable([]), 0);
    held.buildHeld = false;
    compare(BuildOrder.runnable(queue), 3);
  }

  // The holder is the nearest ancestor (from the item itself) with a `buildHeld`
  function test_holder_of_walks_parents() {
    const page = {
      "buildHeld": true,
      "parent": null
    };
    const mid = {
      "parent": page
    };
    const leaf = {
      "parent": mid
    };
    compare(BuildOrder.holderOf(leaf), page);
    compare(BuildOrder.holderOf(page), page);
    compare(BuildOrder.holderOf({
      "parent": null
    }), null);
    compare(BuildOrder.holderOf(null), null);
  }

  // `pending`, a binding over `runnable` as BuildQueueManager's, follows a real holder's `buildHeld`
  function test_runnable_binding_follows_holder() {
    probe.queue = [
      {
        "label": "a",
        "holder": heldPage
      }
    ];
    compare(probe.pending, 0);
    heldPage.buildHeld = false;
    compare(probe.pending, 1);
    heldPage.buildHeld = true;
    compare(probe.pending, 0);
  }
}
