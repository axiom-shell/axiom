pragma Singleton
import QtQuick

// Role: where a surface that grows out of a screen edge goes (pure). Owners:
// ScreenEdgeManager; adapter: EdgePlacement (hosts/popout).
//
// Inputs: `attachedAt` takes the edge a spot picker shows, the spot dragged
// to (0-1 from the top left) and whether the surface floats.
//
// Stages: none yet, extras only (`attachedAt`).
//
// Invariants: a floating surface within `tuning.attachSnap` of an edge stays
// attached to it; past it, it detaches at that distance (EdgeAttach.attachSnap).
//
// Known gaps: SurfaceContext, EdgeAttach, FreeMenuPlace and ToastMotion are
// still called directly by hosts until PL.5-PL.7 (engines-baseline.json lists
// each call); `$flat.SurfaceContext` keeps its rows (engines.json); the wall
// fillet's floor is still SurfaceContext.wallFilletFloorBorders, not `tuning`,
// as no stage reaches `wallFillet` yet.
QtObject {
  id: root

  // The API: each extra's input keys and each output path's producer
  readonly property var api: ({
      "attachedAt": {
        "in": ["edgeName", "spot", "floats"],
        "out": {
          "": "EdgeAttach.attachSnap"
        },
        "extra": true
      }
    })
  // How near an edge, 0-1 of the screen, a floating spot attaches
  readonly property var tuning: ({
      "attachSnap": 0.04
    })

  // The edge a spot attaches to, and whether it detaches: `{ edgeName, along, across, detached, rule }`
  function attachedAt(input) {
    const {
      edgeName,
      spot,
      floats
    } = input;
    return EdgeAttach.attachSnap(input, root.tuning);
  }
}
