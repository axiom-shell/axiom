pragma ComponentBehavior: Bound
import QtQuick
import qs.components.methods

// A working copy of one config section for an editor (settings, bar,
// overlay, edge menu, keybind and monitor editors). Edits mutate `local` in place, then call
// changed(); nothing reaches the running config or disk until save().
// Not a singleton: each editor service owns one. load() starts over from the
// config; loadIfStale() only when it holds no unsaved edits and is empty or
// the config isn't the object it was loaded from (every change makes a new
// one).
QtObject {
  id: root

  // Key path of the section in the config, e.g. ["Bars"]; [] is all of it
  property var path: []

  // Plain values, filled by load(): a binding here would reset the draft
  // on every config change
  property var local: null
  property var saved: null
  property bool isDirty: false

  // load() started over: the editor drops what it showed live
  signal loaded
  // A save was refused and the edits are unsaved again: the editor shows
  // them live again (its save cleared that)
  signal refused

  Component.onCompleted: load()

  function _read() {
    return Utils.valueAt(ConfigManager.config, root.path);
  }

  // Start over from the current config
  function load() {
    root._loadedFrom = _read();
    root.local = Utils.clone(root._loadedFrom);
    root.saved = Utils.clone(root.local);
    root.isDirty = false;
    root.loaded();
  }

  // load(), unless the draft holds unsaved edits or already holds the
  // current config: a page reopening (an editor's ensureLoaded) then
  // rebuilds nothing. A change makes new objects along its path only (the
  // root always), so the one it was loaded from tells whether it's current
  function loadIfStale() {
    if (!root.isDirty && (root.local === null || _read() !== root._loadedFrom))
      load();
  }

  property var _loadedFrom: null

  // A refused save of what this draft holds as saved: `saved` is the
  // config read back, so the edits show unsaved again
  property Connections _refusals: Connections {
    target: ConfigManager

    function onSaveRefused(refused) {
      if (!Utils.deepEqual(Utils.valueAt(refused, root.path), root.saved))
        return;
      root.saved = Utils.clone(root._read());
      root.isDirty = !Utils.deepEqual(root.local, root.saved);
      if (root.isDirty)
        root.refused();
    }
  }

  // After mutating `local` in place: update isDirty, and re-assign it (next
  // tick) so bindings on it see the change, since in-place mutation doesn't
  // notify. Deferred so it doesn't re-enter the binding of the control
  // that made the edit.
  function changed() {
    root.isDirty = !Utils.deepEqual(root.local, root.saved);
    Qt.callLater(() => root.local = Utils.clone(root.local));
  }

  // An item saved to this draft's list section outside it (an editor's
  // shortcut committing one new item: MenuEditor's new menus): added
  // to what the draft holds as saved and to its edits, so it shows saved
  // and a later save keeps it once
  function adopt(item) {
    const wasDirty = root.isDirty;
    root.saved.push(Utils.clone(item));
    root.local.push(Utils.clone(item));
    // Unedited, it holds the current config again
    if (!wasDirty)
      root._loadedFrom = _read();
    root.changed();
  }

  // Merges `local` onto the LATEST config (so settings edited elsewhere
  // meanwhile survive) and commits it. Returns false, staying dirty, if
  // ConfigManager rejects it. A save axiom refuses later makes it dirty
  // again (saveRefused).
  function save() {
    let merged = Utils.clone(root.local);
    if (root.path.length > 0) {
      merged = Utils.clone(ConfigManager.config);
      let cur = merged;
      for (let i = 0; i < root.path.length - 1; i++)
        cur = cur[root.path[i]];
      cur[root.path[root.path.length - 1]] = Utils.clone(root.local);
    }
    if (!ConfigManager.commit(merged))
      return false;
    root.saved = Utils.clone(root.local);
    root.isDirty = false;
    return true;
  }
}
