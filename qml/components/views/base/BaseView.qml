pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.core
import qs.components.methods
import qs.components.hosts.overlay

// The base of every overlay page (views/<type>.qml): its grid and
// viewConfig, and the page sizes hand-built pages lay out with.
Item {
  id: root
  // This screen's card grid (OverlayGrid): size cards and panels from it
  property OverlayGrid grid
  // This view's entry in Overlay.views
  property var viewConfig

  // In a window of its own (a page window's grid): it fills the window's
  // height, and its main area grows wider than in the overlay: editorWidth's
  // cap rises from 2.8 to 3.4 card units, and Settings' content takes the
  // room beside its sidebar (windowedWidth), up to 3 units
  readonly property bool windowed: root.grid?.windowed ?? false
  // Hand-built pages are two cards tall (in a window, its height); one
  // that's a single card is this wide, and an editor's side panel (the
  // lists) is `sideWidth`
  // (Pane geometry in whole pixels)
  readonly property real pageHeight: root.grid ? Math.round(root.windowed ? root.grid.roomHeight : root.grid.span(8)) : 0
  readonly property real cardPageWidth: root.grid ? Math.round(root.grid.unit * 2.6 + OverlayConfig.cardSpacing) : 0
  readonly property real sideWidth: root.grid ? Math.round(root.grid.unit * 0.8) : 0
  // An editor's main area beside its side panel: as wide as the page
  // allows, within reason
  readonly property real editorWidth: root.grid ? Math.round(Math.max(root.grid.unit * 1.8, Math.min(root.grid.unit * (root.windowed ? 3.4 : 2.8), root.grid.roomWidth - root.sideWidth - OverlayConfig.cardSpacing * 3))) : 0
  // Every tool page is this wide, so switching pages never changes the
  // overlay box's width
  readonly property real pageWidth: root.sideWidth + root.editorWidth + OverlayConfig.cardSpacing
  // An inspector beside a list, and the list beside it
  readonly property real inspectorWidth: Math.round(root.sideWidth * 1.45)
  readonly property real listWidth: root.pageWidth - root.inspectorWidth - OverlayConfig.cardSpacing

  // A main area of a fixed `width` in the overlay; in a window, the room
  // left beside `beside` (the page's other columns), between `least` and
  // `most`
  function windowedWidth(width, beside, least, most) {
    if (!root.windowed || !root.grid)
      return width;
    return Math.max(least, Math.min(most, root.grid.roomWidth - beside - OverlayConfig.cardSpacing * 3));
  }
  default property alias content: rowLayout.data

  // While the page is first being built: its StreamedLoaders queue their
  // builds (BuildQueueManager) and fade in. Once the queue has drained,
  // loaders made later (a search narrowing a list, a tab switch) build at
  // once, as the page is already shown. Not while its overlay page holds
  // its jobs (a neighbour, a closed overlay): they aren't in `pending`
  property bool buildStreaming: true
  // The overlay page it's on (BuildOrder.holderOf, found once it's built)
  // and whether that page holds its jobs now
  property var _holder: null
  readonly property bool _held: root._holder?.buildHeld === true
  on_HeldChanged: {
    if (!root._held && BuildQueueManager.pending === 0)
      root.buildStreaming = false;
  }
  Connections {
    target: BuildQueueManager
    enabled: root.buildStreaming
    function onPendingChanged() {
      if (BuildQueueManager.pending === 0 && !root._held)
        root.buildStreaming = false;
    }
  }
  // A page queuing nothing is done at once
  Component.onCompleted: {
    root._holder = BuildOrder.holderOf(root);
    Qt.callLater(() => {
      if (BuildQueueManager.pending === 0 && !root._held)
        root.buildStreaming = false;
    });
  }

  implicitWidth: rowLayout.implicitWidth
  implicitHeight: rowLayout.implicitHeight

  RowLayout {
    id: rowLayout
    spacing: OverlayConfig.cardSpacing
  }
}
