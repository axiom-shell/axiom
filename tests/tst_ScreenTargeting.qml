import QtQuick
import QtTest
import qs.components.methods
import "flat/ScreenTargeting.js" as Rows

TestCase {
  id: test
  name: "ScreenTargeting"

  // screensFor's contract rows (tests/flat/ScreenTargeting.js)
  EngineRows {
    id: rows
    testCase: test
    facade: ScreenTargeting
    fixtures: fixtures
    rows: Rows.rows
  }

  // The fixture the rows start from
  QtObject {
    id: fixtures

    // No target, General's mode focused, two outputs, HDMI-1 in focus
    function twoScreens() {
      return {
        "target": null,
        "general": {
          "mode": "focused"
        },
        "outputs": ["DP-1", "HDMI-1"],
        "primary": "DP-1",
        "focused": "HDMI-1"
      };
    }
  }

  function test_rows_data() {
    return rows.data();
  }

  function test_rows(data) {
    rows.run(data);
  }

  // Every target shape x General's mode x outputs x focus x primary (390
  // cells, each tag unique)
  function test_every_output_is_whole_data() {
    const targets = [null, undefined,
      {
        "mode": "inherit"
      },
      {
        "mode": "primary"
      },
      {
        "mode": "focused"
      },
      {
        "mode": "all"
      },
      {
        "mode": "named",
        "names": ["DP-1"]
      },
      {
        "mode": "named",
        "names": ["HDMI-1", "DP-1"]
      },
      {
        "mode": "named",
        "names": ["DP-9"]
      },
      {
        "mode": "named",
        "names": []
      }
    ];
    const cells = [];
    for (const outputs of [[], ["DP-1"], ["DP-1", "HDMI-1"]]) {
      const primaries = outputs.length === 2 ? ["DP-1", "HDMI-1"] : [outputs.includes("DP-1") ? "DP-1" : ""];
      for (const primary of primaries) {
        for (const focused of outputs.concat(["DP-9", ""])) {
          for (const general of ["primary", "focused", "all"]) {
            for (const target of targets) {
              cells.push({
                "tag": `${JSON.stringify(target)}|${general}|${outputs.join(",")}|${primary}|${focused}`,
                "input": {
                  "target": target,
                  "general": {
                    "mode": general
                  },
                  "outputs": outputs,
                  "primary": primary,
                  "focused": focused
                }
              });
            }
          }
        }
      }
    }
    return cells;
  }

  // Each answer has its five keys and stays within the outputs, the
  // screens it is built on and the names it was given
  function test_every_output_is_whole(data) {
    const {
      outputs,
      primary,
      focused
    } = data.input;
    const out = ScreenTargeting.screensFor(data.input);
    const ids = ["ownMode", "inheritsGeneral", "everyScreen", "primaryScreen", "namedConnected", "namedFallsBackToPrimary", "targetIsFocused", "focusedFallsBackToPrimary", "targetIsFirstScreen", "noScreen"];
    compare(Object.keys(out).sort().join(","), "mode,rules,screens,screensShowing,targetScreenName");
    verify(out.screens.every(name => outputs.includes(name)), "screens within outputs");
    verify(out.screensShowing.every(name => out.screens.includes(name) || name === out.targetScreenName), "screensShowing within screens and the target");
    verify(out.screens.includes(out.targetScreenName) || [focused, primary, ""].includes(out.targetScreenName), "target is a screen, the focused, the primary or none");
    if (outputs.length > 0)
      verify(outputs.includes(out.targetScreenName), "target is an output");
    else
      compare(out.screens.length + out.screensShowing.length + out.targetScreenName.length, 0, "nothing without outputs");
    if (out.mode === "named")
      compare(out.screensShowing, out.screens, "named shows on every screen it is built on");
    for (const field of ["mode", "screens", "targetScreenName"])
      verify(ids.includes(out.rules[field]), `rules.${field} is a rule id`);
  }
}
