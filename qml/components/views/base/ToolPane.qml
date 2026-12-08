pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.reusable
import qs.components.content.base

// A tool page's pane (docs/recipes/tool-page.md): a TitledCard whose title is
// the kind of pane, except an entry detail's, which is the entry's name
// (EntryDetail), with, in this order, a
// `pinned` list above its tabs (`tabModel`), a `toolbar`, the scrolling body
// (children) and a fixed `footer`. While `emptyKind` is set the body shows
// that empty state instead: "none" (nothing yet, with the way to add), "select"
// (nothing selected) or "results" (a search or filter matched nothing).
// emptyIcon is the page's own icon for "none"; "select" and "results" default
// to touch_app and search_off.
TitledCard {
  id: root

  // A ToolBar
  property alias toolbar: toolbarHolder.data
  property var tabModel: []
  property int tabIndex: 0
  // Tab indices with unsaved edits (a dot after their label)
  property var tabMarked: []
  // Fixed content above the tabs, scrolling inside past `pinnedShare` of the
  // room under the pane's header (its edge taken off): at 1 it takes all of
  // it, leaving none for tabs, a toolbar or the body
  property alias pinned: pinnedArea.content
  property real pinnedShare: 0.4
  // "" | "none" | "select" | "results"
  property string emptyKind: ""
  property string emptyIcon: ""
  property string emptyText: ""
  property string emptyHint: ""
  property string emptyActionText: ""
  // The page's own children (its selection-keyed Loaders): the scrolling body
  default property alias paneContent: paneBody.data

  signal tabClicked(int index)
  signal emptyTriggered

  readonly property string _emptyIcon: root.emptyIcon !== "" ? root.emptyIcon : root.emptyKind === "select" ? "touch_app" : root.emptyKind === "results" ? "search_off" : ""

  // Through the base's aliases (a plain child would land in `paneContent`)
  headerExtras: [
    PinnedList {
      id: pinnedArea
      Layout.fillWidth: true
      maxHeight: Math.round(Math.max(0, root.extrasMaxHeight - pinnedEdge.height - Widget.spacing / 2) * root.pinnedShare)
      // Never hidden (its rows would all read hidden and it would stay so)
    },
    // The pinned area's edge, drawn only while its list is cut
    StyledSeparator {
      id: pinnedEdge
      objectName: "pinnedEdge"
      Layout.fillWidth: true
      Layout.topMargin: -Widget.spacing / 2
      visible: pinnedArea.cut
    },
    StyledTabBar {
      id: tabStrip
      visible: root.tabModel.length > 0
      // The toolbar holder is never hidden (its child would read hidden
      // forever) and a Layout item cannot be shorter than 0: with nothing
      // showing in it, a negative margin here takes back its gap
      Layout.bottomMargin: toolbarHolder.visible && toolbarHolder.visibleChildren.length === 0 ? -Widget.spacing : 0
      // With the pinned list empty, a negative margin here takes back the gap the column puts after it (on the 0-high list itself it would be clamped)
      Layout.topMargin: pinnedArea.contentHeight > 0 ? 0 : -Widget.spacing
      scrollable: true
      tabs: root.tabModel
      marked: root.tabMarked
      currentIndex: root.tabIndex
      onTabClicked: index => root.tabClicked(index)
    },
    ColumnLayout {
      id: toolbarHolder
      Layout.fillWidth: true
      Layout.fillHeight: false
      // The same take-back for a toolbar directly under an empty pinned list (no tabs between)
      Layout.topMargin: !tabStrip.visible && pinnedArea.contentHeight === 0 ? -Widget.spacing : 0
      visible: children.length > 0
      spacing: 0
    }
  ]

  bodyContent: [
    Loader {
      id: emptyLoader
      active: root.emptyKind !== ""
      visible: active
      Layout.fillWidth: true
      Layout.preferredHeight: root.bodyHeight

      sourceComponent: Item {
        PaneEmptyState {
          icon: root._emptyIcon
          text: root.emptyText
          hint: root.emptyHint
          actionText: root.emptyActionText
          onTriggered: root.emptyTriggered()
        }
      }
    },
    ColumnLayout {
      id: paneBody
      visible: root.emptyKind === ""
      Layout.fillWidth: true
      spacing: root.contentSpacing
    }
  ]
}
