import QtQuick
import QtQuick.Layouts
import QtTest
import qs.config
import qs.services.ui
import qs.components.forms
import qs.components.views.Layouts

// TargetSettings: a screen layout's first group is titled with its editor's
// name ("Lock screen").
TestCase {
  id: root

  name: "TargetSettings"
  when: windowShown
  visible: true
  width: 900
  height: 600

  Harness {
    id: harness
  }

  Component {
    id: nameComp

    QtObject {
      property string name: "Lock screen"
    }
  }

  Component {
    id: screenComp

    QtObject {
      property var layout: ({})
      property string description: "d"
      property var fieldGroups: []
      property var screenEditor: null
    }
  }

  Component {
    id: targetComp

    QtObject {
      function sizingNote(path) {
        return "";
      }
    }
  }

  Component {
    id: settingsComp

    TargetSettings {
      view: null
      menu: null
      issues: []
    }
  }

  function initTestCase() {
    harness.configure({});
  }

  function test_a_screen_layout_group_is_titled_with_its_name() {
    const screen = createTemporaryObject(screenComp, root);
    screen.screenEditor = createTemporaryObject(nameComp, root);
    const settings = createTemporaryObject(settingsComp, root, {
      "width": 600,
      "target": createTemporaryObject(targetComp, root),
      "screenTarget": screen
    });
    waitForRendering(settings);
    const groups = harness.findAll(settings, it => it.title === "Lock screen" && it.description === "d");
    verify(groups.length > 0, "a group titled Lock screen");
    verify(groups[0].visible, "the screen group shows");
  }
}
