pragma ComponentBehavior: Bound
import QtQuick

import qs.components.reusable

// A step a popout host's drawn place would make in one turn, taken at once
// and eased out, shared by BarPopouts and EdgePopout as JumpLatch is: an
// anchor taken again (a switch in place) or a box that starts or stops keeping
// its ends as its widget moves (EdgePlacement.boxFlipped). `carry(step)` (what
// the place was less what it is now) puts the step on `value`, which the host
// adds to the place it draws, and it eases back to 0 at the box's own pace
// (`Glide`), only while `settled`; unsettled, the host is placed at once and
// nothing is carried. While `switching` the step stays, and eases out once the
// switch lets go. The step is written with its glide off: a Behavior written
// while disabled stops its running animation, and the next enabled write
// eases from the written value.
QtObject {
  id: root

  // The host is shown and placed: it eases only then
  property bool settled: false
  // The host holds its box for a switch in place: a carry stays until it ends
  property bool switching: false
  // The carried step now, px along, easing to 0
  property real value: 0
  property bool _jumps: false
  Glide on value {
    enabled: root.settled && !root._jumps
  }

  function carry(step) {
    if (!root.settled)
      return;
    root._jumps = true;
    root.value += step;
    root._jumps = false;
    if (!root.switching)
      root.value = 0;
  }
  onSwitchingChanged: {
    if (!root.switching)
      root.value = 0;
  }
}
