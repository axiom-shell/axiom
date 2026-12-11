import QtQuick
import QtTest
import qs.config
import qs.services.ui
import qs.components.views.base

// InspectorHost, the plumbing an InspectorSheet needs on a canvas page: the
// sheet is built only while a key `bodies` holds shows; the selection's key
// shows only while something is selected and is dropped once nothing is (and
// at completion); a settings key gives the sheet the keys, the selection's
// never does; a key `bodies` lacks shows nothing, asks nothing and lets
// Escape through; a shown key `bodies` stops holding is closed (no
// binding loop), a key it never held or no longer shows is kept; Escape and the
// sheet's Close clear the page's inspector and call `returnKeys` once;
// `maxWidth` reaches the sheet; closing a body that sizes to its parent warns
// nothing; a switch of key or tab keeps the sheet and its place, and only
// closing and reopening places it beside its anchor again.
TestCase {
  id: root

  name: "InspectorHost"
  when: windowShown
  visible: true
  width: 800
  height: 600

  Harness {
    id: harness
  }

  Component {
    id: bodyComp

    Rectangle {
      width: 50
      height: 20
    }
  }

  // A body sized to its parent, as the editors' are
  Component {
    id: sizedBodyComp

    Rectangle {
      width: parent?.width ?? 0
      height: 20
    }
  }

  Component {
    id: hostComp

    Item {
      id: stage
      width: 600
      height: 400
      property alias host: host
      property alias page: page
      property int returned: 0

      EntryPageState {
        id: page
      }

      InspectorHost {
        id: host
        page: page
        selectionTarget: "element"
        bodies: ({
            "element": bodyComp,
            "library": bodyComp
          })
        anchorRect: host.key === "element" ? Qt.rect(100, 50, 40, 40) : Qt.rect(400, 10, 0, 0)
        returnKeys: () => stage.returned++
        maxWidth: 333
      }
    }
  }

  function make(props, inspector) {
    harness.configure({});
    const stage = createTemporaryObject(hostComp, root, {});
    if (props)
      Object.assign(stage.host, props);
    if (inspector !== undefined)
      stage.page.inspector = inspector;
    return stage;
  }

  // The built sheet, else null
  function sheetOf(host) {
    for (let i = 0; i < host.children.length; i++) {
      const item = host.children[i].item;
      if (item)
        return item;
    }
    return null;
  }

  function escapeEvent() {
    return {
      "accepted": true
    };
  }

  function test_nothing_open_builds_no_sheet() {
    const s = make();
    compare(s.host.key, "");
    compare(sheetOf(s.host), null);
  }

  function test_a_settings_key_builds_the_sheet_and_gives_it_the_keys() {
    const s = make();
    s.page.openInspector("library");
    compare(s.host.key, "library");
    const sheet = sheetOf(s.host);
    verify(sheet !== null);
    tryVerify(() => sheet.activeFocus);
  }

  function test_the_selection_key_shows_only_with_a_selection() {
    const s = make({
      "hasSelection": false
    });
    s.page.openInspector("element");
    compare(s.host.key, "");
    compare(s.page.inspector, "element");
    compare(sheetOf(s.host), null);
    s.host.hasSelection = true;
    compare(s.host.key, "element");
    const sheet = sheetOf(s.host);
    verify(sheet !== null);
    verify(!sheet.activeFocus);
  }

  function test_the_selection_going_clears_its_key() {
    const s = make({
      "hasSelection": true
    }, "element");
    compare(s.host.key, "element");
    s.host.hasSelection = false;
    compare(s.page.inspector, "");
    compare(sheetOf(s.host), null);
  }

  function test_a_switch_between_a_group_and_one_keeps_the_selection_sheet() {
    const component = Qt.createComponent(Qt.resolvedUrl("../qml/services/ui/GridEditor.qml"));
    compare(component.status, Component.Ready, component.errorString());
    const modules = [
      {
        "type": "a"
      },
      {
        "type": "b"
      },
      {
        "type": "c"
      }
    ];
    const editor = createTemporaryObject(component, root, {
      "modulesOf": () => modules
    });
    const s = make(null);
    s.host.hasSelection = Qt.binding(() => editor.selected >= 0 || editor.group.length > 0);
    editor.selectGroup([0, 1]);
    s.page.openInspector("element");
    const sheet = sheetOf(s.host);
    verify(sheet !== null);
    editor.select(2);
    compare(s.page.inspector, "element", "group → one");
    compare(sheetOf(s.host), sheet, "group → one");
    editor.toggleSelected(0);
    compare(s.page.inspector, "element", "one → group");
    compare(sheetOf(s.host), sheet, "one → group");
    editor.toggleSelected(0);
    compare(s.page.inspector, "element", "group → one by toggle");
    compare(sheetOf(s.host), sheet, "group → one by toggle");
    editor.selectGroup([0, 1, 2]);
    compare(s.page.inspector, "element", "one → all (box select)");
    compare(sheetOf(s.host), sheet, "one → all (box select)");
    editor.clearSelection();
    compare(s.page.inspector, "");
    compare(sheetOf(s.host), null);
  }

  function test_a_selection_switch_commits_typed_text_while_the_old_one_is_selected() {
    const component = Qt.createComponent(Qt.resolvedUrl("../qml/services/ui/GridEditor.qml"));
    compare(component.status, Component.Ready, component.errorString());
    const modules = [
      {
        "type": "a"
      },
      {
        "type": "b"
      },
      {
        "type": "c"
      }
    ];
    const editor = createTemporaryObject(component, root, {
      "modulesOf": () => modules
    });
    editor.select(0);
    const field = createTemporaryQmlObject("import QtQuick; QtObject { property var editor: null; property string at: \"none\"; function commitTyped() { at = editor.selection().join(\",\"); } }", root);
    field.editor = editor;
    try {
      EditsManager.typingField = field;
      editor.select(1);
      compare(field.at, "0", "one → another: committed while the one typed in was selected");
      compare(editor.selected, 1);
      editor.selectGroup([1, 2]);
      compare(field.at, "1", "one → group");
      editor.toggleSelected(2);
      compare(field.at, "1,2", "group → one by toggle");
      compare(editor.selected, 1);
    } finally {
      EditsManager.typingField = null;
    }
  }

  function test_a_paste_commits_typed_text_while_the_old_one_is_selected() {
    const component = Qt.createComponent(Qt.resolvedUrl("../qml/services/ui/GridEditor.qml"));
    compare(component.status, Component.Ready, component.errorString());
    const modules = [
      {
        "type": "a",
        "id": "a",
        "place": {
          "x": 0,
          "y": 0,
          "w": 1,
          "h": 1
        }
      },
      {
        "type": "b",
        "id": "b",
        "place": {
          "x": 1,
          "y": 0,
          "w": 1,
          "h": 1
        }
      }
    ];
    const editor = createTemporaryObject(component, root, {
      "modulesOf": () => modules
    });
    editor.select(0);
    const field = createTemporaryQmlObject("import QtQuick; QtObject { property var editor: null; property string at: \"none\"; function commitTyped() { at = editor.selection().join(\",\"); } }", root);
    field.editor = editor;
    try {
      EditsManager.typingField = field;
      editor.pasteModules([modules[0], modules[1]], 1, null);
      compare(field.at, "0", "a group pasted: committed while the one typed in was selected");
      compare(editor.selection().join(","), "2,3");
      editor.select(0);
      field.at = "none";
      editor.pasteModules([modules[1]], 1, null);
      compare(field.at, "0", "one pasted: committed first");
      compare(editor.selected, 4);
    } finally {
      EditsManager.typingField = null;
    }
  }

  function test_a_key_without_a_body_shows_nothing() {
    const s = make();
    s.page.openInspector("other");
    compare(s.host.key, "");
    compare(sheetOf(s.host), null);
    const event = escapeEvent();
    s.host.takeEscape(event);
    compare(event.accepted, false);
    compare(s.returned, 0);
    compare(s.page.inspector, "other");
    s.host.hasSelection = true;
    s.page.openInspector("element");
    compare(s.host.key, "element");
    verify(sheetOf(s.host) !== null);
    verify(!sheetOf(s.host).activeFocus);
  }

  function test_bodies_losing_the_open_key_unbuilds_the_sheet() {
    failOnWarning(/Binding loop/);
    const s = make(null, "library");
    verify(sheetOf(s.host) !== null);
    s.host.bodies = {
      "element": bodyComp
    };
    compare(s.host.key, "");
    compare(s.page.inspector, "");
    compare(sheetOf(s.host), null);
  }

  function test_bodies_changing_keep_a_key_shown_elsewhere() {
    const s = make(null, "library");
    s.page.closeInspector();
    s.page.openInspector("other");
    s.host.bodies = {
      "element": bodyComp
    };
    compare(s.page.inspector, "other");
    s.page.inspector = "library";
    s.host.bodies = {
      "element": bodyComp,
      "module": bodyComp
    };
    compare(s.page.inspector, "library");
  }

  function test_escape_closes_and_returns_the_keys() {
    const s = make(null, "library");
    const event = escapeEvent();
    s.host.takeEscape(event);
    compare(event.accepted, true);
    compare(s.page.inspector, "");
    compare(s.returned, 1);
  }

  function test_the_sheets_close_does_the_same() {
    const s = make(null, "library");
    sheetOf(s.host).closeRequested();
    compare(s.page.inspector, "");
    compare(s.returned, 1);
  }

  function test_close_without_return_keys_runs() {
    const stage = createTemporaryObject(bareComp, root, {});
    stage.page.openInspector("library");
    stage.host.close();
    compare(stage.page.inspector, "");
  }

  function test_max_width_reaches_the_sheet() {
    const s = make(null, "library");
    compare(sheetOf(s.host).maxWidth, 333);
  }

  function test_closing_a_body_that_reads_its_parent_warns_nothing() {
    failOnWarning(/of null/);
    const s = make({
      "bodies": ({
          "library": sizedBodyComp,
          "element": sizedBodyComp
        })
    });
    s.page.openInspector("library");
    verify(sheetOf(s.host) !== null);
    sheetOf(s.host).closeRequested();
    compare(sheetOf(s.host), null);
    s.page.openInspector("library");
    verify(sheetOf(s.host) !== null);
    s.page.openInspector("other");
    compare(sheetOf(s.host), null);
  }

  function test_a_stale_selection_key_is_cleared_at_completion() {
    harness.configure({});
    const stage = createTemporaryObject(staleComp, root, {});
    compare(stage.page.inspector, "");
  }

  Component {
    id: bareComp

    Item {
      property alias host: host
      property alias page: page

      EntryPageState {
        id: page
      }

      InspectorHost {
        id: host
        page: page
        bodies: ({
            "library": bodyComp
          })
      }
    }
  }

  Component {
    id: staleComp

    Item {
      id: stage
      property alias page: page

      EntryPageState {
        id: page
        inspector: "element"
      }

      InspectorHost {
        page: page
        selectionTarget: "element"
        bodies: ({
            "element": bodyComp
          })
      }
    }
  }

  function test_a_key_switch_keeps_the_sheet_and_its_place_and_reopening_places_it_again() {
    const s = make({
      "hasSelection": true,
      "tabModel": ["A", "B"]
    }, "element");
    const sheet = sheetOf(s.host);
    verify(sheet !== null);
    wait(50);
    const b = harness.cardOf(sheet);
    // On the stage: the sheet may still be rising into place
    // (StreamedLoader), which moves the box's own x/y but not where it is
    // under the pointer
    const before = b.mapToItem(s, 0, 0);
    const p = harness.headerDragOf(sheet).mapToItem(s, 150, 25);
    mouseDrag(s, p.x, p.y, 30, 30);
    const after = b.mapToItem(s, 0, 0);
    compare(after.x, before.x + 30);
    compare(after.y, before.y + 30);
    const dragged = Qt.point(b.x, b.y);
    s.page.openInspector("library");
    compare(sheetOf(s.host), sheet);
    wait(50);
    compare(b.x, dragged.x);
    compare(b.y, dragged.y);
    s.host.tabIndex = 1;
    wait(50);
    compare(b.x, dragged.x);
    compare(b.y, dragged.y);
    s.page.closeInspector();
    compare(sheetOf(s.host), null);
    s.page.openInspector("library");
    const again = sheetOf(s.host);
    verify(again !== null);
    verify(again !== sheet);
    wait(50);
    const spot = harness.cardOf(again);
    verify(spot.x !== dragged.x || spot.y !== dragged.y, "placed at the library's anchor, not where it was dragged");
    compare(spot.y, Math.max(Widget.spacing, 10));
  }

  function test_tabs_reach_the_sheet() {
    const stage = make({
      "tabModel": ["A", "B"],
      "tabIndex": 1,
      "tabMarked": [1]
    }, "library");
    const sheet = sheetOf(stage.host);
    verify(sheet);
    compare(sheet.tabModel, ["A", "B"]);
    compare(sheet.tabIndex, 1);
    compare(sheet.tabMarked, [1]);
    const spy = createTemporaryObject(spyComp, root, {
      "target": stage.host
    });
    sheet.tabClicked(0);
    compare(spy.count, 1);
    compare(spy.signalArguments[0][0], 0);
  }

  Component {
    id: spyComp

    SignalSpy {
      signalName: "tabClicked"
    }
  }
}
