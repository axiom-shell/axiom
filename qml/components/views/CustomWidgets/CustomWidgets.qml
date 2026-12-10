pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.apps
import qs.components.reusable
import qs.components.views.base
import qs.components.views.Layouts

// The Custom widgets page (`qml/components/methods/CustomWidgetData.qml`), an
// entry page (docs/recipes/tool-page.md): a home of widget tiles (My widgets,
// a coming-soon Community tab; search, sort, the use chips and New; each tile
// shows the widget as the first bar draws it, while the page is shown) and, over
// it, the open widget's detail: its data (the script, its output, and which
// part of it each field reads), its bar look, its module and Help, each a
// tab. A tile grows into its detail and Back shrinks it into the tile (the
// flow is EntryPage's); the home is built only while no detail has settled
// over it, and an unsaved draft survives Back (CustomWidgetsManager.editor
// keeps it). New opens the New sheet (NewWidgetSheet: Blank, From a template,
// Import) over the home,
// and Help with no widget open a sheet over CustomWidgetsHelp. Where the page
// was (tab, open widget, its tab, an open sheet) is CustomWidgetsManager.page;
// edits go through the editor's draft and show live on the bars and pages.
BaseView {
  id: root

  readonly property var editor: CustomWidgetsManager.editor
  readonly property var page: CustomWidgetsManager.page

  Component.onCompleted: {
    root.editor.ensureLoaded();
    root.editor.pageShown = root.visible;
  }
  onVisibleChanged: root.editor.pageShown = root.visible
  Component.onDestruction: root.editor.pageShown = false

  EntryPage {
    id: entryPage
    page: root.page
    tabs: [
      {
        "id": "mine",
        "label": I18n.tr("My widgets"),
        "page": root.page,
        "homeComponent": homeComp,
        "detailComponent": detailComp,
        "homeLabel": "custom widgets home",
        "detailLabel": "custom widget",
        "marked": root.editor.dirty
      },
      {
        "id": "community",
        "label": I18n.tr("Community"),
        "comingSoon": true
      }
    ]
    implicitWidth: root.windowedWidth(root.pageWidth, 0, root.pageWidth, root.grid.roomWidth)
    implicitHeight: root.pageHeight

    Component {
      id: homeComp

      CustomWidgetsHome {}
    }

    Component {
      id: detailComp

      CustomWidgetsDetail {
        grid: root.grid
      }
    }

    // The New sheet, built only while open (CustomWidgetsManager.page); the
    // loader covers the page, as the home does, so the home's add rect is the
    // sheet's parent's: it sits under + New
    StreamedLoader {
      anchors.fill: parent
      wanted: root.page.sheet === "new"
      label: "new custom widget"

      sourceComponent: NewWidgetSheet {
        anchorRect: entryPage.home?.addRect ?? Qt.rect(0, 0, 0, 0)
        sheetWidth: Widget.textPx(560)
        sheetHeight: Widget.textPx(600)
      }
    }

    // Help with no widget open (inside a detail it is the Help tab)
    StreamedLoader {
      anchors.fill: parent
      wanted: root.page.sheet === "help"
      label: "custom widgets help"

      sourceComponent: PageSheet {
        title: I18n.tr("Help")
        sheetWidth: Widget.textPx(560)
        sheetHeight: Widget.textPx(600)
        onCloseRequested: root.page.closeSheet()

        StyledScrollView {
          id: helpScroll
          Layout.fillWidth: true
          Layout.fillHeight: true
          contentPadding: 0
          showScrollBar: true

          CustomWidgetsHelp {
            width: helpScroll.availableWidth
          }
        }
      }
    }
  }
}
