pragma ComponentBehavior: Bound

import QtQuick

import qs.config
import qs.services.core
import qs.services.ui
import qs.components.methods
import qs.components.methods.placement
import qs.components.methods.bar
import qs.components.methods.chrome
import qs.components.hosts.popout
import qs.components.reusable

// Draws a bar's three widget sections along its main axis where the bar
// engine's `solve` put them (each WidgetGroup reads its own section of that
// result), so they can never overlap: `left`/`right` hug the ends, `center`
// stays centered on the bar, and the engine slides, shrinks and hides widgets
// as the bar crowds.
//
// In pill mode the bar window is `borderRadius` thicker than `depth`, for
// the join fillet, and masked to the bar itself. Each pill's box starts half
// a connector gap out (`boxStart`) but never past the pill's own depth
// (`pillDepth - stripCover`), and its copies (the backing window's fill, the
// bar's shadow) take its `attachFilletRadius` with the rest of its shape.
// Floating bars take `-borderWidth` margins on both ends too, so bar-window
// 0 along the bar is the perpendicular stroke's outer edge.
Rectangle {
  id: root

  required property var barConfig
  property var screen
  property var window
  // Any of it in view (BarWindow.inView; a container with no window is)
  readonly property bool _onScreen: root.window?.inView ?? true

  readonly property bool vertical: barConfig.vertical
  readonly property real length: vertical ? height : width

  // The surface layer paints the bar
  color: "transparent"

  readonly property bool pills: barConfig.pills
  // A floating bar: islands held off the edge, read like pills by the
  // popouts (pillRects), but drawn on their own (as boxes, from stretchedRects)
  readonly property bool island: barConfig.island
  // What each end meets (BarEnds): the frame, or a bar it makes way for
  readonly property var ends: barConfig.ends
  // Where islands may reach along the bar, from its start (the whole bar
  // before it is placed)
  readonly property real islandStart: root._barResult?.islandStart ?? 0
  readonly property real islandEnd: root._barResult?.islandEnd ?? root.length
  // Tabs (the look's shape tab) reach out to the outer edge of what the
  // widgets sit on, this far in from the window's outer edge
  // (BarTabs.tabEdge), an end by an island's or the rounded border's
  // corner taking its curve: as the bar's layout gives them, an island
  // bar's re-bounded by the islands as drawn
  readonly property bool hasTabs: root.barConfig.look.shape.name === "tab"
  readonly property real tabEdge: BarTabs.tabEdge(root.barConfig, Appearance.borderWidth)
  readonly property var tabBounds: root.island ? (root.drawn?.tabs ?? []) : (root._barResult?.tabs ?? [])

  // This bar's layout at rest (null until its window is placed), and the
  // bar as this frame draws it: that layout with the sections and widgets
  // where they glide to, the requests made of it (setRequest) and the
  // popouts lying over it. Each part read outside the container is kept by
  // itself below, so one changing never re-runs what reads the others.
  readonly property var _barResult: ScreenEdgeManager.barResults[root.barConfig.id] ?? null
  readonly property var _drawnInputs: root._barResult?.drawnInputs ?? null
  readonly property var drawn: root._barResult ? BarEngine.drawn({
    "result": root._barResult,
    "motion": {
      "gliding": root._groups.reduce((out, g) => Object.assign(out, g.gliding, {
          ["section:" + g.zone]: {
            "start": g.drawnPos,
            "length": g.drawnLength
          }
        }), {})
    },
    "state": {
      "requests": {
        "stretches": Object.keys(root._stretches).map(k => root._stretches[k]),
        "endReaches": root._requestedEndReaches,
        "openings": root._requestedOpenings
      },
      "covered": ScreenEdgeManager.coveredOn(root.window?.screen ?? null, root.barConfig)
    },
    "tuning": BarEngine.tuning
  }) : null
  // One { start, length, startJoined, endJoined } per pill (or island) along
  // the bar, with the end reaches asked of it but no stretch
  readonly property string _pillRectsKey: JSON.stringify(root.drawn?.pillRects ?? [])
  readonly property var pillRects: JSON.parse(root._pillRectsKey)
  // The pills of its own groups, before any end reach or stretch
  readonly property string _groupRectsKey: JSON.stringify(root.drawn?.groupRects ?? [])
  readonly property var groupRects: JSON.parse(root._groupRectsKey)
  // The pills (or islands) as drawn: stretched to carry the surfaces open
  // on them, and joining any they then reach, while those are open
  readonly property var stretchedRects: root.drawn?.stretchedRects ?? []
  // Whether an end reach asked for its end pill to run straight off the bar
  readonly property bool startStraight: root.drawn?.startStraight ?? false
  readonly property bool endStraight: root.drawn?.endStraight ?? false
  // The stretches as drawn: as their owners send them, already paced (a pill
  // grows out to carry a surface before it slides out, and draws back after
  // it; one joining from the perpendicular edge follows it along)
  readonly property string _stretchesKey: JSON.stringify(root.drawn?.stretches ?? [])
  readonly property var stretches: JSON.parse(root._stretchesKey)
  readonly property string _openingsKey: JSON.stringify(root.drawn?.openings ?? [])
  readonly property var openings: JSON.parse(root._openingsKey)
  // The sections, islands and accent lines (by index) an outer bar's popout lies over
  readonly property string _givingWayKey: JSON.stringify(root.drawn?.givingWay ?? {
    "sections": [],
    "islands": [],
    "lines": []
  })
  readonly property var givingWay: JSON.parse(root._givingWayKey)
  // The accent lines' spans along the bar, { start, end } each
  readonly property string _accentSpansKey: JSON.stringify(root.drawn?.accentSpans ?? [])
  readonly property var accentSpans: JSON.parse(root._accentSpansKey)
  // Per section, how far past its last group the one it joins after it
  // starts, as drawn (WidgetGroup's endJoinReach)
  readonly property var sectionReaches: root.drawn?.sectionReaches ?? []

  // What the surfaces standing on or joining this bar ask of it, by owner
  // (PillStretch: a bar popout, an edge popout, a dock, a submenu, a pill
  // bar merging into this one's corner), each { stretch, opening,
  // endReach }, drawn as sent: each owner sets the pace it changes at.
  // - stretch: a pill stretched past its ends to carry a surface's fillets
  //   ({ index, start, end, startSquare, endSquare, startJoined, endJoined },
  //   EdgeAttach.place's stretch). pillRects stays unstretched.
  // - opening: where a surface covers a pill's (or island's) inner stroke,
  //   { start, end } along the bar. The stroke is left open there (the
  //   copies cut it, opaque or not).
  // - endReach: a pill asked to run from an end of the bar ({ atStart, to,
  //   straight }, BarPills.endReaches), by a surface joining this bar from
  //   the perpendicular edge: a pill bar merging into this one's corner
  //   (CornerMerge), a popout whose side joins it (PillBarJoin)
  // The requests by owner, as sent (drawn's `state.requests`); `stretches`
  // and `openings` above are what `drawn` shows of them.
  property var _stretches: ({})
  property var _endReaches: ({})
  property var _openings: ({})
  readonly property var _requestedEndReaches: Object.keys(root._endReaches).map(k => root._endReaches[k])
  readonly property var _requestedOpenings: Object.keys(root._openings).map(k => root._openings[k])
  // `map` with `owner`'s entry set to `value` (or with null cleared), or
  // null where that changes nothing
  function _withEntry(map, owner, value) {
    return Utils.deepEqual(map[owner] ?? null, value ?? null) ? null : Utils.withEntry(map, owner, value || undefined);
  }
  // Sets (or with null clears) `owner`'s request
  function setRequest(owner, request) {
    // Each map is read right before it is written: a push made while another
    // is written (a tracking stretch re-sent as an end reach reshapes
    // pillRects) is never overwritten by a map read before it
    const stretches = root._withEntry(root._stretches, owner, request?.stretch);
    if (stretches)
      root._stretches = stretches;
    const endReaches = root._withEntry(root._endReaches, owner, request?.endReach);
    if (endReaches)
      root._endReaches = endReaches;
    const openings = root._withEntry(root._openings, owner, request?.opening);
    if (openings)
      root._openings = openings;
  }

  // A stretch changing while its popout is open (the calendar opening its
  // editor) was drawn but not shown: the bar's next frame was rendered,
  // yet the compositor kept showing the one before until something else
  // made the bar commit again (a hover, the clock). So for a few frames
  // after a stretch or an opening changes, the bar draws a frame of its
  // own (an invisible pixel flipping), and the last one shown is the right
  // one: an opening follows a surface sliding in another window.
  onStretchesChanged: repaint.burst()
  onOpeningsChanged: repaint.burst()

  // A stretch along the bar (from..to, in this item's coordinates) that a
  // surface joined to the border's inner stroke covers there, as
  // SurfaceManager.setBorderOpening takes it (screen px along the edge), so
  // the border leaves its stroke open under the surface (the backing window's
  // copies cut it): a pill, a popout merged into the bar or on a solid
  // bar's inner edge. Null with the border off, on a bar the border's stroke
  // isn't on (stacked inside another, BarStacks' offBorder), until the
  // bar's place on screen is known, or once an auto-hiding bar has slid
  // out of view (BarWindow.inView), the stroke whole again. On whole
  // pixels (ChromeEngine.opening), as StrokeOpening._border.
  function borderOpening(from, to) {
    if (!Appearance.screenBorder || root.barConfig.offBorder || !root.blurOrigin || to <= from || !root._onScreen)
      return null;
    const at = root.vertical ? root.blurOrigin.y : root.blurOrigin.x;
    const o = ChromeEngine.opening({
      "start": at + from,
      "end": at + to
    });
    return o ? {
      "screen": root.blurScreen,
      "edge": root.barConfig.edgeName,
      "start": o.start,
      "end": o.end
    } : null;
  }
  // The same for a surface's joined end (`surface`, an AttachedSurface in
  // this item, joined at its start or end): it covers the perpendicular
  // edge's stroke, from the bar's outer edge to its join's fillet
  function joinOpening(surface, atStart) {
    if (!Appearance.screenBorder || !root.blurOrigin || !root._onScreen)
      return null;
    const s = root._joinStretch(surface, atStart);
    const o = ChromeEngine.opening({
      "start": s.start,
      "end": s.end,
      "startFillet": s.startFillet ?? 0,
      "endFillet": s.endFillet ?? 0
    });
    return o ? Object.assign({
      "screen": root.blurScreen
    }, s, o) : null;
  }
  // The stretch of the perpendicular edge a surface's joined end covers,
  // on screen (EdgeAttach.joinOpening, with its fillet), for the border's
  // opening and a solid bar's; needs `blurOrigin`
  function _joinStretch(surface, atStart) {
    const from = root.vertical ? root.blurOrigin.x + surface.x : root.blurOrigin.y + surface.y;
    const span = (root.vertical ? root.window?.screen?.width : root.window?.screen?.height) ?? 0;
    return EdgeAttach.joinOpening(root.barConfig.edgeName, atStart, from, root.vertical ? surface.width : surface.height, atStart ? surface.joinShown : surface.joinShownEnd, span, atStart ? surface.joinFillet : surface.joinFilletEnd);
  }

  // The bar an end makes way for, as its container, when it's of `kind`
  // (BarEnds' end kind) and showing: a solid bar with the border off
  // ("solid"), whose inner stroke a pill joined there curves into, or a
  // pill bar ("pillBar"), whose end pill this bar's end pill merges into
  // (CornerMerge); the one the end meets (`barId`) among the bars stacked
  // on that edge
  function barMetAt(atStart, kind) {
    const end = atStart ? root.ends.start : root.ends.end;
    if (end.kind !== kind)
      return null;
    const barWindow = ScreenEdgeManager.barOn(root.window?.screen, root.vertical ? (atStart ? ScreenEdge.Top : ScreenEdge.Bottom) : (atStart ? ScreenEdge.Left : ScreenEdge.Right), end.barId);
    return barWindow?.present ? barWindow.container : null;
  }
  readonly property var solidStart: root.barMetAt(true, "solid")
  readonly property var solidEnd: root.barMetAt(false, "solid")
  readonly property var pillBarStart: root.barMetAt(true, "pillBar")
  readonly property var pillBarEnd: root.barMetAt(false, "pillBar")
  // Where a surface in this item (`surface`, joined at its start or end)
  // covers the stroke of the bar it joins there (`other`), along that bar
  // (its coordinates), as EdgeAttach.joinOpening for the border's: on
  // whole pixels (ChromeEngine.opening), as the fillet's tail and the
  // stroke would each cover half of a part one, leaving a dark notch. Its
  // fillet (AttachedSurface.joinFillet) lies at the end for a surface on
  // this bar's near side, and that bar's shadow follows round it.
  function _solidJoinOf(surface, atStart, other) {
    const origin = other?.blurOrigin ?? null;
    if (!origin || !root.blurOrigin || !root._onScreen)
      return null;
    const opening = root._joinStretch(surface, atStart);
    const at = root.vertical ? origin.x : origin.y;
    // (its fillet at the far end of its cover: the stretch's end from the
    // near side, its start from the far one)
    const fillet = atStart ? surface.joinFillet : surface.joinFilletEnd;
    const far = root.barConfig.right || root.barConfig.bottom;
    return ChromeEngine.opening({
      "start": opening.start - at,
      "end": opening.end - at,
      "startFillet": far ? fillet : 0,
      "endFillet": far ? 0 : fillet
    });
  }

  // Each end merging into a pill bar it makes way for (CornerMerge)
  CornerMerge {
    bar: root
    atStart: true
  }
  CornerMerge {
    bar: root
    atStart: false
  }

  FrameNudge {
    id: repaint
  }

  readonly property var _groups: [leftGroup, centerGroup, rightGroup]
  // A section's shown widgets; `configIndex` is each one's place in the
  // section's config, which hidden widgets leave out. A widget drawn one
  // box per item is one entry per item (BarBoxes.expand), each with its
  // `box`, all with its configIndex.
  function widgetModel(widgetConfigArray) {
    return BarBoxes.sectionModel(widgetConfigArray, BarsConfig.boxItems);
  }

  // While the bar editor is on screen, what it shows of this bar (see
  // BarManager.live): the widgets hidden for want of room, by section;
  // how the selected widget is sized; and per section (`sections`, by
  // name) how long its widgets want to be, none hidden (`used`), and the
  // most room it could have, the others as they are (`room`), from the
  // solved sections
  readonly property var editorReport: BarManager.editing ? {
    "source": root.barConfig.sourceId,
    "screen": root.screen?.name ?? "",
    "hidden": root._groups.reduce((out, g) => Utils.withEntry(out, g.zone, g.solvedSection.crowdedOut.map(i => g.widgets[i]?.configIndex).filter(i => i !== undefined)), {}),
    "selected": root._groups.map(g => g.selectedMeasure).find(m => m !== null) ?? null,
    "sections": root._groups.reduce((out, g) => Utils.withEntry(out, g.zone, {
        "used": Math.round(g.solvedSection.wantedLength),
        "room": Math.round(g.solvedSection.room)
      }), {})
  } : null
  property string _reportedId: ""
  readonly property string _reportKey: JSON.stringify(root.editorReport)
  on_ReportKeyChanged: root._report()
  // A bar made while the editor is open starts with its report: a change
  // handler never sees a first value
  Component.onCompleted: if (root.editorReport)
    root._report()
  Component.onDestruction: {
    BarManager.clearLive(root._reportedId, root.screen?.name ?? "");
    EngineTrace.forget({
      "engine": "bar",
      "id": root.barConfig.id
    });
  }

  function _report() {
    const id = root.editorReport ? root.barConfig.id : "";
    if (root._reportedId !== "" && root._reportedId !== id)
      BarManager.clearLive(root._reportedId, root.screen?.name ?? "");
    root._reportedId = id;
    BarManager.setLive(id, root.editorReport);
  }

  // A section (`slotIndex` in BarsConfig.sectionNames: left, center,
  // right): the group sits where the result puts it (`mainPos`). Inline
  // components can't see this file's ids, hence `bar`.
  component Section: WidgetGroup {
    id: section
    required property var bar
    required property int slotIndex

    zone: BarsConfig.sectionNames[section.slotIndex]
    // The widgets as a string key and back: they follow only a change of
    // content, not each new config object of equal content (as _pillRectsKey)
    readonly property string _widgetsKey: JSON.stringify(section.bar.widgetModel(section.bar.barConfig.widgets?.[section.zone]))
    widgets: JSON.parse(section._widgetsKey)
    // A powerline segment reaches back under the one before it, across
    // sections too: the earlier section is drawn over the later
    z: 2 - section.slotIndex
    endJoinReach: section.bar.sectionReaches[section.slotIndex] ?? 0
    readonly property real mainPos: section.solvedSection.mainPos
    // The bar's gradient runs along its whole length, wherever widgets are,
    // so a widget coming or going never shifts its colors
    barStart: section.mainPos
    barLength: section.barConfig.look.gradient !== null ? section.bar.length : 0

    barConfig: section.bar.barConfig
    window: section.bar.window
    screen: section.bar.screen

    // crossStart in from the bar's outer edge (see BarEngine.model)
    readonly property real crossPos: {
      const depth = section.bar.vertical ? section.bar.width : section.bar.height;
      const size = section.bar.vertical ? width : height;
      const start = Math.round(section.barConfig.crossStart);
      const farSide = section.barConfig.right || section.barConfig.bottom;
      return farSide ? depth - start - size : start;
    }
    // Tabs reach from the widgets out to the bar's tabEdge, their ends
    // bounded as the bar's, in the section's own coordinates
    tabReach: section.bar.hasTabs ? Math.max(0, Math.round(section.barConfig.crossStart) - section.bar.tabEdge) : 0
    tabBounds: section.bar.tabBounds.map(b => ({
          "start": b.start - section.drawnPos,
          "end": b.end - section.drawnPos,
          "startCornerRadius": b.startCornerRadius,
          "endCornerRadius": b.endCornerRadius
        }))

    // Where it's drawn along the bar, and how long: gliding to the layout's
    // (as its widgets do, BarWidgetHost), which pills follow. Off until
    // first placed, so a new bar doesn't slide its sections in.
    property real drawnPos: section.mainPos
    property real drawnLength: section.solvedSection.usedLength
    FirstPlaced {
      id: placing
      ready: section.ready
    }
    Glide on drawnPos {
      enabled: placing.settled
    }
    Glide on drawnLength {
      enabled: placing.settled
    }

    x: section.bar.vertical ? section.crossPos : section.drawnPos
    y: section.bar.vertical ? section.drawnPos : section.crossPos
    // Gives way under an outer bar's popout (givingWay)
    opacity: section.bar.givingWay.sections.includes(section.slotIndex) ? 0 : 1
    Behavior on opacity {
      NumberAnimation {
        duration: Appearance.animFast
        easing.type: Appearance.easing
      }
    }
  }

  // Where the blur window cuts the bar's shapes and shadow, in screen px
  // (BlurShape.clipRect): its window, for an auto-hiding bar sliding out
  // of it (BarWindow); null for none
  property var blurClip: null
  // The blur window draws the bar's fill (BlurManager), once
  // its window is placed on screen: where its shapes are, the container's
  // top-left on screen
  readonly property var blurOrigin: root.window?.screenOrigin ? Qt.point(root.window.screenOrigin.x + root.x, root.window.screenOrigin.y + root.y) : null
  readonly property string blurScreen: root.window?.screen?.name ?? ""
  readonly property bool backed: BlurManager.backsOn(root.blurScreen, root.window?.inOverlayLayer ?? false) && root.blurOrigin !== null

  // What the bar paints under its widgets: its background, inner stroke
  // and pills, which the shadow follows
  Item {
    id: surface
    anchors.fill: parent

    // A transparent bar over a wallpaper its content can't read on: a soft
    // shade of the theme background, `scrim` strong along the whole bar and
    // fading out over `scrimReach` past it (the window holds that room). It
    // glides with the wallpaper.
    Rectangle {
      id: scrim
      readonly property real reach: root.barConfig.scrimReach ?? 0
      readonly property real total: root.barConfig.depth + scrim.reach
      // The bar's share of the gradient; the screen edge is its far end
      // for a bottom or right bar
      readonly property real share: scrim.total > 0 ? root.barConfig.depth / scrim.total : 1
      readonly property bool far: root.barConfig.bottom || root.barConfig.right
      x: root.vertical && scrim.far ? -scrim.reach : 0
      y: !root.vertical && scrim.far ? -scrim.reach : 0
      width: root.vertical ? scrim.total : root.width
      height: root.vertical ? root.height : scrim.total
      opacity: root.barConfig.scrim ?? 0
      visible: scrim.opacity > 0
      Glide on opacity {
        duration: Appearance.animSlow
      }
      gradient: Gradient {
        orientation: root.vertical ? Gradient.Horizontal : Gradient.Vertical

        GradientStop {
          position: 0
          color: scrim.far ? "transparent" : Style.surfacePage
        }
        GradientStop {
          position: scrim.far ? 1 - scrim.share : scrim.share
          color: Style.surfacePage
        }
        GradientStop {
          position: 1
          color: scrim.far ? Style.surfacePage : "transparent"
        }
      }
    }

    Rectangle {
      id: solidFill
      anchors.fill: parent
      visible: root.barConfig.solid
      color: root.backed ? "transparent" : BlurManager.fillOn(Style.surfacePage, root.blurScreen)

      BlurShape {
        source: solidFill
        kind: "rect"
        screen: root.blurScreen
        x: root.blurOrigin?.x ?? 0
        y: root.blurOrigin?.y ?? 0
        shown: root.backed && solidFill.visible
        shadow: root.barConfig
        paintRank: PaintOrder.rankOf("base")
        clipRect: root.blurClip
      }
    }

    // A solid bar's inner stroke (border off) while the backing window backs
    // it: its stroke alone, over the bar's own fill (a rank above it) and
    // under what joins it, left open where the pieces below are
    // (strokeHoles, which its copy cuts). Not shown here: the pieces draw it
    // while unbacked
    Rectangle {
      id: solidStroke
      visible: false
      color: "transparent"
      width: root.vertical ? Appearance.borderWidth : root.length
      height: root.vertical ? root.length : Appearance.borderWidth
      x: root.vertical ? (root.barConfig.left ? root.width - width : 0) : 0
      y: root.vertical ? 0 : (root.barConfig.top ? root.height - height : 0)
      // The openings along it, across its whole width (the spans the pieces
      // leave out)
      readonly property var strokeHoles: root.openings.map(o => {
        const start = Math.max(0, o.start), end = Math.min(root.length, o.end);
        if (end <= start)
          return null;
        return root.vertical ? Qt.rect(0, start, Appearance.borderWidth, end - start) : Qt.rect(start, 0, end - start, Appearance.borderWidth);
      }).filter(hole => hole !== null)

      BlurShape {
        source: solidStroke
        kind: "rect"
        color: "transparent"
        strokeColor: Style.frameStroke
        paintRank: PaintOrder.rankOf("frame")
        screen: root.blurScreen
        x: (root.blurOrigin?.x ?? 0) + solidStroke.x
        y: (root.blurOrigin?.y ?? 0) + solidStroke.y
        shown: root.backed && root.barConfig.innerStroke && solidFill.visible
        clipRect: root.blurClip
      }
    }

    // Islands: rounded boxes in from the edge, an inner corner squared
    // where a popout runs flush into that end. Modelled by count, as pills.
    Repeater {
      model: root.island ? root.stretchedRects.length : 0

      Rectangle {
        id: island
        required property int index
        readonly property var rect: root.stretchedRects[index] ?? {
          "start": 0,
          "length": 0,
          "startSquare": false,
          "endSquare": false
        }
        readonly property real depth: root.barConfig.depth - root.barConfig.islandNear
        readonly property real across: root.barConfig.right || root.barConfig.bottom ? (root.vertical ? root.width : root.height) - root.barConfig.islandNear - depth : root.barConfig.islandNear
        readonly property real corner: Appearance.borderRadius
        // Under an outer bar's popout it gives way (givingWay): faded,
        // its fill and shadow left out of the blur window
        readonly property bool covered: root.givingWay.islands.includes(index)
        opacity: covered ? 0 : 1
        Behavior on opacity {
          NumberAnimation {
            duration: Appearance.animFast
            easing.type: Appearance.easing
          }
        }
        // The inner side's corners at the bar's start and end
        property real startInner: rect.startSquare ? 0 : corner
        property real endInner: rect.endSquare ? 0 : corner

        x: root.vertical ? across : rect.start
        y: root.vertical ? rect.start : across
        width: root.vertical ? depth : rect.length
        height: root.vertical ? rect.length : depth
        color: root.backed ? "transparent" : BlurManager.fillOn(Style.surfacePage, root.blurScreen)
        // The stroke drawn by the one below, left open where a popout joins
        border.width: 0
        // On the inner side, the stroke and its fringe under each opening (a
        // pixel past the island's wall where the opening reaches it,
        // EdgeAttach.strokeHoleAlong): read by its copy
        readonly property var strokeHoles: root.openings.map(o => {
          const along = root.vertical ? island.y : island.x;
          const start = Math.max(0, o.start - along);
          const end = Math.min(root.vertical ? island.height : island.width, o.end - along);
          if (end <= start)
            return null;
          const run = EdgeAttach.strokeHoleAlong(start, end, 0, root.vertical ? island.height : island.width);
          const sw = Appearance.borderWidth;
          const band = ChromeEngine.strokeHoleAcross({
            "near": root.barConfig.left || root.barConfig.top ? (root.vertical ? island.width : island.height) - sw : 0,
            "strokeWidth": sw
          });
          return root.vertical ? Qt.rect(band.near, run.start, band.far - band.near, run.end - run.start) : Qt.rect(run.start, band.near, run.end - run.start, band.far - band.near);
        }).filter(hole => hole !== null)

        Rectangle {
          anchors.fill: parent
          color: "transparent"
          border.color: root.backed ? "transparent" : Style.frameStroke
          border.width: Appearance.borderWidth
          topLeftRadius: island.topLeftRadius
          topRightRadius: island.topRightRadius
          bottomLeftRadius: island.bottomLeftRadius
          bottomRightRadius: island.bottomRightRadius
        }

        BlurShape {
          source: island
          kind: "rect"
          screen: root.blurScreen
          x: (root.blurOrigin?.x ?? 0) + island.x
          y: (root.blurOrigin?.y ?? 0) + island.y
          // (faded with the island, covered: its border fades with it too)
          shown: root.backed && island.opacity > 0
          fade: island.opacity
          strokeColor: Style.frameStroke
          paintRank: PaintOrder.rankOf("bar")
          shadow: root.barConfig
          clipRect: root.blurClip
        }
        // Inner side: bottom on a top bar, right on a left one, and so on
        topLeftRadius: root.barConfig.bottom || root.barConfig.right ? startInner : corner
        topRightRadius: root.barConfig.bottom ? endInner : root.barConfig.left ? startInner : corner
        bottomLeftRadius: root.barConfig.top ? startInner : root.barConfig.right ? endInner : corner
        bottomRightRadius: root.barConfig.top || root.barConfig.left ? endInner : corner

        Glide on startInner {}
        Glide on endInner {}
      }
    }

    // Pills: each grows out of the bar's outer edge (the border, or the
    // screen edge with the border off) like a popout does, covering the
    // border's stroke where it joins. Modelled by count, so a clock changing
    // width moves its pill without rebuilding it.
    Repeater {
      model: root.pills ? root.stretchedRects.length : 0

      AttachedSurface {
        id: pill
        required property int index
        // Stretched to carry the surfaces open on it, as islands are
        readonly property var span: root.stretchedRects[index] ?? {
          "start": 0,
          "length": 0,
          "startJoined": false,
          "endJoined": false,
          "startSquare": false,
          "endSquare": false
        }
        readonly property real alongStart: span.start - startMargin
        // Its depth (pillReach), less the surface's far half-gap, which is
        // empty. At a high radius the half gap is deeper than the pill:
        // the box then starts at the pill's far side, never past it (which
        // drew the far stroke deeper than pillDepth, where what stands on
        // it and its openings take it to be)
        readonly property real depthBox: (root._drawnInputs?.pillReach ?? 0) - pill.boxStart
        boxStart: Math.min(connectorGap / 2, root._drawnInputs?.pillReach ?? 0)

        edge: ScreenEdge.fromName(root.barConfig.edgeName)
        active: true
        connectorGap: root._drawnInputs?.connectorGap ?? 0
        boxWidth: root.vertical ? depthBox : span.length
        boxHeight: root.vertical ? span.length : depthBox
        startJoined: span.startJoined
        endJoined: span.endJoined
        // Without the border, pills grow straight out of the screen edges,
        // and an end pill runs straight off a bare one, or curves into a
        // solid bar's stroke there as into the border's (BarEnds)
        straight: !Appearance.screenBorder
        startStraightJoin: root.ends.start.straight || (index === 0 && root.startStraight)
        endStraightJoin: root.ends.end.straight || (index === root.stretchedRects.length - 1 && root.endStraight)
        // Its fillets off the outer edge and its far corners, scaled
        // alike to meet across its depth (drawnInputs.radii); square where a
        // popout runs flush into it
        attachFilletRadius: root._drawnInputs?.radii.fillet ?? 0
        startCornerRadius: span.startSquare ? 0 : (root._drawnInputs?.radii.corner ?? 0)
        endCornerRadius: span.endSquare ? 0 : (root._drawnInputs?.radii.corner ?? 0)

        Glide on startCornerRadius {}
        Glide on endCornerRadius {}

        width: implicitWidth
        height: implicitHeight
        x: root.vertical ? (root.barConfig.right ? root.width - width - root.barConfig.stripCover : root.barConfig.stripCover) : alongStart
        y: root.vertical ? alongStart : (root.barConfig.bottom ? root.height - height - root.barConfig.stripCover : root.barConfig.stripCover)
        backed: root.backed
        opaque: BlurManager.opaqueOn(root.blurScreen)
        // Grown out of the border's stroke, which it covers there...
        readonly property real _along: root.vertical ? pill.y : pill.x
        BorderOpening {
          opening: root.borderOpening(pill._along + pill.coverStart, pill._along + pill.coverEnd)
        }
        // ...and, joined to a perpendicular edge, that edge's
        // (not a pill bar's it merges into: its pill covers that, CornerMerge)
        BorderOpening {
          opening: pill.startJoined && root.ends.start.kind !== "pillBar" ? root.joinOpening(pill, true) : null
        }
        BorderOpening {
          opening: pill.endJoined && root.ends.end.kind !== "pillBar" ? root.joinOpening(pill, false) : null
        }
        // ...or, with the border off, a solid bar's own stroke there
        PillStretch {
          owner: "solidJoin:" + root.barConfig.id + ":" + pill.index + ":start"
          container: pill.startJoined ? root.solidStart : null
          opening: root._solidJoinOf(pill, true, container)
        }
        PillStretch {
          owner: "solidJoin:" + root.barConfig.id + ":" + pill.index + ":end"
          container: pill.endJoined ? root.solidEnd : null
          opening: root._solidJoinOf(pill, false, container)
        }
        // The far stroke and its fringe under each opening (a pixel past the
        // pill's wall where the opening reaches it, EdgeAttach.strokeHoleAlong)
        // (in the pill's coordinates), and a joined end's fillet where one reaches it: a
        // surface joined to the same edge runs on down it, over the fillet
        // and, at a squared end a surface joins end-on (`coverStart`), the
        // corner under its wall from where it covers the stroke; there the band
        // stops a pixel (its fringe) short of the wall and the corner piece starts
        // with it, as at a fractional scale the band's last device row would be the
        // wall's first
        strokeHoles: [].concat(...root.openings.map(o => {
          const along = root.vertical ? pill.y : pill.x;
          const start = Math.max(o.start, along);
          const end = Math.min(o.end, along + pill.alongLength);
          if (end <= start)
            return [];
          const R = pill.filletRadius, h = pill.half, L = pill.alongLength;
          const joins = [];
          const run = EdgeAttach.strokeHoleAlong(start, end, pill.startJoined ? -Infinity : along + pill.startMargin, pill.endJoined ? Infinity : along + L - pill.endMargin);
          let farStart = run.start, farEnd = run.end;
          if (pill.startJoined && start <= along + 1)
            joins.push(pill.rectFrom(0, pill.farV - h - 1, h + R + 1, R + h + 2));
          if (pill.endJoined && end >= along + L - 1)
            joins.push(pill.rectFrom(L - h - R - 1, pill.farV - h - 1, h + R + 1, R + h + 2));
          if (o.coverStart !== undefined) {
            const at = o.coverStart - (root.vertical ? pill.x : pill.y);
            const far = pill.rectFrom(0, pill.farV, 0, 0);
            const v = pill.farV + (root.barConfig.left || root.barConfig.top ? 1 : -1) * (at - (root.vertical ? far.x : far.y));
            const joinDepth = pill.farV + h + 1 - v;
            const boxEnd = L - pill.endMargin;
            if (span.endSquare && end >= along + boxEnd - pill.strokeWidth - 1) {
              farEnd = end - 1;
              joins.push(pill.rectFrom(farEnd - along, v, boxEnd + 1 - (farEnd - along), joinDepth));
            }
            if (span.startSquare && start <= along + pill.startMargin + pill.strokeWidth + 1) {
              farStart = start + 1;
              joins.push(pill.rectFrom(pill.startMargin - 1, v, farStart - along - pill.startMargin + 1, joinDepth));
            }
          }
          return [pill._farHole(farStart, farEnd, false)].concat(joins);
        }))
        // The stroke, with its anti-aliased fringe a pixel either side, or
        // (`inner`) that fringe's row inside the pill alone, taken from the
        // pill's own far stroke (`farV`, its centre line) as drawn
        function _farHole(start, end, inner) {
          const band = ChromeEngine.strokeHoleAcross({
            "near": pill.farV - pill.half,
            "strokeWidth": pill.strokeWidth
          });
          const along = root.vertical ? pill.y : pill.x;
          return pill.rectFrom(start - along, band.near, end - start, inner ? 1 : band.far - band.near);
        }
        BlurShape {
          source: pill
          screen: root.blurScreen
          x: (root.blurOrigin?.x ?? 0) + pill.x
          y: (root.blurOrigin?.y ?? 0) + pill.y
          shown: root.backed
          shadow: root.barConfig
          // A pill merging into another bar's (CornerMerge) stands over it
          paintRank: PaintOrder.rankOf((pill.index === 0 && root.ends.start.kind === "pillBar") || (pill.index === root.stretchedRects.length - 1 && root.ends.end.kind === "pillBar") ? "cornerJoin" : "bar")
          clipRect: root.blurClip
        }
      }
    }
  }

  // The accent line along its inner or outer edge, along the bar or each
  // pill or island (the look's accentLine)
  AccentLines {
    anchors.fill: parent
    bar: root
  }

  Section {
    id: leftGroup
    bar: root
    slotIndex: 0
  }

  Section {
    id: centerGroup
    bar: root
    slotIndex: 1
  }

  Section {
    id: rightGroup
    bar: root
    slotIndex: 2
  }
}
