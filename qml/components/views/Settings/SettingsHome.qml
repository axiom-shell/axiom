pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services.ui
import qs.components.views.base

// Settings' home: a card tile per category (its icon, name, the values of its
// `summary` settings, how many of its settings differ from their defaults
// and a dot while it has unsaved edits), in the one section that folds, with
// the search over every setting and the Changed from default chip (each opens
// a category's detail to list its results) and Save/Discard while the draft
// has unsaved edits (an EntryHome over SettingsManager; Settings hosts it).
EntryHome {
  id: root

  ids: SettingsManager.categories.map(category => category.name)
  total: root.ids.length
  scrollKey: "Settings/home"
  searchPlaceholder: I18n.tr("Search settings")
  searchText: SettingsManager.query
  onSearchEdited: {
    SettingsManager.query = root.searchText;
    root._openResults();
  }
  filterChips: [
    {
      "group": "changed",
      "value": "changed",
      "label": I18n.tr("Changed from default")
    }
  ]
  onFilterToggled: {
    SettingsManager.showChanged();
    root._openResults();
  }
  dirty: SettingsManager.dirty
  onSave: SettingsManager.saveChanges()
  onReset: SettingsManager.resetChanges()
  sections: [
    {
      "id": "settings:categories",
      "title": I18n.tr("Categories"),
      "open": EditsManager.layoutSectionOpen("settings:categories"),
      "look": "card"
    }
  ]
  onSectionToggled: (id, open) => EditsManager.setLayoutSectionOpen(id, open)
  entryAt: id => {
    const category = SettingsManager.categories.find(c => c.name === id);
    if (!category)
      return null;
    const changed = SettingsManager.nonDefaultCountOf(id);
    return {
      "id": id,
      "section": "settings:categories",
      "icon": category.icon,
      "title": I18n.tr(id),
      "description": SettingsManager.summaryOf(id).join(" · "),
      "tag": changed > 0 ? I18n.tr("{0} changed", changed) : "",
      "marked": category.sections.some(section => SettingsManager.hasChangesUnder(section))
    };
  }

  // The search or the changed list shows in the detail of the kept category
  // (the first shown if none), without stopping at the home
  function _openResults() {
    const page = SettingsManager.page;
    if (page.detailShown || (SettingsManager.query === "" && !SettingsManager.changedOnly))
      return;
    const kept = SettingsManager.categories.find(c => c.name === SettingsManager.category) ?? SettingsManager.categories[0];
    if (kept)
      page.openDetail(kept.name, null);
  }
}
