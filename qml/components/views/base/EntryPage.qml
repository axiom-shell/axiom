pragma ComponentBehavior: Bound
import QtQuick
import qs.services.ui
import qs.components.reusable

// An entry page's frame (docs/recipes/tool-page.md): the home of tiles and,
// over it, the open entry's full detail, and the flow between them. A tile
// grows into the detail (EntryDetail) and Back shrinks it into the tile; the
// home is built only while no detail has settled over it, and Back builds it
// again before the detail shrinks. The page gives its state (`page`), the two
// Components (an EntryHome and an EntryDetail) and its sheets as children
// (over both), and sets the frame's size; it reads the built home (`home`,
// for a sheet's anchor) and detail (null while unbuilt).
Item {
  id: root

  // -- Public API --
  required property EntryPageState page
  property Component homeComponent
  property Component detailComponent
  // The loaders' build labels (--debug)
  property string homeLabel: ""
  property string detailLabel: ""

  readonly property EntryHome home: homeLoader.item as EntryHome
  readonly property EntryDetail detail: detailLoader.item as EntryDetail

  // The detail has grown over the home, which is then not built
  property bool _settled: false
  // Back is under way: the home is rebuilt, then the detail shrinks into it
  property bool _shrinking: false

  Component.onCompleted: root._settled = root.page.detailShown

  // Back: the home is built again at its remembered scroll, then the detail
  // shrinks into the tile of the open entry (_collapse)
  function _back() {
    if (!root.detail?.shown || root._shrinking)
      return;
    root._shrinking = true;
    root._settled = false;
    root._collapse();
  }

  function _collapse() {
    if (!root.home || !root.detail)
      return;
    const rect = root.home.rectOf(root.page.detailId);
    root.detail.from = rect.length > 0 ? rect : null;
    root.detail.collapse();
  }

  Connections {
    target: root.page
    function onDetailShownChanged() {
      if (!root.page.detailShown)
        root._settled = false;
    }
  }

  Connections {
    target: root.home
    function onOpenRequested(id, from) {
      root.page.openDetail(id, from);
    }
  }

  Connections {
    target: root.detail
    function onOpenRequested(id) {
      root.page.openDetail(id, null);
    }
    function onBackRequested() {
      root._back();
    }
    function onSettled() {
      root._settled = root.page.detailShown;
    }
    function onClosed() {
      const id = root.page.detailId;
      const home = root.home;
      root.page.closeDetail();
      root._shrinking = false;
      home?.focusEntry(id);
    }
  }

  StreamedLoader {
    id: homeLoader
    anchors.fill: parent
    wanted: !root._settled
    label: root.homeLabel
    sourceComponent: root.homeComponent
    // Back is waiting for the home, to shrink into its tile
    onItemChanged: {
      if (root._shrinking)
        Qt.callLater(root._collapse);
    }
  }

  StreamedLoader {
    id: detailLoader
    anchors.fill: parent
    wanted: root.page.detailShown || root._shrinking
    label: root.detailLabel
    rise: false
    sourceComponent: root.detailComponent
    // Grows out of the tile it was opened from; from the whole page when the
    // page was rebuilt with it open
    onItemChanged: {
      (detailLoader.item as EntryDetail)?.open(root._settled ? null : root.page.detailFrom);
    }
  }
}
