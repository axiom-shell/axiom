pragma ComponentBehavior: Bound
import QtQuick

// A dashed outline round its box in `ink`, its corners rounded by
// `radius`: a growing module's reach (CanvasModule) and the page-size
// outlines (GridCanvas) on the layouts canvas, and a window rule tile's
// stand-in and ghost (RuleSchematic)
Canvas {
  id: root

  // The stroke's colour
  property color ink: "transparent"
  // Its corners' radius, px
  property real radius: 0
  // How strongly it's drawn, 0-1
  property real alpha: 1

  onWidthChanged: requestPaint()
  onHeightChanged: requestPaint()
  onInkChanged: requestPaint()
  onRadiusChanged: requestPaint()
  onAlphaChanged: requestPaint()
  onPaint: {
    const ctx = getContext("2d");
    ctx.reset();
    ctx.globalAlpha = root.alpha;
    ctx.strokeStyle = root.ink;
    ctx.lineWidth = 1.5;
    ctx.setLineDash([5, 4]);
    ctx.beginPath();
    ctx.roundedRect(1, 1, width - 2, height - 2, root.radius, root.radius);
    ctx.stroke();
  }
}
