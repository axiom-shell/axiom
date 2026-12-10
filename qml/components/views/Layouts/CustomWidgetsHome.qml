pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services.apps
import qs.services.ui
import qs.components.methods
import qs.components.reusable
import qs.components.views.base

// The Widgets › Mine home of the Layouts page: the custom widgets as tiles, each
// previewing the widget as the first bar draws it while the editor's page is
// shown, with search, sort, the use chips, New and help (an EntryHome over
// CustomWidgetsManager.page and .editor; Layouts hosts it).
EntryHome {
  id: root
  // The first bar's look, across, for the tiles' previews (null: no bar)
  readonly property var _previewBar: ScreenEdgeManager.bars[0] ? Object.assign({}, ScreenEdgeManager.bars[0], {
    "vertical": false
  }) : null

  ids: CustomWidgetsManager.editor.visibleIds
  total: CustomWidgetsManager.editor.items.length
  dirty: CustomWidgetsManager.editor.dirty
  onSave: CustomWidgetsManager.editor.save()
  onReset: CustomWidgetsManager.editor.reset()
  entryAt: id => {
    const index = CustomWidgetsManager.editor.items.findIndex(def => def.id === id);
    const def = CustomWidgetsManager.editor.items[index];
    if (!def)
      return null;
    const kind = CustomWidgetData.kindOf(def) === "both" ? I18n.tr("Bar and module") : I18n.tr("Bar");
    const used = CustomWidgetsManager.editor.usedCount(index);
    return {
      "id": id,
      "title": def.name || def.id,
      "description": used > 0 ? I18n.tr("{0} · used on {1}", kind, used) : I18n.tr("{0} · unused", kind),
      "marked": CustomWidgetsManager.editor.changed(index),
      "dimmed": !def.command
    };
  }
  preview: Component {
    Item {
      id: preview

      required property string entryId
      readonly property var def: CustomWidgetsManager.editor.items.find(item => item.id === preview.entryId)
      // Built with a script and a bar to draw it on (the widget polls its
      // own script); shown once it has an output to show
      readonly property bool built: !!preview.def?.command && root._previewBar !== null
      readonly property bool live: preview.built && CustomWidgetsManager.fields[preview.entryId] !== undefined && !CustomWidgetsManager.fields[preview.entryId].hidden

      // Never reaches the widget: the tile takes the click
      enabled: false

      StyledIcon {
        anchors.centerIn: parent
        visible: !preview.live
        text: preview.def?.icon || "widgets"
        size: "xl"
        opacity: preview.def?.command ? Style.opacityDisabled : 1
      }

      // Only while the page is shown
      Loader {
        anchors.fill: parent
        visible: preview.live
        active: preview.built && CustomWidgetsManager.editor.pageShown

        sourceComponent: ZoomFrame {
          naturalWidth: barPreview.implicitWidth
          naturalHeight: barPreview.implicitHeight

          BarPreview {
            id: barPreview
            anchors.fill: parent
            barConfig: root._previewBar
            widgetId: preview.entryId
          }
        }
      }
    }
  }
  scrollKey: "CustomWidgets/home"
  menuItems: [
    {
      "id": "duplicate",
      "icon": "content_copy",
      "text": I18n.tr("Duplicate")
    },
    {
      "id": "remove",
      "icon": "delete",
      "text": I18n.tr("Remove this custom widget")
    }
  ]
  onMenuTriggered: (id, item) => {
    const index = CustomWidgetsManager.editor.items.findIndex(def => def.id === id);
    if (item === "duplicate")
      CustomWidgetsManager.editor.duplicate(index);
    else
      CustomWidgetsManager.editor.remove(index);
  }

  searchPlaceholder: I18n.tr("Search custom widgets")
  searchText: CustomWidgetsManager.page.query
  onSearchEdited: CustomWidgetsManager.page.query = root.searchText
  filterChips: [
    {
      "group": "use",
      "value": "bar",
      "label": I18n.tr("Bar")
    },
    {
      "group": "use",
      "value": "module",
      "label": I18n.tr("Module")
    },
    {
      "group": "use",
      "value": "unused",
      "label": I18n.tr("Unused")
    }
  ]
  filters: CustomWidgetsManager.page.filters
  onFilterToggled: (group, value) => CustomWidgetsManager.page.toggleFilter(group, value)
  sortOptions: [
    {
      "value": "edited",
      "label": I18n.tr("Recently edited"),
      "icon": "history"
    },
    {
      "value": "name",
      "label": I18n.tr("Name"),
      "icon": "sort_by_alpha"
    },
    {
      "value": "used",
      "label": I18n.tr("Most used"),
      "icon": "bar_chart"
    }
  ]
  sortBy: CustomWidgetsManager.page.sortBy
  onSortPicked: value => CustomWidgetsManager.page.sortBy = value
  addText: I18n.tr("New")
  onAddRequested: CustomWidgetsManager.page.openSheet("new", "blank")
  helpTooltip: I18n.tr("How custom widgets work")
  onHelpRequested: CustomWidgetsManager.editor.openHelp("output")

  emptyIcon: root.total === 0 ? "widgets" : "search_off"
  emptyText: root.total === 0 ? I18n.tr("No custom widgets yet") : I18n.tr("No matches")
  emptyHint: root.total === 0 ? I18n.tr("Add a custom widget with New: point it at a script, then pick what its output shows on the bar and in its module.") : ""
  emptyActionText: root.total === 0 ? I18n.tr("How custom widgets work") : I18n.tr("Clear")
  onEmptyTriggered: {
    if (root.total === 0) {
      CustomWidgetsManager.editor.openHelp("output");
      return;
    }
    CustomWidgetsManager.page.clearFilters();
    CustomWidgetsManager.page.query = "";
    root.searchText = "";
  }
}
