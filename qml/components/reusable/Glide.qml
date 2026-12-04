pragma ComponentBehavior: Bound
import QtQuick
import qs.config

// The shell's eased change to a number: `Glide on width {}` is
// `Behavior on width { NumberAnimation { duration: Appearance.animFast;
// easing.type: Appearance.easing } }`. `duration` takes Appearance.animNormal
// or animSlow instead; `enabled` gates it as a Behavior's does. A Behavior
// with any other animation is written out.
// A fixed duration in ms says why on its line (`// behaviour timing: the cursor
// blink`).
// Where a first layout would fly in from 0, bind `enabled` to a settled flag
// set by `Qt.callLater(root._settle)` from `Component.onCompleted`: a method,
// not a closure, whose call is dropped if the item is destroyed first (a
// closure's runs and throws on its null `root`). The bar's hosts gate through
// surfaces/bar/FirstPlaced.
Behavior {
  id: root

  property int duration: Appearance.animFast

  NumberAnimation {
    duration: root.duration
    easing.type: Appearance.easing
  }
}
