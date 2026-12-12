import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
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

      // A Layout.fillWidth probe in the body (the gap and lane cases)
      Item {
        objectName: "bodyProbe"
        Layout.fillWidth: true
        implicitHeight: 20
      }
    }
  }

  Component {
    id: cardComp

    TitledCard {
      width: 400
      height: 300
      title: "Title"

      // A Layout.fillWidth probe in the body (the gap and lane cases)
      Item {
        objectName: "bodyProbe"
        Layout.fillWidth: true
        implicitHeight: 20
      }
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

  function make(props) {
    harness.configure({});
    const detail = createTemporaryObject(detailComp, root, props ?? {});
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

  // Save shows only while dirty; its label is `saveLabel`, "Save" unset
  function test_save_label_reaches_the_header_button() {
    const detail = make({
      "dirty": true,
      "canSave": true
    });
    verify(find(detail, it => it.text === "Save"), "the default label");
    detail.saveLabel = "Apply";
    verify(find(detail, it => it.text === "Apply"), "the set label");
    verify(!find(detail, it => it.text === "Save"), "no Save left");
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
    const box = harness.boxOf(detail);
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

  function probeIn(host) {
    const probe = find(host, it => it.objectName === "bodyProbe");
    verify(probe);
    waitForRendering(host);
    return probe;
  }

  function test_a_body_without_the_scroll_bar_reaches_the_header_end() {
    const off = make({
      "showScrollBar": false
    });
    const on = make();
    const headerEnd = detail => {
      const header = find(detail, it => it.extrasRoom !== undefined);
      return header.mapToItem(detail, header.width, 0).x;
    };
    const probeEnd = detail => {
      const probe = probeIn(detail);
      return probe.mapToItem(detail, probe.width, 0).x;
    };
    compare(probeEnd(off), headerEnd(off), "no bar: the body reaches the header's end");
    compare(probeEnd(on), headerEnd(on) - Widget.px(12), "the default keeps the bar's lane");
  }

  function test_a_pane_with_nothing_over_its_body_spaces_it_like_a_card() {
    const detail = make();
    // EntryDetail has no line under its header (rule: false): neither has the card it's held to
    const card = createTemporaryObject(cardComp, root, {
      "rule": false
    });
    compare(probeIn(detail).mapToItem(detail, 0, 0).y, probeIn(card).mapToItem(card, 0, 0).y);
  }

  function test_tabs_sit_one_gap_under_the_header() {
    const detail = make({
      "tabModel": ["A", "B"]
    });
    // EntryDetail has no line under its header (rule: false): neither has the card it's held to
    const card = createTemporaryObject(cardComp, root, {
      "rule": false
    });
    waitForRendering(detail);
    const tabs = find(detail, it => it.tabs !== undefined && it.marked !== undefined);
    verify(tabs, "the tab strip");
    compare(tabs.mapToItem(detail, 0, 0).y, probeIn(card).mapToItem(card, 0, 0).y);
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

  Component {
    id: tallComp

    EntryDetail {
      width: 800
      height: 600
      title: "First"

      Item {
        Layout.fillWidth: true
        implicitHeight: 2000
      }

      Item {
        objectName: "lastChild"
        Layout.fillWidth: true
        implicitHeight: 20
      }
    }
  }

  function test_scroll_to_brings_a_descendant_into_view() {
    harness.configure({});
    const detail = createTemporaryObject(tallComp, root);
    detail.open(null);
    tryCompare(detail, "shown", true);
    waitForRendering(detail);
    const last = find(detail, it => it.objectName === "lastChild");
    const flick = find(detail, it => it instanceof Flickable && it.contentHeight > 1000);
    verify(last && flick);
    compare(flick.contentY, 0);
    detail.scrollTo(last, false);
    tryVerify(() => flick.contentY > 1000, 2000, "the body scrolled to the last child");
    tryVerify(() => {
      const at = last.mapToItem(flick, 0, 0).y;
      return at >= 0 && at < flick.height;
    }, 2000, "the last child is in view");
  }
}
