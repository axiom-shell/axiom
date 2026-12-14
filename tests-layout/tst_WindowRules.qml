import QtQuick
import QtTest
import qs.config
import qs.services.core
import qs.services.compositor
import qs.services.ui
import qs.components.views.WindowRules

// Settings › Window rules' body over the stub WindowRulesManager (an editor
// double that records its calls) and the stub SettingsManager's page: a
// tile's click grows the popup and Escape shrinks it and gives the keys back
// (a second Escape leaves the detail), a new selection while it is shown
// swaps without reopening, an edit that keeps the selection never reopens it,
// Discard closes it before the editor resets, and a selection that goes
// stale closes it. The popup's content runs on a sparse schema and logs
// TypeErrors: the cases check the frame and the inspector key, never the
// content.
TestCase {
  id: root

  name: "WindowRules"
  when: windowShown
  visible: true
  width: 900
  height: 600

  readonly property var fixtureSchema: ({
      "definitions": {
        "WindowRule": {
          "properties": {
            "icon": {
              "type": "string",
              "default": "select_window"
            },
            "window": {
              "properties": {}
            },
            "shell": {
              "properties": {}
            }
          }
        }
      },
      "properties": {
        "WindowRules": {
          "properties": {
            "switches": {
              "title": "Built-in rules",
              "description": "Rules axiom ships.",
              "properties": {
                "pictureInPicture": {
                  "type": "boolean",
                  "title": "Picture in picture",
                  "description": "Float video pop-outs."
                }
              }
            }
          }
        }
      }
    })

  Harness {
    id: harness
  }

  Component {
    id: scopeComp

    FocusScope {
      id: scope

      property alias body: body
      property int outerEscapes: 0

      width: 900
      height: 600
      focus: true
      Keys.onEscapePressed: scope.outerEscapes++

      WindowRules {
        id: body
        anchors.fill: parent
      }
    }
  }

  function rule(id) {
    return {
      "id": id,
      "name": id,
      "icon": "select_window",
      "enabled": true,
      "windows": [
        {
          "conditions": [
            {
              "field": "appId",
              "op": "is",
              "value": "a"
            }
          ]
        }
      ],
      "window": {},
      "shell": {}
    };
  }

  function make() {
    harness.configure({});
    ConfigManager.configSchema = root.fixtureSchema;
    const editor = WindowRulesManager.editor;
    editor.rules = [root.rule("a"), root.rule("b")];
    editor.select(0);
    editor.calls = [];
    SettingsManager.page.closeInspector();
    const scope = createTemporaryObject(scopeComp, root);
    verify(scope);
    scope.forceActiveFocus();
    return scope;
  }

  function frameOf(scope) {
    return harness.findAll(scope, it => it.objectName === "frame")[0];
  }

  function homeOf(scope) {
    return harness.findAll(scope, it => it.objectName === "home")[0];
  }

  function open(scope, id) {
    const home = root.homeOf(scope);
    home.openRequested("rule:" + id, home.rectOf("rule:" + id));
    tryCompare(root.frameOf(scope), "shown", true);
  }

  function test_a_tile_click_grows_the_popup_and_escape_gives_the_keys_back() {
    const scope = root.make();
    const frame = root.frameOf(scope);
    root.open(scope, "a");
    compare(SettingsManager.page.inspector, "rule");
    tryCompare(frame, "activeFocus", true);
    keyClick(Qt.Key_Escape);
    tryCompare(frame, "shown", false);
    tryCompare(SettingsManager.page, "inspector", "");
    tryCompare(scope.body, "activeFocus", true);
    verify(!frame.activeFocus, "the shrunk frame gave the keys up");
    keyClick(Qt.Key_Escape);
    compare(scope.outerEscapes, 1);
  }

  function test_a_new_selection_while_shown_swaps_without_reopening() {
    const scope = root.make();
    const frame = root.frameOf(scope);
    root.open(scope, "a");
    const spy = createTemporaryObject(spyComp, root, {
      "target": frame,
      "signalName": "shownChanged"
    });
    WindowRulesManager.editor.editRule(1);
    compare(WindowRulesManager.editor.selectedId, "b");
    compare(spy.count, 0);
    compare(frame.from, root.homeOf(scope).rectOf("rule:b"));
  }

  function test_an_edit_that_keeps_the_selection_never_reopens() {
    const scope = root.make();
    const frame = root.frameOf(scope);
    root.open(scope, "a");
    const shown = createTemporaryObject(spyComp, root, {
      "target": frame,
      "signalName": "shownChanged"
    });
    const closed = createTemporaryObject(spyComp, root, {
      "target": frame,
      "signalName": "closed"
    });
    const editor = WindowRulesManager.editor;
    editor.selected = Object.assign({}, editor.selected);
    wait(100);
    compare(shown.count, 0);
    compare(closed.count, 0);
    verify(frame.shown);
  }

  function test_discard_closes_the_popup_before_the_reset() {
    const scope = root.make();
    const frame = root.frameOf(scope);
    root.open(scope, "a");
    scope.body.reset();
    compare(WindowRulesManager.editor.inspectorAtReset, "");
    tryCompare(frame, "shown", false);
  }

  function test_a_stale_selection_closes_the_popup() {
    const scope = root.make();
    const frame = root.frameOf(scope);
    root.open(scope, "a");
    WindowRulesManager.editor.selectedId = "";
    compare(SettingsManager.page.inspector, "");
    tryCompare(frame, "shown", false);
  }

  Component {
    id: spyComp

    SignalSpy {}
  }
}
