pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.ui
import qs.components.reusable

// What a canvas page needs to host its InspectorSheet, over the work surface
// (declare it after it, a sibling filling the same parent): which key shows
// (`key`: the page's open inspector when `bodies` holds it, and, for the key
// that shows the selection (`selectionTarget`), only while something is
// selected), the sheet built only while one shows, Close and Escape
// (`close()`, `takeEscape()`: the page's inspector closed and the work surface
// handed its keys back by `returnKeys`), the keys given to the sheet when a
// user opens a settings key (`focusSheet()`, and on its own for a key other
// than the selection's), the selection's key dropped once nothing is
// selected, and a shown key closed once `bodies` stops holding it. The sheet
// takes its `title`, `icon`, `scrollKey`, `anchorRect`, `maxWidth` and tabs
// (`tabModel`, `tabIndex`, `tabMarked`) from here, and passes a tab's click up
// (`tabClicked`); its body comes from `bodies` by key. z 1: above the work
// surface's row, below the drag ghost (GridDragLayer, z 10), so a module
// carried from a library shows over the sheet. The sheet stays built while any
// key shows, so a switch of key or selection swaps its body where it is; it is
// placed beside `anchorRect` again only once it has closed.
Item {
  id: root

  // -- Public API --
  required property EntryPageState page
  // The key that shows the selection, and whether something is selected
  property string selectionTarget: ""
  property bool hasSelection: false
  // The body of each key, {key: Component}
  property var bodies: ({})
  // What shows ("" none)
  readonly property string key: root.bodies[root.page.inspector] === undefined || (root.page.inspector === root.selectionTarget && !root.hasSelection) ? "" : root.page.inspector
  // The sheet's own, by key
  property string title: ""
  property string icon: ""
  property string scrollKey: ""
  property rect anchorRect: Qt.rect(0, 0, 0, 0)
  property real maxWidth: Widget.textPx(340)
  property var tabModel: []
  property int tabIndex: 0
  property var tabMarked: []
  // Hands the work surface its keys back
  property var returnKeys: () => {}
  // The key last shown here, while it is still the page's inspector ("" none)
  property string _shownKey: ""

  signal tabClicked(int index)

  // Closes the open inspector and hands the work surface its keys back (Close, Escape)
  function close() {
    root.page.closeInspector();
    root.returnKeys();
  }

  // The sheet takes the keys (a user opened it): at once, or once built
  function focusSheet() {
    loader.focusItem();
  }

  // For the work surface's Escape: closes an open sheet, else passes it on
  function takeEscape(event) {
    if (root.key !== "") {
      root.close();
    } else {
      event.accepted = false;
    }
  }

  // The selection's key has no selection once it is gone (a tab hop clears it as the tab rebuilds)
  function _dropStaleSelection() {
    if (!root.hasSelection && root.page.inspector === root.selectionTarget)
      root.page.closeInspector();
  }

  anchors.fill: parent
  z: 1

  onHasSelectionChanged: root._dropStaleSelection()
  Component.onCompleted: root._dropStaleSelection()

  // A key this host showed that its bodies stop holding is closed, as the
  // selection's (`_dropStaleSelection`), from `bodies` itself: closing from
  // `onKeyChanged` would change `key`'s input while `key` is written (a
  // binding loop); another host's key never showed here and stays
  function _dropUnheldKey() {
    if (root._shownKey !== "" && root.page.inspector === root._shownKey && root.bodies[root._shownKey] === undefined)
      root.page.closeInspector();
  }

  onBodiesChanged: root._dropUnheldKey()
  onKeyChanged: {
    if (root.key !== "")
      root._shownKey = root.key;
  }

  // A key other than the selection's (a settings or library key) gives the
  // sheet the keys; the selection's never does (the canvas keeps its arrows,
  // Delete and Escape); a new key drops the one last shown here
  Connections {
    target: root.page

    function onInspectorChanged() {
      const key = root.page.inspector;
      // The key last shown here counts only while it is still the page's
      if (key !== root._shownKey)
        root._shownKey = "";
      if (key !== root.selectionTarget && root.bodies[key] !== undefined)
        root.focusSheet();
    }
  }

  // Built only while it shows
  StreamedLoader {
    id: loader
    anchors.fill: parent
    wanted: root.key !== ""
    label: "inspector sheet"

    sourceComponent: InspectorSheet {
      maxWidth: root.maxWidth
      title: root.title
      icon: root.icon
      scrollKey: root.scrollKey
      anchorRect: root.anchorRect
      tabModel: root.tabModel
      tabIndex: root.tabIndex
      tabMarked: root.tabMarked
      onCloseRequested: root.close()
      onTabClicked: index => root.tabClicked(index)

      KeyedLoader {
        id: body
        Layout.fillWidth: true
        Layout.preferredHeight: body.childrenRect.height
        key: root.key
        sourceComponent: root.bodies[root.key] ?? null
      }
    }
  }
}
