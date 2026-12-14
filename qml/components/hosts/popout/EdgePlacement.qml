pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

import qs.config
import qs.services.ui
import qs.components.methods
import qs.components.methods.placement
import qs.components.methods.chrome
import qs.components.hosts.chrome

// Where a surface growing out of a screen edge goes along it, and
// everything that follows from what it meets there, for every host alike:
// bar popouts, edge popouts (OSDs, floating edge menus, the attached
// launcher), docks, free menus (on no edge: its request's `edgeName` is "",
// and none of its cuts reads `edge`) and submenus (a child of its parent's
// answer: `surfaceKind` "submenu", `parentPlacement` its parent's adapter,
// `edgeName` "" too, along the parent's side in screen px). It sends
// PlacementEngine.solve one request over the screen's scene and answers a
// host through the result, which holds every rule, so one intersection
// behaves the same whoever draws it: solved at four cuts, so that no member
// reads its own answer (`_frameResult`: the frame, without the box;
// `_roomResult`: the room at its pill point; `_boxResult`: the box's mode,
// without its depth; `result`: the whole request).
// PlacementEngine.drawn says what its ends touch; it owns the side effects
// that follow: the pill stretched to carry it (PillStretch), pill bars it
// joins at an end (a PillStretch each, from its join contact) and the
// strokes it covers (StrokeOpening).
//
// Along the edge, inputs and outputs are in the host's coordinates, whose
// 0 lies `alongStart` px along the screen edge (an edge popout's past
// what's reserved at its start, a bar popout's at its bar window's start).
// Across it, in px from the screen edge.
//
// Given `detached`, `distance` and `detachedDepth`, the room a box keeps at an
// unjoined end (startInset/endInset) is its gaps when detached, else
// SurfaceEnds.endRoom: its fillet's room past the corner into the
// perpendicular edge, and at a wall, where windows start with the fillet
// shrunk to the room there (SurfaceEnds.wallFillet). Without that room
// the fillet's run along the stroke would draw a straight stub beside the
// corner's arc.
QtObject {
  id: root

  required property ShellScreen screen
  // A ScreenEdge (a free menu's is the edge it slides in from)
  property int edge: ScreenEdge.Top
  // Held off the edge (a `detached` OSD, edge menu, dock, launcher or
  // window switcher, or a surface over a fullscreen window): the host's
  // ask; it follows no bar, joins nothing, and keeps the automatic gaps
  // from the frame lines, `distance` (0-0.5) across the free screen from
  // its edge for a box `detachedDepth` deep. Whether it is detached is
  // `attachDetached`
  property bool detached: false
  property real distance: 0
  property real detachedDepth: 0
  // Whether the host slides its detached box in from off the screen (its
  // window's edge on the screen edge): off where it fades in where it sits
  // or keeps the window it opened with (EdgePopout._fromEdge)
  property bool slides: true
  // Over a fullscreen window (a host's hold, with `detached`, which an open
  // EdgePopout takes up at once), which
  // covers the bars and the border: placed as if the screen's edges were
  // bare, its window spanning the screen (ExclusionMode.Ignore), and
  // sliding in from off it
  property bool bare: false
  // The request's `surface` (the lexicon's surface kind): a bar popout, an
  // edge popout (OSDs, edge menus, the attached launcher), a dock, a free menu
  // or a toast set
  property string surfaceKind: "edgePopout"
  readonly property int connectorGap: Appearance.connectorGap

  // What it asks of PlacementEngine.solve over the screen's scene: the bar
  // it follows (a bar popout's own bar, or past the connected bars inside
  // it the innermost of them, which it grows out of as an edge popout
  // would; else the bar on its edge other than a solid one, while it
  // shows), whether it is detached, its box, and what each end meets and
  // does. Along the edge it sends screen px (`_toScreen`). The cuts leave
  // out what reads their answer: the frame's request asks for no box; the
  // room's for the box at its pill point alone (an endless one where the
  // host sets a probe); the box's for its depth; `slides` and the origin's
  // size are the whole request's only. A free menu's fields ride the box's and
  // the whole request, and its room cut is its frame cut
  property var followWindow: undefined
  // A submenu's (`surfaceKind` "submenu"): its parent's adapter, whose answer
  // (`asParent`) its request carries as `parent`
  property var parentPlacement: null
  // A free menu's (`surfaceKind` "freeMenu"), each screen px or null: `opener`
  // `{x, y, width, height, edgeName}` on its screen (the bar widget that opened
  // it), `cursor` `{x, y}` on its screen, `spot` `{x, y}` (its box's top-left
  // asked for), and `freeAnchor`, its config `{at, x, y}` (`x`, `y` 0-1 of the
  // screen); unread for an edge surface
  property var opener: null
  property var cursor: null
  property var spot: null
  property var freeAnchor: null
  readonly property var _freeRequest: root.surfaceKind === "freeMenu" ? {
    "anchor": {
      "kind": root.freeAnchor.at,
      "x": root.freeAnchor.x,
      "y": root.freeAnchor.y
    },
    "opener": root.opener,
    "cursor": root.cursor,
    "spot": root.spot
  } : null
  // A toast set's (`surfaceKind` "toast"): its place among its area's free room
  // (`position`, 0-1 along the edge), its held gap (px, null for Auto) and the
  // spacing between its members
  readonly property var _toastRequest: root.surfaceKind === "toast" ? {
    "anchor": {
      "kind": "start",
      "at": 0,
      "position": root.position,
      "barId": ""
    },
    "gap": root.gap,
    "spacing": root.spacing
  } : null
  readonly property var _frameRequest: Object.assign({
    "id": root.owner,
    "surface": root.surfaceKind,
    "screenName": root.screen?.name ?? "",
    "edgeName": root.surfaceKind === "freeMenu" || root.surfaceKind === "submenu" ? "" : root.edgeName,
    "anchor": {
      "kind": "start",
      "at": 0,
      "barId": root.followWindow?.barConfig.id ?? ""
    },
    "content": null,
    "rest": null,
    "barsKeptRevealed": root.barsKeptRevealed,
    "follow": root.followWindow !== undefined ? "opener" : "edge",
    "detached": root.detached ? {
      "distance": root.distance
    } : null
  }, root.surfaceKind === "submenu" ? {
    "parent": root.parentPlacement?.asParent ?? null
  } : null, root._toastRequest)
  // Where it would rest, which decides its joins: the host's probe, else its
  // box
  readonly property var _rest: {
    const probed = !isNaN(root.probeLength);
    const start = root._toScreen(probed ? root.probeStart : root.aligned);
    return {
      "start": start,
      "end": start + (probed ? root.probeLength : root.contentLength),
      "centre": root._toScreen(root.centre)
    };
  }
  // The request for a box `length` along and `depth` across, starting at
  // `aligned` (host px): the frame's with its content, a free menu's fields
  // or the anchor at its centre (with the glides it was taken in,
  // `anchorGliding`) and `rest`, else the host's probe (`_rest`, read only
  // there); a submenu's, its anchor its start, with no content while it
  // doesn't show; a toast set's, its rows, the frame's anchor and no rest
  function _boxRequestOf(aligned, length, depth, rest) {
    return Object.assign({}, root._frameRequest, {
      "content": root.surfaceKind === "toast" ? {
        "rows": root.contentRows
      } : root.surfaceKind === "submenu" && !root.showing ? null : {
        "length": length,
        "depth": depth
      }
    }, root.surfaceKind === "freeMenu" ? root._freeRequest : root.surfaceKind === "toast" ? null : root.surfaceKind === "submenu" ? {
      "anchor": {
        "kind": "start",
        "at": root._toScreen(aligned),
        "barId": ""
      }
    } : {
      "anchor": {
        "kind": "centre",
        "at": root._toScreen(aligned + length / 2),
        "barId": root.followWindow?.barConfig.id ?? "",
        "gliding": root.anchorGliding
      },
      "rest": rest ?? root._rest
    });
  }
  // How it is held off its edge and whether it slides (a toast set's, the
  // edge it is asked to slide from): the whole request's fields beyond the
  // box's
  readonly property var _heldRequest: Object.assign({
    "detached": root.detached ? {
      "distance": root.distance,
      "depth": root.detachedDepth
    } : null,
    "slides": root.slides
  }, root.surfaceKind === "toast" ? {
    "slideEdge": root.toastSlideEdge
  } : null)
  // The whole request but its depth, which the box's mode (and so the host's
  // `contentDepth`) reads: the inputs alone, without the submenu's stretch
  readonly property var _boxRequest: root._boxRequestOf(root.aligned, root.contentLength, 0)
  // The whole request for a box `length` along and `depth` across at
  // `aligned` (host px) with `rest` (null for the host's own): the box grown by the submenu's `stretch`,
  // along the edge on a side one and across it on a top or bottom one.
  // `vertical` is read only with a stretch: a free menu's edge follows its
  // own answer
  function _wholeRequestOf(aligned, length, depth, rest, stretch) {
    const top = stretch?.top ?? 0;
    const bottom = stretch?.bottom ?? 0;
    const along = stretch !== null && root.vertical;
    const across = stretch !== null && !root.vertical;
    return Object.assign({}, root._boxRequestOf(aligned - (along ? top : 0), length + (along ? top + bottom : 0), depth + (across ? top + bottom : 0), rest), root._heldRequest, root.surfaceKind === "submenu" ? null : {
      "origin": {
        "x": root.origin?.x ?? 0,
        "y": root.origin?.y ?? 0,
        "width": root.origin?.width ?? 0,
        "height": root.origin?.height ?? 0,
        "known": root.origin !== null
      }
    });
  }
  readonly property var request: root._wholeRequestOf(root.aligned, root.contentLength, root.contentDepth, null, root.submenuStretch)
  // Where the box comes to rest, which a rest cut reads in place of the drawn
  // box's (`restBox`, host px along: the box its own probe, its pill picked at
  // the drawn `centre`)
  readonly property var _restBoxRest: {
    if (!root.restBox)
      return null;
    const start = root._toScreen(root.restBox.aligned);
    return {
      "start": start,
      "end": start + root.restBox.length,
      "centre": root._toScreen(root.centre)
    };
  }
  // The box at rest without its depth, as the drawn box is cut for its mode
  readonly property var _restBoxResult: root.restBox ? root._solve(root._boxRequestOf(root.restBox.aligned, root.restBox.length, 0, root._restBoxRest)) : root._boxResult
  // The whole request solved where the box comes to rest (no submenu stretch:
  // a drawn glide), its layer's rect carrying the window it is of (the drawn
  // one's), so the cut is put at the layer's offset from its own modelled
  // window, whatever the drawn window's margins are
  readonly property var _restResult: {
    if (!root.restBox)
      return root.result;
    const request = root._wholeRequestOf(root.restBox.aligned, root.restBox.length, root.restDepth, root._restBoxRest, null);
    return root._solve(Object.assign({}, request, {
      "origin": Object.assign({}, request.origin, {
        "window": root.result.window
      })
    }));
  }
  readonly property var model: Object.assign({}, ScreenEdgeManager.sceneOn(root.screen?.name ?? ""), {
    "fullscreen": root.bare
  })
  function _solve(request, prev = null) {
    return PlacementEngine.solve({
      "request": request,
      "model": root.model,
      "prev": prev,
      "env": Object.assign({
        "screen": root.screen
      }, ScreenEdgeManager.placementEnv),
      "tuning": PlacementEngine.tuning
    });
  }
  // The frame cut alone also asks a bar popout's growth (`barPopoutGrowth`,
  // in screen px): its `maxLength` is drawn at the zoom the room cut decides
  // (BarPopouts._layout), so a room cut asking it would read itself
  readonly property var _frameResult: root._solve(root.barPopoutGrowth ? Object.assign({}, root._frameRequest, {
    "growth": Object.assign({}, root.barPopoutGrowth, {
      "anchorStart": root._toScreen(root.barPopoutGrowth.anchorStart)
    })
  }) : root._frameRequest)
  readonly property var _roomResult: root.surfaceKind === "freeMenu" ? root._frameResult : root._solve(Object.assign({}, root._frameRequest, {
    "anchor": Object.assign({}, root._frameRequest.anchor, {
      "kind": "centre",
      "at": root._toScreen(root.centre),
      "gliding": root.anchorGliding
    })
  }, isNaN(root.probeLength) ? null : {
    "content": {
      "length": Infinity,
      "depth": 0
    },
    "rest": root._rest
  }))
  readonly property var _boxResult: root._solve(root._boxRequest)
  // The box a submenu reads as its parent, without the stretch it asked
  // for: solved only where the host has a submenu
  readonly property var _asParentResult: root.submenu ? root._solve(Object.assign({}, root._boxRequestOf(root.aligned, root.contentLength, root.contentDepth), root._heldRequest)) : root.result
  // What a submenu's request carries of its parent (the box and its ends,
  // what it attaches to, and the side its submenu opens on)
  readonly property var asParent: ({
      "box": root._asParentResult.box,
      "edgeName": root.edgeName,
      "ends": root._asParentResult.ends,
      "attach": root._asParentResult.attach,
      "side": root._asParentResult.side
    })
  // Only `result` is solved with `prev` (it changes the rule stamps alone), so
  // every cut keeps it null
  readonly property var result: root._solve(root.request, root.prev)
  // What `result` held when the claim last opened it, as PlacementEngine.prevFor
  // keeps it: written only by _storePrev, and only when what the sticky pass
  // reads of it (the ends and the bar) differs, so the turn reaches a fixed point
  property var prev: null
  function _storePrev() {
    const next = PlacementEngine.prevFor({
      "outcome": root._claimOutcome,
      "prev": root.prev,
      "result": root.result
    }).prev;
    const keyOf = p => JSON.stringify(p ? {
        "ends": p.ends,
        "barId": p.attach.barId
      } : "");
    if (keyOf(next) !== keyOf(root.prev))
      root.prev = next;
  }
  // A turn later: written inside `result`'s own change (or the claim's,
  // which can turn inside it), `prev` would re-enter the binding it feeds
  onResultChanged: {
    Qt.callLater(root._storePrev); // allowed: apply prev
    root._noteFlip();
  }
  on_ClaimOutcomeChanged: Qt.callLater(root._storePrev) // allowed: apply prev
  readonly property var barWindow: root._frameResult.attach.barId === "" ? null : ScreenEdgeManager.barOn(root.screen, root.edge, root._frameResult.attach.barId)
  // How much further from the screen edge the followed bar's outer edge
  // lies than the host's own bar's (a bar popout grown out of a connected
  // bar inside its own): what attachFromBar, measured from the host's bar,
  // adds
  readonly property real _attachShift: root.followWindow?.barConfig && root.barConfig ? root.barConfig.outer - root.followWindow.barConfig.outer : 0
  readonly property var barConfig: root.barWindow?.barConfig ?? null
  // The bar's BarContainer
  readonly property var container: root.barWindow?.container ?? null

  // Where the host's coordinates start along the screen edge: past what's
  // reserved at its start
  property real alongStart: root._reservedOf(root.startSide)

  // The box, in the host's coordinates (a free menu's `contentLength` and
  // `contentDepth`: its box's width and height): its centre (picks the pill), where
  // its content would start and its length, and where it would like to be
  // at rest, which decides its joins (`probeStart`, `probeLength`: a box
  // that changes size, magnified or capped, never joins or parts an end;
  // NaN, unset: its box), and how deep it is across the edge as its host
  // draws it
  property real centre: 0
  property real aligned: 0
  property real contentLength: 0
  property real contentDepth: 0
  // Where the box comes to rest when its content eases its size, `{aligned,
  // length}` along the edge (host px; null: the whole request's), and how
  // deep it is across the edge there (read only with `restBox`, so the box at
  // rest is cut without it): what `footprint` is solved at
  property var restBox: null
  property real restDepth: 0
  // A toast set's (`surfaceKind` "toast"): its members newest first `[{ id,
  // length, depth }]`, their `spacing` apart detached, `position` the share
  // (0-1) of the area's free room it sits at, `gap` its held gap (px, null for
  // Auto) and `toastSlideEdge` the edge it is asked to slide from
  // (`{edgeName}`, null for the engine's pick)
  property var contentRows: []
  property real spacing: 0
  property real position: 0.5
  property var gap: null
  property var toastSlideEdge: null
  // A bar popout's (`surfaceKind` "barPopout"), host px along, or null: where
  // its anchor is (`anchorStart`, `anchorLength`), the length its box opened
  // at (`openLength`, the host's latch) and the most it may grow to
  // (`maxLength`): what `growth` is decided from
  property var barPopoutGrowth: null
  // The glides of the anchor's bar as the host took the anchor (a widget's
  // popout or menu: PopoutAnchor.screenRect's `gliding`), or null: sent as
  // `anchor.gliding`, so the box is placed where its widget rests
  property var anchorGliding: null
  // What the box reaches past its content for its submenu, `{top, bottom}`
  // px along y, or null: left out of the content inputs, added by `request`
  property var submenuStretch: null
  property real probeStart: NaN
  property real probeLength: NaN
  // The part of the surface (from its start) over the stroke it stands on,
  // left open there (AttachedSurface.coverStart/coverEnd); the whole
  // surface unless set
  property real coverStart: 0
  property real coverEnd: root.place.surfaceLength
  // Where the surface is drawn, which a box gliding along its edge (a bar
  // popout switching in place) lags its place by: its openings follow it
  property real drawnSurfaceStart: root.place.surfaceStart
  // ...and how long, along the edge, which a box easing its length differs
  // from `place`'s by
  property real drawnSurfaceLength: root.place.surfaceLength
  // The host's SubmenuHost, if it has one: where a joined submenu covers the
  // stroke it stands on beside the box ({ start, end }, left open there too
  // while the surface's openings show), and the pill reach it draws; else null
  property var submenu: null
  readonly property var submenuSpan: root.opens ? (root.submenu?.joinSpan ?? null) : null
  // The host's PopoutClaim, if it has one: its key is the surface's own
  // among the popouts, which the docks on its screen are read without
  // (dockFootprints)
  property PopoutClaim claim: null
  // What the claim says of it, for PlacementEngine.prevFor: "open", "yielded",
  // "closing", else "released" (no claim, or not placed)
  readonly property string _claimOutcome: root.claim?.closing ? "closing" : root.claim?.granted ? "open" : root.claim?.yielded ? "yielded" : "released"
  // The bar its claim holds revealed (BarWindow keeps itself shown while it is
  // held), so every cut meets that bar as shown
  readonly property var barsKeptRevealed: root.followWindow && root.claim?.held ? [root.followWindow.barConfig.id] : []

  // Its id in the request: unique per surface, and its own among the zones
  // the request reads past (a dock's is its zone's, so its own band is left
  // out)
  required property string owner
  // Whether it shows (not while the content loads or unloads, the box a
  // placeholder)
  property bool showing: false
  // Whether the surface is to show (open, not closing), and whether the
  // pills have grown out to carry it, its own and any pill bar's it joins
  // at an end: the surface slides out once they have (PillStretch.ready)
  property bool open: false
  // How far out the surface is drawn (0..1): what `drawn`'s motion reads (a
  // submenu's, from its slide)
  property real progress: root.opens ? 1 : 0
  // Its pill's ends glide to a new stretch once out (PillStretch.glides):
  // off for a surface whose box eases its own size or follows its widget's
  // glide, which the pill then follows as published, its box as drawn
  // (`drawnSurfaceStart`, `drawnSurfaceLength`)
  property bool stretchGlides: true
  readonly property bool stretchReady: root._stretch.ready && root._startPill.ready && root._endPill.ready
  // Its pill still carries its stretch, grown out or drawing back after
  // the surface has gone (PillStretch.progress); a host kept for it stays
  // until then
  readonly property bool stretchDrawn: root._stretch.progress > 0

  readonly property bool vertical: root.edge === ScreenEdge.Left || root.edge === ScreenEdge.Right
  readonly property string edgeName: ScreenEdge.name(root.edge)
  readonly property int startSide: root.vertical ? ScreenEdge.Top : ScreenEdge.Left
  readonly property int endSide: root.vertical ? ScreenEdge.Bottom : ScreenEdge.Right
  readonly property real _span: (root.vertical ? root.screen?.height : root.screen?.width) ?? 0
  readonly property real _spanAcross: (root.vertical ? root.screen?.width : root.screen?.height) ?? 0
  // The bar it grows out of, whatever it is (an enriched bar entry): the
  // followed bar, else the innermost in place on the edge, or null
  readonly property var ownBar: root.barConfig ?? ScreenEdgeManager.edgeOn(root.screen, root.edge).inner

  // Where the followed bar's window lies along the screen edge
  readonly property real barStart: root.barWindow ? (root.vertical ? root.barWindow.screenPlaced.y : root.barWindow.screenPlaced.x) : 0
  // Host coordinates to the bar window's and the screen's, and back
  readonly property real _toBar: root.alongStart - root.barStart
  function _toScreen(x) {
    return x + root.alongStart;
  }
  function _fromScreen(x) {
    return x - root.alongStart;
  }

  // Where windows start past the perpendicular edge on `side` (what's
  // reserved there, integrated menus included), in screen px; 0 over a
  // fullscreen window
  function _reservedOf(side) {
    const edge = root.model.edges[ScreenEdge.name(side)];
    return root.bare ? 0 : edge.reserved + edge.menuZone;
  }

  // -- Its frame (_frameResult.frame): ends and room --
  // What each end meets, and what that makes it
  readonly property var startEnd: root._frameResult.frame?.startEnd ?? null
  readonly property var endEnd: root._frameResult.frame?.endEnd ?? null
  // How far the window reaches onto the perpendicular strokes past each
  // end, where a joined end sits (as a bar's inside the border does)
  readonly property real startStrokeInset: root.startEnd?.strokeInset ?? 0
  readonly property real endStrokeInset: root.endEnd?.strokeInset ?? 0
  // The radius each end curves with: a wall's shrunk to the room there, a
  // joined pill bar's decided at the box's far wall (result.ends)
  readonly property real startFillet: root.result.ends.start.fillet
  readonly property real endFillet: root.result.ends.end.fillet
  // In the host's coordinates: where windows start past the perpendicular
  // edges (what an edge popout's window spans), and where an unjoined box may
  // reach
  readonly property real innerStart: root._fromScreen(root._reservedOf(root.startSide))
  readonly property real innerEnd: root._fromScreen(root._span - root._reservedOf(root.endSide))
  // Where windows start past its own edge, across from the screen edge
  readonly property real innerNear: root._reservedOf(root.edge)
  // Where windows start past the opposite edge, across from the screen edge
  readonly property real innerFar: root._spanAcross - root._reservedOf(ScreenEdge.opposite(root.edge))
  readonly property real lo: root._fromScreen(root._frameResult.frame?.startLimit ?? 0)
  readonly property real hi: root._fromScreen(root._frameResult.frame?.endLimit ?? 0)
  // The perpendicular strokes' outer edges (a floating bar's island
  // reach): what a stroke the box grows from reaches to without it
  readonly property real strokeFrom: root._fromScreen(root._frameResult.frame?.strokeFrom ?? 0)
  readonly property real strokeTo: root._fromScreen(root._frameResult.frame?.strokeTo ?? 0)
  // ...and as distances in from the inner sides
  readonly property real startInset: root.lo - root.innerStart
  readonly property real endInset: root.innerEnd - root.hi
  // The longest content box that fits along the edge at its rest joins: from
  // stroke to stroke where both ends join, else keeping its inset from each
  // end that doesn't, and on a floating bar's island no further than islands
  // reach (_roomResult: an endless content at its anchor; 0 where the host
  // sets no probe)
  readonly property real maxBoxLength: {
    const box = root._roomResult.box;
    return box ? box.end - box.start - box.grow : 0;
  }
  // EdgeAttach.place's answer in the host's coordinates (a box without its
  // fields, a free menu's, joins, runs flush and covers nothing; a closed
  // submenu's, with no box, all zeros)
  readonly property var place: {
    const l = root.result.box;
    if (!l)
      return {
        "startJoined": false,
        "endJoined": false,
        "startFlush": false,
        "endFlush": false,
        "surfaceLength": 0,
        "start": 0,
        "end": 0,
        "contentStart": 0,
        "contentOffset": 0,
        "surfaceStart": 0,
        "grow": 0,
        "pill": null,
        "stretch": null
      };
    const shift = r => r ? Object.assign({}, r, {
        "start": root._fromScreen(r.start)
      }) : r;
    return Object.assign({
      "startJoined": false,
      "endJoined": false,
      "startFlush": false,
      "endFlush": false,
      "surfaceLength": 0
    }, l, {
      "start": root._fromScreen(l.start),
      "end": root._fromScreen(l.end),
      "contentStart": root._fromScreen(l.contentStart),
      "surfaceStart": root._fromScreen(l.surfaceStart),
      "pill": shift(l.pill),
      "stretch": l.stretch ? Object.assign({}, l.stretch, {
        "start": root._fromScreen(l.stretch.start),
        "end": root._fromScreen(l.stretch.end),
        "startNeeded": root._fromScreen(l.stretch.startNeeded),
        "endNeeded": root._fromScreen(l.stretch.endNeeded)
      }) : null
    });
  }
  // Standing on a pill's or island's far stroke
  readonly property bool onPill: root.result.box?.onPill ?? false
  // The decided detachment (the input `detached` is the host's ask): held,
  // or on a bar with nothing to grow out of (a transparent one, a floating
  // one showing no islands). It is the same in every cut
  readonly property bool attachDetached: root._frameResult.attach.detached
  // Its edge's bars are all away (`detached`, for a dock, adds it to its own)
  readonly property bool attachEdgeAway: root._frameResult.attach.edgeAway
  // Runs straight off its attach edge: a bare screen edge, or without the
  // border, the outer edge a merged box grows from
  readonly property bool straight: root.result.box?.straight ?? false
  // Extra box depth at the attach edge that a merged box's content keeps
  // clear of where the pills would be by (_boxResult: read by the host's
  // `contentDepth`, so not from a request that asks for it)
  readonly property real attachClearance: root._boxResult.box?.attachClearance ?? 0
  // How deep the plain fill it joins runs from the screen edge to its
  // attach edge (the border's margin, a floating or pill bar's empty
  // depth), which a host takes off its padding there
  readonly property real attachFill: root._boxResult.box?.attachFill ?? 0
  // ...as the box at rest cuts them (`_restBoxResult`)
  readonly property real restAttachClearance: root._restBoxResult.box?.attachClearance ?? 0
  readonly property real restAttachFill: root._restBoxResult.box?.attachFill ?? 0
  // Where its attach edge goes, across from the screen edge (held, a
  // connector gap short of its box), and from its own bar's outer edge
  // (the host's: a bar popout's, past the bars it grows through)
  readonly property real attachAt: root.result.box?.attachAt ?? 0
  // Where it goes by default: on the stroke of what reserves the edge (the
  // border, a bar, integrated menus; not docks), none on a bare edge
  readonly property real attachBase: root.result.box?.attachBase ?? 0
  readonly property real attachFromBar: (root.result.box?.attachFromBar ?? 0) + root._attachShift
  readonly property real barOuter: root.result.box?.barOuter ?? 0
  // A detached box slides in from off the screen, over the bars and border
  // (SurfaceContext; the box's cut: `slides`, which its host latches from
  // it, is the whole request's)
  readonly property bool slidesFromEdge: root._boxResult.box?.slidesFromEdge ?? false
  // How far back from its attach edge its window edge lies: the screen
  // edge, 0 where it doesn't slide (`slides`)
  readonly property real slideDistance: root.result.slideDistance ?? 0
  // What the answer says of the box: the room it may fill whatever its
  // content, the box and its layer window on the screen, what it covers,
  // the edge it slides in from, and, detached, the rect from the screen
  // edge to it
  readonly property var room: root._roomResult.room
  readonly property var box: root.result.box
  readonly property var window: root.result.window
  readonly property var footprint: root._restResult.footprint
  readonly property var slideEdge: root.result.slideEdge
  // A toast set's: each member's slot and footprint; and which way the set
  // (or a bar popout, from `barPopoutGrowth`) grows (`growth`, the frame
  // cut's, `pinned` in host px: no answer of the box a host moves by it)
  readonly property var slots: root.result.slots
  readonly property var footprints: root.result.footprints
  readonly property var growth: root._frameResult.growth ? Object.assign({}, root._frameResult.growth, {
    "pinned": root._fromScreen(root._frameResult.growth.pinned)
  }) : null
  // A submenu's: the side it opens on, how it meets its parent's bar side and
  // what it asks of its parent's box (SubmenuPlace)
  readonly property var side: root.result.side
  readonly property var join: root.result.join
  readonly property var parentStretch: root.result.parentStretch
  readonly property var reach: root.result.reach
  // The open docks' footprints on its screen, not its own, one array each
  readonly property var dockFootprints: PopoutGeometry.dockFootprintsOf(PopoutManager.entries, root.screen?.name ?? "", root.claim?.key ?? "")
  // A detached box's split as it slides in (PlacementEngine.overBarsOf), on
  // the screen: the part over the bars and border it fills itself, the part
  // past them the backing window fills; null attached, over a fullscreen
  // window or on a bare edge. Where a shown dock lies across its slide path
  // the line is that dock's inner side
  readonly property var overBars: root.result.frame === null ? null : PlacementEngine.overBarsOf({
    "result": root.result,
    "docks": root.dockFootprints
  })
  // On a pill's far stroke the surface covers that stroke's inner fringe
  readonly property int backfill: root.result.box?.backfill ?? 0
  // Its pill stretch
  readonly property var stretch: root.place.stretch

  // -- Its shadow (SurfaceContext.shadow) --
  // What it grows out of: its bar (pills, islands, a merged box's outer
  // edge, a solid bar's own stroke with the border off), the border, or a
  // bare edge. AttachedSurface's shadowLook.
  readonly property var shadow: root.result.box?.shadow ?? null
  // (BarStyle's while the bar is gone: bars changing, the decision may
  // lag a moment, and with no shadow decided)
  readonly property var shadowLook: root.shadow?.look === "bar" && root.ownBar ? root.ownBar : BarStyle.look

  // -- Its fill (BlurManager) --
  // Whether its window is on the Overlay layer, and where its window is on
  // screen `{ x, y, width, height }` (LayerOrigin.layerRect; a bar popout's
  // window origin, a point; null until known): the blur window draws its fill and casts its
  // shadow where it backs that layer on its screen; else it fills itself,
  // solid while blur is paused for a fullscreen window there
  required property bool inOverlayLayer
  property var origin: null
  readonly property bool backed: BlurManager.backsOn(root.screen, root.inOverlayLayer) && root.origin !== null
  readonly property bool opaque: BlurManager.opaqueOn(root.screen)

  // -- The strokes it covers --
  // The surface (its AttachedSurface, positioned in the window at
  // `origin`) and whether its openings show: out, and granted
  property var attachedSurface: null
  property bool opens: false
  // A tiled menu draws no box (AttachedSurface.hollow): it opens none of the
  // strokes it covers, which run on under its tiles; its stretches and
  // walls stay
  readonly property bool _hollow: root.attachedSurface?.hollow ?? false
  function _edgeSpan(start, end) {
    return {
      "screen": root.screen?.name ?? "",
      "edge": root.edgeName,
      "start": root._toScreen(start),
      "end": root._toScreen(end)
    };
  }
  readonly property real _coverStart: root.drawnSurfaceStart + root.coverStart
  readonly property real _coverEnd: root.drawnSurfaceStart + root.coverEnd
  // ...with the fillets curving into it at each end
  readonly property var _coverSpan: root.opens && root.attachedSurface && root._coverEnd > root._coverStart ? Object.assign(root._edgeSpan(root._coverStart, root._coverEnd), {
    "startFillet": root.attachedSurface.coverStartFillet,
    "endFillet": root.attachedSurface.coverEndFillet
  }) : null
  // Where the surface is drawn, on screen, with how far each joined end
  // covers the perpendicular stroke and the fillet it curves in with
  // (AttachedSurface), or null until it and its window's origin are known
  readonly property var _drawnSurface: {
    const s = root.attachedSurface;
    if (!s || !root.origin)
      return null;
    return {
      "acrossAt": root.vertical ? root.origin.x + s.x : root.origin.y + s.y,
      "depth": root.vertical ? s.width : s.height,
      "cover": {
        "start": s.joinShown,
        "end": s.joinShownEnd
      },
      "fillet": {
        "start": s.joinFillet,
        "end": s.joinFilletEnd
      }
    };
  }
  // What it touches while its openings show (PlacementEngine.drawn)
  readonly property var drawn: root._drawnOf(root.result, {}, root._drawnSurface)
  function _drawnOf(result, gliding, surface) {
    return PlacementEngine.drawn({
      "result": result,
      "motion": {
        "progress": root.progress,
        "parent": root.parentPlacement ? {
          "progress": root.parentPlacement.progress
        } : null,
        "gliding": gliding
      },
      "state": {
        "edgeName": root.edgeName,
        "screenDepth": root._spanAcross,
        "surface": surface
      }
    });
  }
  // How far each part of the box is drawn off where it is placed, by its
  // widget's glide (`drawn`'s anchorShift, host px along): read from a `drawn`
  // cut with no drawn surface (`drawn` itself reads the surface this moves, so
  // it never reads the glides) and the glides of the bar its anchor stands
  // on, which are the only glides any cut is given
  function _anchorDrawnOf(result) {
    return root._drawnOf(result, root.followWindow?.container?.gliding ?? {}, null);
  }
  readonly property var _anchorDrawn: root._anchorDrawnOf(root.result)
  readonly property var anchorShift: root._anchorDrawn.anchorShift
  // How far each part of the box rests from where it was when the host took
  // its anchor (`attach.glide.boxRestShift`), every part 0 without a glide
  function _boxRestShiftOf(result) {
    return result.attach.glide?.boxRestShift ?? {
      "value": 0,
      "start": 0,
      "end": 0
    };
  }
  readonly property var boxRestShift: root._boxRestShiftOf(root.result)
  // Where `result` draws its box this frame, `{ start, end, contentStart,
  // takenShift }` host px along (null without a box): its box moved by its
  // anchorShift, and `takenShift` `{ value, start, end }` how far each part is
  // drawn off where it was when the anchor was taken. Worked out from `result`
  // and the bar's glides as called, so a handler reads this turn's
  function drawnBoxOf(result) {
    if (!result.box)
      return null;
    const shift = root._anchorDrawnOf(result).anchorShift;
    const rest = root._boxRestShiftOf(result);
    return {
      "start": root._fromScreen(result.box.start) + shift.start,
      "end": root._fromScreen(result.box.end) + shift.end,
      "contentStart": root._fromScreen(result.box.contentStart) + shift.value,
      "takenShift": {
        "value": rest.value + shift.value,
        "start": rest.start + shift.start,
        "end": rest.end + shift.end
      }
    };
  }
  // A part of its box started or stopped keeping its place while open (what
  // `boxRestShift.rules` says changed between two results): where each result
  // draws it (`drawnBoxOf`), and whether the anchor's rest moved that turn (its
  // widget's own move; a scene change or a content resize keep it)
  signal boxFlipped(var from, var to, bool restMoved)
  property var _lastResult: null
  function _noteFlip() {
    const before = root._lastResult;
    root._lastResult = root.result;
    if (!before?.box || !root.result.box || !before.attach.glide || !root.result.attach.glide)
      return;
    const rules = result => root._boxRestShiftOf(result).rules;
    if (!["value", "start", "end"].some(part => rules(before)[part] !== rules(root.result)[part]))
      return;
    root.boxFlipped(root.drawnBoxOf(before), root.drawnBoxOf(root.result), before.attach.glide.restShift !== root.result.attach.glide.restShift);
  }
  // At a joined end, the perpendicular edge's stroke its end covers (the
  // join contact on that edge), its fillet included
  function _joinContact(atStart) {
    const edgeName = ScreenEdge.name(atStart ? root.startSide : root.endSide);
    return root.drawn.contacts.find(c => c.outcome === "join" && c.edgeName === edgeName) ?? null;
  }
  function _contactSpan(atStart) {
    const contact = root._joinContact(atStart);
    return contact ? Object.assign({
      "screen": root.screen?.name ?? "",
      "edge": contact.edgeName
    }, contact) : null;
  }
  property StrokeOpening _ownOpening: StrokeOpening {
    screen: root.screen
    barId: root.barConfig?.id ?? ""
    sink: root.result.box?.ownSink ?? null
    span: root._hollow ? null : root._coverSpan
  }
  property StrokeOpening _submenuOpening: StrokeOpening {
    screen: root.screen
    barId: root.barConfig?.id ?? ""
    sink: root.result.box?.ownSink ?? null
    span: root.submenuSpan ? root._edgeSpan(root.submenuSpan.start, root.submenuSpan.end) : null
  }
  property StrokeOpening _startOpening: StrokeOpening {
    screen: root.screen
    sink: root.startEnd?.sink ?? null
    span: !root._hollow && root.attachedSurface?.startJoined ? root._contactSpan(true) : null
  }
  property StrokeOpening _endOpening: StrokeOpening {
    screen: root.screen
    sink: root.endEnd?.sink ?? null
    span: !root._hollow && root.attachedSurface?.endJoined ? root._contactSpan(false) : null
  }

  // Whether an end joins a pill bar: the box reaches it and the end's
  // outcome joins its pills (`result.ends`)
  function _joinsPillBar(atStart) {
    const side = atStart ? "start" : "end";
    const end = root.result.ends[side];
    return (root.result.box?.[side + "Joined"] ?? false) && end.outcome === "join" && end.face === "pills";
  }
  // Joined ends run straight off a bare screen edge, or into a pill bar's
  // stub where its pill doesn't already run on past the wall (the end's
  // fillet is 0)
  readonly property bool startStraightJoin: root.result.frame ? (root.startEnd?.straight ?? false) || (root._joinsPillBar(true) && root.startFillet === 0) : false
  readonly property bool endStraightJoin: root.result.frame ? (root.endEnd?.straight ?? false) || (root._joinsPillBar(false) && root.endFillet === 0) : false
  // What the pill bar an end joins is published, in that bar's px: its pill
  // runs out to the join contact's `coverTo` as drawn (a stub grown where it
  // has none) and its far stroke is left open under the end. Filleted, the
  // pill is carried a corner past the fillet's tip; else it squares half a
  // stroke past the wall, the opening beginning where the surface does
  // (`drawnStart`: across that bar, screen px). Null where the end joins no
  // pill bar; `endReach` and `opening` null while there is no contact.
  function _pillEndOf(atStart, drawnStart) {
    if (!root._joinsPillBar(atStart))
      return null;
    const end = root.result.ends[atStart ? "start" : "end"];
    const container = ScreenEdgeManager.barOn(root.screen, atStart ? root.startSide : root.endSide, end.sinkId)?.container ?? null;
    const contact = root._joinContact(atStart);
    const origin = container?.blurOrigin;
    if (!contact || !origin || !root.showing)
      return {
        "container": container,
        "endReach": null,
        "opening": null
      };
    const radius = Appearance.borderRadius;
    const half = Appearance.borderWidth / 2;
    // Along that bar, this surface's edge is its start (left, top) or its end
    const atBarStart = root.edge === ScreenEdge.Left || root.edge === ScreenEdge.Top;
    const sign = atBarStart ? 1 : -1;
    const along = root.vertical ? origin.x : origin.y;
    const tip = contact.coverTo - along;
    const filleted = end.fillet > 0;
    let opening = null;
    if (!root._hollow) {
      if (filleted) {
        opening = ChromeEngine.opening({
          "start": atBarStart ? 0 : tip,
          "end": atBarStart ? tip : container.length,
          "startFillet": contact.startFillet,
          "endFillet": contact.endFillet
        });
      } else {
        opening = ChromeEngine.opening({
          "start": atBarStart ? 0 : tip + half,
          "end": atBarStart ? tip - half : container.length
        });
        if (opening !== null && drawnStart !== null)
          opening = Object.assign(opening, {
            "coverStart": drawnStart - (root.vertical ? origin.y : origin.x)
          });
      }
    }
    return {
      "container": container,
      "endReach": filleted ? {
        "atStart": atBarStart,
        "to": tip + sign * radius
      } : {
        "atStart": atBarStart,
        "to": tip + sign * half,
        "square": true
      },
      "opening": opening
    };
  }
  readonly property var _startPillEnd: root._pillEndOf(true, root.attachedSurface && root.origin ? (root.vertical ? root.origin.y + root.attachedSurface.y : root.origin.x + root.attachedSurface.x) : null)
  readonly property var _endPillEnd: root._pillEndOf(false, root.attachedSurface && root.origin ? (root.vertical ? root.origin.y + root.attachedSurface.y + root.attachedSurface.height : root.origin.x + root.attachedSurface.x + root.attachedSurface.width) : null)
  property PillStretch _startPill: PillStretch {
    open: root.open
    container: root._startPillEnd?.container ?? null
    endReach: root._startPillEnd?.endReach ?? null
    opening: root._startPillEnd?.opening ?? null
  }
  property PillStretch _endPill: PillStretch {
    open: root.open
    container: root._endPillEnd?.container ?? null
    endReach: root._endPillEnd?.endReach ?? null
    opening: root._endPillEnd?.opening ?? null
  }

  // The pill (or island) stretched to carry the box's fillets while it
  // shows, and its far stroke left open under the box (or, on a
  // solid bar's own stroke, StrokeOpening above), in the bar's coordinates.
  // Openings go out on whole pixels (ChromeEngine.opening)
  function _toBarSpan(start, end) {
    return {
      "start": start + root._toBar,
      "end": end + root._toBar
    };
  }
  // The pill the box stands on at rest, on screen (`place.pill`, which
  // carries the rest pill's id), or null
  readonly property var _restPill: root.place.pill ? {
    "id": root.place.pill.id,
    "start": root._toScreen(root.place.pill.start),
    "end": root._toScreen(root.place.pill.start) + root.place.pill.length
  } : null
  // A stretch (host coordinates, with EdgeAttach.place's flags) in px from
  // that pill's start, as the bar reads it (pill space), its ends the box's
  // own (`startNeeded`, `endNeeded`: the bar draws the pill's own ends
  // itself). The stretch and its
  // rest pill both follow `place`, and a binding may read one before the other
  // has followed, so it waits for the pill (null)
  function _toPillStretch(stretch) {
    if (!root._restPill)
      return null;
    return {
      "barId": root.barConfig.id,
      "pillId": root._restPill.id,
      "start": root._toScreen(stretch.startNeeded) - root._restPill.start,
      "end": root._toScreen(stretch.endNeeded) - root._restPill.start,
      "startSquare": stretch.startSquare,
      "endSquare": stretch.endSquare,
      "startJoined": stretch.startJoined,
      "endJoined": stretch.endJoined
    };
  }
  property PillStretch _stretch: PillStretch {
    container: root.container
    glides: root.stretchGlides
    open: root.open
    restPill: root._restPill
    restStretch: root.showing && root.stretch ? root._toPillStretch(root.stretch) : null
    startShift: root.drawnSurfaceStart - root.place.surfaceStart
    endShift: root.drawnSurfaceStart + root.drawnSurfaceLength - (root.place.surfaceStart + root.place.surfaceLength)
    opening: {
      if (root._hollow || !root.showing || !root.onPill)
        return null;
      const s = root._toBarSpan(root._coverStart, root._coverEnd);
      return ChromeEngine.opening({
        "start": s.start,
        "end": s.end
      });
    }
  }
  property PillStretch _submenuStretch: PillStretch {
    container: root.container
    tracks: true
    restPill: root._restPill
    restStretch: root.showing ? (root.submenu?.submenuReach ?? null) : null
    // Its reach leaves from the side its submenu opens toward
    startShift: root.submenu?.openToLeft ? root._stretch.startShift : root._stretch.endShift
    endShift: root.submenu?.openToLeft ? root._stretch.startShift : root._stretch.endShift
    opening: {
      if (!root.showing || !root.onPill || !root.submenuSpan)
        return null;
      const s = root._toBarSpan(root.submenuSpan.start, root.submenuSpan.end);
      return ChromeEngine.opening({
        "start": s.start,
        "end": s.end
      });
    }
  }
}
