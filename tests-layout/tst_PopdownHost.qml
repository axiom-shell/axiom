import QtQuick
import QtTest
import qs.services.ui
import qs.components.views.base

// PopdownHost, the plumbing an InspectorSheet popdown needs on a canvas row:
// the sheet is built only while the host is open and available, as a popdown
// with the host's title and maxWidth; its form is built at the sheet body's
// width; `focusSheet` gives the sheet the keys; Close and `close()` shut it and
// call `returnKeys` once; the context going (`available` false) closes an open
// one the same way and a closed one quietly, and keeps it from opening;
// reopening places it under its anchor again, wherever it was dragged.
TestCase {
  id: root

  name: "PopdownHost"
  when: windowShown
  visible: true
  width: 800
  height: 600

  Harness {
    id: harness
  }

  Component {
    id: hostComp

    Item {
      id: stage
      width: 600
      height: 400
      property alias host: host
      property int returned: 0

      PopdownHost {
        id: host
        title: "Pop"
        maxWidth: 333
        returnKeys: () => stage.returned++

        Rectangle {
          implicitWidth: 10
          implicitHeight: 20
        }
      }
    }
  }

  Component {
    id: bareComp

    Item {
      property alias host: host

      PopdownHost {
        id: host

        Rectangle {
          implicitHeight: 20
        }
      }
    }
  }

  function make(props) {
    harness.configure({});
    const stage = createTemporaryObject(hostComp, root, {});
    if (props)
      Object.assign(stage.host, props);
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

  // The form's Loader in the sheet, found by its item
  function formLoader(sheet) {
    const loaders = harness.findAll(sheet, it => it.sourceComponent !== undefined && it.item && it.item.implicitHeight === 20);
    return loaders.length > 0 ? loaders[0] : null;
  }

  function test_closed_builds_no_sheet() {
    const s = make();
    compare(sheetOf(s.host), null);
  }

  function test_open_builds_a_popdown_sheet_with_the_title() {
    const s = make();
    s.host.open = true;
    const sheet = sheetOf(s.host);
    verify(sheet !== null);
    compare(sheet.popdown, true);
    compare(sheet.title, "Pop");
  }

  function test_the_form_is_built_at_the_sheets_width() {
    const s = make();
    s.host.open = true;
    const loader = formLoader(sheetOf(s.host));
    verify(loader !== null);
    verify(loader.item.width > 0);
    compare(loader.item.width, loader.width);
  }

  function test_focus_sheet_gives_it_the_keys() {
    const s = make();
    s.host.open = true;
    s.host.focusSheet();
    tryVerify(() => sheetOf(s.host).activeFocus);
  }

  function test_the_sheets_close_closes_and_returns_the_keys() {
    const s = make();
    s.host.open = true;
    sheetOf(s.host).closeRequested();
    compare(s.host.open, false);
    compare(sheetOf(s.host), null);
    compare(s.returned, 1);
  }

  function test_close_does_the_same() {
    const s = make();
    s.host.open = true;
    s.host.close();
    compare(s.host.open, false);
    compare(sheetOf(s.host), null);
    compare(s.returned, 1);
  }

  function test_the_context_going_while_open_closes() {
    const s = make();
    s.host.open = true;
    s.host.available = false;
    compare(s.host.open, false);
    compare(sheetOf(s.host), null);
    compare(s.returned, 1);
  }

  function test_the_context_going_while_closed_returns_nothing() {
    const s = make();
    s.host.available = false;
    compare(s.returned, 0);
  }

  function test_unavailable_never_opens() {
    const s = make({
      "available": false
    });
    s.host.open = true;
    compare(sheetOf(s.host), null);
  }

  function test_reopening_places_it_under_its_anchor_again() {
    const s = make({
      "anchorRect": Qt.rect(100, 50, 40, 20)
    });
    s.host.open = true;
    let sheet = sheetOf(s.host);
    wait(50);
    let b = box(sheet);
    const placed = Qt.point(b.x, b.y);
    const grip = harness.findAll(sheet, it => it.objectName === "sheetHeaderDrag")[0];
    const p = grip.mapToItem(s, 150, 25);
    mousePress(s, p.x, p.y, Qt.LeftButton);
    mouseMove(s, p.x + 20, p.y + 20, 0, Qt.LeftButton);
    mouseMove(s, p.x + 40, p.y + 40, 0, Qt.LeftButton);
    mouseRelease(s, p.x + 40, p.y + 40, Qt.LeftButton);
    compare(b.x, placed.x + 40);
    compare(b.y, placed.y + 40);
    s.host.close();
    compare(sheetOf(s.host), null);
    s.host.anchorRect = Qt.rect(160, 120, 40, 20);
    s.host.open = true;
    sheet = sheetOf(s.host);
    wait(50);
    b = box(sheet);
    compare(b.x, placed.x + 60, "under the new anchor");
    compare(b.y, placed.y + 70, "under the new anchor");
  }

  function box(sheet) {
    return harness.findAll(sheet, it => it.scroll !== undefined && it.header !== undefined)[0];
  }

  function test_close_without_return_keys_runs() {
    const stage = createTemporaryObject(bareComp, root, {});
    stage.host.open = true;
    stage.host.close();
    compare(stage.host.open, false);
  }

  function test_max_width_reaches_the_sheet() {
    const s = make();
    s.host.open = true;
    compare(sheetOf(s.host).maxWidth, 333);
  }
}
