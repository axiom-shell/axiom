pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.components.content.parts

// An EmptyState placed in a pane's body, as every tool pane shows one:
// centred across, its top a third of the way down less its icon (never
// nearer the top than Style.space4), no wider than the body. It places
// itself in its parent, which fills the body. ToolPane's and EntryHome's.
EmptyState {
  anchors.horizontalCenter: parent.horizontalCenter
  anchors.top: parent.top
  anchors.topMargin: Math.max(Style.space4, Math.round(parent.height / 3) - Style.iconXl)
  width: Math.min(parent.width, implicitWidth)
}
