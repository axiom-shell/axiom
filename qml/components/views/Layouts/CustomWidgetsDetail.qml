pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.apps
import qs.components.reusable
import qs.components.views.base

// An open custom widget's detail in the Layouts page: its data, bar look, module
// and Help tabs (an EntryDetail over CustomWidgetsManager.editor; the page gives
// the grid its Bar and Module tabs draw on).
EntryDetail {
  id: root
  // The page's grid, which the Bar and Module tabs draw on
  required property var grid
  // The tab names, in the editor's tab order
  readonly property var tabNames: [I18n.tr("Data"), I18n.tr("Bar"), I18n.tr("Module"), I18n.tr("Help")]

  title: CustomWidgetsManager.editor.selected?.name || CustomWidgetsManager.editor.selected?.id || ""
  icon: CustomWidgetsManager.editor.selected?.icon || "widgets"
  entryId: CustomWidgetsManager.editor.selectedId
  siblings: CustomWidgetsManager.editor.items.map(def => ({
        "id": def.id,
        "title": def.name || def.id,
        "icon": def.icon || "widgets"
      }))
  switcherTooltip: I18n.tr("Switch widget")
  scrollKey: "CustomWidgets/" + CustomWidgetsManager.editor.tab
  // The Module tab's canvas fills the body: no scroll lane beside it
  showScrollBar: CustomWidgetsManager.editor.tab !== 2
  dirty: CustomWidgetsManager.editor.dirty
  onSave: CustomWidgetsManager.editor.save()
  onReset: CustomWidgetsManager.editor.reset()
  tabModel: root.tabNames
  tabIndex: CustomWidgetsManager.editor.tab
  tabMarked: CustomWidgetsManager.editor.changedTabs
  onTabClicked: index => CustomWidgetsManager.editor.selectTab(index)

  // Undo/Redo for every tab: the one history is the definition's
  headerTools: [
    UndoRedoButtons {
      canUndo: CustomWidgetsManager.editor.elements.canUndo
      canRedo: CustomWidgetsManager.editor.elements.canRedo
      onUndo: CustomWidgetsManager.editor.elements.undo()
      onRedo: CustomWidgetsManager.editor.elements.redo()
    },
    FlatIconButton {
      iconText: "content_copy"
      tooltipText: I18n.tr("Duplicate")
      onClicked: CustomWidgetsManager.editor.duplicate(CustomWidgetsManager.editor.selectedIndex)
    },
    FlatIconButton {
      iconText: "delete"
      tooltipText: I18n.tr("Remove this custom widget")
      onClicked: CustomWidgetsManager.editor.remove(CustomWidgetsManager.editor.selectedIndex)
    },
    // Copy: the definition on the clipboard, to share by hand
    FlatIconButton {
      iconText: "share"
      tooltipText: I18n.tr("Copy this widget to share")
      onClicked: CustomWidgetsManager.editor.copyDefinition()
    }
  ]

  Notice {
    Layout.fillWidth: true
    visible: CustomWidgetsManager.editor.copyNote !== ""
    status: "success"
    text: CustomWidgetsManager.editor.copyNote
    actionText: I18n.tr("Dismiss")
    onTriggered: CustomWidgetsManager.editor.copyNote = ""
  }

  // Only the shown tab is built (the pane's own bleed keeps its rows'
  // hover whole)
  KeyedLoader {
    id: tabLoader
    Layout.fillWidth: true
    Layout.preferredHeight: childrenRect.height
    key: CustomWidgetsManager.editor.tab + ":" + CustomWidgetsManager.editor.selectedId
    sourceComponent: CustomWidgetsManager.editor.tab === 3 ? helpTab : CustomWidgetsManager.editor.tab === 1 ? barTab : CustomWidgetsManager.editor.tab === 2 ? moduleTab : dataTab
  }

  Component {
    id: helpTab
    CustomWidgetsHelp {}
  }
  Component {
    id: dataTab
    DataTab {
      dirty: root.dirty
    }
  }
  Component {
    id: barTab
    BarTab {
      grid: root.grid
    }
  }
  Component {
    id: moduleTab
    ModuleTab {
      grid: root.grid
      availableHeight: root.bodyHeight - tabLoader.y
    }
  }
}
