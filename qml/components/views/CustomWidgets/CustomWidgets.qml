pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.apps
import qs.components.methods
import qs.components.reusable
import qs.components.forms
import qs.components.content.parts
import qs.components.views.base

// The Custom widgets page (`qml/components/methods/CustomWidgetData.qml`), an
// entry page (docs/recipes/tool-page.md): a home of widget tiles (My widgets,
// a coming-soon Community tab; search, sort, the use chips and New) and, over
// it, the open widget's detail: its data (the script, its output, and which
// part of it each field reads), its bar look, its module and Help, each a
// tab. A tile grows into its detail and Back shrinks it into the tile; the
// home is built only while no detail has settled over it, and an unsaved
// draft survives Back (CustomWidgetsManager.editor keeps it). New opens the
// New sheet (NewWidgetSheet: Blank, From a template, Import) over the home,
// and Help with no widget open a sheet over CustomWidgetsHelp. Where the page
// was (tab, open widget, its tab, an open sheet) is CustomWidgetsManager.page;
// edits go through the editor's draft and show live on the bars and pages.
BaseView {
  id: root

  readonly property var editor: CustomWidgetsManager.editor
  readonly property var page: CustomWidgetsManager.page
  readonly property var tabNames: [I18n.tr("Data"), I18n.tr("Bar"), I18n.tr("Module"), I18n.tr("Help")]

  // The detail has grown over the home, which is then not built
  property bool _settled: false
  // Back is under way: the home is rebuilt, then the detail shrinks into it
  property bool _shrinking: false

  Component.onCompleted: {
    root.editor.ensureLoaded();
    root.editor.pageShown = root.visible;
    root._settled = root.page.detailShown;
  }
  onVisibleChanged: root.editor.pageShown = root.visible
  Component.onDestruction: root.editor.pageShown = false

  // Back: the home is built again at its remembered scroll, then the detail
  // shrinks into the tile of the open widget (_collapse)
  function _back() {
    if (!(detailLoader.item as EntryDetail)?.shown || root._shrinking)
      return;
    root._shrinking = true;
    root._settled = false;
    root._collapse();
  }

  function _collapse() {
    const home = homeLoader.item as EntryHome;
    const detail = detailLoader.item as EntryDetail;
    if (!home || !detail)
      return;
    const rect = home.rectOf(root.page.detailId);
    detail.from = rect.length > 0 ? rect : null;
    detail.collapse();
  }

  Connections {
    target: root.page
    function onDetailShownChanged() {
      if (!root.page.detailShown)
        root._settled = false;
    }
  }

  Item {
    id: frame
    implicitWidth: root.windowedWidth(root.pageWidth, 0, root.pageWidth, root.grid.roomWidth)
    implicitHeight: root.pageHeight

    StreamedLoader {
      id: homeLoader
      anchors.fill: parent
      wanted: !root._settled
      label: "custom widgets home"
      // Back is waiting for the home, to shrink into its tile
      onItemChanged: {
        if (root._shrinking)
          Qt.callLater(root._collapse);
      }

      sourceComponent: EntryHome {
        id: home

        ids: root.editor.visibleIds
        total: root.editor.items.length
        entryAt: id => {
          const index = root.editor.items.findIndex(def => def.id === id);
          const def = root.editor.items[index];
          if (!def)
            return {};
          return {
            "id": id,
            "title": def.name || def.id,
            "icon": def.icon || "widgets",
            "description": root.editor.usedBy(index),
            "tag": CustomWidgetData.kindOf(def) === "both" ? I18n.tr("Bar and module") : I18n.tr("Bar"),
            "marked": root.editor.changed(index),
            "dimmed": !def.command
          };
        }
        scrollKey: "CustomWidgets/home"
        tabModel: [I18n.tr("My widgets"), I18n.tr("Community")]
        tabIndex: root.page.homeTab
        tabInfo: [
          {
            "comingSoon": false,
            "description": ""
          },
          {
            "comingSoon": true,
            "description": I18n.tr("Widgets other people share will show here.")
          }
        ]
        onTabClicked: index => root.page.selectHomeTab(index)
        onOpenRequested: (id, from) => root.page.openDetail(id, from)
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

        toolbar: ToolBar {
          id: bar

          searchable: true
          searchPlaceholder: I18n.tr("Search custom widgets")
          count: home.count
          total: home.total
          onSearchEdited: root.page.query = bar.searchText
          Component.onCompleted: bar.searchText = root.page.query

          trailing: [
            StyledTextButton {
              id: sortButton
              kind: "tonal"
              implicitHeight: Widget.height
              iconText: "sort"
              text: I18n.tr("Sort by")
              onClicked: sortMenu.openAt(sortButton, 0, sortButton.height)
            },
            StyledIconButton {
              iconText: "help"
              tooltipText: I18n.tr("How custom widgets work")
              onClicked: root.editor.openHelp("output")
            },
            StyledTextButton {
              kind: "tonal"
              implicitHeight: Widget.height
              iconText: "add"
              text: I18n.tr("New custom widget")
              onClicked: root.page.openSheet("new", "blank")
            }
          ]

          filters: [
            Repeater {
              model: ["bar", "module", "unused"]

              ToggleChip {
                id: chip

                required property string modelData

                text: ({
                    "bar": I18n.tr("Bar"),
                    "module": I18n.tr("Module"),
                    "unused": I18n.tr("Unused")
                  })[chip.modelData]
                checked: (root.page.filters.use ?? []).includes(chip.modelData)
                onToggled: root.page.toggleFilter("use", chip.modelData)
              }
            }
          ]
        }

        empty: Item {
          Layout.fillWidth: true
          Layout.fillHeight: true

          EmptyState {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: Math.max(Style.space4, Math.round(parent.height / 3) - Style.iconXl)
            width: Math.min(parent.width, implicitWidth)
            icon: home.total === 0 ? "widgets" : "search_off"
            text: home.total === 0 ? I18n.tr("No custom widgets yet") : I18n.tr("No matches")
            hint: home.total === 0 ? I18n.tr("Add a custom widget with New: point it at a script, then pick what its output shows on the bar and in its module.") : ""
            actionText: home.total === 0 ? I18n.tr("How custom widgets work") : I18n.tr("Clear")
            onTriggered: {
              if (home.total === 0) {
                root.editor.openHelp("output");
                return;
              }
              root.page.clearFilters();
              root.page.query = "";
              bar.searchText = "";
            }
          }
        }

        StyledContextMenu {
          id: sortMenu
          parent: home
          items: [
            {
              "id": "edited",
              "icon": "history",
              "text": I18n.tr("Recently edited")
            },
            {
              "id": "name",
              "icon": "sort_by_alpha",
              "text": I18n.tr("Name")
            },
            {
              "id": "used",
              "icon": "bar_chart",
              "text": I18n.tr("Most used")
            }
          ]
          onTriggered: id => root.page.sortBy = id
        }
      }
    }

    StreamedLoader {
      id: detailLoader
      anchors.fill: parent
      wanted: root.page.detailShown || root._shrinking
      label: "custom widget"
      rise: false

      sourceComponent: EntryDetail {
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
        dirty: root.editor.isDirty
        onSave: root.editor.save()
        onReset: root.editor.reset()
        tabModel: root.tabNames
        tabIndex: root.editor.tab
        tabMarked: root.editor.changedTabs
        onTabClicked: index => root.editor.selectTab(index)
        onOpenRequested: id => root.page.openDetail(id, null)
        onBackRequested: root._back()
        onSettled: root._settled = root.page.detailShown
        onClosed: {
          const id = root.page.detailId;
          const home = homeLoader.item as EntryHome;
          root.page.closeDetail();
          root._shrinking = false;
          home?.focusEntry(id);
        }
        // Grows out of the tile it was opened from; from the whole page when
        // the page was rebuilt with it open
        Component.onCompleted: detail.open(root._settled ? null : root.page.detailFrom)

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

        // Where to put it: hints only (nothing here writes a bar or a page);
        // hidden while unsaved, so no bar or page names an unsaved id
        RowLayout {
          Layout.fillWidth: true
          spacing: Widget.spacing
          visible: !root.editor.isDirty

          SettingsLink {
            page: "BarEditor"
            text: I18n.tr("Put it on a bar")
            icon: "toolbar"
          }
          SettingsLink {
            page: "Layouts"
            text: I18n.tr("Put it on a page")
            icon: "dashboard"
          }
        }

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
          DataTab {}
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
            availableHeight: detail.bodyHeight
          }
        }
      }
    }

    // The New sheet, built only while open (CustomWidgetsManager.page); the
    // loader covers the page, so the sheet is centred on it
    StreamedLoader {
      anchors.fill: parent
      wanted: root.page.sheet === "new"
      label: "new custom widget"

      sourceComponent: NewWidgetSheet {
        sheetWidth: frame.width - Widget.padding * 4
        sheetHeight: frame.height * 0.8
      }
    }

    // Help with no widget open (inside a detail it is the Help tab)
    StreamedLoader {
      anchors.fill: parent
      wanted: root.page.sheet === "help"
      label: "custom widgets help"

      sourceComponent: PageSheet {
        title: I18n.tr("Help")
        sheetWidth: frame.width - Widget.padding * 4
        sheetHeight: frame.height * 0.8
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
