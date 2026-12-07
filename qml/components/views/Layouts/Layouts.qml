pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.session
import qs.services.ui
import qs.components.methods
import qs.components.reusable
import qs.components.views.base

// The layouts editor: always the last page (pinned by OverlayPages; not
// part of config), an entry page (docs/recipes/tool-page.md; the home and
// its flow to the detail are EntryPage's). The home is the layouts as tiles
// in four sections that fold (EditsManager.layoutSectionOpen: Overlay pages,
// Tool pages, Menus, Screens), each tile previewing its layout as a
// schematic, pages and menus dragged to reorder within their section, a
// tile's menu to duplicate, remove or hide it and New to add a page or a
// menu. An entry's id is "page:<view id>", "menu:<menu id>", "desktop",
// "lockscreen" or "greeter" (OverlayManager.editEntryId). The open entry is
// the editor's selection; its detail is its canvas with its sheets over it
// (the module's settings, the entry's own, TargetSettings, and the module
// library: LayoutsEditorLayout; the desktop's monitor choice drops from a
// Monitor button on the canvas row: DesktopMonitorForm), and it closes when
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
  readonly property var _entries: [].concat(root._entriesOf("pages"), root._entriesOf("tools"), root._entriesOf("menus"), root._entriesOf("screens"))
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

  // The drafts' objects an entry id names (null, or -1, for none)
  function _resolve(id) {
    const viewIndex = root._viewIndex(id);
    const menuIndex = root._menuIndex(id);
    return {
      "view": OverlayManager.localViews?.[viewIndex] ?? null,
      "viewIndex": viewIndex,
      "menu": OverlayManager.menus.localMenus?.[menuIndex] ?? null,
      "menuIndex": menuIndex,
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
    if (found.menu) {
      const placement = root._placementLabel(found.menu);
      return {
        "id": id,
        "title": OverlayManager.menus.menuLabel(found.menu, found.menuIndex),
        "description": OverlayManager.menus.previewing === found.menu.id ? I18n.tr("{0} · {1}", placement, I18n.tr("Shown on screen")) : placement,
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

  // What a tile's preview draws: a tool page's `icon`, else a layout's
  // `modules` with its menu `edge` and `screenBox` (read from the entry's own
  // layout only)
  function _previewOf(id) {
    const found = root._resolve(id);
    if (found.view && OverlayConfig.isTool(found.view.type))
      return {
        "icon": OverlayConfig.viewIcon(found.view.type),
        "modules": [],
        "edge": "",
        "screenBox": null
      };
    if (found.view)
      return {
        "icon": "",
        "modules": found.view.layout.modules,
        "edge": "",
        "screenBox": null
      };
    if (found.menu)
      return {
        "icon": "",
        "modules": found.menu.layout.modules,
        "edge": MenusConfig.isFree(found.menu) ? "" : found.menu.edge,
        "screenBox": OverlayManager.menus.screenBoxOf(found.menu)
      };
    return {
      "icon": "",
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

  Component.onCompleted: OverlayManager.loadLayouts()
  // The page unloads `keptFor` after the overlay closes (or it pages two away)
  Component.onDestruction: OverlayManager.menus.stopPreviewing()

  EntryPage {
    id: entryPage
    page: root.page
    homeLabel: "layouts home"
    detailLabel: "layout"
    implicitWidth: root.windowedWidth(root.pageWidth, 0, root.pageWidth, root.grid.roomWidth)
    implicitHeight: root.pageHeight

    homeComponent: EntryHome {
      id: home

      sections: [
        {
          "id": "pages",
          "title": I18n.tr("Overlay pages"),
          "hint": "",
          "open": EditsManager.layoutSectionOpen("pages"),
          "reorderable": true
        },
        {
          "id": "tools",
          "title": I18n.tr("Tool pages"),
          "hint": "",
          "open": EditsManager.layoutSectionOpen("tools"),
          "reorderable": true
        },
        {
          "id": "menus",
          "title": I18n.tr("Menus"),
          "hint": "",
          "open": EditsManager.layoutSectionOpen("menus"),
          "reorderable": true
        },
        {
          "id": "screens",
          "title": I18n.tr("Screens"),
          "hint": I18n.tr("The desktop, lock screen and login screen."),
          "open": EditsManager.layoutSectionOpen("screens"),
          "reorderable": false
        }
      ]
      onSectionToggled: (id, open) => EditsManager.setLayoutSectionOpen(id, open)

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

          StyledIcon {
            anchors.centerIn: parent
            visible: preview.shown.icon !== ""
            text: preview.shown.icon
            size: "xl"
          }

          Loader {
            anchors.fill: parent
            active: preview.shown.icon === ""
            sourceComponent: LayoutSchematic {
              modules: preview.shown.modules
              edge: preview.shown.edge
              screenBox: preview.shown.screenBox
            }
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
          menuIndex
        } = root._resolve(id);
        if (item === "visibility")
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
      addText: I18n.tr("New")
      onAddRequested: newMenu.openAt(home, home.addRect.x, home.addRect.y + home.addRect.height)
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

      // What New adds: a page, or a menu asking what it is for
      // (MenuSeeds.purposes: how it starts out); the new entry opens
      StyledContextMenu {
        id: newMenu
        parent: home
        items: [
          {
            "id": "page",
            "icon": "add",
            "text": I18n.tr("New page")
          },
          {
            "id": "menu",
            "icon": "menu_open",
            "text": I18n.tr("New menu"),
            "submenu": [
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
        ]
        onTriggered: id => {
          if (id === "page") {
            OverlayManager.addView();
          } else {
            OverlayManager.menus.addMenu(id);
            OverlayManager.editMenu(OverlayManager.menus.selectedMenuIndex);
          }
          root.page.openDetail(OverlayManager.editEntryId, null);
        }
      }
    }

    detailComponent: EntryDetail {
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

      Item {
        id: body

        // The Monitor popdown is open (the detail's, not remembered)
        property bool monitorOpen: false

        Layout.fillWidth: true
        Layout.preferredHeight: detail.bodyHeight

        // Another entry: no popdown, and the canvas takes the keys back
        Connections {
          target: OverlayManager

          function onEditTargetChanged() {
            if (OverlayManager.editTarget !== "desktop" && body.monitorOpen) {
              body.monitorOpen = false;
              editorLayout.focusCanvas();
            }
          }
        }

        LayoutsEditorLayout {
          id: editorLayout
          anchors.fill: parent
          grid: root.grid
          target: root.target

          // The desktop's monitor, in the room the header leaves
          canvasExtras: StyledTextButton {
            id: monitorButton
            visible: OverlayManager.editTarget === "desktop"
            Layout.maximumWidth: editorLayout.canvasExtrasRoom
            implicitHeight: Widget.height
            text: desktopTarget.target?.label ?? ""
            iconText: "arrow_drop_down"
            iconAfter: true
            tooltipText: I18n.tr("Monitor")
            onClicked: {
              body.monitorOpen = true;
              popdownLoader.focusItem();
            }
          }
        }

        // The Monitor popdown, under its button, built only while open
        StreamedLoader {
          id: popdownLoader
          anchors.fill: parent
          z: 2
          wanted: body.monitorOpen && OverlayManager.editTarget === "desktop"
          label: "monitor popdown"

          sourceComponent: InspectorSheet {
            popdown: true
            maxWidth: Style.columnTarget
            title: I18n.tr("Monitor")
            // The button's place; the width and the room are read so a resize re-reads it
            anchorRect: {
              void (body.width + editorLayout.canvasExtrasRoom);
              return monitorButton.mapToItem(body, 0, 0, monitorButton.width, monitorButton.height);
            }
            onCloseRequested: {
              body.monitorOpen = false;
              editorLayout.focusCanvas();
            }

            DesktopMonitorForm {
              screenTarget: desktopTarget
            }
          }
        }
      }
    }
  }
}
