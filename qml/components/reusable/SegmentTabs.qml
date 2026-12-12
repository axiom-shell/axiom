pragma ComponentBehavior: Bound
import QtQuick
import qs.config

// One SegmentButton tab per entry in a wrapping row: `count` tabs, the
// `current` one active, `labelAt(i)` / `iconAt(i)` giving each one's text and
// glyph (after the label with `iconAfter`), `availableAt(i)` whether it can be
// chosen; `picked(i)` when one is clicked; `tipAt(i)` is a tab's tooltip (none
// while ""). Items declared inside it (`trailing`: an add button) follow the
// last tab in the same wrapping row. The entry list cards (EntryListCard,
// CalendarAccountsCard) use it.
Flow {
  id: root

  property int count: 0
  property int current: 0
  property var labelAt: i => ""
  property var iconAt: i => ""
  // Whether a tab can be chosen (off: faint, no click)
  property var availableAt: i => true
  // Each tab draws its icon after its label
  property bool iconAfter: false
  // Each tab's tooltip, none while ""
  property var tipAt: i => ""
  // Items after the last tab, in its wrapping row
  default property alias trailing: root.data

  signal picked(int index)

  spacing: Widget.spacing / 2

  Repeater {
    model: root.count

    delegate: SegmentButton {
      id: tab
      required property int index

      text: root.labelAt(tab.index)
      iconText: root.iconAt(tab.index)
      available: root.availableAt(tab.index)
      tooltipText: root.tipAt(tab.index)
      active: tab.index === root.current
      iconAfter: root.iconAfter
      onClicked: root.picked(tab.index)
    }
  }
}
