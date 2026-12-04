import QtQuick
import QtTest

// GoldenMatrix's four paths over a stand-in test case: no golden recorded
// yet, a group missing from the golden, a stale key (case count), and a differing value; equal data
// records no failure. The stand-in throws on a failed verify or compare as
// QtTest does.
TestCase {
  id: root

  name: "GoldenMatrix"

  // Records the failures reported to it and throws as QtTest does
  QtObject {
    id: standIn

    property var calls: []
    readonly property string name: "GoldenStandIn"

    function fail(message) {
      calls.push(message);
      throw new Error("QtQuickTest::fail");
    }

    function verify(ok, message) {
      if (!ok)
        fail(message);
    }

    function compare(actual, expected, message) {
      if (actual !== expected)
        fail(message);
    }

    function skip(message) {
      calls.push("skip " + message);
      throw new Error("QtQuickTest::skip");
    }
  }

  GoldenMatrix {
    id: golden

    testCase: standIn
  }

  // The messages the stand-in was told of while check(all, expected) ran
  function failuresOf(all, expected) {
    standIn.calls = [];
    try {
      golden.check(all, expected);
    } catch (e) {}
    return standIn.calls;
  }

  function test_no_golden_yet() {
    compare(root.failuresOf({
      "g": {
        "k": "1"
      }
    }, null), ["GoldenStandIn: no golden recorded yet"]);
  }

  function test_group_missing() {
    compare(root.failuresOf({
      "g": {
        "k": "1"
      }
    }, {
      "h": {
        "k": "1"
      }
    }), ["no expected g"]);
  }

  function test_value_differs() {
    const out = root.failuresOf({
      "g": {
        "k": "1"
      }
    }, {
      "g": {
        "k": "2"
      }
    });
    compare(out.length, 1);
    verify(out[0].startsWith("1 cases differ:"), out[0]);
    verify(out[0].includes("g k"), out[0]);
  }

  // The recording path (GoldenMatrix's @@MATRIX logging) isn't reachable from
  // the stand-in: it reads RepoFiles.recording
  function test_case_count() {
    const out = root.failuresOf({
      "g": {
        "k": "1"
      }
    }, {
      "g": {
        "k": "1",
        "j": "2"
      }
    });
    compare(out.length, 1);
    verify(out[0].includes("g: case count"), out[0]);
  }

  function test_equal_values() {
    compare(root.failuresOf({
      "g": {
        "k": "1"
      }
    }, {
      "g": {
        "k": "1"
      }
    }), []);
  }
}
