import QtQuick
import QtQuick.Layouts
import QtTest
import qs.config
import qs.services.ui
import qs.components.forms
import qs.components.views.Layouts

// TargetSettings: a screen layout's first group is titled with its editor's
// name ("Lock screen"); an edge menu's arrows and Grid sit under Placement.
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
      // EditTarget's nudge fields, at its defaults
      property string nudgeText: ""
      property bool nudgeVertical: false
      property bool canNudgeBack: false
      property bool canNudgeForward: false
      property bool canCentre: false
      property var nudge: step => {}
      property var centre: () => {}
      property int gridOffset: 0
      property int gridOffsetLimit: 0
      property var setGridOffset: px => {}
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

  function test_an_edge_menu_moves_along_its_edge_from_placement() {
    const steps = [];
    const target = createTemporaryObject(targetComp, root, {
      "nudgeText": "Centred",
      "canNudgeForward": true,
      "gridOffsetLimit": 8,
      "nudge": step => steps.push(step)
    });
    const settings = createTemporaryObject(settingsComp, root, {
      "width": 600,
      "target": target,
      "screenTarget": null,
      "menu": ({
          "id": "m",
          "edge": "left"
        })
    });
    waitForRendering(settings);
    const label = harness.findAll(settings, it => it.text === "Centred")[0];
    verify(label && label.visible, "the nudge line shows");
    let titled = false;
    for (let it = label.parent; it; it = it.parent)
      titled = titled || it.title === "Placement";
    verify(titled, "under the group titled Placement");
    const grid = harness.findAll(settings, it => it.label === "Grid" && it.unit === "px")[0];
    verify(grid && grid.visible, "the Grid field shows");
    const forward = harness.findAll(settings, it => it.iconText === "chevron_right")[0];
    verify(forward);
    mouseClick(forward);
    compare(steps, [1]);
    target.nudgeText = "";
    waitForRendering(settings);
    verify(!label.visible, "no nudge line without text");
  }
}
