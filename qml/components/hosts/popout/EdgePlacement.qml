pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

import qs.config
import qs.services.compositor
import qs.services.ui
import qs.components.methods
import qs.components.methods.placement
import qs.components.methods.chrome
import qs.components.hosts.chrome

// Where a surface growing out of a screen edge goes along it, and
// everything that follows from what it meets there, for every host alike:
// bar popouts, edge popouts (OSDs, floating edge menus, the attached
// launcher) and docks. It asks PlacementEngine.solve what its ends meet and
// do and PlacementEngine.drawn what they touch, and gathers what's on the
// screen for SurfaceContext (frame: its room; layout: its box), which hold
// every rule, so one intersection behaves the same whoever draws it; and it
// owns the side effects that follow: the pill stretched to carry it
// (PillStretch), pill bars it joins at an end (PillBarJoin) and the strokes
// it covers (StrokeOpening).
//
// Along the edge, inputs and outputs are in the host's coordinates, whose
// 0 lies `alongStart` px along the screen edge (an edge popout's past
// what's reserved at its start, a bar popout's at its bar window's start).
// Across it, in px from the screen edge.
//
// Given `held`, `distance` and `heldDepth`, the room a box keeps at an
// unjoined end (startInset/endInset) is its gaps when held, else
// SurfaceContext.endRoom: its fillet's room past the corner into the
// perpendicular edge, and at a wall, where windows start with the fillet
// shrunk to the room there (SurfaceContext.wallFillet). Without that room
// the fillet's run along the stroke would draw a straight stub beside the
// corner's arc.
QtObject {
  id: root

  required property ShellScreen screen
  // A ScreenEdge
  property int edge: ScreenEdge.Top
  // Held off the edge (a `detached` OSD, edge menu, dock, launcher or
  // window switcher, or a surface over a fullscreen window): it follows no
  // bar, joins nothing, and keeps `gaps` from the frame lines: the
  // automatic ones, `distance` (0-0.5) across the free screen from its edge
  // for a box `heldDepth` deep (ScreenEdgeManager.detachedGaps)
  property bool held: false
  property real distance: 0
  property real heldDepth: 0
  // Over a fullscreen window (a host's hold, with `held`, which an open
  // EdgePopout takes up at once), which
  // covers the bars and the border: placed as if the screen's edges were
  // bare, its window spanning the screen (ExclusionMode.Ignore), and
  // sliding in from off it
  property bool bare: false
  // The request's `surface` (the lexicon's surface kind): a bar popout, an
  // edge popout (OSDs, edge menus, the attached launcher) or a dock
  property string surfaceKind: "edgePopout"
  // Whether it is a box of its own held off the edge: the host's `held`
  // (EdgePopout's includes over a fullscreen window) or an edge away
  // (result.attach.edgeAway)
  readonly property bool holds: root.held || root.result.attach.edgeAway
  readonly property var gaps: root.holds ? ScreenEdgeManager.detachedGaps(root.screen, root.edge, root.distance, root.heldDepth, root.bare) : null
  readonly property int connectorGap: Appearance.connectorGap

  // What it asks of PlacementEngine.solve over the screen's scene: the bar
  // it follows (a bar popout's own bar, or past the connected bars inside
  // it the innermost of them, which it grows out of as an edge popout
  // would; else the bar on its edge other than a solid one, while it
  // shows), whether it is detached, and what each end meets and does. Its
  // box stays `layout`'s: it asks for none (no `content`, `anchor.at` 0), as
  // its size and start depend on what `result` gives
  property var followWindow: undefined
  readonly property var request: ({
      "id": root.owner,
      "surface": root.surfaceKind,
      "screenName": root.screen?.name ?? "",
      "edgeName": root.edgeName,
      "anchor": {
        "kind": "start",
        "at": 0,
        "barId": root.followWindow?.barConfig.id ?? ""
      },
      "content": null,
      "follow": root.followWindow !== undefined ? "opener" : "edge",
      "detached": root.held ? {
        "distance": 0
      } : null
    })
  readonly property var model: Object.assign({}, ScreenEdgeManager.sceneOn(root.screen?.name ?? ""), {
    "fullscreen": root.bare
  })
  readonly property var result: PlacementEngine.solve({
    "request": root.request,
    "model": root.model,
    "prev": null,
    "env": Object.assign({
      "screen": root.screen
    }, ScreenEdgeManager.placementEnv),
    "tuning": PlacementEngine.tuning
  })
  readonly property var barWindow: root.result.attach.barId === "" ? null : ScreenEdgeManager.barOn(root.screen, root.edge, root.result.attach.barId)
  // How much further from the screen edge the followed bar's outer edge
  // lies than the host's own bar's (a bar popout grown out of a connected
  // bar inside its own): what attachFromBar, measured from the host's bar,
  // adds
  readonly property real _attachShift: root.followWindow?.barConfig && root.barConfig ? root.barConfig.outer - root.followWindow.barConfig.outer : 0
  readonly property var barConfig: root.barWindow?.barConfig ?? null
  // The bar's BarContainer
  readonly property var container: root.barWindow?.container ?? null
  readonly property bool island: root.barConfig?.island ?? false

  // Where the host's coordinates start along the screen edge
  property real alongStart: root.bare ? 0 : ScreenEdgeManager.reservedWithMenusOn(root.screen, root.startSide)

  // The box, in the host's coordinates: its centre (picks the pill), where
  // its content would start and its length, and where it would like to be
  // at rest, which decides its joins (`probeStart`, `probeLength`: a box
  // that changes size, magnified or capped, never joins or parts an end)
  property real centre: 0
  property real aligned: 0
  property real contentLength: 0
  property real probeStart: 0
  property real probeLength: 0
  // The part of the surface (from its start) over the stroke it stands on,
  // left open there (AttachedSurface.coverStart/coverEnd); the whole
  // surface unless set
  property real coverStart: 0
  property real coverEnd: root.place.surfaceLength
  // Where the surface is drawn, which a box gliding along its edge (a bar
  // popout switching in place) lags its place by: its openings follow it
  property real drawnSurfaceStart: root.place.surfaceStart
  // The host's SubmenuHost, if it has one: where a joined submenu's outer
  // wall rests (how it meets the stroke there is submenuJoin), and where
  // it covers the stroke it stands on beside the box ({ start, end }, left
  // open there too while the surface's openings show); else null
  property var submenu: null
  readonly property var submenuWall: root.submenu?.wall ?? null
  readonly property var submenuSpan: root.opens ? (root.submenu?.joinSpan ?? null) : null
  // The host's PopoutClaim, if it has one: its resting footprint is the box
  // whose slide path the split reads (overBars)
  property PopoutClaim claim: null

  // Its pill stretch: a key unique per surface on a bar, and whether it
  // shows (not while the content loads or unloads, the box a placeholder)
  required property string owner
  property bool showing: false
  // Whether the surface is to show (open, not closing), and whether the
  // pills have grown out to carry it, its own and any pill bar's it joins
  // at an end: the surface slides out once they have (PillStretch.ready)
  property bool open: false
  // Its pill's ends glide to a new stretch once out (PillStretch.glides):
  // off for a surface whose box eases its own size, which the pill then
  // follows as published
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
  readonly property bool bareEdge: root.bare || ScreenEdgeManager.screenEdgeOpen(root.screen, root.edge)
  // The bar it grows out of, whatever it is (an enriched bar entry): the
  // followed bar, else the innermost in place on the edge, or null
  readonly property var ownBar: root.barConfig ?? ScreenEdgeManager.edgeOn(root.screen, root.edge).inner

  // Where the followed bar's window lies along the screen edge
  readonly property real barStart: root.barWindow ? (root.vertical ? root.barWindow.screenPlaced.y : root.barWindow.screenPlaced.x) : 0
  readonly property real _barLength: root.container?.length ?? root._span
  // Host coordinates to the bar window's and the screen's, and back
  readonly property real _toBar: root.alongStart - root.barStart
  function _toScreen(x) {
    return x + root.alongStart;
  }
  function _fromScreen(x) {
    return x - root.alongStart;
  }

  // -- Its frame (SurfaceContext.sides): ends and room --
  function _side(location, held) {
    const frame = root.bare ? 0 : ScreenEdgeManager.frameLineOn(root.screen, location);
    const reserved = root.bare ? 0 : ScreenEdgeManager.reservedWithMenusOn(root.screen, location);
    return {
      "frame": frame,
      "reserved": reserved,
      "gapsOut": CompositorManager.gapsOut[ScreenEdge.name(location)] ?? 0,
      "barHeld": held
    };
  }
  readonly property var _params: ({
      "edge": root.edge,
      "span": root._span,
      "border": Appearance.screenBorder,
      "bareEdge": root.bareEdge,
      "gap": root.connectorGap,
      "stroke": Appearance.borderWidth,
      "radius": Appearance.borderRadius,
      "held": root.holds,
      "gaps": root.gaps,
      "bare": root.bare,
      "bar": root.barConfig,
      "barStart": root.barStart,
      "barLength": root._barLength,
      "islandStart": root.barStart + (root.container?.islandStart ?? 0),
      "islandEnd": root.barStart + (root.container?.islandEnd ?? root._barLength),
      "start": root._side(root.startSide, root.barConfig?.ends?.start?.held ?? false),
      "end": root._side(root.endSide, root.barConfig?.ends?.end?.held ?? false)
    })
  readonly property var frame: SurfaceContext.sides(Object.assign({}, root._params, {
    "ends": root.result.ends,
    "detached": root.result.attach.detached
  }))
  // What each end meets, and what that makes it (result.ends, as
  // SurfaceContext.sides gives them)
  readonly property var startEnd: root.frame.startEnd
  readonly property var endEnd: root.frame.endEnd
  // How far the window reaches onto the perpendicular strokes past each
  // end, where a joined end sits (as a bar's inside the border does)
  readonly property real startStrokeInset: root.startEnd.strokeInset
  readonly property real endStrokeInset: root.endEnd.strokeInset
  // The radius each unjoined end curves with, a wall's shrunk to the room
  // there (result.ends)
  readonly property real startFillet: root.startEnd.fillet
  readonly property real endFillet: root.endEnd.fillet
  // In the host's coordinates: where windows start past the perpendicular
  // edges (what an edge popout's window spans), where an unjoined box may
  // reach, where joined ends sit, and where a floating bar's islands may
  // reach
  readonly property real innerStart: root._fromScreen(root._params.start.reserved)
  readonly property real innerEnd: root._fromScreen(root._span - root._params.end.reserved)
  readonly property real lo: root._fromScreen(root.frame.startLimit)
  readonly property real hi: root._fromScreen(root.frame.endLimit)
  readonly property real joinStart: root._fromScreen(root.frame.joinStart)
  readonly property real joinEnd: root._fromScreen(root.frame.joinEnd)
  // The perpendicular strokes' outer edges (a floating bar's island
  // reach): what a stroke the box grows from reaches to without it
  readonly property real strokeFrom: root._fromScreen(root.frame.strokeFrom)
  readonly property real strokeTo: root._fromScreen(root.frame.strokeTo)
  readonly property real islandStart: root._fromScreen(root.frame.islandStart)
  readonly property real islandEnd: root._fromScreen(root.frame.islandEnd)
  // ...and as distances in from the inner sides
  readonly property real startInset: root.lo - root.innerStart
  readonly property real endInset: root.innerEnd - root.hi
  // Standing on an island, decided without the box's length, which may be
  // capped by what it decides
  readonly property bool atIsland: root.island && root.result.attach.pills.length > 0
  // Which ends it joins, from where it would rest
  readonly property var _joins: SurfaceContext.joinsOf(root.frame, {
    "start": root._toScreen(root.probeStart),
    "end": root._toScreen(root.probeStart) + root.probeLength
  }, root.connectorGap)
  readonly property bool startJoined: root._joins.startJoined
  readonly property bool endJoined: root._joins.endJoined
  // The followed bar's pills or islands at rest, in screen coordinates
  readonly property var _pills: root.result.attach.pills
  // How far a transparent bar's box moves in to line up with the windows as
  // they start past it when it reserves its space, whether it does or not
  // (the same spot either way)
  readonly property real _detachedPush: root.barConfig ? BarsConfig.detachedPush(root.barConfig, ScreenEdgeManager.windowsPast(root.screen, root.edge, root.barConfig.frame, root.barConfig.trim), root.connectorGap) : 0
  // -- Its box (SurfaceContext.layout) --
  readonly property var _layout: SurfaceContext.layout(root.frame, Object.assign({}, root._params, {
    "pills": root._pills,
    "centre": root._toScreen(root.centre),
    "aligned": root._toScreen(root.aligned),
    "length": root.contentLength,
    "startJoined": root.startJoined,
    "endJoined": root.endJoined,
    // The followed bar's own inner side (a bar popout's, past the
    // connected bars inside its own), wherever it lies among the bars
    // stacked on the edge; else the innermost's
    "frameLine": root.bare ? 0 : root.barConfig ? ScreenEdgeManager.barFrameLineOn(root.screen, root.barConfig) : ScreenEdgeManager.frameLineOn(root.screen, root.edge),
    "reserved": root.bare ? 0 : ScreenEdgeManager.reservedWithMenusOn(root.screen, root.edge),
    "detachedGap": root._detachedPush,
    "detached": root.result.attach.detached,
    "ownBar": root.ownBar,
    "across": root.gaps?.across ?? 0,
    "menuZone": root.bare ? 0 : ScreenEdgeManager.zoneOn(root.screen?.name ?? "", root.edgeName)
  }))
  // The deepest its attach edge may go from its bar's outer edge whatever
  // the box's length (SurfaceContext.contentFrom), for what is fitted
  // without it, which a box between pills would otherwise loop on: its
  // length picks how deep it attaches. Decided without the box, as
  // `atIsland` is, so it reads none of `contentLength`, `aligned`, the
  // probe or `_layout`
  readonly property real contentFromBar: SurfaceContext.contentFrom(Object.assign({}, root._params, {
    "pills": root._pills,
    "centre": root._toScreen(root.centre),
    "detachedGap": root._detachedPush
  })) + root._attachShift
  // EdgeAttach.place's answer in the host's coordinates
  readonly property var place: {
    const l = root._layout;
    const shift = r => r ? Object.assign({}, r, {
        "start": root._fromScreen(r.start)
      }) : r;
    return Object.assign({}, l, {
      "start": root._fromScreen(l.start),
      "end": root._fromScreen(l.end),
      "contentStart": root._fromScreen(l.contentStart),
      "surfaceStart": root._fromScreen(l.surfaceStart),
      "pill": shift(l.pill),
      "stretch": l.stretch ? Object.assign({}, l.stretch, {
        "start": root._fromScreen(l.stretch.start),
        "end": root._fromScreen(l.stretch.end)
      }) : null
    });
  }
  // Standing on a pill's or island's far stroke
  readonly property bool onPill: root._layout.onPill
  // A box of its own (result.attach.detached): held, or on a bar with
  // nothing to grow out of (a transparent one, a floating one showing no
  // islands)
  readonly property bool detached: root.result.attach.detached
  // Runs straight off its attach edge: a bare screen edge, or without the
  // border, the outer edge a merged box grows from
  readonly property bool straight: root._layout.straight
  // Extra box depth at the attach edge that a merged box's content keeps
  // clear of where the pills would be by
  readonly property real attachClearance: root._layout.attachClearance
  // How deep the plain fill it joins runs from the screen edge to its
  // attach edge (the border's margin, a floating or pill bar's empty
  // depth), which a host takes off its padding there
  readonly property real attachFill: root._layout.attachFill
  // Where its attach edge goes, across from the screen edge (held, a
  // connector gap short of its box), and from its own bar's outer edge
  // (the host's: a bar popout's, past the bars it grows through)
  readonly property real attachAt: root._layout.attachAt
  // Where it goes by default: on the stroke of what reserves the edge (the
  // border, a bar, integrated menus; not docks), none on a bare edge
  readonly property real attachBase: root._layout.attachBase
  readonly property real attachFromBar: root._layout.attachFromBar + root._attachShift
  readonly property real barOuter: root._layout.barOuter
  // A detached box slides in from off the screen, over the bars and border
  // (SurfaceContext)
  readonly property bool slidesFromEdge: root._layout.slidesFromEdge
  // How far back from its attach edge its window edge lies (the screen
  // edge, SurfaceContext.slideDistanceOf), whether or not it slides from there
  // now (the host gates it on its latched slidesFromEdge)
  readonly property real slideFrom: SurfaceContext.slideDistanceOf(root._layout)
  // A detached box's split as it slides in (SurfaceContext.overBars), on the
  // screen: the part over the bars and border it fills itself, the part
  // past them the backing window fills; null attached, over a fullscreen
  // window or on a bare edge. Where a shown dock lies across its slide path
  // the line is that dock's inner side
  readonly property var overBars: SurfaceContext.overBars({
    "edge": root.edge,
    "frameLine": root._layout.frameLine,
    "width": root.screen?.width ?? 0,
    "height": root.screen?.height ?? 0,
    "detached": root.detached,
    "bare": root.bare,
    "footprint": root.claim?.footprint ?? [],
    "id": root.claim?.key ?? "",
    "screen": root.screen?.name ?? "",
    "entries": PopoutManager.entries
  })
  // On a pill's far stroke the surface covers that stroke's inner fringe
  readonly property int backfill: root._layout.backfill
  // How a joined submenu meets the stroke the box grows from, from where
  // its outer wall rests (SurfaceContext.submenuJoin): its fillet curving
  // in, or its wall running straight up into it, and the box's pill or
  // island stretched for it (kept between the strokes at the edge's ends,
  // or within where islands may reach)
  readonly property var _ownPill: {
    if (!root.onPill)
      return null;
    const p = root.place.stretch ?? root.place.pill;
    return p ? Object.assign({}, p, {
      "end": p.end ?? p.start + p.length
    }) : null;
  }
  readonly property var submenuJoin: root.submenuWall === null ? null : SurfaceContext.submenuJoin({
    "wall": root.submenuWall,
    "before": root.submenu?.openToLeft ?? false,
    "radius": Appearance.borderRadius,
    "stroke": Appearance.borderWidth,
    "merge": root.barConfig?.mergeGap ?? 0,
    "own": root._ownPill,
    "pills": root.onPill ? root.result.attach.pills.map(p => Object.assign({}, p, {
        "start": root._fromScreen(p.start)
      })) : [],
    "stretchFrom": root._fromScreen(root._layout.stretchFrom),
    "stretchTo": root._fromScreen(root._layout.stretchTo),
    "strokeFrom": root.strokeFrom,
    "strokeTo": root.strokeTo
  })
  // Its pill stretch
  readonly property var stretch: root.place.stretch
  // A joined submenu's, as its outer wall is drawn: it slides out along
  // the stroke, and the pill runs out with it, never past where it rests
  // nor back inside what the box's own stretch covers
  readonly property var _submenuReach: {
    const j = root.submenuJoin;
    const own = root._ownPill;
    if (!j?.stretch || j.at === null || !own)
      return null;
    const before = root.submenu?.openToLeft ?? false;
    const tip = j.at + (before ? 1 : -1) * Math.max(0, root.submenu?.hidden ?? 0);
    return Object.assign({}, j.stretch, before ? {
      "start": Math.min(own.start, tip)
    } : {
      "end": Math.max(own.end, tip)
    });
  }

  // -- Its shadow (SurfaceContext.shadow) --
  // What it grows out of: its bar (pills, islands, a merged box's outer
  // edge, a solid bar's own stroke with the border off), the border, or a
  // bare edge. AttachedSurface's shadowLook.
  readonly property var shadow: root._layout.shadow
  // (BarStyle's while the bar is gone: bars changing, the decision may
  // lag a moment)
  readonly property var shadowLook: root.shadow.look === "bar" && root.ownBar ? root.ownBar : BarStyle.look

  // -- Its fill (BlurManager) --
  // Whether its window is on the Overlay layer, and where it is on screen
  // (null until known): the blur window draws its fill and casts its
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
  // From the screen edge, how far in the surface's attach side is at
  // rest, and how far a joined end's far wall reaches
  // (AttachedSurface.joinSide). From the layout, not where the surface is
  // drawn: that slides in, and the join this decides (PillBarJoin.filleted)
  // resizes it and its window a frame apart, which moved the wall it was
  // decided from and flipped it back.
  readonly property real _surfaceFromEdge: root.attachAt - root.backfill
  readonly property real joinReach: root._surfaceFromEdge + (root.attachedSurface?.joinSide ?? 0)
  // How much of the surface is still behind its edge as it slides: what a
  // pill bar joined at an end follows it along by (PillBarJoin.hidden,
  // AttachedSurface.hiddenNow)
  readonly property real _surfaceHidden: Math.max(0, root.attachedSurface?.hiddenNow ?? 0)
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
      "from": root.vertical ? root.origin.x + s.x : root.origin.y + s.y,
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
  readonly property var drawn: PlacementEngine.drawn({
    "result": root.result,
    "motion": {
      "progress": root.opens ? 1 : 0,
      "gliding": {}
    },
    "state": {
      "edgeName": root.edgeName,
      "screenDepth": root._spanAcross,
      "surface": root._drawnSurface
    }
  })
  // At a joined end, the perpendicular edge's stroke its end covers (the
  // join contact on that edge), its fillet included
  function _contactSpan(atStart) {
    const edgeName = ScreenEdge.name(atStart ? root.startSide : root.endSide);
    const contact = root.drawn.contacts.find(c => c.outcome === "join" && c.edgeName === edgeName);
    return contact ? Object.assign({
      "screen": root.screen?.name ?? "",
      "edge": contact.edgeName
    }, contact) : null;
  }
  property StrokeOpening _ownOpening: StrokeOpening {
    screen: root.screen
    barId: root.barConfig?.id ?? ""
    sink: root._layout.ownSink
    span: root._hollow ? null : root._coverSpan
  }
  property StrokeOpening _submenuOpening: StrokeOpening {
    screen: root.screen
    barId: root.barConfig?.id ?? ""
    sink: root._layout.ownSink
    span: root.submenuSpan ? root._edgeSpan(root.submenuSpan.start, root.submenuSpan.end) : null
  }
  property StrokeOpening _startOpening: StrokeOpening {
    screen: root.screen
    sink: root.startEnd.sink
    span: !root._hollow && root.attachedSurface?.startJoined ? root._contactSpan(true) : null
  }
  property StrokeOpening _endOpening: StrokeOpening {
    screen: root.screen
    sink: root.endEnd.sink
    span: !root._hollow && root.attachedSurface?.endJoined ? root._contactSpan(false) : null
  }

  // Joined ends run straight off a bare screen edge, or into a pill bar's
  // stub where its pill doesn't already run on past the wall
  // (PillBarJoin.filleted)
  readonly property bool startStraightJoin: root.startEnd.straight || (root._startPill.joined && !root._startPill.filleted)
  readonly property bool endStraightJoin: root.endEnd.straight || (root._endPill.joined && !root._endPill.filleted)
  property PillBarJoin _startPill: PillBarJoin {
    screen: root.screen
    edge: root.edge
    side: root.startSide
    open: root.open
    joined: root.place.startJoined && root.startEnd.sink === "pillBar"
    showing: root.showing
    hollow: root._hollow
    joinReach: root.joinReach
    hidden: root._surfaceHidden
    drawnStart: root.attachedSurface && root.origin ? (root.vertical ? root.origin.y + root.attachedSurface.y : root.origin.x + root.attachedSurface.x) : null
  }
  property PillBarJoin _endPill: PillBarJoin {
    screen: root.screen
    edge: root.edge
    side: root.endSide
    open: root.open
    joined: root.place.endJoined && root.endEnd.sink === "pillBar"
    showing: root.showing
    hollow: root._hollow
    joinReach: root.joinReach
    hidden: root._surfaceHidden
    drawnStart: root.attachedSurface && root.origin ? (root.vertical ? root.origin.y + root.attachedSurface.y + root.attachedSurface.height : root.origin.x + root.attachedSurface.x + root.attachedSurface.width) : null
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
  // that pill's start, as the bar reads it (pill space)
  function _toPillStretch(stretch) {
    return {
      "barId": root.barConfig.id,
      "pillId": root._restPill.id,
      "start": root._toScreen(stretch.start) - root._restPill.start,
      "end": root._toScreen(stretch.end) - root._restPill.start,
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
    restStretch: root.showing && root._submenuReach ? root._toPillStretch(root._submenuReach) : null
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
