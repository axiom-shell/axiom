pragma Singleton
import QtQuick

// Stand-in for the shell's SettingsManager in the layout harness: what a
// settings card (SettingsGroupCard, SettingsField) reads. Fold state is kept
// (setFoldOpen stores it, so a fold row flips through it like the real one);
// nothing is ever changed or collapsed, and the schema and config are empty.
// The Settings page's state is a test's to set: `categories`, `tools`,
// `summaries` and `nonDefaultCounts` (by category name), `nonDefaultPaths`,
// `dirty` and `query` (`listing`, `shownDetail` and `detailLinks` follow them
// and the categories as the real ones do); `page` selects a shown category as
// the real one does, the search leaves with the detail, and what the page asks
// of the manager is in `calls` ([name, ...args]).
QtObject {
  id: root

  readonly property EntryPageState page: EntryPageState {
    id: pageState
    detailId: root.category
    selectEntry: id => {
      if (root.categories.some(c => c.name === id))
        root.category = id;
    }
  }
  property Connections _pageWatch: Connections {
    target: pageState
    function onDetailShownChanged() {
      if (!pageState.detailShown)
        root.clearSearch();
    }
  }

  property string category: ""
  property string query: ""
  property bool changedOnly: false
  property var changedSet: ({})
  property var categories: []
  property var tools: []
  property var summaries: ({})
  property var nonDefaultCounts: ({})
  property var nonDefaultPaths: []
  property bool dirty: false
  property var localConfig: ({})
  readonly property bool listing: root.query !== "" || root.changedOnly
  readonly property string shownDetail: root.listing ? "" : root.categories.find(c => c.name === root.category)?.detail ?? ""
  readonly property var detailLinks: root.categories.filter(c => c.detail !== "").map(c => "Settings:" + c.detail)
  property var pendingJump: null
  property var calls: []
  signal jumpRequested(string key, bool unfolded)

  function summaryOf(name) {
    return summaries[name] ?? [];
  }

  function nonDefaultCountOf(name) {
    return nonDefaultCounts[name] ?? 0;
  }

  function clearSearch() {
    query = "";
    changedOnly = false;
  }

  function showChanged() {
    calls = calls.concat([["showChanged"]]);
    query = "";
    changedOnly = true;
  }

  function openCategory(name, link) {
    calls = calls.concat([["openCategory", name, link === true]]);
  }

  function jumpTo(key, row, setting) {
    calls = calls.concat([["jumpTo", key]]);
  }

  function jumpDone() {
    pendingJump = null;
  }

  function ensureLoaded() {
  }

  function setValue(path, value) {
  }

  function setDraftValue(path, value) {
  }

  function saveChanges() {
    calls = calls.concat([["saveChanges"]]);
  }

  function resetChanges() {
    calls = calls.concat([["resetChanges"]]);
  }

  property var collapsed: ({})
  // Dotted path -> schema / value / { title, category } a link leads to
  // (empty: nothing found), for tests of the rows that read them
  property var schemas: ({})
  property var values: ({})
  property var located: ({})

  function isFoldOpen(path) {
    return collapsed[path + ":open"] === true;
  }

  function setFoldOpen(path, open) {
    setCollapsed(path + ":open", open);
  }

  function isCollapsed(key) {
    return collapsed[key] === true;
  }

  // `keys`: one key or a list; true sets, false deletes
  function setCollapsed(keys, value) {
    const next = Object.assign({}, collapsed);
    for (const key of [].concat(keys)) {
      if (value)
        next[key] = true;
      else
        delete next[key];
    }
    collapsed = next;
  }

  function isChanged(path) {
    return false;
  }

  function hasChangesUnder(path) {
    return false;
  }

  function showIfValue(key) {
    return undefined;
  }

  function schemaAt(path) {
    return schemas[path.join(".")];
  }

  function configValueAt(key) {
    return values[key];
  }

  function commitValues(values) {
  }

  function locate(key) {
    return located[key] ?? null;
  }

  // The paths discard() was given, for tests
  property var discarded: []

  function discard(paths) {
    discarded = discarded.concat(paths);
  }

  function optionsFor(schema) {
    return [];
  }

  // What a field that refers to something (`x-ref`) can pick from
  function refOptions(kind) {
    return [];
  }

  function refLabels(kind) {
    return ({});
  }

  function refIcons(kind) {
    return ({});
  }

  function suggestionsFor(schema) {
    return [];
  }
}
