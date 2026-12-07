pragma Singleton
import QtQuick

// Role: what lies on each edge of a screen and where a surface that grows out
// of one goes (pure). Owners: ScreenEdgeManager; adapter: EdgePlacement
// (hosts/popout).
//
// Inputs: `model` takes one screen's `state` (the bar model's records, the
// zones integrated menus and docks reserve, what the compositor reported
// and which bars are slid in, whether a window is fullscreen or the overlay
// open) and `env` (the screen, the border, the margin, the gaps, what the
// compositor supports). `attachedAt` takes the edge a spot picker shows, the
// spot dragged to (0-1 from the top left) and whether the surface floats.
//
// Stages: `model` answers the screen's scene: each edge's stack and bands,
// what the bars and border leave on it, where windows start, other programs'
// space, the frame and corner lines, and the work area (EdgeBands). `solve`
// and `drawn` are not stages yet; `attachedAt` is an extra.
//
// Invariants: windows start past the bars, the menu and dock zones and what
// other programs reserve, the compositor's gaps on; the work area is the
// screen less those lines. A floating surface within `tuning.attachSnap` of
// an edge stays attached to it; past it, it detaches at that distance
// (EdgeAttach.attachSnap).
//
// Known gaps: ScreenEdgeManager runs `model` per screen, but no host reads the
// scene yet (hosts call its queries, which read it through `sceneOn`); `solve`
// and `drawn` do not exist; SurfaceContext, EdgeAttach, FreeMenuPlace and
// ToastMotion are still called directly by hosts (engines-baseline.json lists
// each call);
// `$flat.SurfaceContext` keeps its rows (engines.json); the wall
// fillet's floor is still SurfaceContext.wallFilletFloorBorders, not `tuning`,
// as no stage reaches `wallFillet` yet.
QtObject {
  id: root

  // The API: each extra's input keys and each output path's producer
  readonly property var api: ({
      "model": {
        "in": ["config", "state", "env", "tuning"],
        "out": {
          "edges": "EdgeBands.sceneEdges",
          "edges.*.stack": "EdgeBands.stacksOn",
          "edges.*.bands": "EdgeBands.sceneEdges",
          "edges.*.reserved": "EdgeBands.stackEdgeOf",
          "edges.*.frame": "EdgeBands.stackEdgeOf",
          "edges.*.corner": "EdgeBands.stackEdgeOf",
          "edges.*.strip": "EdgeBands.stackEdgeOf",
          "edges.*.solidZone": "EdgeBands.stackEdgeOf",
          "edges.*.insideTaken": "EdgeBands.stackEdgeOf",
          "edges.*.innerBarId": "EdgeBands.stackEdgeOf",
          "edges.*.facingBarId": "EdgeBands.stackEdgeOf",
          "edges.*.frameLine": "EdgeBands.sceneEdges",
          "edges.*.cornerLine": "EdgeBands.sceneEdges",
          "edges.*.foreign": "EdgeBands.foreignOf",
          "edges.*.rule": "EdgeBands.foreignOf",
          "edges.*.lags": "EdgeBands.foreignOf",
          "edges.*.windowsLine": "EdgeBands.sceneEdges",
          "edges.*.endKind": "EdgeBands.endKindOf",
          "workArea": "EdgeBands.workAreaInsideWindowsLines",
          "fullscreen": "PlacementEngine.model",
          "overlayOpen": "PlacementEngine.model",
          "problems": "EdgeBands.sceneProblems"
        }
      },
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

  // One screen's scene: `{ edges, workArea, fullscreen, overlayOpen, problems }`
  function model(input) {
    const {
      config,
      state,
      env,
      tuning = root.tuning
    } = input;
    const edges = EdgeBands.sceneEdges({
      "state": state,
      "env": env
    });
    return {
      "edges": edges,
      "workArea": EdgeBands.workAreaInsideWindowsLines(edges, env.screen),
      "fullscreen": state.fullscreen,
      "overlayOpen": state.overlayOpen,
      "problems": EdgeBands.sceneProblems(edges)
    };
  }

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
