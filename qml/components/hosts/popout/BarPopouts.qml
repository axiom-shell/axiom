pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.services.compositor
import qs.services.ui
import qs.config
import qs.components.methods
import qs.components.reusable
import qs.components.hosts.window
// Imported (though loaded by URL) so qs scans the content folders whose
// files see each other (scripts/check_structure.py)
import qs.components.content.Submenu // qmllint disable unused-imports

// Popout wrapper for bar widgets
// Handles positioning, animation, and content loading for popouts that emerge from the bar.
// Opened from a widget under or beside the open box, it switches in place
// (canSwitchTo): the box glides to the new widget and resizes while the
// old content, held as a still, fades out over the new.
// Open/close/queue state and dismiss timing live in PopoutWrapperBase — this
// file only adds what's specific to bar popouts: which content type to
// load, where to position it, and how to animate it in/out.
PopoutWrapperBase {
  id: root

  required property ShellScreen screen
  required property var barConfig
  required property var barWindow

  // The window showing the popout, a layer surface along the bar's edge,
  // on the Overlay layer, over the bar: a detached box (a transparent
  // bar's, a floating bar's showing no islands) slides in from off the
  // screen, over the bars (EdgePlacement.slideDistance)
  // Over the overlay and fullscreen windows (BlurManager.backsOn), the box
  // and a submenu in its window
  readonly property bool inOverlayLayer: layerSlot.inOverlayLayer
  window: mainPopup
  // Content box in its window's coordinates (see AttachedSurface.boxRect)
  readonly property rect boxRect: Qt.rect(surface.x + surface.boxRect.x, surface.y + surface.boxRect.y, surface.boxRect.width, surface.boxRect.height)

  // Its place among the popouts (PopoutManager), one per bar: it shows
  // once granted, closing what it covers below it, and closes when a
  // higher popout covers it (or won't open under one)
  property PopoutClaim claim: PopoutClaim {
    key: "bar:" + root.barConfig.id
    kind: "bar"
    screen: root.screen?.name ?? ""
    edge: root.barConfig.edgeName
    barId: root.barConfig.id
    occupied: root.occupied
    closing: root.isClosing
    wanted: still.showing && !root.isClosing
    // Where its box comes to rest (the answer's, on the screen), not the
    // drawn box gliding there
    footprint: placement.footprint
    onEvicted: root.requestDismiss()
    onRefused: root.requestDismiss()
  }
  // Granted (or closing after it was, PopoutClaim.held)
  readonly property bool claimed: root.claim.held

  // -- Its submenu (SubPopout, through its SubmenuHost) --
  // Opened by a PopoutAnchor in its content (mainPopup.popoutHost): the
  // tray's submenus, any other content's. What it meets on the box's side
  // is the stroke the box grows from on a horizontal bar: a solid bar's, a
  // pill's or island's far stroke as the box stretches it, else the
  // perpendicular strokes, or the border at a merged box's outer edge.
  submenuHost: slot
  SubmenuHost {
    id: slot
    wrapper: root
    screen: root.screen
    popupSurface: surface
    boxRect: root.boxRect
    // Where the popout's window is on screen, for a submenu's (its popup)
    // blur: null until the bar's is known
    popupScreenOrigin: surface.barOrigin ? mainPopup.windowOrigin : null
    animate: still.settled
    geometry: placement
    windowShift: mainPopup.alongShift
    zoom: root.zoom
  }
  // -- end submenu --

  // content/<name>/<name>.qml (Paths.contentUrl), loaded by URL like bar
  // widgets and overlay modules: a new popout is just a type folder there
  // plus a PopoutAnchor naming it. The
  // name travels inside the payload (`name`, see PopoutAnchor.qml) rather
  // than as a separate argument, so this file never needs to override
  // openPopout/safeOpenPopout from the base.
  function _loadContent() {
    root._payloadApplied = false;
    const name = root.currentData?.name ?? "";
    if (loader.active && name !== "") {
      const url = Paths.contentUrl(name);
      // The same type for another widget (a switch in place) is built anew
      if (loader.source.toString() === url.toString())
        loader.source = "";
      // A module's options arrive at their defaults, as a card has them; a
      // schema-less content keeps what its widget sends (SystemTray is a
      // bare Item and gets nothing: its payload has none)
      const props = {
        "wrapper": root
      };
      const given = root.currentData?.properties;
      if (OverlayConfig.moduleInfo(name) !== null)
        props.properties = OverlayConfig.moduleProperties(name, given ?? {});
      else if (given !== undefined)
        props.properties = given;
      loader.setSource(url, props);
    } else if (!loader.active)
      // Cleared, so reactivating doesn't first rebuild the previous popout
      loader.source = "";
  }

  currentItem: loader.item ?? null
  // Loaded, and done fetching anything it must show before mapping (the
  // tray menu's contentReady); content without the property is ready
  // The Loader reports Ready before its onLoaded hands the content its
  // payload (the widget's data, which can size it), so it waits for that
  readonly property bool contentReady: loader.status === Loader.Ready && root._payloadApplied && (root.currentItem?.contentReady ?? true)
  property bool _payloadApplied: false

  // Content with a text field up asks for the keyboard (Panel's
  // wantsKeyboardFocus): a focus grab over the popout and its bar, which a
  // click outside clears (the content's focusLost())
  readonly property bool wantsKeyboardFocus: root.window.visible && (root.currentItem?.wantsKeyboardFocus ?? false)

  FocusGrab {
    id: focusGrab
    windows: [root.window, root.barWindow].concat(SurfaceManager.modalWindows)
    active: root.wantsKeyboardFocus
    onCleared: root.currentItem?.focusLost?.()
  }

  // Positioners (Row, Column, Grid, Flow) lay out on their window's
  // polish, which a window not yet mapped never runs: until then their
  // implicit size is 0, so content built from them (the workspace grid)
  // would map too small and grow a frame later. On a bottom or right bar
  // the popup then has to move as well, which the compositor doesn't
  // always follow, leaving it off the screen. So the loaded content is
  // laid out at once, innermost first.
  function _layOut(item) {
    for (const child of item.children)
      root._layOut(child);
    if (typeof item.forceLayout === "function")
      item.forceLayout();
  }

  // -- Its Size --
  // The popout is laid out at its content's own size and drawn zoomed
  // (PopoutsConfig.layoutFor: its widget's `popout.sizing`, from the
  // payload, shrunk to fit its screen), the box drawn around that. The
  // fit reads the most the content will take (a content that grows while
  // open declares it, Panel.maxImplicitHeight) and the room the screen
  // leaves it (mainPopup.contentRoom), neither of which depends on the box,
  // its length or the zoom: across, the room is less the deepest the box
  // could attach at its anchor, not where it does (which its length picks
  // between pills)
  readonly property var _layout: PopoutsConfig.layoutFor(root.screen, {
    "width": Math.max(mainPopup.contentWidth, root._content?.maxImplicitWidth ?? 0),
    "height": Math.max(mainPopup.contentHeight, root._content?.maxImplicitHeight ?? 0)
  }, mainPopup.contentRoom, root.currentData?.sizing ?? null)
  // What the content is drawn at
  readonly property real zoom: root._layout.zoom
  // The card size content laid out in cards lays out at (CustomWidget)
  readonly property real cardUnit: root._layout.unit
  // -- end its size --

  // Where the anchor widget was when it opened, in bar-window coordinates
  // (from currentData.anchorItem; the anchorX/anchorY snapshot in the
  // payload is the fallback for callers that don't pass an item), with the
  // glides of its bar then (`anchorGliding`, null for the fallback). Taken
  // once, as it opens or switches in place. The popout stays on its widget's
  // pill (a floating bar's island): it is placed where the widget rests
  // (EdgePlacement, from the rect and the glides), whether it opened mid-glide
  // or the widget moves while it is open, and drawn moved by the pill's own
  // glide (`anchorShift`). A box joined at the screen's corner keeps that end
  // in place while its far end and content glide with the widget; one pushed
  // back from a limit keeps its place while the pill glides under it; one that
  // starts or stops doing either as its widget moves eases to its new place.
  // On a bar without pills it keeps the place it opened at.
  property rect anchorRect: Qt.rect(0, 0, 0, 0)
  property var anchorGliding: null
  // Set while the anchor is taken: a flip it makes is part of the take
  property bool _taking: false

  // The take, the glides first: each write re-solves at once, and with the
  // glides written first a result between the two is a point taken against
  // the current glides, not an old rect against new ones
  function _takeAnchor(data) {
    const item = data.anchorItem;
    if (item) {
      try {
        const pos = item.mapToItem(null, 0, 0);
        root.anchorGliding = root.barWindow?.container?.gliding ?? null;
        root.anchorRect = Qt.rect(pos.x, pos.y, item.width, item.height);
        return;
      } catch (e) {
        // Anchor was destroyed (e.g. the bar rebuilt on a config reload)
      }
    }
    root.anchorGliding = null;
    root.anchorRect = Qt.rect(data.anchorX ?? 0, data.anchorY ?? 0, data.anchorWidth ?? 0, data.anchorHeight ?? 0);
  }

  // A re-take steps how far each end's drawn place lies off where the anchor
  // was taken (a glide's share, 0 for a kept end), which the carries take
  function updateAnchorRect() {
    const data = root.currentData;
    if (!data)
      return;
    const before = placement.drawnBoxOf(placement.result);
    root._taking = true;
    root._takeAnchor(data);
    root._taking = false;
    const after = placement.drawnBoxOf(placement.result);
    if (before && after) {
      root._startCarry.carry(before.takenShift.start - after.takenShift.start);
      root._endCarry.carry(before.takenShift.end - after.takenShift.end);
    }
  }

  // Every payload loads afresh: a switch in place may bring the same
  // content type with another widget's data
  onCurrentDataChanged: {
    updateAnchorRect();
    _loadContent();
  }

  // -- Switching in place --
  // A widget under the box, or within a connector gap of it, along the bar
  canSwitchTo: (anchor, data) => {
    const item = data?.anchorItem;
    if (anchor !== root.currentAnchor || !still.showing || !item)
      return false;
    const pos = item.mapToItem(null, 0, 0);
    const from = root.barConfig.vertical ? pos.y : pos.x;
    const to = from + (root.barConfig.vertical ? item.height : item.width);
    return from <= mainPopup.boxEnd + placement.anchorShift.end + root._endCarry.value + placement.connectorGap && to >= mainPopup.boxStart + placement.anchorShift.start + root._startCarry.value - placement.connectorGap;
  }
  // The old content held as a still where it is along the bar
  // (SwitchStill), then the new payload opened under it
  prepareSwitch: done => still.prepare(root.currentItem, done)
  // -- end switching in place --

  // Where the box goes along the bar and everything that follows from what
  // it meets there (EdgePlacement, shared with edge popouts and docks), in
  // bar-window coordinates: growing out of the anchor's pill or island,
  // stretching it to carry the box; grown from a pill bar's outer edge when
  // it shows no pills (merged), its box as deep as the pills would be; a
  // detached box past a transparent bar; joining the perpendicular edges
  // where it reaches them (their stroke, or a pill bar's far side), with
  // the strokes it covers left open
  readonly property real anchorCenter: root.barConfig.vertical ? root.anchorRect.y + root.anchorRect.height / 2 : root.anchorRect.x + root.anchorRect.width / 2
  // Out and granted: what the openings and the joined pill bars follow
  readonly property bool _out: root.occupied && root.claimed && root.window.visible
  EdgePlacement {
    id: placement
    screen: root.screen
    claim: root.claim
    edge: ScreenEdge.fromName(root.barConfig.edgeName)
    surfaceKind: "barPopout"
    followWindow: root.barWindow
    anchorGliding: root.anchorGliding
    alongStart: root.barConfig.vertical ? mainPopup.barOrigin.y : mainPopup.barOrigin.x
    centre: root.anchorCenter
    aligned: mainPopup.alignedBoxStart
    contentLength: mainPopup.boxLength
    contentDepth: root.barConfig.vertical ? root.targetBoxWidth : root.targetBoxHeight
    // Which way it grows as its content does (from where it opened)
    barPopoutGrowth: ({
        "anchorStart": root.barConfig.vertical ? root.anchorRect.y : root.anchorRect.x,
        "anchorLength": root.barConfig.vertical ? root.anchorRect.height : root.anchorRect.width,
        "openLength": root._openLength,
        "maxLength": root._maxLength
      })
    // Along a top or bottom bar the box reaches away from it for a submenu
    submenuStretch: root.barConfig.vertical ? null : ({
        "top": slot.stretchTop,
        "bottom": slot.stretchBottom
      })
    coverStart: surface.coverStart
    coverEnd: surface.coverEnd
    drawnSurfaceStart: mainPopup.shownAlongPos
    drawnSurfaceLength: surface.alongLength
    // Its box eases its own size and place (its glides, taken shifts and
    // carries): the pill follows it as sent, not chasing it with an ease of
    // its own
    stretchGlides: false
    onBoxFlipped: (from, to, restMoved) => {
      if (root._taking)
        return;
      const startStep = from.takenShift.start - to.takenShift.start;
      root._startCarry.carry(startStep);
      root._endCarry.carry(from.takenShift.end - to.takenShift.end);
      root._contentCarry.carry((restMoved ? from.contentStart - to.contentStart : 0) - startStep);
    }
    submenu: slot
    owner: "barPopout:" + root.barConfig.id
    showing: root.occupied && root.claimed
    open: still.showing && !root.isClosing && root.claimed
    inOverlayLayer: root.inOverlayLayer
    origin: placeOnScreen.layerRect
    attachedSurface: surface
    opens: root._out
  }
  readonly property var place: placement.place

  // How far past the bar's outer edge a merged popout's content starts:
  // where a pill's far stroke would be, with the border on or off
  readonly property real pillClearance: placement.attachClearance
  // Where the popout attaches, measured from the bar's outer edge
  // (EdgePlacement.attachFromBar)
  readonly property real attachAt: placement.attachFromBar
  // The bar window's thickness (more than the bar's depth with pills)
  readonly property real barWindowThickness: root.barWindow?.thickness ?? root.barConfig.depth
  // How far back from its attach edge a detached box's window edge lies:
  // the screen edge (EdgePlacement.slideDistance)
  readonly property real slideDistance: surface.detached ? placement.slideDistance : 0
  // Where the surface starts, from the bar's outer edge: a detached box's
  // reaches back to the screen edge (attachAt less slideDistance is 0), to
  // slide in from there
  readonly property real surfaceFrom: root.attachAt - root.slideDistance

  // Resizing a window while it shows is a round trip to the compositor
  // (a popup's reposition, a layer surface's configure), so the outline
  // lagged content that changes size (the calendar's editor). So the
  // windows never follow the content: along the bar the popup spans the
  // whole bar, and across it both keep the most room the box has needed
  // since the popout opened, or that its content declares it can take
  // (Panel.maxImplicitHeight/Width), with the surface on the bar side of
  // that room. Content resizing changes only the scene, and the box
  // animates to its new size (and place along the bar) in it.
  readonly property real targetBoxWidth: mainPopup.drawnWidth + surface.contentInset * 2 + (root.barConfig.vertical ? root.pillClearance : mainPopup.boxGrow)
  readonly property real targetBoxHeight: mainPopup.drawnHeight + surface.contentInset * 2 + (root.barConfig.vertical ? mainPopup.boxGrow : root.pillClearance)
  // What's drawn: the targets, animated once the popout shows
  // Along the bar they are in the taken frame of their end (where it was when
  // the anchor was taken: its place less `placement.boxRestShift`'s start or
  // end), the glides run in it, and each is drawn at its value plus how far
  // that end is drawn off it (`_startTakenShift`, `_endTakenShift`)
  property real shownBoxWidth: still.holding ? still.held.width : root.targetBoxWidth - (root.barConfig.vertical ? 0 : placement.boxRestShift.end - placement.boxRestShift.start)
  property real shownBoxHeight: still.holding ? still.held.height : root.targetBoxHeight - (root.barConfig.vertical ? placement.boxRestShift.end - placement.boxRestShift.start : 0)
  property real shownBoxStart: still.holding ? still.held.start : mainPopup.boxStart - placement.boxRestShift.start
  readonly property real _startTakenShift: placement.boxRestShift.start + placement.anchorShift.start + root._startCarry.value
  readonly property real _endTakenShift: placement.boxRestShift.end + placement.anchorShift.end + root._endCarry.value
  // What a step of the taken shifts, from a re-take or a flip, eases out
  // beside the glides: the start's, the far end's and the content's
  // (StepCarry), held while the box is held for a switch
  property StepCarry _startCarry: StepCarry {
    settled: still.settled
    switching: still.switching
  }
  property StepCarry _endCarry: StepCarry {
    settled: still.settled
    switching: still.switching
  }
  property StepCarry _contentCarry: StepCarry {
    settled: still.settled
    switching: still.switching
  }
  // Where the box is drawn along the bar, held or free alike (a held still's
  // box stays on its gliding pill): on a vertical bar, reaching up past its
  // start for a submenu (shownStretchTop)
  readonly property real drawnBoxStart: root.shownBoxStart + root._startTakenShift - (root.barConfig.vertical ? slot.shownStretchTop : 0)
  Glide on shownBoxWidth {
    enabled: still.settled
  }
  Glide on shownBoxHeight {
    enabled: still.settled
  }
  Glide on shownBoxStart {
    enabled: still.settled
  }

  // (a submenu's stretch included, so the window keeps room for it too)
  readonly property real _boxDepth: placement.contentDepth + slot.stretchAcross
  readonly property real _shownBoxDepth: root.barConfig.vertical ? root.shownBoxWidth : root.shownBoxHeight + slot.shownStretchAcross
  // Read through a var: content declares it on Panel, not Item
  readonly property var _content: root.currentItem
  readonly property real _declaredDepth: {
    const item = root._content;
    const declared = root.barConfig.vertical ? item?.maxImplicitWidth ?? 0 : item?.maxImplicitHeight ?? 0;
    const content = root.barConfig.vertical ? mainPopup.drawnWidth : mainPopup.drawnHeight;
    return root._boxDepth + Math.max(0, Math.ceil(declared * root.zoom) - content);
  }
  property real _peakDepth: 0
  function _notePeak() {
    if (root.occupied && root.contentReady)
      root._peakDepth = Math.max(root._peakDepth, root._boxDepth);
  }
  on_BoxDepthChanged: _notePeak()
  onContentReadyChanged: {
    _notePeak();
    root._openLength = root.contentReady ? mainPopup.boxLength : 0;
  }
  onOccupiedChanged: {
    if (!root.occupied)
      root._peakDepth = 0;
  }

  // -- Growing while open --
  // Which way the box grows as its content does, so the controls on the
  // side it grows from stay put (EdgePlacement.growth): away from the bar,
  // or along a vertical one from where it opened. Content reads it
  // (Panel.growth) to keep its controls on that side. Taken from the box's
  // length once its content is ready (again after a switch in place) and
  // the most its content declares it can take (Panel.maxImplicitHeight).
  property real _openLength: 0
  readonly property real _maxLength: {
    const declared = root.barConfig.vertical ? root._content?.maxImplicitHeight ?? 0 : 0;
    return declared > 0 ? Math.ceil(declared * root.zoom) + surface.contentInset * 2 : 0;
  }
  readonly property string growth: placement.growth.direction
  // -- end growing while open --
  // The room past the drawn box, on the side away from the bar: the
  // window's depth stays put while the box animates within it
  // (and room for the shadow the surface casts, see SurfaceShadow)
  readonly property real spareDepth: Math.max(0, Math.max(root._peakDepth, root._declaredDepth, root._boxDepth) - root._shownBoxDepth) + surface.shadowReach
  // On a bottom or right bar the room lies before the surface
  readonly property bool spareBefore: root.barConfig.vertical ? root.barConfig.right : root.barConfig.bottom

  Component.onDestruction: SurfaceManager.unregisterGrabPartner(mainPopup)

  // The overlay's focus grab lets input through to the popout (see
  // SurfaceManager.grabPartners)
  function _registerGrabPartners() {
    SurfaceManager.registerGrabPartner(mainPopup, root.screen?.name);
  }
  Component.onCompleted: _registerGrabPartners()
  onScreenChanged: _registerGrabPartners()

  // Ignoring what others reserve, it starts at the screen's edge, so where
  // things are in it follows from where the bar is (BarWindow.screenPlaced)
  // alone: along the bar it spans the whole screen, and across it reaches
  // from the screen's edge past the box.
  PanelWindow {
    id: mainPopup
    screen: root.screen
    visible: layerSlot.shown
    color: "transparent"

    WlrLayershell.layer: layerSlot.layer
    readonly property string layerNamespace: "axiom-popout"
    WlrLayershell.namespace: mainPopup.layerNamespace
    LayerSlot {
      id: layerSlot
      window: mainPopup
      wanted: still.showing
    }
    WlrLayershell.keyboardFocus: root.wantsKeyboardFocus ? (focusGrab.exclusive ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand) : WlrKeyboardFocus.None
    // The answer's exclusion and anchors (EdgePlacement.window: over the
    // bars, along its edge and both ends, no margins); the depth is its own
    exclusionMode: placement.window.exclusion === "ignore" ? ExclusionMode.Ignore : ExclusionMode.Normal
    exclusiveZone: 0

    anchors {
      top: placement.window.anchors.top
      bottom: placement.window.anchors.bottom
      left: placement.window.anchors.left
      right: placement.window.anchors.right
    }

    // Where the window is on screen: the blur window draws a surface's fill
    // from there (EdgePlacement.backed), the claim's layer
    LayerOrigin {
      id: placeOnScreen
      window: mainPopup
      edge: placement.edge
      layer: layerSlot.layer
    }

    // What PopoutAnchors in its content open in
    readonly property var popoutHost: root.submenu

    // Where the bar window is on the screen, else where it most likely is
    readonly property point barOrigin: root.barWindow?.screenPlaced ?? Qt.point(0, 0)
    // Where this window is on the screen: at its edge
    readonly property point windowOrigin: Qt.point(root.barConfig.right ? root.screen.width - width : 0, root.barConfig.bottom ? root.screen.height - height : 0)
    // Along the bar, bar-window coordinates to this window's
    readonly property real alongShift: (root.barConfig.vertical ? barOrigin.y - windowOrigin.y : barOrigin.x - windowOrigin.x)

    // Content dimensions
    readonly property int contentWidth: root.currentItem?.implicitWidth ?? 200 // a placeholder until content loads
    readonly property int contentHeight: root.currentItem?.implicitHeight ?? 100 // a placeholder until content loads
    // What they're drawn at, in whole px (the layout pair is an int, the
    // product isn't): the box is sized to these
    readonly property int drawnWidth: Math.ceil(mainPopup.contentWidth * root.zoom)
    readonly property int drawnHeight: Math.ceil(mainPopup.contentHeight * root.zoom)

    // Along the bar, in bar-window coordinates: the box centred on the
    // anchor (on a vertical bar, as it opened: see Growing while open),
    // and the surface around it with a fillet margin each side, placed by
    // EdgeAttach (root.place). One that would be pushed back from
    // an end, or come within a connector gap of it, joins it instead: flush
    // on the perpendicular stroke, merging into that edge.
    readonly property real boxLength: (root.barConfig.vertical ? mainPopup.drawnHeight : mainPopup.drawnWidth) + surface.contentInset * 2
    readonly property real alignedBoxStart: {
      if (!root.currentData)
        return 0;
      // Open along a vertical bar: its start or end held where it opened
      if (root._openLength > 0 && isFinite(placement.growth.pinned))
        return root.growth === "down" ? placement.growth.pinned : placement.growth.pinned - mainPopup.boxLength;
      const start = root.barConfig.vertical ? root.anchorRect.y : root.anchorRect.x;
      const length = root.barConfig.vertical ? root.anchorRect.height : root.anchorRect.width;
      return start + (length - mainPopup.boxLength) / 2;
    }
    readonly property real boxStart: root.place.start
    // Room the box takes past its content: to an island's ends, or from
    // stroke to stroke when it joins both
    readonly property real boxGrow: root.place.grow
    readonly property real boxEnd: root.place.end
    // Where the surface is drawn along the bar, the box animating to its
    // place (see shownBoxStart)
    readonly property real shownAlongPos: root.drawnBoxStart - surface.startMargin

    // Where the surface sits, in bar-window coordinates
    readonly property real barX: {
      if (!root.currentData)
        return 0;
      if (root.barConfig.left) {
        return root.surfaceFrom - surface.backfill;
      } else if (root.barConfig.right) {
        // Mirror of the left case: measured from the bar's outer edge,
        // not relative to the anchor (tray icons are narrower than modules)
        return root.barWindowThickness - root.surfaceFrom + surface.backfill - surface.implicitWidth;
      } else {
        return mainPopup.shownAlongPos;
      }
    }

    readonly property real barY: {
      if (!root.currentData)
        return 0;
      if (root.barConfig.top) {
        return root.surfaceFrom - surface.backfill;
      } else if (root.barConfig.bottom) {
        return root.barWindowThickness - root.surfaceFrom + surface.backfill - surface.implicitHeight;
      } else {
        return mainPopup.shownAlongPos;
      }
    }

    // Only the surface takes input; a detached one only its box. Its
    // surface reaches back over the bar (and the strip it slides through),
    // and over a bar (niri, sway) the window would take the pointer from
    // the widget that opened it, which closes it and opens it again
    mask: Region {
      item: surface.detached ? boxArea : surface
    }
    Item {
      id: boxArea
      x: root.boxRect.x
      y: root.boxRect.y
      width: root.boxRect.width
      height: root.boxRect.height
    }

    // Across the bar, from the screen's edge to past the box and the room
    // it may grow into (see spareDepth). On a bottom or right bar the
    // window instead takes the screen's whole depth: one growing there
    // would also have to move, and the compositor shows a resize a frame
    // or more before the move, flashing the new size in the old place
    // (switching in place to taller content). At a fixed size it never does.
    // So does a top bar's: a submenu longer than the box stretches it away
    // from the bar, and a window growing while it shows is drawn for a
    // frame with its old contents squeezed into the new size
    readonly property bool wholeDepth: root.spareBefore || !root.barConfig.vertical
    readonly property real _barNear: root.barConfig.vertical ? (root.barConfig.right ? root.screen.width - barOrigin.x - root.barWindowThickness : barOrigin.x) : (root.barConfig.bottom ? root.screen.height - barOrigin.y - root.barWindowThickness : barOrigin.y)
    readonly property real depth: wholeDepth ? (root.barConfig.vertical ? root.screen.width : root.screen.height) : _barNear + root.surfaceFrom - surface.backfill + (root.barConfig.vertical ? surface.implicitWidth : surface.implicitHeight) + root.spareDepth
    implicitWidth: root.barConfig.vertical ? depth : 0
    implicitHeight: root.barConfig.vertical ? 0 : depth

    // What's left of the screen for the content, as drawn: along the bar
    // and across it, less the deepest the popout could attach there whatever
    // its length (EdgePlacement.room, not attachAt, which follows the box's
    // length) and the box's chrome (the popout's Size fits it into this,
    // BarPopouts._layout). A submenu's stretch (slot.stretchAcross) is left
    // out: it follows the box, and so the zoom
    readonly property var contentRoom: {
      const depth = placement.room.across - surface.contentInset * 2;
      const length = placement.room.along - surface.contentInset * 2;
      return {
        "width": root.barConfig.vertical ? depth : length,
        "height": root.barConfig.vertical ? length : depth
      };
    }
    // How much more the box can grow before it meets what's on the
    // screen's far side (along a vertical bar, its ends'), in the
    // content's px (it's drawn at the zoom). Content that grows on its own
    // reads it through its window: StyledComboEntry opens its list inline
    // here, no taller than this
    readonly property real popoutRoom: (root.barConfig.vertical ? placement.room.along - root.targetBoxHeight : placement.room.across - root._boxDepth) / root.zoom
    // The surface in this window: where it is in the bar's, moved by where
    // the bar is on the screen
    readonly property real surfaceX: barOrigin.x - windowOrigin.x + barX
    readonly property real surfaceY: barOrigin.y - windowOrigin.y + barY
  }

  EdgeSurface {
    id: surface
    // In whichever window shows the popout
    parent: mainPopup.contentItem
    x: mainPopup.surfaceX
    y: mainPopup.surfaceY
    width: implicitWidth
    height: implicitHeight

    geometry: placement
    submenu: slot
    screenName: root.screen?.name ?? ""
    windowShown: root.window.visible
    animateShape: still.settled
    // Once its pill has grown out to carry it
    active: still.showing && !root.isClosing && root.claimed && placement.stretchReady
    // Where the bar window is on screen (null until known): the surface is
    // at (barX, barY) in its coordinates, in either window
    readonly property var barOrigin: root.barWindow?.screenOrigin ?? null
    boxWidth: root.shownBoxWidth + (root.barConfig.vertical ? 0 : root._endTakenShift - root._startTakenShift)
    // A submenu's stretch: along the bar on a vertical one, away from it
    // on a horizontal one
    boxHeight: root.shownBoxHeight + slot.shownStretchTop + slot.shownStretchBottom + (root.barConfig.vertical ? root._endTakenShift - root._startTakenShift : 0)
    // A detached box slides in from off the screen, over the bars, its
    // window edge on the screen edge (slideDistance)
    detachedOffset: root.slideDistance

    // The content keeps its target size while the box animates to it,
    // hung from the box's start along the bar and from its bar side
    // across it, and cut to the box
    Item {
      id: clipBox
      anchors.fill: parent
      clip: true

      ZoomLoader {
        id: loader
        // Merged (a pill bar showing no pills), the content starts past
        // where the pills would be
        readonly property real barSide: surface.contentInset + root.pillClearance
        // Along the bar, where it wants to be (root.place's
        // contentStart), however far the box grows past it either side
        readonly property real along: surface.contentInset + root.place.contentStart + placement.anchorShift.value + root._startCarry.value + root._contentCarry.value - root.drawnBoxStart
        // Laid out at its own size and drawn zoomed from its top left,
        // so the drawn pair places it
        width: mainPopup.contentWidth
        height: mainPopup.contentHeight
        zoom: root.zoom
        x: root.barConfig.left ? barSide : root.barConfig.right ? clipBox.width - barSide - mainPopup.drawnWidth : along
        y: root.barConfig.top ? barSide : root.barConfig.bottom ? clipBox.height - barSide - mainPopup.drawnHeight : along
        opacity: still.contentOpacity

        active: root.occupied
        asynchronous: false

        onActiveChanged: root._loadContent()

        onLoaded: {
          if (item) {
            if (root.currentData) {
              for (let key in root.currentData) {
                // A module's `properties` was set, filled, at setSource
                if (key === "properties" && OverlayConfig.moduleInfo(root.currentData.name) !== null)
                  continue;
                if (item.hasOwnProperty(key)) {
                  // Content may derive one itself (a readonly property):
                  // skip it rather than abort
                  try {
                    item[key] = root.currentData[key];
                  } catch (e) {}
                }
              }
            }
            root._layOut(item);
          }
          root._payloadApplied = true;
          root.updateDismissTimer();
        }
      }

      // The content switched away from, held where it was along the bar
      // while the box glides on
      SwitchStill {
        id: still
        contentReady: root.contentReady
        occupied: root.occupied
        zoom: root.zoom
        snapshot: () => ({
              "start": root.shownBoxStart,
              "width": root.shownBoxWidth,
              "height": root.shownBoxHeight,
              "along": surface.contentInset + root.place.contentStart + placement.anchorShift.value + root._contentCarry.value - (placement.boxRestShift.start + placement.anchorShift.start)
            })
        readonly property real along: (held?.along ?? 0) + root._startTakenShift - root.drawnBoxStart
        x: root.barConfig.left ? loader.barSide : root.barConfig.right ? clipBox.width - loader.barSide - width : along
        y: root.barConfig.top ? loader.barSide : root.barConfig.bottom ? clipBox.height - loader.barSide - height : along
      }
    }
  }
}
