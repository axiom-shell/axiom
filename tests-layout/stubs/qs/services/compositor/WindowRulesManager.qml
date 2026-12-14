pragma Singleton
import QtQuick
import qs.services.core
import qs.services.ui

// Stand-in for the shell's WindowRulesManager in the layout harness: an editor
// double a test drives, which records its calls ([name, ...args] in
// `editor.calls`). A test sets `rules`, `selectedIndex` and `switches` as the
// real editor's draft would; `selected` and `selectedId` follow as the
// editor's do, `select` clamps and `editRule` opens the popup as the real ones
// do, and `reset` notes the page's inspector key at the time it was called
// and, when `resetTo` is set, reloads the draft to it as the real one does.
QtObject {
  id: root

  property var state: ({
      "running": true
    })
  readonly property QtObject editor: QtObject {
    id: ed

    property var rules: []
    property int selectedIndex: 0
    readonly property var selected: ed.rules[ed.selectedIndex] ?? null
    readonly property string selectedId: ed.selected?.id ?? ""
    property var switches: ({})
    property var builtinRules: ({})
    property var report: ({
        "issues": [],
        "rules": []
      })
    property bool isDirty: false
    property var calls: []
    property string inspectorAtReset: "unset"
    property var resetTo: null

    function _note(name, args) {
      ed.calls = ed.calls.concat([[name].concat(args)]);
    }

    function ensureLoaded() {
    }

    function acquire(owner) {
    }

    function release(owner) {
    }

    function select(index) {
      ed._note("select", [index]);
      ed.selectedIndex = Math.max(0, Math.min(index, ed.rules.length - 1));
    }

    function editRule(index) {
      ed.select(index);
      SettingsManager.page.openInspector("rule");
    }

    function add() {
      ed._note("add", []);
    }

    function save() {
      ed._note("save", []);
    }

    function remove(index) {
      ed._note("remove", [index]);
    }

    function reset() {
      ed.inspectorAtReset = SettingsManager.page.inspector;
      ed._note("reset", []);
      if (ed.resetTo) {
        ed.rules = ed.resetTo;
        ed.selectedIndex = Math.max(0, Math.min(ed.selectedIndex, ed.rules.length - 1));
      }
    }

    function openCount(index) {
      return 0;
    }

    function changed(index) {
      return false;
    }

    function issueText(issue) {
      return "";
    }

    function setEnabled(index, on) {
      ed._note("setEnabled", [index, on]);
    }

    function switchField(key) {
      return ConfigManager.configSchema.properties.WindowRules.properties.switches.properties[key];
    }

    function switchEnabled(key) {
      return ed.switches[key] === true;
    }

    function setSwitchEnabled(key, enabled) {
      ed._note("setSwitchEnabled", [key, enabled]);
    }

    function setSwitch(path, value) {
      ed._note("setSwitch", [path, value]);
    }

    function duplicate(index) {
      ed._note("duplicate", [index]);
    }

    function copySwitch(key) {
      ed._note("copySwitch", [key]);
    }

    function move(from, to) {
      ed._note("move", [from, to]);
    }

    function set(path, value) {
      ed._note("set", [path, value]);
    }

    function addKind() {
    }

    function removeKind(k) {
    }

    function addCondition(k) {
    }

    function removeCondition(k, c) {
    }

    function setCondition(k, c, field, value) {
    }

    function addApp(desktopId) {
    }

    function addKindFromWindow(id) {
    }

    function addRuleForApp(desktopId) {
      ed._note("addRuleForApp", [desktopId]);
    }
  }

  function applyNow(ruleId, callback) {
    root.editor._note("applyNow", [ruleId]);
  }

  function newFromFocused() {
    root.editor._note("newFromFocused", []);
  }

  function newFromWindow(id) {
    root.editor._note("newFromWindow", [id]);
  }

  function windows(callback) {
    callback([]);
  }

  function apps(query) {
    return [];
  }

  function windowDetail(window) {
    return "";
  }

  function appOption(desktopId) {
    return {
      "value": desktopId,
      "label": desktopId
    };
  }
}
