import QtQuick
import QtTest

// EntryPageState (services/ui, loaded from its file: it imports only
// QtQuick): the open entry and where it grew from, a bound owner's
// selection, the sheet beside the detail, the chips and the tab.
TestCase {
  id: root

  name: "EntryPageState"
  when: windowShown

  Component {
    id: bound

    QtObject {
      property string selected: ""
      property var page
      function select(id) {
        if (id !== "unknown")
          selected = id;
      }
    }
  }

  function make(props) {
    const component = Qt.createComponent(Qt.resolvedUrl("../qml/services/ui/EntryPageState.qml"));
    compare(component.status, Component.Ready, component.errorString());
    const page = createTemporaryObject(component, root, props ?? {});
    verify(page);
    return page;
  }

  function test_open_close_keeps_from() {
    const page = make();
    page.openDetail("a", [1, 2, 3, 4]);
    verify(page.detailShown);
    compare(page.detailId, "a");
    page.closeDetail();
    verify(!page.detailShown);
    compare(page.detailFrom, [1, 2, 3, 4]);
  }

  function test_hop_keeps_from() {
    const page = make();
    page.openDetail("a", [1, 2, 3, 4]);
    page.openDetail("b", [9, 9, 9, 9]);
    compare(page.detailId, "b");
    compare(page.detailFrom, [1, 2, 3, 4]);
  }

  function test_bound_id_follows_owner() {
    const owner = createTemporaryObject(bound, root);
    const page = make({
      "detailId": Qt.binding(() => owner.selected)
    });
    page.selectEntry = id => owner.select(id);
    page.openDetail("a", null);
    verify(page.detailShown);
    owner.selected = "c";
    compare(page.detailId, "c");
  }

  function test_unselectable_id_opens_nothing() {
    const owner = createTemporaryObject(bound, root);
    const page = make({
      "detailId": Qt.binding(() => owner.selected)
    });
    page.selectEntry = id => owner.select(id);
    page.openDetail("unknown", null);
    verify(!page.detailShown);
  }

  function test_sheet_over_detail() {
    const page = make();
    page.openDetail("a", null);
    page.openSheet("new", "a");
    compare(page.sheet, "new");
    compare(page.sheetId, "a");
    verify(page.detailShown);
    page.closeSheet();
    compare(page.sheet, "");
    compare(page.sheetId, "");
    verify(page.detailShown);
  }

  function test_inspector_opens_and_closes() {
    const page = make();
    compare(page.inspector, "");
    page.openInspector("module");
    compare(page.inspector, "module");
    page.openInspector("library");
    compare(page.inspector, "library");
    page.closeInspector();
    compare(page.inspector, "");
  }

  function test_close_detail_clears_inspector() {
    const page = make();
    page.openDetail("a", null);
    page.openInspector("module");
    page.closeDetail();
    compare(page.inspector, "");
  }

  function test_sheet_leaves_inspector() {
    const page = make();
    page.openInspector("module");
    page.openSheet("new", "a");
    compare(page.inspector, "module");
    page.closeSheet();
    compare(page.inspector, "module");
  }

  function test_filters() {
    const page = make();
    verify(!page.filtering);
    page.toggleFilter("use", "bar");
    page.toggleFilter("use", "module");
    compare(page.filters.use, ["bar", "module"]);
    verify(page.filtering);
    page.toggleFilter("use", "bar");
    compare(page.filters.use, ["module"]);
    page.toggleFilter("use", "module");
    verify(!page.filtering);
    page.toggleFilter("use", "bar");
    page.clearFilters();
    verify(!page.filtering);
  }

  function test_tab_and_sort() {
    const page = make();
    compare(page.homeTab, "");
    page.selectHomeTab("widgets/community");
    compare(page.homeTab, "widgets/community");
    compare(page.lastTabs, {
      "widgets": "widgets/community"
    });
    page.selectHomeTab("mine");
    compare(page.homeTab, "mine");
    compare(page.lastTabs, {
      "widgets": "widgets/community"
    });
    page.selectHomeTab("widgets");
    compare(page.homeTab, "widgets");
    page.sortBy = "edited";
    compare(page.sortBy, "edited");
  }
}
