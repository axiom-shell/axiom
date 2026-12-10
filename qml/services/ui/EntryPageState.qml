pragma ComponentBehavior: Bound
import QtQuick

// An entry page's view state (a home of tiles that open into a full-page
// editor), in memory for the session like ScrollMemory: a restart starts at
// home. Not a singleton, and imports only QtQuick: the page's owner holds
// one as `page` (CustomWidgetsManager, and later the owners of the other
// entry pages), kept past the page, which is rebuilt each time the overlay
// opens. It also holds the open inspector target (the settings box beside
// the page's selection), cleared with the detail.
QtObject {
  id: root

  // The home's tab: a tab's full id (a leaf's `"<group id>/<option id>"`, a
  // tab without options its `id`) or a group's id; "" the first leaf
  property string homeTab: ""
  // The option each group showed last, `{group id: leaf full id}`
  property var lastTabs: ({})

  // The home's search, its chips as `{group: [values]}` and its chosen sort
  // key
  property string query: ""
  property var filters: ({})
  property string sortBy: ""
  readonly property bool filtering: Object.values(root.filters).some(values => values.length > 0)

  // The open entry's id (an owner binds it to its own selection), and the
  // rect [x, y, w, h] its detail grows out of (null: from the whole page)
  property string detailId: ""
  property var detailFrom: null
  readonly property bool detailShown: root._detailShown
  property bool _detailShown: false

  // How an open selects the owner's entry; an owner that binds `detailId`
  // sets it to select by id (ignoring an unknown one)
  property var selectEntry: id => root.detailId = id

  // The open sheet over the home or the detail, by key, and the entry it's
  // about
  property string sheet: ""
  property string sheetId: ""

  // The open inspector's target by key (an in-page settings box beside the
  // selection, "" for none); it goes when the detail closes
  property string inspector: ""

  // `id` as `homeTab`; a leaf id with a "/" first records its group's last
  // option, so the page resolving a group's id reads the new one
  function selectHomeTab(id) {
    const slash = id.indexOf("/");
    if (slash > 0) {
      const next = Object.assign({}, root.lastTabs);
      next[id.slice(0, slash)] = id;
      root.lastTabs = next;
    }
    root.homeTab = id;
  }

  // group: the chip row's name
  function toggleFilter(group, value) {
    const current = root.filters[group] ?? [];
    const next = Object.assign({}, root.filters);
    next[group] = current.includes(value) ? current.filter(v => v !== value) : current.concat([value]);
    root.filters = next;
  }

  function clearFilters() {
    root.filters = {};
  }

  // Shows `id`'s detail if the owner selected it. `from` is kept only when
  // the detail wasn't shown (a hop between entries keeps where it grew from)
  function openDetail(id, from) {
    root.selectEntry(id);
    if (root.detailId !== id)
      return;
    if (!root._detailShown)
      root.detailFrom = from;
    root._detailShown = true;
  }

  // `detailFrom` stays: the detail shrinks into it as it closes
  function closeDetail() {
    root._detailShown = false;
    root.inspector = "";
  }

  function openInspector(key) {
    root.inspector = key;
  }

  function closeInspector() {
    root.inspector = "";
  }

  function openSheet(key, id) {
    root.sheet = key;
    root.sheetId = id ?? "";
  }

  function closeSheet() {
    root.sheet = "";
    root.sheetId = "";
  }
}
