pragma ComponentBehavior: Bound
import QtQuick
import qs.components.methods
import qs.components.views.base

// The one mini-screen of the Settings tiles' placement pictures (Overlay &
// Popouts, Dock, OSD, Launcher, Notifications): a 16:10 screen in a
// LayoutSchematic (its `screenBox` the screen in grid cells, 16 by 10) with
// a box per place, each as ScreenEdge.edgeBox puts it (fractions of the
// screen, scaled by 16 and 10 into cells, at least one cell each so a
// small box stays drawn), and `edge`, the one screen edge it marks, or "".
// Nothing is live and it takes no input (the tile takes the click).
Item {
  id: root

  // [{ edge ("top", …), along, distance, width, height }], fractions of the screen
  property var places: []
  // The screen edge marked with a strip, or ""
  property string edge: ""

  readonly property var _screen: ({
      "x": 0,
      "y": 0,
      "w": 16,
      "h": 10
    })
  readonly property var _modules: root.places.map(place => {
    const box = ScreenEdge.edgeBox(place);
    const w = Math.max(1, box.width * root._screen.w);
    const h = Math.max(1, box.height * root._screen.h);
    return {
      "place": {
        "x": Math.min(box.x * root._screen.w, root._screen.w - w),
        "y": Math.min(box.y * root._screen.h, root._screen.h - h),
        "w": w,
        "h": h
      }
    };
  })

  enabled: false

  LayoutSchematic {
    anchors.fill: parent
    modules: root._modules
    edge: root.edge
    screenBox: root._screen
  }
}
