pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.config
import qs.services.compositor
import qs.services.ui
import qs.components.methods
import qs.components.hosts.chrome
import qs.components.methods.chrome
import qs.components.hosts.window

// A popout that slides out of a screen edge and joins the screen border
// (or a bar on that edge) with the same connector + fillets as bar
// popouts — see AttachedSurface.qml.
//
// Open/close/queue state and hover-loss dismissal come from
// PopoutWrapperBase, the same as bar popouts. Unlike bar popouts, every
// instance owns its own state, so instantiate one per screen (Variants
// over General.screensFor(mode)) and they open independently.
//
// Content is a Component, loaded only while open (unless keepLoaded). It
// can optionally expose `autoDismiss` / `dismissDelay` / `hovered`
// exactly like bar popout content; hovering the surface or the trigger strip already
// keeps it open without the content doing anything.
//
// Usage:
//   Variants {
//     model: General.screensFor(mode)
//     delegate: EdgePopout {
//       required property ShellScreen modelData
//       screen: modelData
//       edge: ScreenEdge.Right
//       content: Component { MyPanel {} }
//     }
//   }
PopoutWrapperBase {
  id: root

  required property ShellScreen screen

  // Side of the screen to attach to (a ScreenEdge value)
  property int edge: ScreenEdge.Right
  // Position along the edge: 0-1 of the available length, plus pixels
  property real position: 0.5
  property real positionOffset: 0

  property Component content: null
  readonly property Item contentItem: loader.item as Item
  // The content's largest size across the edge, if it changes size while
  // open: the window keeps room for it, so it isn't resized (and, on the
  // bottom or right edge, moved by the compositor a frame late) each time
  property real maxContentDepth: 0
  // The content's size once it is at rest, `{width, height}` px, which its
  // footprint is placed at where it isn't yet drawn at it; null: its own
  property var restContentSize: null
  // On a top or bottom edge, content that can open submenus (an edge
  // menu's Submenu modules): the window takes the whole depth the screen
  // has across its edge, as a submenu longer than the box stretches it
  // away from its edge, and a window growing while it shows is drawn for a
  // frame with its old contents squeezed into the new size
  property bool roomForSubmenus: false
  // Keep content alive while closed (e.g. content that itself decides
  // when the popout should open)
  property bool keepLoaded: false

  // Hover strip at the very edge of the screen that opens the popout
  property bool triggerEnabled: true
  // Its length along the edge: the box's own, unless the host knows it
  // from config (an edge menu's, the same open or closed)
  property int triggerLength: root._contentAlong
  property int hoverDelay: PopoutsConfig.openDelay
  // The strip's centre along the edge in screen px (NaN: at the box's
  // `position`, EdgeTriggerWindow.centre)
  property real triggerCentre: NaN

  property bool wantsKeyboardFocus: false
  // Take the keyboard when clicked, without a focus grab (content that may
  // hold a text field, e.g. an edge menu's modules)
  property bool keyboardOnDemand: false
  property bool closeOnClickOutside: false
  // Space between the box and its content
  property real contentPadding: Appearance.borderWidth + PopoutsConfig.padding
  // A detached box (`detached`, over a fullscreen window, or past a bar it
  // doesn't grow out of) slides in from off the screen
  // (EdgePlacement.slidesFromEdge), over the bars, its window on
  // the Overlay layer. Whether it slides from the edge follows only while
  // closed, and as it jumps over a fullscreen window or back (`jump.snapping`),
  // so an open popout keeps its window when the overlay opens or its
  // edge's bar changes or goes away. Its value goes to the placement as
  // `slides`.
  // One that fades (`fade`, a detached box only) fades in where it sits.
  property ClosedLatch _fromEdge: ClosedLatch {
    source: placement.slidesFromEdge && !root.fades
    closed: !root.occupied || jump.snapping
  }
  // How far back from its attach edge its window edge lies, 0 while it
  // doesn't slide (EdgePlacement.slideDistance)
  readonly property real slideDistance: placement.slideDistance
  // Over the overlay and fullscreen windows (BlurManager.backsOn), it and
  // a submenu in its window
  readonly property bool inOverlayLayer: layerSlot.inOverlayLayer
  property color fillColor: Style.surfacePage
  property color strokeColor: Style.frameStroke
  // No box of its own drawn, only its content (AttachedSurface.hollow: a
  // tiled edge menu, whose cards draw their own tiles)
  property bool hollow: false
  // The rank its surface's BlurShape paints at (BlurShape.paintRank)
  property int paintRank: PaintOrder.rankOf("surface")
  // Off leaves the focus grab to another window (see SurfaceGroup)
  property bool grabEnabled: true
  // Other windows the grab lets input through to
  property var grabWindows: []
  // Its layer namespace
  property string layerNamespace: "axiom-edge-popout"
  // The surface's window, its layer namespace, and the box within it
  window: surfaceWindow
  // The hover strip's window (a focus grab's partner, see MenuSync)
  readonly property var triggerWindow: trigger
  readonly property rect boxInWindow: Qt.rect(boxArea.x, boxArea.y, boxArea.width, boxArea.height)
  // ...its content's top-left in the window where it rests
  readonly property point contentInWindow: Qt.point(surface.x + surface.boxRect.x + loader.x, surface.y + surface.boxRect.y + loader.y)
  // Its surface (where it slides, how far it has faded in, whether the
  // blur window backs it): what a tiled edge menu's tiles follow
  readonly property AttachedSurface surfaceItem: surface
  // Its content's top-left on the screen as it's drawn now (a submenu's
  // stretch above it left out): where a popped-out edge menu's free box
  // puts its content (MenuManager.popOut)
  function contentOnScreen() {
    const at = loader.mapToItem(null, 0, slot.shownStretchTop);
    return Qt.point(placeOnScreen.placed.x + at.x, placeOnScreen.placed.y + at.y);
  }

  // Its place among the popouts (PopoutManager), under `claimKey` (none:
  // it takes no part): it shows once granted, closes when a higher popout
  // covers it, and a `resident` one hides while covered and comes back
  property string claimKey: ""
  property string claimKind: "osd"
  property bool pinned: false
  property bool resident: false
  // Granted (or closing after it was, PopoutClaim.held)
  readonly property bool claimed: root.claimKey === "" || root.claim.held
  // In use: the pointer on it, its hover strip or what opened it, or just
  // opened or asked for again (engage()) and not let go since. A pinned
  // one ranks as its kind meanwhile, so it opens (or comes forward) over
  // what it would give way to as pinned, and drops to pinned once let go
  readonly property bool engaged: surface.hovered || trigger.containsMouse || root.anchorHovered || root._grace
  property bool _grace: false
  function engage() {
    root._grace = true;
    graceTimer.restart();
  }
  // Long enough for the pointer to reach it; leaving it ends it at once
  property Timer graceTimer: Timer {
    interval: Math.max(root.dismissDelay, 2500)
    onTriggered: root._grace = false
  }
  readonly property bool _pointerIn: surface.hovered
  on_PointerInChanged: {
    if (!root._pointerIn)
      root._grace = false;
  }
  onIsOpenChanged: {
    if (root.isOpen)
      root.engage();
  }
  property PopoutClaim claim: PopoutClaim {
    key: root.claimKey
    kind: root.claimKind
    screen: root.screen?.name ?? ""
    edge: ScreenEdge.name(root.edge)
    pinned: root.pinned && !root.engaged
    resident: root.resident
    occupied: root.occupied
    closing: root.isClosing
    // Once Hyprland has said where its window is (or a moment has passed,
    // LayerOrigin.settled): the estimate before that can be far off, so a
    // claim made from it can miss what it covers
    wanted: root.claimKey !== "" && root.isOpen && root.contentItem !== null && placeOnScreen.settled
    // What it covers on the screen, placed from its layer's rect
    // (EdgePlacement.footprint)
    footprint: placement.footprint ?? []
    onEvicted: root.hide()
    onRefused: root.hide()
  }

  readonly property bool vertical: placement.vertical

  // Held off the edge (a `detached` OSD, edge menu, launcher or window
  // switcher): a detached box at its automatic gaps from the frame lines
  // on its edge and at its ends, so it lines up with a floating bar's
  // islands, or with the windows, and `distance` (0-0.5) across the free
  // screen from its edge (SurfaceRest.detachedGaps): 0.5 centres it. Its
  // gaps are what places it, so a change of `detached` never reads them
  // before they follow.
  property bool detached: false
  property real distance: 0
  // The bar window it follows, as a widget's popout does (PopoutAnchor.window):
  // its edge's bar, not the innermost one; undefined, it follows its edge
  property var followWindow: undefined
  // The glides of that bar as its widget's anchor was taken (a widget's edge
  // menu: DetachedEdgeMenu's `anchorRect.gliding`), null for none
  property var anchorGliding: null
  // A detached box fades in where it sits instead of sliding in
  property bool fade: false
  readonly property bool fades: root.fade && placement.attachDetached
  // Over a fullscreen window, which covers the border and the bars, there's
  // nothing to join: it's detached as well, with an automatic gap unless
  // detached already (and slides under nothing, whose layer that window hides).
  // The one change an open box moves for: it jumps straight to the shape
  // and place it would open at now, with no animation (`settled` off while
  // it jumps, the latches following at `jump.snapping`).
  readonly property bool fullscreenNow: CompositorManager.hasFullscreen(root.screen?.name ?? "")
  property JumpLatch _jumpLatch: JumpLatch {
    id: jump

    screen: root.screen
    occupied: root.occupied
    active: root.isOpen
    fullscreenNow: root.fullscreenNow
    onJumpingChanged: root.settled = jump.jumping ? false : root._shown
  }
  readonly property bool _overFullscreen: jump.fullscreen
  // Placed as if the bars and the border weren't there (they're under the
  // fullscreen window): its window spans the screen, its gaps from the
  // screen's edges (EdgePlacement.bare)
  readonly property bool bare: root._overFullscreen

  // The perpendicular edges at its start and end (ScreenEdges)
  readonly property int startSide: placement.startSide
  readonly property int endSide: placement.endSide

  // Where the window's attach edge goes by default (EdgePlacement.attachBase)
  readonly property real attachBase: placement.attachBase
  // Where it goes: detached, a connector gap short of where its box goes;
  // following a bar, as that meets it; else on what reserves the edge
  // (EdgePlacement.attachAt)
  readonly property real attachAt: placement.attachAt
  // Its pill still carries its stretch (EdgePlacement.stretchDrawn), so
  // its host keeps it loaded until it has drawn back (MenuHosts)
  readonly property bool stretchDrawn: placement.stretchDrawn

  // Whether the overlay is open on its screen (DetachedEdgeMenu gives its
  // grab to the overlay's then)
  readonly property bool overlayOpen: SurfaceManager.surfaceOpenOn("overlay", root.screen)

  // Extra box depth at the attach edge that a merged box's content keeps
  // clear of the pills by
  readonly property real attachClearance: placement.attachClearance
  // What the content moves in by at the attach edge, past the box's
  // stroke and padding: the clearance, less the plain fill it joins there
  // (EdgePlacement.attachFill: the border's margin, a floating or pill
  // bar's empty depth), taken off the padding (never the stroke), so the
  // content is as far from the screen edge as from the box's other sides
  readonly property real attachExtra: root._attachExtraOf(root.attachClearance, placement.attachFill)
  function _attachExtraOf(clearance, fill) {
    return clearance - Math.min(fill, Math.max(0, root.contentPadding - Appearance.borderWidth));
  }

  // Unless detached (or on an island), it joins the perpendicular edges
  // when the box reaches them, as a bar popout pushed to an end does: flush
  // on that edge's stroke (or a pill bar's far side, a pill-bar end),
  // merging into it (EdgePlacement.drawn, SurfaceContext). Both ends joined
  // stretch the box along the whole edge.
  // The content's length along the edge, ignoring the cap (maxBoxLength),
  // which the joins are decided from: they raise the cap, so deciding from
  // the capped length would feed back into itself. Infinity for content
  // that grows to fill whatever room it's given.
  property real reachLength: root.contentItem ? (root.vertical ? root.contentItem.implicitHeight : root.contentItem.implicitWidth) : 0

  // A joining window reaches onto the perpendicular strokes (the border's,
  // a solid bar's, a pill bar's far side), so a joined end can sit on the
  // stroke's outer edge (EdgePlacement)
  readonly property real startStrokeInset: placement.startStrokeInset
  readonly property real endStrokeInset: placement.endStrokeInset
  // Length of the edge between the perpendicular edges' inner sides
  readonly property real edgeLength: placement.innerEnd - placement.innerStart
  // Where this window's edge coordinates start along the screen edge, and
  // where windows end past the perpendicular edge at its end, in them
  // (EdgePlacement.alongStart, innerEnd)
  readonly property real alongStart: placement.alongStart
  readonly property real innerEnd: placement.innerEnd
  // The least room the box keeps from each end that isn't joined: detached,
  // its gaps from the frame lines there; at a wall (another bar, a menu's
  // strip), up to where windows start; else its fillet's past the corner
  // (EdgePlacement.startInset/endInset, in this window's edge coordinates)
  readonly property real startInset: placement.startInset
  readonly property real endInset: placement.endInset
  // Where edge coordinates start in the window
  readonly property real _windowStart: root.startStrokeInset

  // The natural box centred at `position`: an end joins when the box would
  // be pushed back from that edge, or leave less than a connector gap
  // between its fillet and it (the adapter's probe)
  readonly property real naturalBox: reachLength + contentPadding * 2

  // Largest content box that fits along the edge (EdgePlacement.maxBoxLength)
  readonly property real maxBoxLength: placement.maxBoxLength
  // What the box may fill whatever its content (EdgePlacement.room)
  readonly property var room: placement.room

  // The box along the edge, in edge coordinates (0 at the perpendicular
  // edges' inner side): flush on a joined end, else centred at `position`
  // and clamped to its insets (startInset/endInset), so its fillets stay
  // on the edge; on a bar's pills or islands, as a bar popout's
  // (EdgePlacement). Both ends joined, it runs the whole edge, the content
  // centred.
  readonly property real _contentAlong: root._contentBoxSize.along
  // ...and across it, on whole pixels too: a far side between two pixels
  // drew its stroke faint, or dotted with a thin one
  readonly property real _contentAcross: root._contentBoxSize.across
  // The box for a content `width` by `height`: along and across the edge,
  // padding included
  function _boxSizeOf(width, height) {
    return {
      "along": Math.ceil((root.vertical ? height : width) + root.contentPadding * 2),
      "across": Math.ceil((root.vertical ? width : height) + root.contentPadding * 2)
    };
  }
  readonly property var _contentBoxSize: root._boxSizeOf(root.contentItem?.implicitWidth ?? 100, root.contentItem?.implicitHeight ?? 100)
  // ...and where it is once at rest (`restContentSize`), null for its own
  readonly property var _restBoxSize: root.restContentSize ? root._boxSizeOf(root.restContentSize.width, root.restContentSize.height) : null
  EdgePlacement {
    id: placement
    screen: root.screen
    claim: root.claim
    // Its box eases its own size (its content's): the pill follows it as
    // sent, not chasing it with an ease of its own
    stretchGlides: false
    edge: root.edge
    followWindow: root.followWindow
    anchorGliding: root.anchorGliding
    detached: root.detached || root._overFullscreen
    bare: root.bare
    distance: root.detached ? root.distance : 0
    slides: root._fromEdge.value ?? false
    // Its box across the edge as it draws it (the surface's boxWidth or
    // boxHeight)
    contentDepth: root._contentAcross + root.attachExtra
    // ...as deep as its content gets (maxContentDepth), so a box held off the
    // edge doesn't move as it grows
    detachedDepth: Math.max(root._contentAcross, root.maxContentDepth > 0 ? Math.ceil(root.maxContentDepth + root.contentPadding * 2) : 0)
    centre: root.edgeLength * root.position + root.positionOffset
    probeStart: placement.centre - root.naturalBox / 2
    probeLength: root.naturalBox
    // On a whole pixel: content easing its length (an OSD's) flipped a half
    // pixel every other frame
    aligned: Math.round(placement.centre - root._contentAlong / 2)
    contentLength: root._contentAlong
    // Where its box comes to rest, from the size its content comes to rest at
    restBox: root._restBoxSize ? {
      "aligned": Math.round(placement.centre - root._restBoxSize.along / 2),
      "length": root._restBoxSize.along
    } : null
    restDepth: root._restBoxSize ? root._restBoxSize.across + root._attachExtraOf(placement.restAttachClearance, placement.restAttachFill) : 0
    // The box reaches past its content for a submenu: along a side edge,
    // across a top or bottom one
    submenuStretch: ({
        "top": slot.shownStretchTop,
        "bottom": slot.shownStretchBottom
      })
    submenu: slot
    coverStart: surface.coverStart
    coverEnd: surface.coverEnd
    drawnSurfaceStart: root.surfaceStart
    drawnSurfaceLength: surface.alongLength
    // Its box has no glide of its own along the edge: a flip made as its
    // widget's rest moves is carried to its new place, any other placed at
    // once
    onBoxFlipped: (from, to, restMoved) => {
      if (!restMoved)
        return;
      root._startCarry.carry(from.start - to.start);
      root._endCarry.carry(from.end - to.end);
      root._contentCarry.carry(from.contentStart - to.contentStart);
    }
    owner: "edgePopout:" + root
    showing: root.occupied && root.contentItem !== null && root.claimed
    open: root.isOpen && root.claimed
    inOverlayLayer: root.inOverlayLayer
    origin: placeOnScreen.layerRect
    attachedSurface: surface
    opens: surfaceWindow.visible && root.claimed
  }
  readonly property var place: placement.place
  // Its box as drawn: placed, moved by its widget's glide (`anchorShift`, each
  // part by its own) and by the step of a flip it eases out (the carries)
  readonly property real boxLength: root.place.end + placement.anchorShift.end + root._endCarry.value - (root.place.start + placement.anchorShift.start + root._startCarry.value)
  // The surface (fillets included) along the edge
  readonly property real surfaceStart: root.place.surfaceStart + placement.anchorShift.start + root._startCarry.value
  property StepCarry _startCarry: StepCarry {
    settled: root.settled
  }
  property StepCarry _endCarry: StepCarry {
    settled: root.settled
  }
  property StepCarry _contentCarry: StepCarry {
    settled: root.settled
  }

  currentItem: root.contentItem

  // Set a tick after the box first shows, so it opens at its size and
  // shape and only animates after (as a bar popout's, SwitchStill.settled)
  readonly property bool _shown: surfaceWindow.visible && root.isOpen
  property bool settled: false
  on_ShownChanged: {
    if (!root._shown)
      root.settled = false;
    else
      Qt.callLater(() => root.settled = root._shown); // allowed: settle the box's first show
  }

  // -- Its submenu (SubPopout, through its SubmenuHost) --
  // Opened by a PopoutAnchor in its content (an edge menu's modules), on
  // the side of its box: away from a side edge, else towards the screen's
  // nearer half. On a top or bottom edge one with no room for its fillet
  // at the box's edge side joins the stroke the box grows from (the
  // border's, a solid bar's, a pill's or island's, stretched to its wall
  // where its fillet won't land on it), and one longer than the side
  // stretches the box: away from its edge, or along a side edge past the
  // box's ends.
  submenuHost: slot
  SubmenuHost {
    id: slot
    wrapper: root
    screen: root.screen
    popupSurface: surface
    boxRect: root.boxInWindow
    popupScreenOrigin: placeOnScreen.origin
    animate: root.settled
    geometry: placement
    windowShift: root._windowStart
  }
  // -- end submenu --
  keepAlive: surface.hovered || trigger.containsMouse || (focusGrab.active && wantsKeyboardFocus)

  EdgeTriggerWindow {
    id: trigger
    screen: root.screen
    slotWanted: root.triggerEnabled
    edge: root.edge
    position: root.position
    positionOffset: root.positionOffset
    centre: root.triggerCentre
    triggerLength: root.triggerLength
    hoverDelay: root.hoverDelay
    onTriggered: {
      root.engage();
      root.show();
    }
  }

  PanelWindow {
    id: surfaceWindow
    screen: root.screen
    visible: layerSlot.shown
    color: "transparent"

    // Overlay so the connector draws over the border or bar stroke it joins.
    // Its anchors, margins and exclusion are the placement answer's
    // (EdgePlacement.window: its edge from its attach edge, less its
    // backfill and the way it slides in, past the docks; along, onto the
    // perpendicular strokes; over a fullscreen window the whole screen). Its
    // depth is its own: the surface, its shadow and the room it keeps, past
    // the answer's box
    WlrLayershell.layer: layerSlot.layer
    readonly property string layerNamespace: root.layerNamespace
    LayerSlot {
      id: layerSlot
      window: surfaceWindow
      wanted: root.occupied && loader.status === Loader.Ready
    }
    WlrLayershell.namespace: surfaceWindow.layerNamespace
    // Its top-left on its screen, or null while unknown (a wallpaper
    // picker's click point)
    readonly property var screenOrigin: placeOnScreen.origin
    WlrLayershell.keyboardFocus: root.wantsKeyboardFocus || root.keyboardOnDemand ? (focusGrab.exclusive ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand) : WlrKeyboardFocus.None
    // The answer's exclusion (EdgePlacement.window)
    exclusionMode: placement.window?.exclusion === "ignore" ? ExclusionMode.Ignore : ExclusionMode.Normal
    exclusiveZone: 0

    // What PopoutAnchors in its content open in
    readonly property var popoutHost: root.submenu
    // Its content doesn't grow the box (a menu's cards are fixed): a
    // StyledComboEntry opens its list inline, in what scrolls around it
    // (BarPopouts' room is a number)
    readonly property var popoutRoom: null

    // Spans the whole edge; the input mask limits it to the surface.
    anchors {
      top: placement.window?.anchors.top ?? false
      bottom: placement.window?.anchors.bottom ?? false
      left: placement.window?.anchors.left ?? false
      right: placement.window?.anchors.right ?? false
    }

    readonly property string screenName: root.screen?.name ?? ""
    margins {
      top: placement.window?.margins.top ?? 0
      bottom: placement.window?.margins.bottom ?? 0
      left: placement.window?.margins.left ?? 0
      right: placement.window?.margins.right ?? 0
    }

    // The surface, or room for it at the content's largest
    readonly property real depth: {
      // (a submenu's stretch as it will be, not as it animates there)
      const surfaceDepth = (root.vertical ? surface.implicitWidth : surface.implicitHeight) - slot.shownStretchAcross + slot.stretchAcross;
      // and room for the shadow it casts (SurfaceShadow)
      // (whole pixels: the surface's depth is, its content may not be, and
      // a window flipping a pixel taller and back moved a bottom one's
      // content with it)
      // With `maxContentDepth`, at least the surface's depth at that
      // content outright: the surface's less the content's are two
      // bindings a pass apart as a part eases, which wobbled a few pixels
      // a frame, each wobble resizing the layer window (a stutter on a
      // fast monitor). Content past it (a toast stack taller than its
      // estimate) still gets its room
      const largest = root.maxContentDepth > 0 ? surface.depthFor(Math.ceil(root.maxContentDepth + root.contentPadding * 2) + root.attachExtra + (root.vertical ? 0 : slot.stretchAcross)) : 0;
      const own = Math.ceil(Math.max(surfaceDepth, largest) + surface.shadowReach);
      if (!root.roomForSubmenus || root.vertical)
        return own;
      // From this window's edge (its attach edge, less its backfill and
      // the way it slides in from) to the far edge's reserved space
      // (EdgePlacement.innerFar)
      return Math.max(own, placement.innerFar - root.attachAt + surface.backfill + root.slideDistance);
    }
    implicitWidth: root.vertical ? surfaceWindow.depth : 0
    implicitHeight: root.vertical ? 0 : surfaceWindow.depth

    // A detached one takes input on its box alone: its surface reaches
    // back over the bars (and the strip it slides through), which keep
    // their own; none until it's granted its place, or while it's given
    // it up
    mask: Region {
      item: !root.claimed ? null : placement.attachDetached ? boxArea : surface
    }

    Item {
      id: boxArea
      x: surface.x + surface.boxRect.x
      y: surface.y + surface.boxRect.y
      width: surface.boxRect.width
      height: surface.boxRect.height
    }

    FocusGrab {
      id: focusGrab
      // Its submenu's window too: a click there is inside the menu
      windows: [surfaceWindow, slot.submenu.popupWindow].concat(root.grabWindows, SurfaceManager.modalWindows)
      active: surfaceWindow.visible && root.grabEnabled && (root.wantsKeyboardFocus || root.closeOnClickOutside)

      onActiveChanged: {
        if (active)
          root.contentItem?.forceActiveFocus();
      }

      // Only a real click, never another surface's grab starting or the
      // keyboard leaving (a hover-opened keyboard popout, a prompt closing)
      onDismissed: root.hide()
    }

    // Where the window is on screen: the blur window draws the surface's
    // fill (BlurManager) from there
    LayerOrigin {
      id: placeOnScreen
      window: surfaceWindow
      edge: root.edge
      layer: layerSlot.layer
    }

    EdgeSurface {
      id: surface

      geometry: placement
      submenu: slot
      screenName: surfaceWindow.screenName
      windowShown: surfaceWindow.visible
      blurClip: placeOnScreen.screenRect
      animateShape: root.settled

      // At the attach edge of a window that may be deeper than it
      x: root.vertical ? (root.edge === ScreenEdge.Right ? surfaceWindow.width - width : 0) : root._windowStart + root.surfaceStart
      y: root.vertical ? root._windowStart + root.surfaceStart : (root.edge === ScreenEdge.Bottom ? surfaceWindow.height - height : 0)
      width: implicitWidth
      height: implicitHeight

      detachedOffset: root.slideDistance
      fade: root.fades
      // Once its pill has grown out to carry it
      // Once it knows where this one is (LayerOrigin.settled)
      active: root.isOpen && root.claimed && placement.stretchReady && placeOnScreen.settled
      boxWidth: root.vertical ? root._contentAcross + root.attachExtra : root.boxLength
      boxHeight: root.vertical ? root.boxLength : root._contentAcross + root.attachExtra + slot.shownStretchAcross
      fillColor: root.fillColor
      strokeColor: root.strokeColor
      hollow: root.hollow
      paintRank: root.paintRank

      Loader {
        id: loader
        // Across the edge it fills the box; along it, it keeps its own
        // length, where it wants to be (EdgeAttach.place's contentOffset:
        // the box can grow past it, to a joined stroke or an island's end).
        // Plain geometry, not anchors switched by `vertical`: those
        // re-evaluate one at a time when the edge changes, and QML drops
        // the anchor that briefly conflicts (top + bottom + verticalCenter)
        // for good.
        readonly property real leftMargin: root.contentPadding + (root.edge === ScreenEdge.Left ? root.attachExtra : 0)
        readonly property real rightMargin: root.contentPadding + (root.edge === ScreenEdge.Right ? root.attachExtra : 0)
        readonly property real topMargin: root.contentPadding + (root.edge === ScreenEdge.Top ? root.attachExtra : 0)
        readonly property real bottomMargin: root.contentPadding + (root.edge === ScreenEdge.Bottom ? root.attachExtra : 0)
        // (below a submenu's stretch above it, clear of one below)
        readonly property real along: root.place.contentOffset + placement.anchorShift.value + root._contentCarry.value - (placement.anchorShift.start + root._startCarry.value)
        x: root.vertical ? leftMargin : root.contentPadding + loader.along
        y: root.vertical ? root.contentPadding + loader.along + slot.shownStretchTop : topMargin + slot.shownStretchTop
        width: root.vertical ? parent.width - leftMargin - rightMargin : (root.contentItem?.implicitWidth ?? 0)
        height: root.vertical ? (root.contentItem?.implicitHeight ?? 0) : parent.height - topMargin - bottomMargin - slot.shownStretchAcross

        active: root.occupied || root.keepLoaded
        asynchronous: false
        sourceComponent: root.content

        onLoaded: root.updateDismissTimer()
      }
    }
  }
}
