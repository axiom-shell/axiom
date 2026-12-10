pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.apps
import qs.components.methods
import qs.components.reusable
import qs.components.views.base

// Custom widgets page, the New sheet over it (CustomWidgetsManager.page, sheet
// "new"): its tabs are the sheet's id (`page.openSheet("new", id)`), each a
// way to add a widget. Blank: a bar text from a script. From a template: the
// interactive cards (GalleryForm), then the known scripts. Import: paste
// what someone shared (ImportForm). Any add closes the sheet
// (CustomWidgetsEditor.add); Escape, a press outside and Close ask the page
// to.
PageSheet {
  id: root

  readonly property var page: CustomWidgetsManager.page
  readonly property var tabIds: ["blank", "template", "import"]

  title: I18n.tr("New custom widget")
  onCloseRequested: root.page.closeSheet()

  StyledTabBar {
    tabs: [I18n.tr("Blank"), I18n.tr("From a template"), I18n.tr("Import")]
    currentIndex: Math.max(0, root.tabIds.indexOf(root.page.sheetId))
    onTabClicked: index => root.page.openSheet("new", root.tabIds[index])
  }

  StyledScrollView {
    id: scroll
    Layout.fillWidth: true
    Layout.fillHeight: true
    contentPadding: 0
    showScrollBar: true

    ColumnLayout {
      width: scroll.availableWidth

      // A tab's form is built anew whenever the tab changes
      KeyedLoader {
        Layout.fillWidth: true
        Layout.preferredHeight: childrenRect.height
        key: root.page.sheetId
        sourceComponent: root.page.sheetId === "import" ? importTab : root.page.sheetId === "template" ? templateTab : blankTab
      }
    }
  }

  Component {
    id: blankTab

    StyledTextButton {
      implicitHeight: Widget.height
      iconText: "text_fields"
      text: I18n.tr("Bar text from a script")
      onClicked: CustomWidgetsManager.editor.addBlank()
    }
  }

  Component {
    id: templateTab

    ColumnLayout {
      width: parent?.width ?? 0
      spacing: Style.cardGap

      GalleryForm {
        Layout.fillWidth: true
      }

      // Known scripts: names declared in CustomWidgetData.scriptPresets
      FieldGroup {
        Layout.fillWidth: true
        title: I18n.tr("From a known script")

        TileFlow {
          id: scripts
          Layout.fillWidth: true
          minTileWidth: Appearance.fontSize * 14

          Repeater {
            model: CustomWidgetData.scriptPresets.length

            PreviewTile {
              id: script
              required property int index
              readonly property var preset: CustomWidgetData.scriptPresets[script.index]

              width: scripts.tileWidth
              icon: script.preset.icon
              title: I18n.tr(script.preset.name)
              onClicked: CustomWidgetsManager.editor.addScript(script.preset)
            }
          }
        }
      }
    }
  }

  Component {
    id: importTab
    ImportForm {}
  }
}
