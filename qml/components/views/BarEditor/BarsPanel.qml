pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.ui
import qs.components.methods
import qs.components.reusable
import qs.components.views.base

// Bar editor, left: the bars (a list: select, copy, remove, New bar). The
// selected bar's settings are the board's gear sheet (BarSettings), its
// widgets the board's; Save and Discard are the board's.
Item {
  ToolPane {
    anchors.fill: parent
    title: I18n.tr("Bars")
    headerIcon: "toolbar"
    scrollKey: "BarEditor"
    showActions: false
    pinnedShare: 1

    pinned: ColumnLayout {
      Layout.fillWidth: true
      spacing: Widget.spacing / 2

      Repeater {
        model: BarManager.localConfig?.length ?? 0

        delegate: ListEntryRow {
          id: entry
          required property int index
          readonly property var entryBar: BarManager.localConfig[index] ?? ({})

          icon: Utils.edgeArrow(entry.entryBar.edge)
          label: BarManager.barLabel(entry.index)
          selected: BarManager.selectedBarIndex === entry.index
          dimmed: entry.entryBar.enabled === false
          changed: BarManager.barChanged(entry.index)
          escapeClears: true
          onClicked: BarManager.selectBar(entry.index)
          canDuplicate: true
          duplicateTooltip: I18n.tr("Copy this bar")
          onDuplicated: BarManager.duplicateBar(entry.index)
          // (removeBar keeps the last bar)
          canRemove: (BarManager.localConfig?.length ?? 0) > 1
          removeTooltip: I18n.tr("Remove this bar")
          onRemoveRequested: BarManager.removeBar(entry.index)
          onEscapePressed: BarManager.selectBar(-1)

          // One copy per monitor
          badges: TipIcon {
            visible: entry.entryBar.screen.mode === "all"
            text: "desktop_windows"
            tip: I18n.tr("On every monitor")
            textColor: entry.ink
          }
        }
      }

      AddEntryButton {
        text: I18n.tr("New bar")
        onClicked: BarManager.addBar()
      }
    }
  }
}
