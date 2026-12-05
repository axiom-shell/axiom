import QtQuick
import QtQuick.Controls
import QtTest
import qs.config
import qs.components.content.base
import qs.components.reusable
import qs.components.views.base

// EntryDetail, an entry's full-page detail: the entry's name and icon in its
// header, a switcher over its siblings whose pick is `openRequested`, Back
// and Escape asking to leave (Escape not while a PageSheet over it takes it
// first), and a shrink into whatever `from` is when collapse() is called. A
// TitledCard with nothing in `headerLeadingTools` has the header of one
// without. Save and Discard take header room only while they show: the
// header's tools sit at its right edge and move left when they show.
TestCase {
  id: root

  name: "EntryDetail"
  when: windowShown
  visible: true
  width: 800
  height: 600

  Harness {
    id: harness
  }

  Component {
    id: detailComp

    EntryDetail {
      width: 800
      height: 600
      title: "First"
      icon: "widgets"
      entryId: "a"
      siblings: [
        {
          "id": "a",
          "title": "First",
          "icon": "widgets",
          "marked": false
        },
        {
          "id": "b",
          "title": "Second",
          "icon": "widgets",
          "marked": false
        }
      ]
    }
  }

  Component {
    id: cardComp

    TitledCard {
      width: 400
      height: 300
      title: "Title"
    }
  }

  Component {
    id: sheetComp

    PageSheet {
      title: "Sheet"
      sheetWidth: 200
      sheetHeight: 100
    }
  }

  Component {
    id: toolProbeComp

    Item {
      objectName: "toolProbe"
      implicitWidth: 30
      implicitHeight: 20
    }
  }

  SignalSpy {
    id: pickSpy
    signalName: "openRequested"
  }

  SignalSpy {
    id: backSpy
    signalName: "backRequested"
  }

  function boxOf(item) {
    const walk = it => {
      if (it.solid === true && it.outlined === true && it.tone !== undefined)
        return it;
      for (const child of it.children) {
        const found = walk(child);
        if (found)
          return found;
      }
      return null;
    };
    return walk(item);
  }

  function find(item, test) {
    if (test(item))
      return item;
    for (const child of [...(item.children ?? []), ...(item.resources ?? [])]) {
      const found = find(child, test);
      if (found)
        return found;
    }
    return null;
  }

  function make() {
    harness.configure({});
    const detail = createTemporaryObject(detailComp, root);
    verify(detail);
    pickSpy.clear();
    pickSpy.target = detail;
    backSpy.clear();
    backSpy.target = detail;
    detail.open(null);
    tryCompare(detail, "shown", true);
    detail.forceActiveFocus();
    return detail;
  }

  function test_title_and_icon_in_the_header() {
    const detail = make();
    verify(find(detail, it => it.text === "First" && it.role === "headline"), "the title");
    verify(find(detail, it => it.text === "widgets" && it.tone === "accent"), "the icon");
  }

  function test_the_switcher_lists_siblings_and_a_pick_asks_to_open() {
    const detail = make();
    const switcher = find(detail, it => it.iconText === "arrow_drop_down");
    verify(switcher, "the switcher");
    switcher.clicked();
    const picker = find(detail, it => it.matches !== undefined && it.typeSelected !== undefined);
    verify(picker, "the picker");
    tryVerify(() => picker.opened);
    compare(picker.matches.map(m => m.type), ["a", "b"]);
    picker.activate(1);
    compare(pickSpy.count, 1);
    compare(pickSpy.signalArguments[0][0], "b");
  }

  function test_back_asks_to_leave() {
    const detail = make();
    const back = find(detail, it => it.iconText === "arrow_back");
    verify(back, "Back");
    back.clicked();
    compare(backSpy.count, 1);
  }

  function test_escape_asks_to_leave() {
    const detail = make();
    keyClick(Qt.Key_Escape);
    compare(backSpy.count, 1);
  }

  function test_escape_goes_to_a_sheet_over_it_first() {
    const detail = make();
    const sheet = createTemporaryObject(sheetComp, detail);
    tryVerify(() => sheet.opened);
    keyClick(Qt.Key_Escape);
    tryVerify(() => !sheet.visible);
    compare(backSpy.count, 0);
    keyClick(Qt.Key_Escape);
    compare(backSpy.count, 1);
  }

  function test_it_shrinks_into_the_new_rect() {
    const detail = make();
    const box = boxOf(detail);
    detail.from = [200, 100, 150, 90];
    detail.collapse();
    tryCompare(box, "x", 200);
    tryCompare(box, "y", 100);
    tryCompare(box, "width", 150);
    tryCompare(box, "height", 90);
  }

  function test_an_empty_leading_slot_leaves_the_header_as_it_was() {
    harness.configure({});
    const plain = createTemporaryObject(cardComp, root);
    const empty = createTemporaryObject(cardComp, root, {
      "headerLeadingTools": []
    });
    const titleOf = card => find(card, it => it.text === "Title" && it.role === "headline");
    const headerOf = card => find(card, it => it.showActions !== undefined && it.leadingTools !== undefined);
    verify(titleOf(plain) && titleOf(empty));
    compare(headerOf(empty).height, headerOf(plain).height, "header height");
    compare(titleOf(empty).mapToItem(empty, 0, 0).x, titleOf(plain).mapToItem(plain, 0, 0).x, "title x");
  }

  // The space between the tools' right edge and their header's
  function toolsGap(host) {
    const header = find(host, it => it.showActions !== undefined && it.leadingTools !== undefined);
    const probe = find(host, it => it.objectName === "toolProbe");
    verify(header && probe);
    return header.width - (probe.mapToItem(header, 0, 0).x + probe.width);
  }

  // The tools' right edge in their header, with Save hidden, shown and hidden again
  function checkToolsMoveWithSave(host) {
    const gap = () => toolsGap(host);
    tryVerify(() => Math.abs(gap()) <= 1, 1000, `clean gap ${gap()}`);
    host.dirty = true;
    tryVerify(() => gap() >= 40, 1000, `dirty gap ${gap()}`);
    host.dirty = false;
    tryVerify(() => Math.abs(gap()) <= 1, 1000, `clean again gap ${gap()}`);
  }

  function test_detail_tools_move_with_save() {
    const detail = make();
    detail.headerTools = [toolProbeComp.createObject(detail)];
    checkToolsMoveWithSave(detail);
  }

  function test_card_tools_move_with_save() {
    harness.configure({});
    const card = createTemporaryObject(cardComp, root, {
      "headerTools": [toolProbeComp.createObject(root)]
    });
    checkToolsMoveWithSave(card);
  }

  function test_card_tools_flush_without_actions() {
    harness.configure({});
    const card = createTemporaryObject(cardComp, root, {
      "headerTools": [toolProbeComp.createObject(root)],
      "showActions": false
    });
    tryVerify(() => Math.abs(toolsGap(card)) <= 1, 1000, `gap ${toolsGap(card)}`);
  }
}
