pragma Singleton
import QtQuick

// Role: what lies on each edge of a screen and where a surface that grows out
// of one goes (pure). Owners: ScreenEdgeManager; adapter: EdgePlacement.
//
// Inputs: `model` takes one screen's `state` (the bar model's records, the menu
// and dock zones, what the compositor reported, the bars slid in, fullscreen,
// the overlay) and `env` (the screen, border, margin, gaps and what the
// compositor supports). `solve` takes one surface's `request` over that scene
// (a free menu's with its opener, cursor and spot, a submenu's with `parent`,
// its parent's answer), `drawn` its `solve` result,
// `motion` and where it is drawn (`state`), `attachedAt` the edge a spot picker
// shows, the spot (0-1 from the top left) and whether the surface floats.
//
// Stages: `model` answers the screen's scene: each edge's stack and bands
// (each with the face an end meets there), what the bars and border leave on
// it, where windows start, other programs' space, the frame and corner lines,
// the work area (EdgeBands) and the bars by id. `solve` answers one surface at
// rest: the bar it follows, whether it is detached (`attach`), what each end
// does against what it meets (`ends`, one EndOutcomes cell each), its `room`,
// and with content its `box`, `outline`, `reach`, `window`, `footprint`, a
// toast set's `slots` and `footprints`, `slideEdge` and `slideDistance`, and
// `growth`; over a fullscreen window an edge popout, edge menu, free menu, OSD,
// launcher or toast is placed bare; a submenu stands beside its parent's box:
// its `side` by room, its `join` on the parent's bar and the `parentStretch` it
// asks (SubmenuPlace). `drawn` answers it per frame (`contacts`, `stretch`,
// `cover`; SurfaceDrawn); `attachedAt` and `overBarsOf` are extras.
//
// Invariants: windows start past the bars, the menu and dock zones and what
// other programs reserve, the compositor's gaps on; the work area is the
// screen less those lines. A floating surface within `tuning.attachSnap` of
// an edge stays attached to it, past it detaches (EdgeAttach.attachSnap). A
// shown bar is never covered; a hidden one is looked past.
//
// Known gaps: owners read the scene through `sceneOn`, hosts the answer through
// `EdgePlacement`; engines-baseline.json lists the files still calling
// placement files directly (ToastStack also reads ScreenEdgeManager's gap
// queries, so `SurfaceRest.autoGaps` twins its own). `prev` and the fullscreen
// latch stay the hosts' (`solve` reads neither); an end-anchored side box
// beside another program's bar (off the screen) is not solved yet.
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
          "edges.*.bands.*.face": "EdgeBands.faceOf",
          "edges.*": "EdgeBands.stackEdgeOf",
          "edges.*.menuZone": "EdgeBands.sceneEdges",
          "edges.*.frameLine": "EdgeBands.sceneEdges",
          "edges.*.cornerLine": "EdgeBands.sceneEdges",
          "edges.*.foreign": "EdgeBands.foreignOf",
          "edges.*.rule": "EdgeBands.foreignOf",
          "edges.*.lags": "EdgeBands.foreignOf",
          "edges.*.windowsLine": "EdgeBands.sceneEdges",
          "barsById": "PlacementEngine.model",
          "workArea": "EdgeBands.workAreaInsideWindowsLines",
          "fullscreen": "PlacementEngine.model",
          "overlayOpen": "PlacementEngine.model",
          "problems": "EdgeBands.sceneProblems"
        }
      },
      "solve": {
        "in": ["request", "model", "prev", "env", "tuning"],
        "out": {
          "attach": "SurfaceContext.surfaceAttachOf",
          "attach.barId": "SurfaceContext.followOneBar",
          "attach.mode": "SurfaceRest.surfaceRestOf",
          "ends": "SurfaceContext.surfaceEndsOf",
          "room": "SurfaceRest.surfaceRoomOf",
          "box": "SurfaceContext.surfaceBoxOf",
          "outline": "SurfaceRest.outlineOf",
          "reach": "SurfaceRest.surfaceReachOf",
          "window": "SurfaceRects.surfaceWindowOf",
          "footprint": "SurfaceRects.footprintOf",
          "slots": "ToastMotion.toastSlotsOf",
          "footprints": "ToastMotion.toastFootprintsOf",
          "slideEdge": "SurfaceRest.slideEdgeOf",
          "slideDistance": "SurfaceContext.slideDistanceOf",
          "growth": "ToastMotion.stackGrowsAwayFromEdge",
          "side": "SubmenuPlace.sideByRoom",
          "join": "SubmenuPlace.joinOf",
          "parentStretch": "SubmenuPlace.parentStretchOf",
          "rules": "SurfaceRest.surfaceRestOf",
          "frameLine": "SurfaceContext.boxParamsOf",
          "frame": "SurfaceContext.surfaceFrameOf",
          "screen": "SurfaceRest.surfaceRestOf",
          "problems": "SurfaceRest.surfaceRestOf"
        }
      },
      "drawn": {
        "in": ["result", "motion", "state", "tuning"],
        "out": {
          "contacts": "SurfaceDrawn.contactsOf",
          "stretch": "SurfaceDrawn.pillStretchOf",
          "cover": "SurfaceDrawn.coverOf"
        }
      },
      "attachedAt": {
        "in": ["edgeName", "spot", "floats"],
        "out": {
          "": "EdgeAttach.attachSnap"
        },
        "extra": true
      },
      "overBarsOf": {
        "in": ["result", "docks"],
        "out": {
          "": "SurfaceRects.overBarsSplitOf"
        },
        "extra": true
      }
    })
  // attachSnap: how near an edge (0-1 of the screen) a floating spot
  // attaches; wallFilletFloorBorders: the wall fillet's floor, in border
  // widths (SurfaceContext.wallFillet)
  readonly property var tuning: ({
      "attachSnap": 0.04,
      "wallFilletFloorBorders": 2
    })

  // One screen's scene: `{ edges, barsById, workArea, fullscreen, overlayOpen,
  // problems }`, `barsById` the bar records of `state` by id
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
      "barsById": state.bars.reduce((byId, bar) => Object.assign(byId, {
          [bar.id]: bar
        }), {}),
      "workArea": EdgeBands.workAreaInsideWindowsLines(edges, env.screen),
      "fullscreen": state.fullscreen,
      "overlayOpen": state.overlayOpen,
      "problems": EdgeBands.sceneProblems(edges)
    };
  }

  // One surface at rest on `model`'s scene (SurfaceRest.surfaceRestOf)
  function solve(input) {
    const {
      request,
      model,
      prev,
      env,
      tuning = root.tuning
    } = input;
    return SurfaceRest.surfaceRestOf(input, tuning);
  }

  // One surface as drawn this frame, `{ contacts, stretch, cover }`, from
  // `solve`'s `result`, `motion` and `state` (SurfaceDrawn.contactsOf)
  function drawn(input) {
    const {
      result,
      motion,
      state,
      tuning
    } = input;
    return {
      "contacts": SurfaceDrawn.contactsOf(input),
      "stretch": SurfaceDrawn.pillStretchOf(input),
      "cover": SurfaceDrawn.coverOf(input)
    };
  }

  // Where a detached box sliding in draws itself and where the backing
  // window does: `{ over, past, rule }`, or null (SurfaceRects.overBarsSplitOf)
  function overBarsOf(input) {
    const {
      result,
      docks
    } = input;
    return SurfaceRects.overBarsSplitOf(input);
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
