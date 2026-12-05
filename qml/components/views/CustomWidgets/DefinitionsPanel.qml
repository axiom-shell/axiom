pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.apps
import qs.components.reusable
import qs.components.views.base

// Custom widgets page, left: the definitions (select, duplicate, remove) and
// New, which opens the New sheet (a blank widget, a template or a known
// script, an import). The selected one's script is on the Data tab.
Item {
  id: root

  readonly property var editor: CustomWidgetsManager.editor

  ToolPane {
    anchors.fill: parent
    title: I18n.tr("Custom widgets")
    headerIcon: "widgets"
    scrollKey: "CustomWidgets/list"
    showActions: false

    pinned: ColumnLayout {
      Layout.fillWidth: true
      spacing: Widget.spacing / 2

      Repeater {
        model: root.editor.items.length

        delegate: ListEntryRow {
          id: entry
          required property int index
          readonly property var item: root.editor.items[index] ?? ({})

          icon: entry.item.icon || "widgets"
          label: entry.item.name || entry.item.id || ""
          selected: root.editor.selectedIndex === entry.index
          dimmed: !entry.item.command
          changed: root.editor.changed(entry.index)
          onClicked: root.editor.selectDefinition(entry.index)
          canDuplicate: true
          duplicateTooltip: I18n.tr("Duplicate")
          canRemove: true
          removeTooltip: I18n.tr("Remove this custom widget")
          onDuplicated: root.editor.duplicate(entry.index)
          onRemoveRequested: root.editor.remove(entry.index)
        }
      }

      AddEntryButton {
        text: I18n.tr("New custom widget")
        onClicked: CustomWidgetsManager.page.openSheet("new", "blank")
      }
    }
  }
}
