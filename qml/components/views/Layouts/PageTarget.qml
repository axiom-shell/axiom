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
  // The page's size when its history began (GridPlacement.flooredBox), moved
  // as edits shift the grid
  fitBox: GridPlacement.shiftedBox(GridPlacement.flooredBox(root.editor.startBounds), root.editor.viewShift)
  // Where it really shows: the primary monitor's overlay
  realGrid: root.view ? OverlayManager.pageGridOf(root.view) : null
  // One per monitor: the room its overlay has, centred on the modules as they
  // were when the history began, so a room holds still as the page grows
  // (none until that overlay reports), then "Opens here": the modules as
  // the real overlay centres them now, in every room
  outlines: {
    const start = root.editor.startBounds;
    const shift = root.editor.viewShift;
    const rooms = General.outputs.map(screen => {
      const room = root.view ? OverlayManager.pageRoomOf(root.view, screen.name) : null;
      return {
        "key": screen.name,
        "label": screen.name,
        "box": room ? GridPlacement.shiftedBox(GridPlacement.centeredBox(start, room.cols, room.rows), shift) : null
      };
    });
    const bounds = GridPlacement.bounds(root.modules);
    return rooms.concat([
      {
        "key": "opens",
        "label": I18n.tr("Opens here"),
        "box": root.modules?.length ? GridPlacement.shiftedBox(GridPlacement.centeredBox(start, bounds.cols, bounds.rows), shift) : null
      }
    ]);
  }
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
