pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

import qs.components.methods
import qs.components.methods.chrome
import qs.services.ui

// A stretch of a stroke a surface covers, left open there, whatever draws
// that stroke: every host publishes its openings through this, so one
// joined the same way opens the same way. `span` is in screen px along its
// `edge` ({ screen, edge, start, end, startFillet?, endFillet? }: what
// EdgeAttach.joinOpening gives: a popout's through its join contact,
// PlacementEngine.drawn; or a stretch along the surface's own edge), `sink`
// who draws it (an end's `sink`, EdgePlacement.startEnd, or for the surface's
// own edge "border"/"solid"):
// - "border": the border's strip (SurfaceManager.borderOpenings), open under
//   the surface in every mode (the backing window's copies cut it)
// - "solid": with the border off, a solid bar's own inner stroke, open
//   opaque or not (the bar and the surface are separate windows, whose
//   stacking isn't the bar's), on whole pixels (ChromeEngine.opening)
// Anything else ("pillBar": PillBarJoin, null) publishes nothing.
//
// A surface joined to a perpendicular edge (a pill, a bar popout, an edge
// popout or dock running the whole edge) opens that edge's stroke down to
// its join's fillet (`EdgeAttach.joinOpening`), and RoundedBorders' strokeHoles
// take the corner piece's box there (`FrameOutline.cornerCovered`).
QtObject {
  id: root

  required property ShellScreen screen
  // Unique per opening, for the solid bar's owner-keyed openings
  required property string owner
  property var span: null
  property var sink: null
  // The bar whose own stroke a "solid" sink is, when it's one of the
  // bars stacked on the span's edge (a bar popout's own bar); "" for the
  // innermost there
  property string barId: ""

  // On whole pixels too: a fractional span re-sent every frame redrew the
  // border's strips and shadow for nothing
  readonly property var _border: BorderOpening {
    opening: {
      if (root.sink !== "border" || !root.span)
        return null;
      const o = ChromeEngine.opening({
        "start": root.span.start,
        "end": root.span.end,
        "startFillet": root.span.startFillet ?? 0,
        "endFillet": root.span.endFillet ?? 0
      });
      return o ? Object.assign({}, root.span, o) : null;
    }
  }
  readonly property var _solid: PillStretch {
    readonly property var window: root.sink === "solid" && root.span ? ScreenEdgeManager.barOn(root.screen, ScreenEdge.fromName(root.span.edge), root.barId) : null
    owner: root.owner
    container: window?.visible && (window.barConfig?.innerStroke ?? false) ? window.container : null
    opening: {
      const origin = container?.blurOrigin ?? null;
      if (!origin)
        return null;
      const along = root.span.edge === "left" || root.span.edge === "right" ? origin.y : origin.x;
      return ChromeEngine.opening({
        "start": root.span.start - along,
        "end": root.span.end - along,
        "startFillet": root.span.startFillet ?? 0,
        "endFillet": root.span.endFillet ?? 0
      });
    }
  }
}
