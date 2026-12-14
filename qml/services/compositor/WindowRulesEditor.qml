pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.config
import qs.components.methods
import qs.services.core
import qs.services.ui

// The editor behind Settings › Window rules (WindowRulesManager.editor): a draft of
// the WindowRules section, the selected rule, the edits, and the problems
// Go finds in it (compositor.checkRules on the draft, 300 ms after the last
// edit; the saved rules' are compositor.state's), and how many open windows
// each rule's conditions match (windowRules.match on the draft, while the
// body holds the editor: acquire/release), and the built-ins' rules for
// their tiles (windowRules.builtin, while the body holds the editor). Unsaved rules are never shown to
// the compositor: no preview.
// Not a singleton: WindowRulesManager owns it.
QtObject {
  id: root

  // -- The draft --
  readonly property var rules: _draft.local?.rules ?? []
  readonly property bool isDirty: _draft.isDirty
  // The draft's built-in switches (WindowRules.switches)
  readonly property var switches: _draft.local?.switches ?? ({})
  // The built-ins as rules, for their tiles: switch key → the rule
  // WindowRulesManager.builtin gives ({ icon, windows, window, shell });
  // absent while unknown. Filled while a body holds the editor
  readonly property var builtinRules: root._builtinRules

  property int selectedIndex: 0
  readonly property var selected: rules[selectedIndex] ?? null
  readonly property string selectedId: selected?.id ?? ""

  // The open windows each draft rule matches ([{ rule, windows }], the
  // draft's order), null until known
  property var _matches: null

  // How many open windows the rule at `index` matches now
  function openCount(index) {
    return WindowRuleIssues.countOf(root._matches, root.rules[index]?.id, index);
  }

  // The body takes the editor: the count runs until it lets go
  function acquire(owner) {
    root._counting.set(owner, true);
  }

  function release(owner) {
    root._counting.drop(owner);
  }

  // The problems and per-rule facts to show ({ issues, rules },
  // WindowRuleIssues): the draft's while it differs from what's saved (or
  // the saved rules' report isn't known), else the compositor's
  readonly property var report: {
    const saved = WindowRulesManager.savedReport;
    if (root._draftReport !== null && (_draft.isDirty || saved === null))
      return root._draftReport;
    return saved ?? ({
        "issues": [],
        "rules": []
      });
  }

  // Loads the draft unless it holds unsaved edits (the body is rebuilt
  // whenever the overlay reopens)
  function ensureLoaded() {
    _draft.loadIfStale();
  }

  function save() {
    EditsManager.commitTyping();
    return _draft.save();
  }

  function reset() {
    root._load();
  }

  function select(index) {
    EditsManager.commitTyping();
    root.selectedIndex = Math.max(0, Math.min(index, root.rules.length - 1));
  }

  // Opens the rule at `index` in its popup in Settings › Window rules: a
  // tile's click and every rule added (New rule, a copy, Copy as rule, a rule
  // from a window)
  function editRule(index) {
    root.select(index);
    SettingsManager.page.openInspector("rule");
  }

  // Whether a rule differs from its saved version (matched by id)
  function changed(index) {
    const item = root.rules[index];
    const saved = (_draft.saved?.rules ?? []).find(r => r.id === item?.id);
    return !saved || !Utils.deepEqual(saved, item);
  }

  // A new rule, last (lowest priority), selected
  function add() {
    const name = I18n.tr("New rule");
    root._addRule(name, {
      "windows": [
        {
          "conditions": [root._newCondition()]
        }
      ]
    });
  }

  // A new rule, last and selected, from what a window gave
  // (WindowRulesManager.fromWindow's result): named after its installed
  // app, else its title, else its app id
  function addRuleFrom(result) {
    if (!result?.kind)
      return;
    const window = result.window ?? ({});
    const name = (window.appId ? DesktopEntries.heuristicLookup(window.appId)?.name : "") || window.title || window.appId || I18n.tr("New rule");
    root._addRule(name, {
      "windows": [result.kind]
    });
  }

  // A new rule, last and selected, for an installed app (its desktop file
  // name), named after it
  function addRuleForApp(desktopId) {
    root._addRule(WindowRulesManager.appOption(desktopId).label, {
      "windows": [root._appKind(desktopId)]
    });
  }

  // Adds a kind to the rule `ruleId` (found by id: the selection may have
  // moved since a picker opened); a kind still the new-rule placeholder
  // (one empty app id condition) is replaced
  function addKindFrom(ruleId, kind) {
    const rule = root._local()?.rules.find(r => r.id === ruleId);
    if (!rule || !kind)
      return;
    EditsManager.commitTyping();
    const last = rule.windows[rule.windows.length - 1];
    const placeholder = last && last.conditions.length === 1 && last.conditions[0].field === "appId" && last.conditions[0].op === "is" && last.conditions[0].value === "";
    if (placeholder)
      rule.windows.splice(rule.windows.length - 1, 1);
    rule.windows.push(kind);
    root._apply();
  }

  // Add from open window: a kind from the window `windowId` for the rule
  // selected now
  function addKindFromWindow(windowId) {
    const ruleId = root.selectedId;
    WindowRulesManager.fromWindow(windowId, result => {
      if (result)
        root.addKindFrom(ruleId, result.kind);
    });
  }

  // Add app: a kind for an installed app, for the rule selected now
  function addApp(desktopId) {
    root.addKindFrom(root.selectedId, root._appKind(desktopId));
  }

  // The copy goes under the rule, selected
  function duplicate(index) {
    EditsManager.commitTyping();
    const local = root._local();
    const source = local.rules[index];
    if (!source)
      return;
    const copy = Utils.clone(source);
    copy.id = Utils.newId(source.id, local.rules);
    copy.name = I18n.tr("{0} (copy)", source.name);
    local.rules.splice(index + 1, 0, copy);
    root._apply();
    root.editRule(index + 1);
  }

  function remove(index) {
    EditsManager.commitTyping();
    const local = root._local();
    if (!local.rules[index])
      return;
    const selectedId = root.selectedId;
    local.rules.splice(index, 1);
    root._apply();
    const kept = local.rules.findIndex(rule => rule.id === selectedId);
    root.selectedIndex = Math.max(0, kept >= 0 ? kept : Math.min(index, local.rules.length - 1));
  }

  // Moves the rule at `from` to before row `to` (the count: after the
  // last), counted as if it were still in place: dropped where it was,
  // nothing moves. The selection follows the moved rule
  function move(from, to) {
    if (to === from || to === from + 1)
      return;
    EditsManager.commitTyping();
    const rules = root._local().rules;
    const selectedId = root.selectedId;
    const [moved] = rules.splice(from, 1);
    rules.splice(to > from ? to - 1 : to, 0, moved);
    root._apply();
    root.selectedIndex = Math.max(0, rules.findIndex(rule => rule.id === selectedId));
  }

  function setEnabled(index, on) {
    const rule = root._local().rules[index];
    if (!rule || rule.enabled === on)
      return;
    rule.enabled = on;
    root._apply();
  }

  // Sets a key of the selected rule: `path` a key or a list of keys into it
  // (["window", "size", "width"])
  function set(path, value) {
    const rule = root._local().rules[root.selectedIndex];
    if (!rule)
      return;
    const keys = Array.isArray(path) ? path : [path];
    let target = rule;
    for (const key of keys.slice(0, -1)) {
      if (target[key] === null || typeof target[key] !== "object")
        target[key] = {};
      target = target[key];
    }
    const last = keys[keys.length - 1];
    if (Utils.deepEqual(target[last], value))
      return;
    if (value === undefined)
      delete target[last];
    else
      target[last] = value;
    root._apply();
  }

  // Sets a key of the built-in switches: `path` a list of keys under them
  // (["gamesSpecial", "enabled"])
  function setSwitch(path, value) {
    const local = root._local();
    if (!local?.switches)
      return;
    let target = local.switches;
    for (const key of path.slice(0, -1)) {
      if (target[key] === null || typeof target[key] !== "object")
        target[key] = {};
      target = target[key];
    }
    const last = path[path.length - 1];
    if (Utils.deepEqual(target[last], value))
      return;
    target[last] = value;
    root._apply();
    // The games switch's rule is the one built from switch values
    if (path[0] === "gamesSpecial")
      root._fetchBuiltins(["gamesSpecial"]);
  }

  // The schema entry that names and describes switch `key`
  function switchField(key) {
    const props = ConfigManager.configSchema.properties.WindowRules.properties.switches.properties;
    return key === "gamesSpecial" ? props.gamesSpecial.properties.enabled : props[key];
  }

  // Whether switch `key` is on
  function switchEnabled(key) {
    const value = root.switches[key];
    return value === true || value?.enabled === true;
  }

  // Turns switch `key` on or off
  function setSwitchEnabled(key, enabled) {
    root.setSwitch(key === "gamesSpecial" ? [key, "enabled"] : [key], enabled);
  }

  // Copy as rule: the built-in switch `key` (a WindowRules.switches key)
  // as a rule of the user's: last among the user's rules (just above the
  // built-ins, where the switch ranked), selected and unsaved,
  // with the switch turned off so it isn't done twice
  function copySwitch(key) {
    EditsManager.commitTyping();
    const draft = root._local();
    if (!draft)
      return;
    WindowRulesManager.builtin(key, draft, builtinRule => {
      if (!builtinRule)
        return;
      // The switch's own title, a schema string
      const name = I18n.tr(root.switchField(key).title);
      root._addRule(name, builtinRule);
      root.setSwitchEnabled(key, false);
    });
  }

  function addKind() {
    root._selectedRule()?.windows.push({
      "conditions": [root._newCondition()]
    });
    root._apply();
  }

  function removeKind(k) {
    EditsManager.commitTyping();
    root._selectedRule()?.windows.splice(k, 1);
    root._apply();
  }

  function addCondition(k) {
    root._selectedRule()?.windows[k]?.conditions.push(root._newCondition());
    root._apply();
  }

  function removeCondition(k, c) {
    EditsManager.commitTyping();
    root._selectedRule()?.windows[k]?.conditions.splice(c, 1);
    root._apply();
  }

  // Sets a key of a condition; a new field resets a test it doesn't allow
  // to "is"
  function setCondition(k, c, key, value) {
    const condition = root._selectedRule()?.windows[k]?.conditions[c];
    if (!condition || condition[key] === value)
      return;
    const previous = condition[key];
    condition[key] = value;
    if (key === "field") {
      // A typed text is no desktop file, and the reverse
      if ((value === "app") !== (previous === "app"))
        condition.value = "";
      const allowed = root._opSchema["x-enumShowIf"]?.[condition.op];
      if (allowed && !SchemaLayout.showIfHolds(allowed, name => condition[name]))
        condition.op = "is";
    }
    root._apply();
  }

  // An issue as the user reads it: its English message translated, its
  // arguments filled in (a field's id as its label)
  // Every message of windowrules/validate.go, so each is translated (a Go
  // test keeps the list complete):
  // I18n.tr("This rule has no id.")
  // I18n.tr("Another rule above has the same id.")
  // I18n.tr("Add at least one kind of window.")
  // I18n.tr("This kind has no conditions, so it would match every window.")
  // I18n.tr("{0} can't be tested this way.")
  // I18n.tr("A kind can test {0} only once with is, contains or matches: join them into one pattern.")
  // I18n.tr("A Steam game id is a number.")
  // I18n.tr("Enter a value.")
  // I18n.tr("Patterns can't use {0} here.")
  // I18n.tr("This pattern doesn't work: {0}")
  // I18n.tr("Give both a width and a height.")
  // I18n.tr("Pick a workspace or a special workspace, not both.")
  // I18n.tr("A workspace is a number from 1 up, or a name.")
  // I18n.tr("A special workspace id is up to 32 letters, digits, dots, dashes or underscores.")
  // I18n.tr("Pick when it applies.")
  // I18n.tr("Pick performance or power saver.")
  // I18n.tr("Pick at least one place to hide it from.")
  // I18n.tr("Pick at least one shortcut to pause.")
  // I18n.tr("Keep at least one shortcut, your way out.")
  // I18n.tr("The shortcuts you keep are paused or have no key: keep one that works, your way out.")
  // I18n.tr("All except works only while the window is focused or fullscreen.")
  // I18n.tr("Shortcut {0} no longer exists.")
  // I18n.tr("Pick a special workspace.")
  function issueText(issue) {
    const labels = root._fieldSchema["x-enumLabels"] ?? ({});
    const args = (issue.args ?? []).map(arg => labels[arg] !== undefined ? I18n.tr(labels[arg]) : arg);
    return I18n.tr(issue.message, ...args);
  }

  // -- Private --
  readonly property var _conditionSchema: ConfigManager.configSchema.definitions.WindowRuleCondition.properties
  readonly property var _fieldSchema: root._conditionSchema.field
  readonly property var _opSchema: root._conditionSchema.op

  property ConfigDraft _draft: ConfigDraft {
    path: ["WindowRules"]
    onLoaded: {
      root.selectedIndex = Math.max(0, Math.min(root.selectedIndex, root.rules.length - 1));
      root._draftReport = null;
      ++root._sequence;
      root._checkSoon();
      if (root._counting.active)
        root._fetchBuiltins(Object.keys(root.switches));
    }
  }

  // The newest draft report, and the number of the check that asked for it
  property var _draftReport: null
  property int _sequence: 0

  // Pages holding the editor: the count runs while there is one
  property OwnerRegistry _counting: OwnerRegistry {}
  property int _matchSequence: 0

  property Timer _timer: Timer {
    interval: 300
    onTriggered: root._check()
  }

  // The compositor's abilities change what is a problem
  property Connections _supports: Connections {
    target: CompositorManager

    function onSupportsChanged() {
      root._checkSoon();
    }
  }

  // A window opening or closing, or the body taking it, recounts: the
  // state's `open` (the open windows' ids) changes with each, so the count
  // follows a window that no saved rule matches
  property Connections _windows: Connections {
    target: WindowRulesManager

    function onStateChanged() {
      root._count();
    }
  }

  property Connections _counted: Connections {
    target: root._counting

    function onActiveChanged() {
      root._count();
      if (root._counting.active && _draft.local !== null)
        root._fetchBuiltins(Object.keys(root.switches));
    }
  }

  function _checkSoon() {
    root._timer.restart();
  }

  // A report changing never edits the draft
  function _check() {
    if (_draft.local === null)
      return;
    const sequence = ++root._sequence;
    CompositorConfigManager.checkRules(_draft.local, report => {
      if (report !== null && sequence === root._sequence)
        root._draftReport = report;
    });
    root._count();
  }

  // The count of open windows per draft rule; only sets `_matches`, never
  // the draft. The latest answer wins
  function _count() {
    if (!root._counting.active || _draft.local === null)
      return;
    const sequence = ++root._matchSequence;
    WindowRulesManager.match(_draft.local, rows => {
      if (rows !== null && sequence === root._matchSequence)
        root._matches = rows;
    });
  }

  // The built-ins' rules by switch key, and the number of the newest request
  // per key (an overtaken reply is dropped)
  property var _builtinRules: ({})
  property var _builtinSequence: ({})

  // Asks the daemon for the rule of each switch in `keys`, for the draft's
  // switch values; only sets `_builtinRules`, never the draft
  function _fetchBuiltins(keys) {
    const local = root._local();
    if (!local)
      return;
    for (const key of keys) {
      const sequence = (root._builtinSequence[key] ?? 0) + 1;
      root._builtinSequence[key] = sequence;
      WindowRulesManager.builtin(key, local, rule => {
        if (!rule || sequence !== root._builtinSequence[key])
          return;
        const next = Object.assign({}, root._builtinRules);
        next[key] = rule;
        root._builtinRules = next;
      });
    }
  }

  function _local() {
    return _draft.local;
  }

  function _selectedRule() {
    return root._local().rules[root.selectedIndex] ?? null;
  }

  // The app kind for a desktop file name
  function _appKind(desktopId) {
    return {
      "conditions": [
        {
          "field": "app",
          "op": "is",
          "value": desktopId
        }
      ]
    };
  }

  // Pushes a rule last, `{ id, name, ...fields }` (the fields' keys win),
  // with its defaults, and selects it
  function _addRule(name, fields) {
    EditsManager.commitTyping();
    const local = root._local();
    if (!local)
      return;
    const rule = Object.assign({
      "id": Utils.newId(Utils.slug(name) || "rule", local.rules),
      "name": name
    }, fields);
    local.rules.push(ConfigManager.withDefaults(rule, "WindowRule"));
    root._apply();
    root.editRule(local.rules.length - 1);
  }

  function _newCondition() {
    return {
      "field": "appId",
      "op": "is",
      "value": ""
    };
  }

  function _load() {
    EditsManager.commitTyping();
    _draft.load();
  }

  // After an edit in place
  function _apply() {
    _draft.changed();
    root._checkSoon();
  }
}
