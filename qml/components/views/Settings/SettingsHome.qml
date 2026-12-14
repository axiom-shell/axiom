pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services.ui
import qs.components.views.base

// Settings' home: a card tile per category (its icon, name and a dot while it
// has unsaved edits), in a section per heading the schema names (each folds), with the search over
// every setting (it opens a category's detail to list its results) and
// Save/Discard while the draft has unsaved edits (an EntryHome over SettingsManager; Settings hosts it),
// and a Tools section of link tiles (↗: each leaves the page, with its summary)
// for the tool pages while they are in the overlay.
EntryHome {
  id: root

  ids: SettingsManager.categories.map(category => category.name).concat(SettingsManager.tools.filter(link => OverlayManager.pageLinkAvailable(link)).map(link => root._toolPrefix + link))
  total: root.ids.length
  scrollKey: "Settings/home"
  searchPlaceholder: I18n.tr("Search settings")
  searchText: SettingsManager.query
  onSearchEdited: {
    SettingsManager.query = root.searchText;
    root._openResults();
  }
  dirty: SettingsManager.dirty
  onSave: SettingsManager.saveChanges()
  onReset: SettingsManager.resetChanges()
  sections: SettingsManager.categoryHeadings.map(heading => ({
        "id": "settings:" + heading,
        "title": I18n.tr(heading),
        "open": EditsManager.layoutSectionOpen("settings:" + heading),
        "look": "card"
      })).concat([
    {
      "id": "settings:tools",
      "title": I18n.tr("Tools"),
      "open": EditsManager.layoutSectionOpen("settings:tools"),
      "look": "card"
    }
  ])
  onSectionToggled: (id, open) => EditsManager.setLayoutSectionOpen(id, open)
  // A tool tile opens no detail (the page ignores its id): it follows its link
  onOpenRequested: id => {
    if (id.startsWith(root._toolPrefix))
      OverlayManager.followPageLink(id.slice(root._toolPrefix.length));
  }
  entryAt: id => {
    if (id.startsWith(root._toolPrefix)) {
      const link = id.slice(root._toolPrefix.length);
      return {
        "id": id,
        "section": "settings:tools",
        "icon": OverlayManager.pageLinkIcon(link),
        "title": OverlayManager.pageLinkLabel(link),
        "description": OverlayManager.pageLinkSummary(link),
        "outward": true
      };
    }
    const category = SettingsManager.categories.find(c => c.name === id);
    if (!category)
      return null;
    return {
      "id": id,
      "section": "settings:" + category.heading,
      "icon": category.icon,
      "title": I18n.tr(id),
      "marked": category.sections.some(section => SettingsManager.hasChangesUnder(section))
    };
  }

  readonly property string _toolPrefix: "tool:"

  // The search shows in the detail of the kept category
  // (the first shown if none), without stopping at the home
  function _openResults() {
    const page = SettingsManager.page;
    if (page.detailShown || SettingsManager.query === "")
      return;
    const kept = SettingsManager.categories.find(c => c.name === SettingsManager.category) ?? SettingsManager.categories[0];
    if (kept)
      page.openDetail(kept.name, null);
  }
}
