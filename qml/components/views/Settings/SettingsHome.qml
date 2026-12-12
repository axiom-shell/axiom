pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services.ui
import qs.components.forms
import qs.components.reusable
import qs.components.views.base

// Settings' home (an EntryHome over SettingsManager; Settings hosts it): a tile
// per category (its picture, or a large icon, over its icon and name, and a dot
// while it has unsaved edits, its own draft for a hand-built category), in a
// section per heading the schema names (each folds), with the search over every setting (it opens a category's detail to
// list its results) and Save/Discard while the draft has unsaved edits, and a
// pinned footer of links (↗: each leaves the page, with its summary) to the
// tool pages while they are in the overlay.
EntryHome {
  id: root

  ids: SettingsManager.categories.map(category => category.name)
  total: root.ids.length
  scrollKey: "Settings/home"
  searchPlaceholder: I18n.tr("Search settings")
  minTileWidth: Widget.textPx(280)
  searchCentered: true
  searchWidth: Widget.textPx(360)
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
        "look": "preview"
      }))
  onSectionToggled: (id, open) => EditsManager.setLayoutSectionOpen(id, open)
  entryAt: id => {
    const category = SettingsManager.categories.find(c => c.name === id);
    if (!category)
      return null;
    return {
      "id": id,
      "section": "settings:" + category.heading,
      "icon": category.icon,
      "title": I18n.tr(id),
      "marked": category.sections.some(section => SettingsManager.hasChangesUnder(section)) || (category.detail !== "" && EditsManager.unsaved.includes(category.detail))
    };
  }

  // A category's picture: its `sample` (views/Settings/<sample>Sample.qml,
  // by URL) or, with none, a large icon
  preview: Component {
    Item {
      id: picture

      required property string entryId
      readonly property var category: SettingsManager.categories.find(c => c.name === picture.entryId)

      Loader {
        anchors.fill: parent
        source: picture.category?.sample ? Qt.resolvedUrl(picture.category.sample + "Sample.qml") : ""
      }

      StyledIcon {
        anchors.centerIn: parent
        visible: !picture.category?.sample
        text: picture.category?.icon ?? ""
        size: "xl"
      }
    }
  }

  footer: Repeater {
    model: SettingsManager.tools

    SettingsLink {
      required property string modelData

      page: modelData
      text: I18n.tr("{0} · {1}", OverlayManager.pageLinkLabel(modelData), OverlayManager.pageLinkSummary(modelData))
    }
  }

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
