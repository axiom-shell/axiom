pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.apps
import qs.services.ui
import qs.components.methods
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
  readonly property var tabNames: [I18n.tr("Data"), I18n.tr("Bar"), I18n.tr("Module"), I18n.tr("Help")]

  // The first bar's look, across, for the tiles' previews (null: no bar)
  readonly property var _previewBar: ScreenEdgeManager.bars[0] ? Object.assign({}, ScreenEdgeManager.bars[0], {
    "vertical": false
  }) : null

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

      EntryHome {
        id: home

        ids: root.editor.visibleIds
        total: root.editor.items.length
        dirty: root.editor.dirty
        onSave: root.editor.save()
        onReset: root.editor.reset()
        entryAt: id => {
          const index = root.editor.items.findIndex(def => def.id === id);
          const def = root.editor.items[index];
          if (!def)
            return null;
          const kind = CustomWidgetData.kindOf(def) === "both" ? I18n.tr("Bar and module") : I18n.tr("Bar");
          const used = root.editor.usedCount(index);
          return {
            "id": id,
            "title": def.name || def.id,
            "description": used > 0 ? I18n.tr("{0} · used on {1}", kind, used) : I18n.tr("{0} · unused", kind),
            "marked": root.editor.changed(index),
            "dimmed": !def.command
          };
        }
        preview: Component {
          Item {
            id: preview

            required property string entryId
            readonly property var def: root.editor.items.find(item => item.id === preview.entryId)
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
              active: preview.built && root.editor.pageShown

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
          const index = root.editor.items.findIndex(def => def.id === id);
          if (item === "duplicate")
            root.editor.duplicate(index);
          else
            root.editor.remove(index);
        }

        searchPlaceholder: I18n.tr("Search custom widgets")
        searchText: root.page.query
        onSearchEdited: root.page.query = home.searchText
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
        filters: root.page.filters
        onFilterToggled: (group, value) => root.page.toggleFilter(group, value)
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
        sortBy: root.page.sortBy
        onSortPicked: value => root.page.sortBy = value
        addText: I18n.tr("New")
        onAddRequested: root.page.openSheet("new", "blank")
        helpTooltip: I18n.tr("How custom widgets work")
        onHelpRequested: root.editor.openHelp("output")

        emptyIcon: home.total === 0 ? "widgets" : "search_off"
        emptyText: home.total === 0 ? I18n.tr("No custom widgets yet") : I18n.tr("No matches")
        emptyHint: home.total === 0 ? I18n.tr("Add a custom widget with New: point it at a script, then pick what its output shows on the bar and in its module.") : ""
        emptyActionText: home.total === 0 ? I18n.tr("How custom widgets work") : I18n.tr("Clear")
        onEmptyTriggered: {
          if (home.total === 0) {
            root.editor.openHelp("output");
            return;
          }
          root.page.clearFilters();
          root.page.query = "";
          home.searchText = "";
        }
      }
    }

    Component {
      id: detailComp

      EntryDetail {
        id: detail

        title: root.editor.selected?.name || root.editor.selected?.id || ""
        icon: root.editor.selected?.icon || "widgets"
        entryId: root.editor.selectedId
        siblings: root.editor.items.map(def => ({
              "id": def.id,
              "title": def.name || def.id,
              "icon": def.icon || "widgets"
            }))
        switcherTooltip: I18n.tr("Switch widget")
        scrollKey: "CustomWidgets/" + root.editor.tab
        // The Module tab's canvas fills the body: no scroll lane beside it
        showScrollBar: root.editor.tab !== 2
        dirty: root.editor.dirty
        onSave: root.editor.save()
        onReset: root.editor.reset()
        tabModel: root.tabNames
        tabIndex: root.editor.tab
        tabMarked: root.editor.changedTabs
        onTabClicked: index => root.editor.selectTab(index)

        // Undo/Redo for every tab: the one history is the definition's
        headerTools: [
          UndoRedoButtons {
            canUndo: root.editor.elements.canUndo
            canRedo: root.editor.elements.canRedo
            onUndo: root.editor.elements.undo()
            onRedo: root.editor.elements.redo()
          },
          FlatIconButton {
            iconText: "content_copy"
            tooltipText: I18n.tr("Duplicate")
            onClicked: root.editor.duplicate(root.editor.selectedIndex)
          },
          FlatIconButton {
            iconText: "delete"
            tooltipText: I18n.tr("Remove this custom widget")
            onClicked: root.editor.remove(root.editor.selectedIndex)
          },
          // Copy: the definition on the clipboard, to share by hand
          FlatIconButton {
            iconText: "share"
            tooltipText: I18n.tr("Copy this widget to share")
            onClicked: root.editor.copyDefinition()
          }
        ]

        Notice {
          Layout.fillWidth: true
          visible: root.editor.copyNote !== ""
          status: "success"
          text: root.editor.copyNote
          actionText: I18n.tr("Dismiss")
          onTriggered: root.editor.copyNote = ""
        }

        // Only the shown tab is built (the pane's own bleed keeps its rows'
        // hover whole)
        KeyedLoader {
          id: tabLoader
          Layout.fillWidth: true
          Layout.preferredHeight: childrenRect.height
          key: root.editor.tab + ":" + root.editor.selectedId
          sourceComponent: root.editor.tab === 3 ? helpTab : root.editor.tab === 1 ? barTab : root.editor.tab === 2 ? moduleTab : dataTab
        }

        Component {
          id: helpTab
          CustomWidgetsHelp {}
        }
        Component {
          id: dataTab
          DataTab {
            dirty: detail.dirty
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
            availableHeight: detail.bodyHeight - tabLoader.y
          }
        }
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
