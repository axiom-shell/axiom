pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.apps
import qs.services.session
import qs.services.ui
import qs.components.methods
import qs.components.reusable
import qs.components.views.base

// The layouts editor: always the last page (pinned by OverlayPages; not
// part of config), an entry page (docs/recipes/tool-page.md; the home and
// its flow to the detail are EntryPage's). Its tabs are Layouts {Mine, Other
// configs} and Widgets {Mine, Other configs, Community}; the Other configs and
// Community leaves are coming soon (OverlayManager.layoutsPage holds the tab
// shown). Layouts > Mine is described below. Widgets > Mine is the custom
// widgets (CustomWidgetsHome's tiles, CustomWidgetsDetail's Data, Bar, Module
// and Help tabs; their state is CustomWidgetsManager.page, their draft
// CustomWidgetsManager.editor): its New sheet (NewWidgetSheet, under + New) and
// help sheet are this page's children and show only while that leaf does (the
// sheet key outlives a leaf switch), and the widgets' previews and samples run
// only while it shows (`editor.pageShown`).
// Layouts > Mine's home is the layouts as tiles
// in five sections that fold (EditsManager.layoutSectionOpen: Overlay pages,
// Bars, Menus, Screens, Tool pages), an empty one saying so, each page, bar,
// menu and screen tile previewing its layout as a schematic, a tool page a
// short card, pages and menus dragged to reorder within their section, a
// tile's menu to duplicate, remove or hide it and a + on Overlay pages, Bars and
// Menus to add one. An entry's id is "page:<view id>", "bar:<bar id>", "menu:<menu id>", "desktop",
// "lockscreen" or "greeter" (OverlayManager.editEntryId). The open entry is
// the editor's selection; its detail is its canvas, unboxed under the
// detail's header (which holds the count, ⓘ, undo/redo, the entry's settings,
// Show on screen, Add module and the Desktop's Monitor button, whose choice
// drops from it: DesktopMonitorForm), with its sheets over it (the module's
// settings, the entry's own, TargetSettings, and the module library:
// LayoutsEditorLayout; a bar's detail is its board over docked columns,
// BarBoardLayout, with its settings in a sheet), and it closes when
// the selection names nothing (a discarded new page, the last menu gone, a
// lock or login screen no longer editable). Where the page was is
// OverlayManager.layoutsPage.
// Edits go through OverlayManager's (pages and menus), DesktopManager's,
// LockManager's and GreeterManager's drafts until saved; a menu's and the
// desktop's show live on screen.
BaseView {
  id: root

  readonly property var page: OverlayManager.layoutsPage

  // The entries the home shows (their ids and titles, in section then config
  // order): from the drafts only
  readonly property var _entries: [].concat(root._entriesOf("pages"), root._entriesOf("bars"), root._entriesOf("menus"), root._entriesOf("screens"), root._entriesOf("tools"))
  readonly property var _editors: ({
      "desktop": DesktopManager.editor,
      "lockscreen": LockManager.editor,
      "greeter": GreeterManager.editor
    })

  // What's being edited (OverlayManager.editTarget), as the canvas shows it
  readonly property EditTarget target: OverlayManager.editTarget === "menu" ? menuTarget : OverlayManager.editTarget === "desktop" ? desktopTarget : OverlayManager.editTarget === "lockscreen" ? lockscreenTarget : OverlayManager.editTarget === "greeter" ? greeterTarget : pageTarget

  // The section's entries [{ id, title }] in config order
  function _entriesOf(section) {
    const views = OverlayManager.localViews ?? [];
    if (section === "pages" || section === "tools")
      return views.map((view, i) => ({
            "id": "page:" + view.id,
            "title": OverlayConfig.viewLabel(view, i),
            "tool": OverlayConfig.isTool(view.type)
          })).filter(entry => entry.tool === (section === "tools"));
    if (section === "bars")
      return (BarManager.localConfig ?? []).map((bar, i) => ({
            "id": "bar:" + bar.id,
            "title": BarManager.barLabel(i)
          }));
    if (section === "menus")
      return (OverlayManager.menus.localMenus ?? []).map((menu, i) => ({
            "id": "menu:" + menu.id,
            "title": OverlayManager.menus.menuLabel(menu, i)
          }));
    if (section !== "screens")
      return [];
    return [
      {
        "id": "desktop",
        "title": I18n.tr("Desktop")
      }
    ].concat(OverlayManager.lockscreenEditable ? [
      {
        "id": "lockscreen",
        "title": I18n.tr("Lock screen")
      }
    ] : [], OverlayManager.greeterEditable ? [
      {
        "id": "greeter",
        "title": I18n.tr("Login screen")
      }
    ] : []);
  }

  function _viewIndex(id) {
    return (OverlayManager.localViews ?? []).findIndex(view => "page:" + view.id === id);
  }

  function _menuIndex(id) {
    return (OverlayManager.menus.localMenus ?? []).findIndex(menu => "menu:" + menu.id === id);
  }

  function _barIndex(id) {
    return (BarManager.localConfig ?? []).findIndex(bar => "bar:" + bar.id === id);
  }

  // The drafts' objects an entry id names (null, or -1, for none)
  function _resolve(id) {
    const viewIndex = root._viewIndex(id);
    const menuIndex = root._menuIndex(id);
    const barIndex = root._barIndex(id);
    return {
      "view": OverlayManager.localViews?.[viewIndex] ?? null,
      "viewIndex": viewIndex,
      "menu": OverlayManager.menus.localMenus?.[menuIndex] ?? null,
      "menuIndex": menuIndex,
      "bar": BarManager.localConfig?.[barIndex] ?? null,
      "barIndex": barIndex,
      "editor": root._editors[id] ?? null
    };
  }

  function _countLabel(n) {
    return n === 0 ? I18n.tr("No modules") : n === 1 ? I18n.tr("1 module") : I18n.tr("{0} modules", n);
  }

  // I18n.tr("Edge") I18n.tr("Strip") I18n.tr("Free") (a menu's placement label)
  function _placementLabel(menu) {
    return I18n.tr(MenusConfig.placementLabels[menu.placement] ?? menu.placement);
  }

  function _entryIcon(id) {
    const found = root._resolve(id);
    if (found.view)
      return OverlayConfig.pageIcon(found.view);
    if (found.bar)
      return Utils.edgeArrow(found.bar.edge);
    if (found.menu)
      return MenusConfig.isFree(found.menu) ? "menu_open" : Utils.edgeArrow(found.menu.edge);
    return id === "desktop" ? "desktop_windows" : id === "lockscreen" ? "lock" : id === "greeter" ? "login" : "";
  }

  // What a tile shows (EntryHome.entryAt); null for an id the drafts no
  // longer hold
  function _entry(id) {
    const found = root._resolve(id);
    if (found.view) {
      const tool = OverlayConfig.isTool(found.view.type);
      const hidden = found.view.visible === false;
      const items = tool ? [] : [
        {
          "id": "duplicate",
          "icon": "content_copy",
          "text": I18n.tr("Duplicate this page")
        },
        {
          "id": "remove",
          "icon": "delete",
          "text": I18n.tr("Remove this page")
        }
      ];
      return {
        "id": id,
        "title": OverlayConfig.viewLabel(found.view, found.viewIndex),
        "description": tool ? "" : root._countLabel(found.view.layout.modules.length),
        "section": tool ? "tools" : "pages",
        "origin": tool ? "builtin" : "mine",
        "icon": tool ? OverlayConfig.viewIcon(found.view.type) : "",
        "hidden": hidden,
        "marked": OverlayManager.viewChanged(found.viewIndex),
        "dimmed": false,
        "menuItems": items.concat([
          {
            "id": "visibility",
            "icon": hidden ? "visibility_off" : "visibility",
            "text": hidden ? I18n.tr("Show in the navigator") : I18n.tr("Hide from the navigator")
          }
        ])
      };
    }
    if (found.bar) {
      return {
        "id": id,
        "title": BarManager.barLabel(found.barIndex),
        "description": found.bar.screen?.mode === "all" ? I18n.tr("On every monitor") : "",
        "section": "bars",
        "origin": "mine",
        "hidden": false,
        "marked": BarManager.barChanged(found.barIndex),
        "dimmed": found.bar.enabled === false,
        "menuItems": [
          {
            "id": "duplicate",
            "icon": "content_copy",
            "text": I18n.tr("Copy this bar")
          }
        ].concat((BarManager.localConfig?.length ?? 0) > 1 ? [
          {
            "id": "remove",
            "icon": "delete",
            "text": I18n.tr("Remove this bar")
          }
        ] : [])
      };
    }
    if (found.menu) {
      const placement = root._placementLabel(found.menu);
      return {
        "id": id,
        "title": OverlayManager.menus.menuLabel(found.menu, found.menuIndex),
        "description": placement,
        "tag": OverlayManager.menus.previewing === found.menu.id ? I18n.tr("On screen") : "",
        "section": "menus",
        "origin": "mine",
        "hidden": false,
        "marked": OverlayManager.menus.menuChanged(found.menuIndex),
        "dimmed": found.menu.enabled === false,
        "menuItems": [
          {
            "id": "duplicate",
            "icon": "content_copy",
            "text": I18n.tr("Duplicate this menu")
          },
          {
            "id": "remove",
            "icon": "delete",
            "text": I18n.tr("Remove this menu")
          }
        ]
      };
    }
    const editor = found.editor;
    if (!editor)
      return null;
    return {
      "id": id,
      "title": root._entriesOf("screens").find(entry => entry.id === id)?.title ?? "",
      "description": root._countLabel(editor.localLayout?.modules?.length ?? 0),
      "section": "screens",
      "origin": "mine",
      "hidden": false,
      "dimmed": false,
      "menuItems": []
    };
  }

  // What a tile's preview draws: a layout's `modules` with its menu `edge` and `screenBox` (read from the entry's own
  // layout only)
  function _previewOf(id) {
    const found = root._resolve(id);
    if (found.view)
      return {
        "modules": found.view.layout.modules,
        "edge": "",
        "screenBox": null
      };
    if (found.bar)
      return {
        "modules": [],
        "edge": found.bar.edge,
        "screenBox": {
          "x": 0,
          "y": 0,
          "w": 16,
          "h": 9
        }
      };
    if (found.menu)
      return {
        "modules": found.menu.layout.modules,
        "edge": MenusConfig.isFree(found.menu) ? "" : found.menu.edge,
        "screenBox": OverlayManager.menus.screenBoxOf(found.menu)
      };
    return {
      "modules": found.editor?.localLayout?.modules ?? [],
      "edge": "",
      "screenBox": found.editor?.localLayout ? ({
          "x": 0,
          "y": 0,
          "w": found.editor.grid.cols,
          "h": found.editor.grid.rows
        }) : null
    };
  }

  // Moves page `from` to place `to` within `group` (indices into the
  // views), counted as if it were still in place
  function moveWithin(group, from, to) {
    if (group.length === 0)
      return;
    OverlayManager.moveView(from, to < group.length ? group[to] : group[group.length - 1] + 1);
  }

  PageTarget {
    id: pageTarget
  }
  MenuTarget {
    id: menuTarget
  }
  DesktopTarget {
    id: desktopTarget
  }
  LockscreenTarget {
    id: lockscreenTarget
  }
  GreeterTarget {
    id: greeterTarget
  }

  Component.onCompleted: {
    OverlayManager.loadLayouts();
    CustomWidgetsManager.editor.ensureLoaded();
  }
  // The page unloads `keptFor` after the overlay closes (or it pages two away)
  Component.onDestruction: OverlayManager.menus.stopPreviewing()

  // The widgets' previews and samples run only while Widgets › Mine shows
  Binding {
    target: CustomWidgetsManager.editor
    property: "pageShown"
    value: root.visible && entryPage.tabId === "widgets/mine"
    restoreMode: Binding.RestoreValue
  }

  EntryPage {
    id: entryPage
    page: root.page
    tabs: [
      {
        "id": "layouts",
        "label": I18n.tr("Layouts"),
        "options": [
          {
            "id": "mine",
            "label": I18n.tr("Mine"),
            "page": root.page,
            "homeComponent": homeComp,
            "detailComponent": detailComp,
            "homeLabel": "layouts home",
            "detailLabel": "layout",
            "marked": OverlayManager.layoutsDirty
          },
          {
            "id": "other",
            "label": I18n.tr("Other configs"),
            "comingSoon": true
          }
        ]
      },
      {
        "id": "widgets",
        "label": I18n.tr("Widgets"),
        "options": [
          {
            "id": "mine",
            "label": I18n.tr("Mine"),
            "page": CustomWidgetsManager.page,
            "homeComponent": widgetsHomeComp,
            "detailComponent": widgetsDetailComp,
            "homeLabel": "custom widgets home",
            "detailLabel": "custom widget",
            "marked": CustomWidgetsManager.editor.dirty
          },
          {
            "id": "other",
            "label": I18n.tr("Other configs"),
            "comingSoon": true
          },
          {
            "id": "community",
            "label": I18n.tr("Community"),
            "comingSoon": true
          }
        ]
      }
    ]
    implicitWidth: root.windowedWidth(root.pageWidth, 0, root.pageWidth, root.grid.roomWidth)
    implicitHeight: root.pageHeight

    Component {
      id: widgetsHomeComp

      CustomWidgetsHome {}
    }

    Component {
      id: widgetsDetailComp

      CustomWidgetsDetail {
        grid: root.grid
      }
    }

    // The widgets' New sheet, built only while open (CustomWidgetsManager.page)
    // and while Widgets › Mine shows (the sheet key outlives a leaf switch); the
    // loader covers the page, as the home does, so the home's add rect is the
    // sheet's parent's: it sits under + New
    StreamedLoader {
      anchors.fill: parent
      wanted: CustomWidgetsManager.page.sheet === "new" && entryPage.tabId === "widgets/mine"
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
      wanted: CustomWidgetsManager.page.sheet === "help" && entryPage.tabId === "widgets/mine"
      label: "custom widgets help"

      sourceComponent: PageSheet {
        title: I18n.tr("Help")
        sheetWidth: Widget.textPx(560)
        sheetHeight: Widget.textPx(600)
        onCloseRequested: CustomWidgetsManager.page.closeSheet()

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

    Component {
      id: homeComp

      EntryHome {
        id: home

        sections: [
          {
            "id": "pages",
            "title": I18n.tr("Overlay pages"),
            "open": EditsManager.layoutSectionOpen("pages"),
            "actions": [
              {
                "id": "page",
                "icon": "add",
                "tooltip": I18n.tr("New page")
              }
            ],
            "emptyText": I18n.tr("No overlay pages yet"),
            "hideable": true,
            "reorderable": true
          },
          {
            "id": "bars",
            "title": I18n.tr("Bars"),
            "open": EditsManager.layoutSectionOpen("bars"),
            "actions": [
              {
                "id": "bar",
                "icon": "add",
                "tooltip": I18n.tr("New bar")
              }
            ],
            "emptyText": I18n.tr("No bars yet"),
            "reorderable": false
          },
          {
            "id": "menus",
            "title": I18n.tr("Menus"),
            "open": EditsManager.layoutSectionOpen("menus"),
            "actions": [
              {
                "id": "menu",
                "icon": "add",
                "tooltip": I18n.tr("New menu"),
                "menuItems": [
                  {
                    "id": "edge",
                    "icon": "border_outer",
                    "text": I18n.tr("On a screen edge")
                  },
                  {
                    "id": "popout",
                    "icon": "web_asset",
                    "text": I18n.tr("A bar widget's popout")
                  },
                  {
                    "id": "submenu",
                    "icon": "menu_open",
                    "text": I18n.tr("A submenu")
                  },
                  {
                    "id": "free",
                    "icon": "picture_in_picture",
                    "text": I18n.tr("Free")
                  }
                ]
              }
            ],
            "emptyText": I18n.tr("No menus yet"),
            "reorderable": true
          },
          {
            "id": "screens",
            "title": I18n.tr("Screens"),
            "open": EditsManager.layoutSectionOpen("screens"),
            "reorderable": false
          },
          {
            "id": "tools",
            "title": I18n.tr("Tool pages"),
            "open": EditsManager.layoutSectionOpen("tools"),
            "look": "card",
            "hideable": true,
            "reorderable": true
          }
        ]
        hideTooltip: I18n.tr("Hide from the navigator")
        showTooltip: I18n.tr("Show in the navigator")
        onHiddenToggled: (id, hidden) => OverlayManager.setViewVisible(root._viewIndex(id), !hidden)
        onSectionToggled: (id, open) => EditsManager.setLayoutSectionOpen(id, open)
        // A + on Overlay pages adds a page; on Bars a bar; on Menus a pick of what the menu is for
        // (MenuSeeds.purposes: how it starts out) adds one; the new entry opens
        onSectionTriggered: (sectionId, itemId) => {
          if (sectionId === "pages") {
            OverlayManager.addView();
          } else if (sectionId === "bars") {
            BarManager.addBar();
            OverlayManager.editBar(BarManager.selectedBarIndex);
          } else {
            OverlayManager.menus.addMenu(itemId);
            OverlayManager.editMenu(OverlayManager.menus.selectedMenuIndex);
          }
          root.page.openDetail(OverlayManager.editEntryId, null);
        }

        ids: LibraryOrder.filtered(root._entries, root.page.query, entry => entry.title, () => "").map(entry => entry.id)
        total: root._entries.length
        entryAt: id => {
          const entry = root._entry(id);
          return entry?.section === "screens" ? Object.assign({}, entry, {
            "marked": root._editors[id].isDirty
          }) : entry;
        }
        preview: Component {
          Item {
            id: preview

            required property string entryId
            readonly property var shown: root._previewOf(preview.entryId)

            // Never reaches the layout: the tile takes the click
            enabled: false

            LayoutSchematic {
              anchors.fill: parent
              modules: preview.shown.modules
              edge: preview.shown.edge
              screenBox: preview.shown.screenBox
            }
          }
        }
        scrollKey: "Layouts/home"

        reorderable: root.page.query === ""
        onMoveRequested: (id, toIndex) => {
          if (id.startsWith("menu:")) {
            OverlayManager.menus.moveMenu(root._menuIndex(id), toIndex);
            return;
          }
          const tool = root._entry(id)?.section === "tools";
          const group = (OverlayManager.localViews ?? []).map((view, i) => i).filter(i => OverlayConfig.isTool(OverlayManager.localViews[i].type) === tool);
          root.moveWithin(group, root._viewIndex(id), toIndex);
        }

        onMenuTriggered: (id, item) => {
          const {
            viewIndex: index,
            menuIndex,
            barIndex
          } = root._resolve(id);
          if (barIndex >= 0) {
            if (item === "duplicate")
              BarManager.duplicateBar(barIndex);
            else
              BarManager.removeBar(barIndex);
          } else if (item === "visibility")
            OverlayManager.setViewVisible(index, OverlayManager.localViews[index].visible === false);
          else if (item === "duplicate" && index >= 0)
            OverlayManager.duplicateView(index);
          else if (item === "duplicate")
            OverlayManager.menus.duplicateMenu(menuIndex);
          else if (index >= 0)
            OverlayManager.removeView(index);
          else
            OverlayManager.menus.removeMenu(menuIndex);
        }

        searchPlaceholder: I18n.tr("Search layouts")
        searchText: root.page.query
        onSearchEdited: root.page.query = home.searchText
        dirty: OverlayManager.layoutsDirty
        onSave: OverlayManager.saveLayouts()
        onReset: OverlayManager.resetLayouts()

        emptyIcon: "search_off"
        emptyText: I18n.tr("No matches")
        emptyActionText: I18n.tr("Clear")
        onEmptyTriggered: {
          root.page.query = "";
          home.searchText = "";
        }
      }
    }

    Component {
      id: detailComp

      EntryDetail {
        id: detail

        title: root._entry(root.page.detailId)?.title ?? ""
        icon: root._entryIcon(root.page.detailId)
        entryId: root.page.detailId
        siblings: root._entriesOf(root._entry(root.page.detailId)?.section ?? "").map(entry => ({
              "id": entry.id,
              "title": entry.title,
              "icon": root._entryIcon(entry.id)
            }))
        switcherTooltip: I18n.tr("Switch layout")
        // The body is the editor, sized to the pane (bodyHeight): it never
        // scrolls, so no scroll lane beside it
        showScrollBar: false
        dirty: OverlayManager.layoutsDirty
        canSave: OverlayManager.layoutsProblems.length === 0
        onSave: OverlayManager.saveLayouts()
        onReset: OverlayManager.resetLayouts()
        count: body.editorLayout?.canvasCount ?? -1
        help: body.barBoard?.boardHelp ?? body.editorLayout?.canvasHelp ?? ""

        // The desktop's monitor, in the room the header leaves
        titleExtras: StyledTextButton {
          id: monitorButton
          visible: OverlayManager.editTarget === "desktop"
          Layout.maximumWidth: detail.titleExtrasRoom
          implicitHeight: Widget.height
          text: desktopTarget.target?.label ?? ""
          iconText: "arrow_drop_down"
          iconAfter: true
          tooltipText: I18n.tr("Monitor")
          onClicked: {
            monitorPopdown.open = true;
            monitorPopdown.focusSheet();
          }
        }

        // Undo and redo, then (a bar's) the drop order, the entry's settings,
        // Show on screen and Add module (not a bar's: its library is docked)
        headerTools: [
          UndoRedoButtons {
            visible: OverlayManager.editTarget === "bar" || root.target.editable
            canUndo: OverlayManager.editTarget === "bar" ? BarManager.history.canUndo : root.target.editor.canUndo
            canRedo: OverlayManager.editTarget === "bar" ? BarManager.history.canRedo : root.target.editor.canRedo
            onUndo: OverlayManager.editTarget === "bar" ? BarManager.history.undo() : root.target.editor.undo()
            onRedo: OverlayManager.editTarget === "bar" ? BarManager.history.redo() : root.target.editor.redo()
          },
          StyledIconButton {
            visible: OverlayManager.editTarget === "bar"
            kind: body.barBoard?.showDropOrder ? "primary" : "text"
            iconText: "format_list_numbered"
            size: Widget.height
            tooltipText: body.barBoard?.showDropOrder ? I18n.tr("Hide the drop order") : I18n.tr("Show the order widgets drop in when the bar is crowded")
            onClicked: body.barBoard.showDropOrder = !body.barBoard.showDropOrder
          },
          FlatIconButton {
            id: settingsButton
            iconText: "settings"
            size: Widget.height
            enabled: OverlayManager.editTarget === "bar" ? BarManager.selectedBar() !== null : root.target.settingsHint === ""
            tooltipText: OverlayManager.editTarget === "bar" ? I18n.tr("Bar settings") : root.target.settingsHint !== "" ? root.target.settingsHint : root.target.settingsTitle
            Layout.minimumWidth: settingsButton.implicitWidth
            onClicked: OverlayManager.layoutsPage.openInspector(OverlayManager.editTarget === "bar" ? "bar" : "target")
          },
          StyledIconButton {
            visible: OverlayManager.editTarget !== "bar" && root.target.canPreview
            enabled: root.target.previewHint === ""
            kind: root.target.previewing ? "primary" : "text"
            iconText: root.target.previewing ? "visibility_off" : "visibility"
            size: Widget.height
            tooltipText: root.target.previewHint !== "" ? root.target.previewHint : root.target.previewing ? I18n.tr("Hide from screen") : root.target.previewTooltip
            onClicked: root.target.togglePreviewing()
          },
          StyledTextButton {
            visible: OverlayManager.editTarget !== "bar" && root.target.editable
            iconText: "add"
            text: I18n.tr("Add module")
            implicitHeight: Widget.height
            onClicked: OverlayManager.layoutsPage.openInspector("library")
          }
        ]

        Item {
          id: body

          Layout.fillWidth: true
          Layout.preferredHeight: detail.bodyHeight

          readonly property LayoutsEditorLayout editorLayout: bodyLoader.item as LayoutsEditorLayout
          readonly property BarBoardLayout barBoard: bodyLoader.item as BarBoardLayout

          // The layouts editor, or for a bar its board
          Loader {
            id: bodyLoader
            anchors.fill: parent
            sourceComponent: OverlayManager.editTarget === "bar" ? boardComponent : editorComponent
          }

          Component {
            id: editorComponent

            LayoutsEditorLayout {
              grid: root.grid
              target: root.target
            }
          }

          Component {
            id: boardComponent

            BarBoardLayout {}
          }

          // The Monitor popdown, under its button
          PopdownHost {
            id: monitorPopdown
            available: OverlayManager.editTarget === "desktop"
            title: I18n.tr("Monitor")
            label: "monitor popdown"
            // The button's place; the width and the room are read so a resize re-reads it
            anchorRect: {
              void (body.width + detail.titleExtrasRoom);
              return monitorButton.mapToItem(body, 0, 0, monitorButton.width, monitorButton.height);
            }
            returnKeys: () => body.editorLayout?.focusCanvas()

            DesktopMonitorForm {
              screenTarget: desktopTarget
            }
          }
        }
      }
    }
  }
}
