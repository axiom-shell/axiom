import QtQuick
import qs.components.hosts.overlay

// A hand-built Settings detail body for the layout tests (a category's
// `detail: DetailBody`, loaded by SettingsDetail): the inputs and save model
// a body has, counting what it is asked to do, and the jumps it is given.
Item {
  id: root

  property bool settingsLinks: false
  property OverlayGrid grid
  property bool dirty: false
  property bool canSave: true
  property bool canReset: true
  property string saveLabel: "Save"
  property int saves: 0
  property int resets: 0
  property var jumps: []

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
