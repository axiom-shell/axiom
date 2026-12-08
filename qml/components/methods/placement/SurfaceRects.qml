pragma Singleton
import QtQuick
import qs.components.methods

// The rects a surface takes on the screen (pure): where a box sliding in
// from a screen edge draws itself and where the backing window does
// (overBarsSplitOf, its line from the rule functions overBarsAtFrameLine and
// overBarsAtDock). PlacementEngine.overBarsOf's producer, also read by
// SurfaceContext.overBars.
QtObject {
  id: root

  /**
   * Where a box sliding in from screen edge `result.slideEdge.edgeName`
   * draws itself and where the backing window does: `{ over: the rect from
   * that edge to the line, past: the rest of the screen, rule }`, rects
   * { x, y, width, height } on the screen, or null where nothing is split.
   * `result` (a solve answer's fields): slideEdge `{ edgeName }`, frameLine
   * (the inner side of what's on the edge, px from it), screen `{ width,
   * height }`, attach `{ detached }`, rules `{ ends }` (over a fullscreen
   * window: "edgesBareOverFullscreen"), footprint (its resting box, rects on
   * the screen); `docks`: each shown dock's footprint (rects on the screen),
   * already filtered by the caller.
   * In order: an attached box, or one over a fullscreen window, isn't split
   * (it grows from its bar or border; nothing lies under it). Its slide
   * path is each footprint rect stretched to the screen edge. The line is
   * the frame line, or nearer the edge where the resting box starts nearer
   * (one standing on a transparent bar's inner accent line), or, if the
   * path touches a dock, that dock's inner side. No line, no split. So at
   * rest no box lies in `over`: a dock between it and the edge is crossed,
   * one it overlaps gives way. `rule` is overBarsAtDock where a dock sets
   * the line, else overBarsAtFrameLine.
   */
  function overBarsSplitOf(input) {
    const {
      result
    } = input;
    if (!result.attach.detached || result.rules.ends === "edgesBareOverFullscreen")
      return null;
    const atFrame = root.overBarsAtFrameLine(input);
    const atDock = root.overBarsAtDock(input);
    const line = Math.max(atFrame, atDock ?? -Infinity);
    if (line <= 0)
      return null;
    const s = root._slideOf(result);
    const L = s.vertical ? s.height : s.width;
    const D = s.vertical ? s.width : s.height;
    return {
      "over": ScreenEdge.rectFrom({
        "edge": s.edge,
        "width": s.width,
        "height": s.height,
        "back": 0,
        "start": 0,
        "near": 0,
        "length": L,
        "depth": line
      }),
      "past": ScreenEdge.rectFrom({
        "edge": s.edge,
        "width": s.width,
        "height": s.height,
        "back": 0,
        "start": 0,
        "near": line,
        "length": L,
        "depth": D - line
      }),
      "rule": atDock !== null && atDock > atFrame ? "overBarsAtDock" : "overBarsAtFrameLine"
    };
  }

  // The line from the frame line, capped at the resting footprint's near
  // side (a box standing nearer the edge than the frame line); px from the
  // screen edge
  function overBarsAtFrameLine(input) {
    const {
      result
    } = input;
    const s = root._slideOf(result);
    return Math.min(result.frameLine, ...result.footprint.map(s.near));
  }

  // The line from the docks: the farthest crossed dock's inner side, px from
  // the screen edge, or null where the slide path crosses none
  function overBarsAtDock(input) {
    const {
      result,
      docks
    } = input;
    const s = root._slideOf(result);
    const crossed = docks.filter(footprint => PopoutGeometry.intersects(s.path, footprint));
    return crossed.length > 0 ? Math.max(...[].concat(...crossed.map(footprint => footprint.map(s.far)))) : null;
  }

  // A sliding box's geometry from a solve answer's fields: the screen edge
  // (ScreenEdge) and size, whether it slides along a column, `far`/`near` a
  // rect's far and near side px from the screen edge, `path` each footprint
  // rect stretched to the screen edge
  function _slideOf(result) {
    const edge = ScreenEdge.fromName(result.slideEdge.edgeName);
    const w = result.screen.width;
    const h = result.screen.height;
    const vertical = edge === ScreenEdge.Left || edge === ScreenEdge.Right;
    const u = r => vertical ? r.y : r.x;
    const len = r => vertical ? r.height : r.width;
    const far = r => {
      switch (edge) {
      case ScreenEdge.Top:
        return r.y + r.height;
      case ScreenEdge.Bottom:
        return h - r.y;
      case ScreenEdge.Left:
        return r.x + r.width;
      default:
        return w - r.x;
      }
    };
    return {
      "edge": edge,
      "width": w,
      "height": h,
      "vertical": vertical,
      "far": far,
      "near": r => far(r) - (vertical ? r.width : r.height),
      "path": result.footprint.map(r => ScreenEdge.rectFrom({
          "edge": edge,
          "width": w,
          "height": h,
          "back": 0,
          "start": u(r),
          "near": 0,
          "length": len(r),
          "depth": far(r)
        }))
    };
  }
}
