import QtQuick
import QtQuick.Layouts
import QtTest
import qs.config
import qs.components.views.base

// ListSection: a collapsible header is a Tab stop that Space folds, the
// hint folds with the rows, and the header's line runs from the title to the count.
TestCase {
  id: root

  name: "ListSection"
  when: windowShown
  visible: true
  width: 500
  height: 400

  Harness {
    id: harness
  }

  Component {
    id: sectionComp

    ListSection {
      property int toggles: 0
      width: 400
      title: "Section"
      hint: "A hint"
      collapsible: true
      onToggled: toggles++

      Rectangle {
        Layout.fillWidth: true
        implicitHeight: 20
      }
    }
  }

  Component {
    id: lineComp

    ListSection {
      width: 400
      title: "Section"
      count: 3
      trailing: Rectangle {
        objectName: "trail"
        implicitWidth: 20
        implicitHeight: 20
      }
    }
  }

  function initTestCase() {
    harness.configure({});
  }

  function hintOf(section) {
    const walk = it => {
      if (it.text === "A hint")
        return it;
      for (const child of it.children) {
        const found = walk(child);
        if (found)
          return found;
      }
      return null;
    };
    return walk(section);
  }

  function test_space_on_the_header_toggles() {
    const section = createTemporaryObject(sectionComp, root);
    verify(section);
    waitForRendering(section);
    keyClick(Qt.Key_Tab);
    keyClick(Qt.Key_Space);
    compare(section.toggles, 1, "Tab reaches the header, Space emits toggled");
  }

  function test_folded_hides_the_hint() {
    const section = createTemporaryObject(sectionComp, root);
    verify(section);
    verify(root.hintOf(section).visible, "shown while open");
    section.open = false;
    verify(!root.hintOf(section).visible, "hidden while folded");
  }

  function test_the_line_runs_from_the_title_to_the_count() {
    const section = createTemporaryObject(lineComp, root);
    verify(section);
    waitForRendering(section);
    const lines = harness.findAll(section, it => it.strong !== undefined && it.backTone !== undefined);
    compare(lines.length, 1, "one line in the header");
    const line = lines[0];
    verify(line.visible);
    const title = harness.findAll(section, it => it.text === "Section")[0];
    const count = harness.findAll(section, it => it.text === "3")[0];
    const trail = harness.findAll(section, it => it.objectName === "trail")[0];
    verify(title && count && trail);
    const left = it => it.mapToItem(section, 0, 0).x;
    verify(left(line) >= left(title) + title.width, "right of the title");
    verify(left(line) + line.width <= left(count), "left of the count");
    verify(left(count) + count.width <= left(trail), "count before trailing");
    verify(line.width > 200, "runs across");
  }
}
