pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.ui
import qs.components.reusable
import qs.components.views.base

// The bar editor's board with its sheet (a bar's detail in Layouts): the
// selected bar's sections (SectionsBoard) filling this item, a gear (the bar's
// settings) and "+ Add widget" on the board's row, and an InspectorSheet over
// it (one at a time, `OverlayManager.layoutsPage.inspector`; InspectorHost
// holds the plumbing): the selected widget's settings (a chip's click or its
// menu's Edit asks for them), the bar's own settings (BarSettings, under its
// tabs) and the widget library, all in one BarDragLayer so a widget is carried
// from the library onto a lane. The "widget" sheet sits beside its chip, the
// others flush right under "+ Add widget". They need a selected bar. The
// running bars outline the selected widget and report how they fit while this
// is shown (BarManager.watch).
BarDragLayer {
  id: root

  // Only the current page is visible; its neighbours are loaded too
  onVisibleChanged: root._watch()
  Component.onCompleted: root._watch()
  Component.onDestruction: BarManager.unwatch(root)

  function _watch() {
    if (root.visible)
      BarManager.watch(root);
    else
      BarManager.unwatch(root);
  }

  SectionsBoard {
    id: board
    anchors.fill: parent
    dragLayer: root
    onSettingsRequested: (zone, index) => OverlayManager.layoutsPage.openInspector("widget")

    // The bar's settings, then Add widget, at the row's right end
    tools: [
      FlatIconButton {
        id: barSettingsButton
        iconText: "settings"
        size: Widget.height
        enabled: BarManager.selectedBar() !== null
        tooltipText: I18n.tr("Bar settings")
        Layout.minimumWidth: barSettingsButton.implicitWidth
        onClicked: OverlayManager.layoutsPage.openInspector("bar")
      },
      StyledTextButton {
        id: addWidgetButton
        iconText: "add"
        text: I18n.tr("Add widget")
        implicitHeight: Widget.height
        enabled: BarManager.selectedBar() !== null
        onClicked: OverlayManager.layoutsPage.openInspector("library")
      }
    ]
  }

  // The selected widget's cards
  Component {
    id: widgetBody

    WidgetInspector {
      width: parent?.width ?? 0
      dragLayer: root
    }
  }

  // The bar's own settings
  Component {
    id: barBody

    BarSettings {
      width: parent?.width ?? 0
    }
  }

  // The widget types to add: carried onto a lane, or clicked to add
  Component {
    id: libraryBody

    EditorLibrary {
      id: widgetLibrary
      title: I18n.tr("Widget library")
      caption: I18n.tr("Drag a widget onto a section, or click one to add it to the {0} section.", root.zoneLabel(BarManager.lastZone))
      types: BarsConfig.libraryWidgetTypes
      groups: OverlayConfig.libraryGroups
      minColumns: 2
      fitsContent: true
      width: parent?.width ?? 0

      delegate: WidgetChip {
        id: tile
        required property var modelData
        dragLayer: root
        implicitWidth: widgetLibrary.tileWidth
        type: tile.modelData.type
        payload: ({
            "kind": "add",
            "type": tile.modelData.type
          })
        onClicked: BarManager.addWidget(BarManager.lastZone, tile.modelData.type)
      }
    }
  }

  // The inspector sheet over the board (InspectorHost: key, Close, focus,
  // Escape); the bodies above are its
  InspectorHost {
    id: inspectorHost
    page: OverlayManager.layoutsPage
    selectionTarget: "widget"
    hasSelection: BarManager.selectedWidgetConfig() !== null
    returnKeys: () => board.forceActiveFocus()
    maxWidth: Style.columnTarget
    bodies: Object.assign({
      "widget": widgetBody
    }, BarManager.selectedBar() !== null ? {
      "bar": barBody,
      "library": libraryBody
    } : {})
    title: inspectorHost.key === "widget" ? I18n.tr("Widget settings") : inspectorHost.key === "bar" ? I18n.tr("Bar settings") : I18n.tr("Add widget")
    icon: inspectorHost.key === "widget" ? root.icon(BarManager.selectedWidgetConfig()?.type ?? "") : inspectorHost.key === "bar" ? "settings" : "add"
    scrollKey: "Layouts/bar/inspector/" + inspectorHost.key
    tabModel: inspectorHost.key === "bar" ? BarsConfig.editorTabs.map(tab => tab.label) : []
    tabIndex: BarManager.panelTab
    tabMarked: BarManager.changedTabs
    onTabClicked: index => BarManager.selectPanelTab(index)
    // A widget's: beside its chip (the board fills this, so its rect is in
    // this frame); the bar's settings and Add widget: flush right, just under
    // the row's tools
    anchorRect: inspectorHost.key === "widget" ? board.chipRect(BarManager.selectedWidget.zone, BarManager.selectedWidget.index) : Qt.rect(root.width, addWidgetButton.mapToItem(root, 0, addWidgetButton.height).y + Widget.spacing, 0, 0)
  }

  Keys.onEscapePressed: event => inspectorHost.takeEscape(event)
}
