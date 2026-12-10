import QtQuick
import QtTest
import qs.config
import qs.services.compositor
import qs.services.ui
import qs.components.views.Layouts

// The grid's right-click menus: a module's (ModuleContextMenu, as the
// layouts editor and the custom widgets editor's element menu set it) lists
// its rows by the selection and what the module can do, and acts on the
// selection; the background's (CanvasContextMenu) lists what the entry
// being edited offers and acts through the editor, the menu editor and the
// canvas.
TestCase {
  id: root

  name: "ModuleContextMenus"
  when: windowShown
  visible: true
  width: 400
  height: 300

  Harness {
    id: harness
  }

  Component {
    id: moduleComp

    GridDragLayer {
      id: layer

      property alias menu: menu

      width: 400
      height: 300
      editor: editor

      GridEditor {
        id: editor
      }

      ModuleContextMenu {
        id: menu

        dragLayer: layer
      }
    }
  }

  Component {
    id: canvasComp

    GridDragLayer {
      id: layer

      property alias menu: menu
      property var fakeTarget: null
      property var fakeCanvas: null

      width: 400
      height: 300
      editor: editor

      GridEditor {
        id: editor
      }

      CanvasContextMenu {
        id: menu

        dragLayer: layer
        target: layer.fakeTarget
        gridCanvas: layer.fakeCanvas
      }
    }
  }

  Component {
    id: targetComp

    QtObject {
      property var moduleHost: ({
          "kind": "menu"
        })
      property bool editable: true
      property var menu: ({
          "placement": "free",
          "edge": "left",
          "freeAnchor": {
            "at": "centre"
          }
        })
      property bool free: true
      property string settingsTitle: "Menu settings"
      property string settingsHint: ""
    }
  }

  Component {
    id: canvasStub

    QtObject {
      property var realGrid: null
      property int fits: 0

      function fitView() {
        fits++;
      }

      function showRealSize() {
      }
    }
  }

  Component {
    id: spyComp

    SignalSpy {}
  }

  function initTestCase() {
    harness.configure({});
  }

  function cleanup() {
    OverlayConfig.requiredTypes = [];
    OverlayConfig.hostsOf = {};
    OverlayConfig.moduleTypes = [];
    OverlayManager.localViews = [];
    OverlayManager.menus.localMenus = [];
    OverlayManager.editEntryId = "";
    OverlayManager.copiedModules = [];
    OverlayManager.calls = [];
    CompositorManager.supports = {};
    DesktopManager.targets = [];
  }

  function mod(id, type) {
    return {
      "id": id,
      "type": type,
      "place": {
        "x": 0,
        "y": 0,
        "w": 4,
        "h": 4
      }
    };
  }

  // A drag layer with the stub editor holding `modules`, `selected` as the
  // selection ([i]: one, more: a group) and the menu opened on its first
  function moduleLayer(modules, selected, props) {
    const layer = createTemporaryObject(moduleComp, root);
    verify(layer);
    layer.editor.modulesOf = () => modules;
    layer.editor.nextPlan = {
      "valid": true,
      "noop": false
    };
    if (selected.length > 1)
      layer.editor.group = selected;
    else
      layer.editor.selected = selected[0];
    layer.menu.source = selected[0];
    layer.menu.others = selected.slice(1);
    Object.assign(layer.menu, props ?? {});
    return layer;
  }

  function rows(menu) {
    return menu.items.filter(item => !item.separator);
  }

  function texts(menu) {
    return root.rows(menu).map(item => item.text);
  }

  function row(menu, id) {
    return menu.items.find(item => item.id === id);
  }

  function calls(layer) {
    return layer.editor.calls.map(call => call[0]);
  }

  function layoutsMenu(layer) {
    OverlayManager.localViews = [
      {
        "id": "p1",
        "type": "Custom",
        "name": "Page One"
      }
    ];
    OverlayManager.menus.localMenus = [
      {
        "id": "m1",
        "name": "Menu One"
      }
    ];
    layer.menu.target = targetComp.createObject(layer);
    layer.menu.replaceTypes = [
      {
        "type": "Clock",
        "label": "Clock",
        "group": ""
      },
      {
        "type": "Notes",
        "label": "Notes",
        "group": ""
      }
    ];
  }

  // A10
  function test_module_menu_on_one_module() {
    const layer = root.moduleLayer([root.mod("a", "Clock")], [0]);
    root.layoutsMenu(layer);
    const menu = layer.menu;
    compare(root.texts(menu), ["Settings", "Duplicate", "Copy", "Paste", "Size", "Move to", "Replace with", "Remove"]);
    compare(root.row(menu, "duplicate").shortcut, "Ctrl+D");
    compare(root.row(menu, "copy").shortcut, "Ctrl+C");
    compare(root.row(menu, "paste").shortcut, "Ctrl+V");
    compare(root.row(menu, "remove").shortcut, "Del");
    compare(root.row(menu, "paste").enabled, false);
    compare(root.row(menu, "size").submenu.map(item => item.text), ["Default size", "1 × 1 cards", "2 × 1 cards", "1 × 2 cards", "2 × 2 cards", "4 × 2 cards"]);
    compare(root.row(menu, "replace").submenu.map(item => item.id), ["replace:Notes"]);
    menu.canPaste = true;
    compare(root.row(menu, "paste").enabled, true);
  }

  function test_module_menu_acts_on_the_selection() {
    const layer = root.moduleLayer([root.mod("a", "Clock")], [0]);
    root.layoutsMenu(layer);
    const menu = layer.menu;
    const settings = createTemporaryObject(spyComp, root, {
      "target": menu,
      "signalName": "settingsRequested"
    });
    const copied = createTemporaryObject(spyComp, root, {
      "target": menu,
      "signalName": "copyRequested"
    });
    menu.triggered("settings");
    compare(settings.count, 1);
    compare(settings.signalArguments[0][0], 0);
    menu.triggered("copy");
    compare(copied.count, 1);
    menu.triggered("duplicate");
    menu.triggered("remove");
    menu.triggered("replace:Notes");
    menu.triggered("size:2x2");
    compare(root.calls(layer), ["duplicateSelection", "removeSelection", "replaceModule", "resizeModule"]);
    compare(layer.editor.calls[2].slice(1), [0, "Notes"]);
    compare(JSON.stringify(layer.editor.calls[3][2]), JSON.stringify({
      "x": 0,
      "y": 0,
      "w": 2,
      "h": 2
    }));
  }

  function test_module_menu_on_a_group() {
    const layer = root.moduleLayer([root.mod("a", "Clock"), root.mod("b", "Notes")], [0, 1]);
    root.layoutsMenu(layer);
    const menu = layer.menu;
    compare(root.texts(menu), ["Duplicate", "Copy", "Paste", "Align", "Distribute", "Move to", "Remove 2"]);
    compare(root.row(menu, "align").submenu.length, 6);
    compare(root.row(menu, "distribute").submenu.map(item => item.text), ["Across", "Down"]);
    compare(root.row(menu, "align").submenu[0].enabled, true);
    menu.triggered("align:y:end");
    menu.triggered("distribute:x");
    compare(layer.editor.calls[0].slice(1), ["y", "end"]);
    compare(layer.editor.calls[1].slice(1), ["x"]);
    layer.editor.nextPlan = {
      "valid": true,
      "noop": true
    };
    menu.others = [1];
    compare(root.row(menu, "distribute").submenu[0].enabled, false);
  }

  function test_module_menu_with_a_required_module() {
    OverlayConfig.requiredTypes = ["Clock"];
    const layer = root.moduleLayer([root.mod("a", "Clock")], [0]);
    root.layoutsMenu(layer);
    compare(root.row(layer.menu, "remove").enabled, false);
    compare(root.row(layer.menu, "duplicate").enabled, false);
    compare(root.row(layer.menu, "replace"), undefined);
    compare(root.row(layer.menu, "move"), undefined);
  }

  function test_move_to_lists_what_takes_the_modules() {
    const layer = root.moduleLayer([root.mod("a", "Clock")], [0]);
    root.layoutsMenu(layer);
    compare(root.row(layer.menu, "move").submenu.map(item => item.id), ["move:page:p1", "move:menu:m1"]);
    OverlayConfig.hostsOf = {
      "Clock": ["overlay"]
    };
    layer.menu.others = [];
    layer.menu.source = 0;
    compare(root.row(layer.menu, "move").submenu.map(item => item.id), ["move:page:p1"]);
    OverlayManager.editEntryId = "page:p1";
    compare(root.row(layer.menu, "move"), undefined);
    OverlayManager.editEntryId = "";
    layer.menu.triggered("move:page:p1");
    compare(OverlayManager.calls[0][1], "page:p1");
    compare(OverlayManager.calls[0][3], 1);
    compare(root.calls(layer), ["removeSelection"]);
  }

  // A16
  function test_element_menu_as_the_element_editor_sets_it() {
    const layer = root.moduleLayer([root.mod("a", "Text"), root.mod("b", "Icon")], [0], {
      "replaceTypes": [
        {
          "type": "Text",
          "label": "Text",
          "group": ""
        },
        {
          "type": "Icon",
          "label": "Icon",
          "group": ""
        }
      ]
    });
    layer.editor.factory = {};
    const menu = layer.menu;
    menu.leadItems = Qt.binding(() => menu.others.length > 0 ? [
        {
          "id": "look",
          "text": "Copy look to the selected"
        }
      ] : []);
    menu.extraItems = [
      {
        "id": "copyTo",
        "text": "Copy to screen",
        "submenu": [
          {
            "id": "to:0",
            "text": "Base"
          }
        ]
      }
    ];
    compare(root.texts(menu), ["Settings", "Duplicate", "Copy", "Paste", "Replace with", "Copy to screen", "Remove"]);
    layer.editor.group = [0, 1];
    layer.editor.selected = -1;
    menu.others = [1];
    compare(root.texts(menu), ["Copy look to the selected", "Duplicate", "Copy", "Paste", "Align", "Distribute", "Copy to screen", "Remove 2"]);
    const picked = createTemporaryObject(spyComp, root, {
      "target": menu,
      "signalName": "triggered"
    });
    menu.triggered("duplicate");
    menu.triggered("remove");
    compare(root.calls(layer), ["duplicateSelection", "removeSelection"]);
    menu.triggered("look");
    menu.triggered("to:0");
    compare(picked.count, 4);
    compare(picked.signalArguments[2][0], "look");
    compare(picked.signalArguments[3][0], "to:0");
  }

  function canvasLayer(kind, props) {
    OverlayConfig.moduleTypes = [
      {
        "type": "Clock",
        "label": "Clock",
        "group": ""
      }
    ];
    const target = targetComp.createObject(root, Object.assign({
      "moduleHost": {
        "kind": kind
      }
    }, props));
    const layer = createTemporaryObject(canvasComp, root, {
      "fakeTarget": target,
      "fakeCanvas": canvasStub.createObject(root)
    });
    verify(layer);
    layer.menu.at = {
      "x": 5,
      "y": 5
    };
    return layer;
  }

  // A11
  function test_background_menu_on_a_free_menu() {
    const layer = root.canvasLayer("menu");
    const menu = layer.menu;
    compare(root.texts(menu), ["Add module", "Paste", "Select all", "Placement", "Opens at", "Menu settings", "Fit view", "Real size"]);
    compare(root.row(menu, "placement").submenu.map(item => item.text), ["Edge", "Strip", "Free"]);
    compare(root.row(menu, "placement").submenu[2].checked, true);
    compare(root.row(menu, "anchor").submenu.map(item => item.text), ["Center", "Placed"]);
    compare(root.row(menu, "realSize").enabled, false);
    compare(root.row(menu, "paste").enabled, false);
    CompositorManager.supports = {
      "cursorPos": true
    };
    compare(root.row(menu, "anchor").submenu.map(item => item.text), ["Center", "Cursor", "Placed"]);
    menu.triggered("placement:edge");
    menu.triggered("anchor:cursor");
    compare(OverlayManager.calls.map(call => call.slice(1)), [["placement", "edge"], ["freeAnchor.at", "cursor"]]);
  }

  function test_background_menu_on_an_edge_and_a_strip_menu() {
    ["edge", "strip"].forEach(placement => {
      const layer = root.canvasLayer("menu", {
        "free": false,
        "menu": {
          "placement": placement,
          "edge": "top"
        }
      });
      compare(root.texts(layer.menu), ["Add module", "Paste", "Select all", "Screen edge", "Placement", "Menu settings", "Fit view", "Real size"]);
      compare(root.row(layer.menu, "edge").submenu.map(item => item.text), ["Top", "Bottom", "Left", "Right"]);
      compare(root.row(layer.menu, "edge").submenu[0].checked, true);
    });
  }

  function test_background_menu_on_a_page_and_the_desktop() {
    const page = root.canvasLayer("overlay", {
      "settingsTitle": "Page settings"
    });
    compare(root.texts(page.menu), ["Add module", "Paste", "Select all", "Page settings", "Fit view", "Real size"]);
    DesktopManager.targets = [
      {
        "key": "primary",
        "label": "Primary"
      }
    ];
    const desktop = root.canvasLayer("desktop", {
      "settingsTitle": "Desktop settings"
    });
    compare(root.texts(desktop.menu), ["Add module", "Paste", "Select all", "Monitor", "Desktop settings", "Fit view", "Real size"]);
    compare(root.row(desktop.menu, "monitor").submenu[0].checked, true);
  }

  function test_background_menu_acts_through_the_editor_and_canvas() {
    const layer = root.canvasLayer("overlay");
    const pasted = createTemporaryObject(spyComp, root, {
      "target": layer.menu,
      "signalName": "pasteRequested"
    });
    compare(root.row(layer.menu, "paste").enabled, false);
    layer.menu.canPaste = true;
    compare(root.row(layer.menu, "paste").enabled, true);
    layer.menu.triggered("paste");
    compare(pasted.count, 1);
    layer.menu.triggered("add:Clock");
    layer.menu.triggered("selectAll");
    layer.menu.triggered("fit");
    compare(layer.editor.calls[0][1], "Clock");
    compare(JSON.stringify(layer.editor.calls[0][2]), JSON.stringify({
      "x": 4,
      "y": 4,
      "w": 4,
      "h": 4
    }));
    compare(layer.editor.calls[1][0], "selectAll");
    compare(layer.fakeCanvas.fits, 1);
  }
}
