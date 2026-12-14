import QtQuick
import qs.services.ui
import qs.components.hosts.overlay

// A hand-built Settings detail body for the layout tests (a category's
// `detail: DetailBody`, loaded by SettingsDetail): the inputs and save model
// a body has, counting what it is asked to do, and the jumps it is given;
// each build is logged in SettingsManager.calls as ["bodyBuilt"].
Item {
  id: root

  property bool settingsLinks: false
  property OverlayGrid grid
  property bool dirty: false
  property bool canSave: true
  property bool canReset: true
  property string saveLabel: "Save"
  property string searchPlaceholder: ""
  property string searchText: ""
  property Component toolbarTrailing: null
  property int saves: 0
  property int resets: 0
  property var jumps: []

  Component.onCompleted: SettingsManager.calls = SettingsManager.calls.concat([["bodyBuilt"]])

  function save() {
    root.saves++;
  }

  function reset() {
    root.resets++;
  }

  function takeJump(jump) {
    root.jumps = root.jumps.concat([jump]);
  }
}
