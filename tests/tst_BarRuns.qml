import QtQuick
import QtTest
import qs.components.methods.bar
import "bar/Fixtures.js" as Fixtures

// Where a bar section's backgrounds and marks go (BarRuns)
TestCase {
  name: "BarRuns"

  function test_context() {
    const c = Fixtures.runLook("slant", "powerline", true);
    compare([c.grouping, c.opaque, c.thickness, c.looseGap], ["powerline", true, 30, 6]);
    compare(Fixtures.runLook("slant", "merged").looseGap, 0, "no loose gap off a powerline");
  }

  function test_segment_at_is_the_shapes() {
    const c = Fixtures.runLook("arrow", "powerline");
    const place = {
      "index": 1,
      "count": 3
    };
    compare(BarRuns.segmentAt(c, place, 14), BarShapes.segment({
      "shape": c.shape,
      "grouping": "powerline",
      "opaque": false,
      "index": 1,
      "count": 3,
      "thickness": 30,
      "content": 14
    }));
    compare(BarRuns.segmentAt(c, null, 14), BarShapes.segment({
      "shape": c.shape,
      "grouping": "powerline",
      "opaque": false,
      "index": 0,
      "count": 1,
      "thickness": 30,
      "content": 14
    }), "alone");
    compare(BarRuns.segmentAt(c, null), BarShapes.segment({
      "shape": c.shape,
      "grouping": "powerline",
      "opaque": false,
      "index": 0,
      "count": 1,
      "thickness": 30,
      "content": 30
    }), "no content given: the bar's thickness");
  }

  // A run's last widget carries on past it only where the run goes on into
  // the next section (a middle place) and that end joins
  function test_reach_on() {
    compare(BarRuns.reachOn({
      "index": 1,
      "count": 3
    }, true, 12), 12);
    compare(BarRuns.reachOn({
      "index": 2,
      "count": 3
    }, true, 12), 0, "its last place: the run ends");
    compare(BarRuns.reachOn({
      "index": 1,
      "count": 3
    }, false, 12), 0, "not joined");
    compare(BarRuns.reachOn(null, true, 12), 0, "no place");
  }

  function test_run_background() {
    const c = Fixtures.runLook("slant", "merged");
    // Widgets 0..2 in one run, carried on from the section before and into
    // the next (places 1..3 of 5)
    const run = {
      "start": 0,
      "count": 3,
      "members": [0, 1, 2]
    };
    const places = [1, 2, 3].map(i => ({
          "index": i,
          "count": 5
        }));
    const b = BarRuns.runBackground({
      "runLook": c,
      "run": run,
      "places": places,
      "offsets": [0, 40, 90],
      "sizes": [36, 46, 30],
      "endChain": true,
      "endJoinReach": 8
    });
    compare([b.first, b.last, b.startCap, b.endCap, b.startOpen, b.endOpen, b.reach, b.start, b.end], [0, 2, "flat", "flat", true, true, 8, 0, 128]);
    // A run alone in its section: its own caps, closed, no reach
    const alone = [0, 1, 2].map(i => ({
          "index": i,
          "count": 3
        }));
    const a = BarRuns.runBackground({
      "runLook": c,
      "run": run,
      "places": alone,
      "offsets": [0, 40, 90],
      "sizes": [36, 46, 30],
      "endChain": true,
      "endJoinReach": 8
    });
    compare([a.startCap, a.endCap, a.startOpen, a.endOpen, a.reach, a.end], ["slant", "slant", false, false, 0, 120]);
  }

  // A mark in each gap between shown widgets, and after the last where the
  // section joins the next; never beside a divider, never after a spacer
  function test_marks() {
    const m = BarRuns.marks([20, 0, 30, 10, 40], [false, false, false, true, false], [false, false, false, false, false], false);
    compare(m.map(s => s.shown), [true, false, false, false, false]);
    const joined = BarRuns.marks([20, 30], [false, false], [false, false], true);
    compare(joined.map(s => [s.shown, s.joined]), [[true, false], [true, true]]);
    // A spacer last: the mark goes after the widget before it, not the spacer
    const spaced = BarRuns.marks([20, 50], [false, false], [false, true], true);
    compare(spaced.map(s => [s.shown, s.joined]), [[true, false], [false, false]]);
    compare(BarRuns.marks([], [], [], true), []);
  }
}
