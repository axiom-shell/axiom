pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services.ui
import qs.components.methods
import qs.components.reusable

// The right-click menu of a grid's module or group, for both editors (the
// layouts editor's, and the custom widgets editor's as its element menu): the
// host sets `source` and `others` as it opens it (the right click has already
// made the selection source plus others), and every row acts on the
// selection as its key does. A host's own rows go in `leadItems` (first) and
// `extraItems` (before Remove), answered by the host's own `onTriggered` on
// the instance; this one acts only on its own ids (settings, duplicate, copy,
// paste, size:, align:, distribute:, replace:, move:, remove). Copy and Paste
// are signals the host answers with its clipboard. `target` is the layouts
// editor's EditTarget (null elsewhere: no Move to); the replace types come
// from the host (the layouts modules or the element kinds).
StyledContextMenu {
  id: root

  // The drag layer holding the grid: its `editor` is the grid acted on
  required property var dragLayer
  property var target: null
  // The module right-clicked, and the rest of its group
  property int source: -1
  property var others: []
  // Whether the host's clipboard holds something
  property bool canPaste: false
  // The types Replace with offers ({ type, label, group }) and their group
  // order, as EditorLibrary's `types` and `groups`
  property var replaceTypes: []
  property var replaceGroups: []
  // The host's own rows
  property var leadItems: []
  property var extraItems: []

  signal settingsRequested(int index)
  signal copyRequested
  signal pasteRequested

  readonly property var editor: root.dragLayer.editor

  // Size ▸: the module's default size, then the card presets that differ
  // from it, each where it fits
  function _sizeItems(module) {
    const editor = root.editor;
    const scale = editor.sizeScale;
    const size = editor.defaultSize(CustomWidgetsConfig.libraryKey(module));
    const row = (w, h, text) => ({
          "id": "size:" + w + "x" + h,
          "text": text,
          "enabled": editor.canResize(root.source, w, h)
        });
    return [row(size[0], size[1], I18n.tr("Default size"))].concat([[1, 1], [2, 1], [1, 2], [2, 2], [4, 2]].filter(card => card[0] * scale !== size[0] || card[1] * scale !== size[1]).map(card => row(card[0] * scale, card[1] * scale, I18n.tr("{0} × {1} cards", card[0], card[1]))));
  }

  // A row per align or distribute choice, enabled when its plan moves something
  function _arrangeItems(choices, prefix, planOf) {
    return choices.map(choice => {
      const plan = planOf(choice);
      return {
        "id": prefix + choice.id,
        "icon": choice.icon,
        "text": choice.text,
        "enabled": plan.valid && !plan.noop
      };
    });
  }

  // Move to ▸: the other Custom pages and the menus whose host takes every
  // module carried
  function _moveItems(modules) {
    const fits = host => modules.every(module => OverlayConfig.allowedIn(CustomWidgetsConfig.libraryKey(module), host));
    const pages = fits("overlay") ? (OverlayManager.localViews ?? []).map((view, i) => view.type === "Custom" ? {
        "id": "move:page:" + view.id,
        "text": OverlayConfig.viewLabel(view, i)
      } : null) : [];
    const menus = fits("menu") ? (OverlayManager.menus.localMenus ?? []).map((menu, i) => ({
          "id": "move:menu:" + menu.id,
          "text": OverlayManager.menus.menuLabel(menu, i)
        })) : [];
    return pages.concat(menus).filter(entry => entry && entry.id.slice(5) !== OverlayManager.editEntryId);
  }

  function _items() {
    const editor = root.editor;
    const group = root.others.length > 0;
    const module = editor.module(root.source);
    const removable = editor.selection().filter(i => editor.canRemove(i));
    const items = root.leadItems.slice();
    if (!group)
      items.push({
        "id": "settings",
        "icon": "settings",
        "text": I18n.tr("Settings")
      });
    items.push({
      "id": "duplicate",
      "icon": "content_copy",
      "text": I18n.tr("Duplicate"),
      "shortcut": I18n.tr("Ctrl+D"),
      "enabled": removable.length > 0
    }, {
      "id": "copy",
      "icon": "copy_all",
      "text": I18n.tr("Copy"),
      "shortcut": I18n.tr("Ctrl+C")
    }, {
      "id": "paste",
      "icon": "content_paste",
      "text": I18n.tr("Paste"),
      "shortcut": I18n.tr("Ctrl+V"),
      "enabled": root.canPaste
    });
    if (!group && !editor.factory && module)
      items.push({
        "id": "size",
        "icon": "aspect_ratio",
        "text": I18n.tr("Size"),
        "submenu": root._sizeItems(module)
      });
    if (group) {
      items.push({
        "id": "align",
        "icon": "align_horizontal_left",
        "text": I18n.tr("Align"),
        "submenu": root._arrangeItems([
          {
            "id": "x:start",
            "icon": "align_horizontal_left",
            "text": I18n.tr("Left")
          },
          {
            "id": "x:center",
            "icon": "align_horizontal_center",
            "text": I18n.tr("Center")
          },
          {
            "id": "x:end",
            "icon": "align_horizontal_right",
            "text": I18n.tr("Right")
          },
          {
            "id": "y:start",
            "icon": "align_vertical_top",
            "text": I18n.tr("Top")
          },
          {
            "id": "y:center",
            "icon": "align_vertical_center",
            "text": I18n.tr("Middle")
          },
          {
            "id": "y:end",
            "icon": "align_vertical_bottom",
            "text": I18n.tr("Bottom")
          }
        ], "align:", choice => {
          const axisSide = choice.id.split(":");
          return editor.planAlign(axisSide[0], axisSide[1]);
        })
      }, {
        "id": "distribute",
        "icon": "horizontal_distribute",
        "text": I18n.tr("Distribute"),
        "submenu": root._arrangeItems([
          {
            "id": "x",
            "icon": "horizontal_distribute",
            "text": I18n.tr("Across")
          },
          {
            "id": "y",
            "icon": "vertical_distribute",
            "text": I18n.tr("Down")
          }
        ], "distribute:", choice => editor.planDistribute(choice.id))
      });
    }
    if (root.target && removable.length > 0) {
      const moves = root._moveItems(removable.map(i => editor.module(i)));
      if (moves.length > 0)
        items.push({
          "id": "move",
          "icon": "drive_file_move",
          "text": I18n.tr("Move to"),
          "submenu": moves
        });
    }
    if (!group && module && root.replaceTypes.length > 0 && !OverlayConfig.isRequired(module.type)) {
      const own = CustomWidgetsConfig.libraryKey(module);
      const rows = LibraryOrder.menuItems(LibraryOrder.sections(root.replaceTypes.filter(type => type.type !== own), root.replaceGroups, EditsManager.libraryLabelOf, root.replaceGroups.length > 0 && EditsManager.libraryGrouped), "replace:", EditsManager.libraryLabelOf, EditsManager.libraryHeadingOf);
      if (rows.length > 0)
        items.push({
          "id": "replace",
          "icon": "swap_horiz",
          "text": I18n.tr("Replace with"),
          "submenu": rows
        });
    }
    return items.concat(root.extraItems, [
      {
        "separator": true
      },
      {
        "id": "remove",
        "icon": "delete",
        "text": group ? I18n.tr("Remove {0}", removable.length) : I18n.tr("Remove"),
        "shortcut": I18n.tr("Del"),
        "enabled": removable.length > 0,
        "danger": true
      }
    ]);
  }

  items: root._items()

  onTriggered: id => {
    const editor = root.editor;
    if (id === "settings") {
      root.settingsRequested(root.source);
    } else if (id === "duplicate") {
      editor.duplicateSelection();
    } else if (id === "copy") {
      root.copyRequested();
    } else if (id === "paste") {
      root.pasteRequested();
    } else if (id === "remove") {
      editor.removeSelection();
    } else if (id.startsWith("size:")) {
      const size = id.slice(5).split("x").map(Number);
      const place = editor.module(root.source)?.place;
      if (place)
        editor.resizeModule(root.source, {
          "x": place.x,
          "y": place.y,
          "w": size[0],
          "h": size[1]
        });
    } else if (id.startsWith("align:")) {
      const axisSide = id.slice(6).split(":");
      editor.alignSelection(axisSide[0], axisSide[1]);
    } else if (id.startsWith("distribute:")) {
      editor.distributeSelection(id.slice(11));
    } else if (id.startsWith("replace:")) {
      editor.replaceModule(root.source, id.slice(8));
    } else if (id.startsWith("move:")) {
      const modules = editor.selection().filter(i => editor.canRemove(i)).map(i => editor.module(i));
      if (OverlayManager.addModulesTo(id.slice(5), modules, editor.sizeScale))
        editor.removeSelection();
    }
  }
}
