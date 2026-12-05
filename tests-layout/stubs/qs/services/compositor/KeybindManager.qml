pragma Singleton
import QtQuick

// Stand-in for the shell's KeybindManager in the layout harness: the key
// map's modifier chips toggle the page's modifiers; here that does nothing.
// The preset sheet reads the editor's presets and plan: two built-in presets,
// one saved, a plan of two steps.
QtObject {
  readonly property QtObject page: QtObject {
    property bool presetSheetShown: false
    property string presetId: ""
    property string presetMode: "replace"
    property bool presetBuiltInFolded: false
    property bool presetSavedFolded: false
    readonly property var keyMapMods: []

    function toggleKeyMapMod(mod) {
    }
  }

  readonly property QtObject editor: QtObject {
    readonly property var presets: [
      {
        "id": "a",
        "title": "Preset A",
        "description": "The first",
        "binds": [
          {},
          {}
        ]
      },
      {
        "id": "b",
        "title": "Preset B",
        "description": "The second",
        "binds": [
          {}
        ]
      }
    ]
    readonly property var savedPresets: [
      {
        "id": "s",
        "title": "Mine",
        "saved": true,
        "binds": [
          {}
        ]
      }
    ]
    readonly property var binds: []

    function presetPlan(id) {
      return [];
    }

    function savePreset(name) {
      return "";
    }
  }
}
