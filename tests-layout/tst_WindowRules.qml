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
// Remove and Discard wait for the shrink before the editor call, and a
// selection that goes stale closes it. The popup's content runs on a sparse schema and logs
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
    editor.resetTo = null;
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
    editor.rules = editor.rules.map(rule => Object.assign({}, rule, {
        "name": rule.name + "!"
      }));
    wait(100);
    compare(shown.count, 0);
    compare(closed.count, 0);
    verify(frame.shown);
  }

  function callsOf(name) {
    return WindowRulesManager.editor.calls.filter(call => call[0] === name);
  }

  function test_discard_waits_for_the_shrink() {
    const scope = root.make();
    const frame = root.frameOf(scope);
    root.open(scope, "a");
    scope.body.reset();
    verify(!frame.shown);
    compare(root.callsOf("reset").length, 0);
    wait(Appearance.animNormal / 2);
    compare(root.callsOf("reset").length, 0);
    verify(frame.visible);
    tryCompare(frame, "visible", false);
    compare(root.callsOf("reset").length, 1);
    compare(WindowRulesManager.editor.inspectorAtReset, "");
  }

  function test_remove_waits_for_the_shrink() {
    const scope = root.make();
    const frame = root.frameOf(scope);
    WindowRulesManager.editor.editRule(1);
    tryCompare(frame, "shown", true);
    const header = harness.findAll(scope, it => it.removeTooltip !== undefined)[0];
    verify(header);
    header.remove();
    compare(root.callsOf("remove").length, 0);
    verify(!frame.shown);
    tryCompare(frame, "visible", false);
    compare(WindowRulesManager.editor.calls.filter(call => call[0] === "remove"), [["remove", 1]]);
    compare(SettingsManager.page.inspector, "");
  }

  function test_discard_of_a_new_rule_leaves_no_popup() {
    const scope = root.make();
    const frame = root.frameOf(scope);
    const editor = WindowRulesManager.editor;
    const kept = [root.rule("a"), root.rule("b")];
    editor.rules = kept.concat([root.rule("new")]);
    editor.resetTo = kept;
    editor.editRule(2);
    tryCompare(frame, "shown", true);
    scope.body.reset();
    tryCompare(frame, "visible", false);
    const shown = createTemporaryObject(spyComp, root, {
      "target": frame,
      "signalName": "shownChanged"
    });
    wait(2 * Appearance.animNormal);
    compare(shown.count, 0);
    verify(!frame.visible);
    compare(SettingsManager.page.inspector, "");
  }

  function test_a_stale_selection_closes_the_popup() {
    const scope = root.make();
    const frame = root.frameOf(scope);
    root.open(scope, "a");
    WindowRulesManager.editor.rules = [];
    compare(SettingsManager.page.inspector, "");
    tryCompare(frame, "shown", false);
  }

  Component {
    id: spyComp

    SignalSpy {}
  }
}
