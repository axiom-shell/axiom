pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.reusable

// An entry page's full detail (docs/recipes/tool-page.md): an ExpandFrame
// that takes the whole page, growing out of the entry's tile (`from`) and
// shrinking back into it on collapse(), holding a ToolPane filling the box.
// The pane's members pass through unchanged, except that its title is the
// entry's name (the one exception to a pane naming its kind), with Back
// and a ▾ switcher to the entry's `siblings` ({ id, title, icon })
// before it. Back and Escape ask the page to
// leave (`backRequested`: it calls collapse()), a switcher pick asks it to
// open that entry (`openRequested`).
ExpandFrame {
  id: root

  // -- Public API --
  property alias title: pane.title
  property alias icon: pane.headerIcon
  // The open entry's id, marked in the switcher
  property string entryId: ""
  property var siblings: []
  // The ▾ switcher's tooltip ("" shows none)
  property string switcherTooltip: ""
  property alias tabModel: pane.tabModel
  property alias tabIndex: pane.tabIndex
  property alias tabMarked: pane.tabMarked
  property alias toolbar: pane.toolbar
  property alias footer: pane.footer
  readonly property alias bodyHeight: pane.bodyHeight
  property alias scrollKey: pane.scrollKey
  // The body's scroll bar and its lane; off for a body that never scrolls
  property alias showScrollBar: pane.showScrollBar
  property alias dirty: pane.dirty
  property alias canSave: pane.canSave
  property alias canReset: pane.canReset
  property alias headerTools: pane.headerTools
  // Children go into the pane's scrolling body
  default property alias bodyContent: pane.paneContent

  signal openRequested(string id)
  signal backRequested
  signal tabClicked(int index)
  signal save
  signal reset

  inset: 0

  Keys.onEscapePressed: root.backRequested()

  content: ToolPane {
    id: pane
    anchors.fill: parent
    headerLeadingTools: [
      RowLayout {
        spacing: Style.space1

        FlatIconButton {
          iconText: "arrow_back"
          tooltipText: I18n.tr("Back")
          onClicked: root.backRequested()
        }

        StyledIconButton {
          id: switcher
          iconText: "arrow_drop_down"
          tooltipText: root.switcherTooltip
          onClicked: picker.openAt(switcher)
        }
      }
    ]
    onTabClicked: index => root.tabClicked(index)
    onSave: root.save()
    onReset: root.reset()
  }

  TypePickerPopup {
    id: picker
    parent: root
    types: root.siblings.map(sibling => ({
          "type": sibling.id,
          "label": sibling.title,
          "icon": sibling.icon
        }))
    current: root.entryId
    labelOf: type => type.label
    onTypeSelected: id => root.openRequested(id)
  }
}
