pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config

// A FoldHeader over a FoldingColumn: clicking the heading emits
// `toggled`, and the body folds shut while `collapsed`.
// FoldingCard's fold without the card, for sections inside one (the theme
// list's groups).
// For a fold in free-form content that isn't a row of a form column (the theme
// list's groups, the presets sheet, the help page, the welcome page); inside a
// column of FormRows a fold is a FoldFormRow. Never a hand-built chevron
// header: FoldHeader and FoldChevron draw every fold.
ColumnLayout {
  id: root

  property string title
  // Shown only while unfolded
  property string description
  property bool collapsed: false
  property alias bodySpacing: body.spacing
  default property alias content: body.content

  signal toggled

  Layout.fillWidth: true
  spacing: Widget.spacing

  FoldHeader {
    title: root.title
    description: root.description
    collapsed: root.collapsed
    reachLeft: Widget.smallPadding
    reachRight: Widget.smallPadding
    onToggled: root.toggled()
  }

  FoldingColumn {
    id: body
    open: !root.collapsed
    Layout.fillWidth: true
    spacing: Widget.spacing
  }
}
