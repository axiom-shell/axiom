pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.ui
import qs.components.reusable
import qs.components.views.base

// The bar editor's board with its docked columns (a bar's detail in Layouts):
// the selected bar's sections (SectionsBoard) at the top at their natural
// height (the detail's header holds its gear, for the bar's settings), and
// under it two fixed docked columns (an InspectorSheet each, `docked`, in a
// StreamedLoader, always shown): the selected widget's settings on the left
// (WidgetInspector; "Select a widget" and the fit problems while none is
// selected) and the widget library on the right, all in one BarDragLayer so a
// widget is carried from the library onto a lane. Docked columns suit this
// board: it is short and wide, and a popup over it hid only empty page; pages
// and menus fill their canvas, so they keep popups (LayoutsEditorLayout,
// ElementEditorLayout). The bar's own settings (BarSettings, under its tabs)
// stay a popup sheet (`OverlayManager.layoutsPage.inspector`; InspectorHost
// holds the plumbing), flush right at the top of this item, under the
// detail's header; it needs a selected bar. The running bars outline the
// selected widget and report how they fit while this is shown
// (BarManager.watch).
BarDragLayer {
  id: root

  // Only the current page is visible; its neighbours are loaded too
  onVisibleChanged: root._watch()
  Component.onCompleted: root._watch()
  Component.onDestruction: BarManager.unwatch(root)

  // The board's help and drop order switch, for the detail's header
  readonly property alias boardHelp: board.help
  property alias showDropOrder: board.showDropOrder

  function _watch() {
    if (root.visible)
      BarManager.watch(root);
    else
      BarManager.unwatch(root);
  }

  ColumnLayout {
    anchors.fill: parent
    spacing: Widget.spacing

    SectionsBoard {
      id: board
      Layout.fillWidth: true
      Layout.preferredHeight: board.implicitHeight
      dragLayer: root
      // A chip's menu Edit gives the left column the keys
      onSettingsRequested: widgetColumn.focusItem()
    }

    RowLayout {
      Layout.fillWidth: true
      Layout.fillHeight: true
      spacing: Widget.spacing

      // The selected widget's cards
      StreamedLoader {
        id: widgetColumn
        label: "bar widget column"
        Layout.fillHeight: true
        Layout.preferredWidth: Style.columnTarget

        sourceComponent: InspectorSheet {
          docked: true
          title: I18n.tr("Widget settings")
          icon: root.icon(BarManager.selectedWidgetConfig()?.type ?? "")
          scrollKey: "Layouts/bar/inspector/widget"

          WidgetInspector {
            Layout.fillWidth: true
            dragLayer: root
            returnKeys: () => board.forceActiveFocus()
          }
        }
      }

      // The widget types to add: carried onto a lane, or clicked to add
      StreamedLoader {
        id: libraryColumn
        label: "bar library column"
        Layout.fillHeight: true
        Layout.fillWidth: true

        sourceComponent: InspectorSheet {
          docked: true
          title: I18n.tr("Widget library")
          icon: "widgets"
          scrollKey: "Layouts/bar/inspector/library"
          // The section a click adds to
          headerTools: [
            StyledToggle {
              id: zoneToggle
              options: root.zones.map(z => z.key)
              labels: root.zones.reduce((map, z) => Object.assign(map, {
                  [z.key]: z.label
                }), {})
              value: BarManager.lastZone
              onPicked: value => BarManager.setLastZone(value)
            }
          ]

          EditorLibrary {
            id: widgetLibrary
            caption: BarManager.addsAfterSelection ? I18n.tr("Drag a widget onto a section, or click one to add it after the selected widget.") : I18n.tr("Drag a widget onto a section, or click one to add it at the end of the {0} section.", root.zoneLabel(BarManager.lastZone))
            types: BarsConfig.libraryWidgetTypes
            groups: OverlayConfig.libraryGroups
            minColumns: 2
            fitsContent: true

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
              onClicked: BarManager.addLibraryWidget(tile.modelData.type)
            }
          }
        }
      }
    }
  }

  // The bar's own settings
  Component {
    id: barBody

    BarSettings {
      width: parent?.width ?? 0
    }
  }

  // The bar's settings sheet over the board and the library (InspectorHost:
  // key, Close, focus, Escape); the body above is its
  InspectorHost {
    id: inspectorHost
    page: OverlayManager.layoutsPage
    returnKeys: () => board.forceActiveFocus()
    maxWidth: Style.columnTarget
    bodies: BarManager.selectedBar() !== null ? {
      "bar": barBody
    } : {}
    title: I18n.tr("Bar settings")
    icon: "settings"
    scrollKey: "Layouts/bar/inspector/" + inspectorHost.key
    tabModel: BarsConfig.editorTabs.map(tab => tab.label)
    tabIndex: BarManager.panelTab
    tabMarked: BarManager.changedTabs
    onTabClicked: index => BarManager.selectPanelTab(index)
    // Flush right at the top of the body, just under the detail's header
    anchorRect: Qt.rect(root.width, 0, 0, 0)
  }

  // Escape from a docked column hands the keys back to the board; the board
  // has them: an open settings sheet closes, else the event passes on
  Keys.onEscapePressed: event => {
    if (!board.activeFocus)
      board.forceActiveFocus();
    else
      inspectorHost.takeEscape(event);
  }
}
