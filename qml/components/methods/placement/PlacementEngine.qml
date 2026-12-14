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
// its parent's answer) and its `prev`, `drawn` its `solve` result, `motion` and
// where it is drawn (`state`), `attachedAt` the edge a spot picker shows, the
// spot (0-1 from the top left) and whether the surface floats.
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
// asks (SubmenuPlace); with its `prev` it stamps what a scene change moved
// (SurfaceSticky); `attach.glide` is where its widget rests and how each part
// of its box follows it. `drawn` answers it per frame (`contacts`, `stretch`,
// `cover`, `anchorShift`: its pill's glide per part; SurfaceDrawn);
// `attachedAt`, `overBarsOf` and `prevFor` are extras.
//
// Invariants: windows start past the bars, the menu and dock zones and what
// other programs reserve, the compositor's gaps on; the work area is the
// screen less those lines. A floating surface within `tuning.attachSnap` of
// an edge stays attached to it, past it detaches (EdgeAttach.attachSnap). A
// shown bar is never covered; a hidden one is looked past.
//
// Known gaps: owners read the scene through `sceneOn`, hosts the answer through
// `EdgePlacement`; engines-baseline.json lists the files still calling
// placement files directly. Hosts keep the fullscreen latch; an end-anchored
// side box beside another program's bar (off the screen) is not solved yet.
QtObject {
  id: root

  // The API: each extra's input keys and each output path's producer
  readonly property var api: ({
      "model": {
        "in": ["config", "state", "env", "tuning"],
        "out": {
          "edges": "EdgeBands.sceneEdges",
          "edges.*.stack": "EdgeBands.stacksOn",
          "edges.*.bands.*.face": "EdgeBands.faceOf",
          "edges.*": "EdgeBands.stackEdgeOf",
          "edges.*.foreign": "EdgeBands.foreignOf",
          "edges.*.rule": "EdgeBands.foreignOf",
          "edges.*.lags": "EdgeBands.foreignOf",
          "barsById": "EdgeBands.screenSceneOf",
          "workArea": "EdgeBands.workAreaInsideWindowsLines",
          "fullscreen": "EdgeBands.screenSceneOf",
          "overlayOpen": "EdgeBands.screenSceneOf",
          "problems": "EdgeBands.sceneProblems"
        }
      },
      "solve": {
        "in": ["request", "model", "prev", "env", "tuning"],
        "out": {
          "attach": "SurfaceContext.surfaceAttachOf",
          "attach.barId": "SurfaceContext.followOneBar",
          "attach.glide": "SurfaceContext.boxGlideOf",
          "attach.mode": "SurfaceRest.surfaceRestOf",
          "ends": "SurfaceEnds.surfaceEndsOf",
          "room": "SurfaceRest.surfaceRoomOf",
          "box": "SurfaceBox.surfaceBoxOf",
          "outline": "SurfaceRest.outlineOf",
          "reach": "SurfaceRest.surfaceReachOf",
          "window": "SurfaceRects.surfaceWindowOf",
          "footprint": "SurfaceRects.footprintOf",
          "slots": "ToastMotion.toastSlotsOf",
          "footprints": "ToastMotion.toastFootprintsOf",
          "slideEdge": "SurfaceRest.slideEdgeOf",
          "slideDistance": "SurfaceContext.slideDistanceOf",
          "growth": "EdgeAttach.growthPinnedAtOpen",
          "side": "SubmenuPlace.sideByRoom",
          "join": "SubmenuPlace.joinOf",
          "parentStretch": "SubmenuPlace.parentStretchOf",
          "rules": "SurfaceRest.surfaceRestOf",
          "frameLine": "SurfaceBox.boxParamsOf",
          "frame": "SurfaceBox.surfaceFrameOf",
          "screen": "SurfaceRest.surfaceRestOf",
          "problems": "SurfaceRest.surfaceRestOf"
        }
      },
      "drawn": {
        "in": ["result", "motion", "state", "tuning"],
        "out": {
          "contacts": "SurfaceDrawn.contactsOf",
          "stretch": "SurfaceDrawn.pillStretchOf",
          "cover": "SurfaceDrawn.coverOf",
          "anchorShift": "SurfaceDrawn.anchorGlidesWithPill"
        }
      },
      "attachedAt": {
        "in": ["edgeName", "spot", "floats"],
        "out": {
          "": "EdgeAttach.attachSnap"
        },
        "extra": true
      },
      "prevFor": {
        "in": ["outcome", "prev", "result"],
        "out": {
          "": "SurfaceSticky.prevSeededOnOpen"
        },
        "extra": true
      },
      "overBarsOf": {
        "in": ["result", "docks", "footprint"],
        "out": {
          "": "SurfaceRects.overBarsSplitOf"
        },
        "extra": true
      }
    })
  // attachSnap: how near an edge (0-1 of the screen) a floating spot
  // attaches; wallFilletFloorBorders: the wall fillet's floor, in border
  // widths (SurfaceEnds.wallFillet)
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
    return EdgeBands.screenSceneOf(input, tuning);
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

  // One surface as drawn this frame (SurfaceDrawn.surfaceDrawnOf): `{ contacts,
  // stretch, cover, anchorShift }` from `solve`'s `result`, `motion`, `state`
  function drawn(input) {
    const {
      result,
      motion,
      state,
      tuning
    } = input;
    return SurfaceDrawn.surfaceDrawnOf(input);
  }

  // Where a detached box sliding in draws itself and where the backing
  // window does: `{ over, past, rule }`, or null (SurfaceRects.overBarsSplitOf)
  function overBarsOf(input) {
    const {
      result,
      docks,
      footprint
    } = input;
    return SurfaceRects.overBarsSplitOf(input);
  }

  // The `prev` to keep after a claim's `outcome`, `{ prev, rule }` (SurfaceSticky.prevSeededOnOpen)
  function prevFor(input) {
    const {
      outcome,
      prev,
      result
    } = input;
    return SurfaceSticky.prevSeededOnOpen(input);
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
