pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.components.methods
import qs.services.ui

// The layouts editor on an overlay page (OverlayManager's selected view):
// a Custom page's modules, with how they fit each monitor's overlay. A
// tool page has nothing to edit.
EditTarget {
  id: root

  readonly property var view: OverlayManager.selectedView()
  readonly property bool isCustom: root.view?.type === "Custom"

  // How the page fits each monitor's overlay (a tool page's isn't drawn on
  // the canvas, only in its Size line)
  readonly property var _fits: root.view ? OverlayManager.fitOf(root.view) : []
  readonly property var fits: root.isCustom ? root._fits : []
  // The fits that shrink it, with their shrunkTo (Sizing.shrinkOf)
  readonly property var shrunk: root.fits.map(fit => Object.assign({
      "screen": fit.screen
    }, Sizing.shrinkOf(fit.scale))).filter(fit => fit.shrunk)

  editor: OverlayManager.layout
  // The page's size when its history began (at least 8 × 4 units), moved as
  // edits shift the grid
  fitBox: GridPlacement.shiftedBox({
    "x": 0,
    "y": 0,
    "w": Math.max(root.editor.startBounds.cols, 8),
    "h": Math.max(root.editor.startBounds.rows, 4)
  }, root.editor.viewShift)
  // Where it really shows: the primary monitor's overlay
  realGrid: root.view ? OverlayManager.pageGridOf(root.view) : null
  // One per monitor: the room its overlay has, centred on the modules as the
  // overlay centres them (none until that overlay reports)
  outlines: General.outputs.map(screen => {
    const room = root.view ? OverlayManager.pageRoomOf(root.view, screen.name) : null;
    return {
      "key": screen.name,
      "label": screen.name,
      "box": room ? GridPlacement.centeredBox(GridPlacement.bounds(root.modules), room.cols, room.rows) : null
    };
  })
  // The page colour, as drawn, behind it (not dimmed)
  backdropBox: root.fitBox
  backdrop: Component {
    Rectangle {
      anchors.fill: parent
      color: Style.surfacePage
    }
  }
  backdropDimmed: false
  // As Custom hosts its modules
  moduleHost: ({
      "kind": "overlay",
      "id": root.view?.id ?? "",
      "page": root.view?.name ?? "",
      "bare": !OverlayConfig.moduleBorders,
      "padded": true
    })
  sizing: root.view?.sizing ?? null
  // The monitor that shrinks it most
  sizingFit: Sizing.tightest(root._fits)
  modules: root.isCustom ? root.view.layout.modules : null
  icon: root.view ? OverlayConfig.pageIcon(root.view) : "dashboard"
  emptyText: I18n.tr(root.view ? "A tool page: it has no layout to edit." : "No pages yet: add one with the + beside Overlay pages.")
  fitText: {
    if (root.fits.length === 0)
      return "";
    if (root.shrunk.length === 0)
      return I18n.tr("Fits {0}", root.fits.map(fit => fit.screen).join(", "));
    return root.shrunk.map(fit => root.shrinkClause(fit.shrunkTo, fit.screen)).join(" · ");
  }
  fitWarning: root.shrunk.length > 0
  editable: root.isCustom
}
