pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Wayland

import qs.config
import qs.services.compositor
import qs.services.system
import qs.services.ui
import qs.components.methods
import qs.components.methods.placement
import qs.components.methods.chrome
import qs.components.hosts.chrome
import qs.components.hosts.popout
import qs.components.hosts.window
import qs.components.reusable

// One screen's notification toasts (shell/Notifications builds one per
// screen of NotificationsConfig.screen): an edge, a place along it and a
// gap, as the OSD's and the dock's. Detached they're cards in a window
// over the free area; attached, rows of one box grown out of the border
// or a bar (an EdgePopout). Newest at the stack's start, the rest gliding
// along as toasts come and go; they slide in from and out to one edge
// (the placement engine's slide edge). They rank under every popout (PopoutGeometry):
// one shown over them hides them until it closes, their timers paused; and
// over a dock: a dock under them gives way until they've gone
// (PopoutGeometry.rankAgainst).
Scope {
  id: root

  required property ShellScreen screen
  readonly property string screenName: root.screen?.name ?? ""

  // A toast the user closed here: the host closes it on every screen
  signal userClosed(var notification)
  // A toast is gone from this stack
  signal dropped(var notification)

  // The toasts, newest first: { key, notification, uid }. One stays while
  // it leaves, until it's out of sight.
  property var toasts: []
  property int _serial: 0
  // key -> its ToastItem while it's built, as a card and as a row of the
  // attached box (both while the stack switches between them)
  property var _cards: ({})
  property var _rows: ({})
  // key -> its height
  property var _heights: ({})
  // Keys leaving, and the slot and footprint each had as it started to
  property var _leaving: ({})

  readonly property int spacing: Widget.padding
  // A toast's tallest (ToastItem.maxHeight), and the height a toast not
  // drawn yet counts as: its claim is decided before any toast draws, on
  // a footprint at least as large as the toasts will be, so it never
  // grows into a popout once they show (it only shrinks to fit them).
  // Grown under a popout after showing, the claim yielded inside the
  // attached box's show (its rows' heights arriving as it loaded), a
  // binding loop that left the box open over the popout.
  readonly property int toastMaxHeight: Widget.px(260)
  // A toast's drawn height; until it draws it counts at its tallest
  // (toastMaxHeight)
  function _heightOf(key) {
    return root._heights[key] ?? root.toastMaxHeight;
  }
  readonly property int count: root.toasts.length
  readonly property bool showing: root.count > 0

  // A fullscreen window on its screen now (quietFullscreen)
  readonly property bool fullscreenNow: CompositorManager.hasFullscreen(root.screenName)
  // Over a fullscreen window nothing else shows: the stack sits on the
  // whole screen, its gaps from the screen's edges. Showing toasts jump
  // there and back at once, as an EdgePopout does (`jump`), the cards not
  // gliding (`jump.jumping`), and likewise as the auto-hiding bars on its
  // screen go out of place or back.
  property JumpLatch _jumpLatch: JumpLatch {
    id: jump

    screen: root.screen
    occupied: root.showing
    active: root.showing
    fullscreenNow: root.fullscreenNow
  }
  readonly property bool fullscreen: jump.fullscreen

  // One box out of its edge (NotificationsConfig.detached off); over a
  // fullscreen window it's held off the bare edge, as every EdgePopout
  readonly property bool attached: !NotificationsConfig.detached

  // -- Toasts --

  function show(notification) {
    if (!ShellManager.showsOn(root.screen, NotificationsConfig.screen))
      return;
    const critical = NotificationManager.urgencyOf(notification) === NotificationUrgency.Critical;
    if (NotificationsConfig.quietFullscreen && root.fullscreenNow && !critical)
      return;
    // Make room: the oldest go
    const staying = root.toasts.filter(t => root._leaving[t.key] === undefined);
    staying.slice(NotificationsConfig.maxToasts - 1).forEach(t => root.hide(t.key));
    if (!root.showing)
      root._heldSlideEdge = placement.slideEdge;
    root._serial += 1;
    root.toasts = [
      {
        "key": "t" + root._serial,
        "notification": notification,
        "uid": NotificationManager.uidOf(notification)
      }
    ].concat(root.toasts);
  }

  // Hides a toast (it stays in the history)
  function hide(key) {
    if (root._leaving[key] !== undefined)
      return;
    const slot = placement.slots[key];
    if (!slot)
      return;
    root._leaving = Utils.withEntry(root._leaving, key, {
      "slot": slot,
      "footprint": placement.footprints[key]
    });
    const item = (root.attached ? root._rows : root._cards)[key];
    if (item)
      item.dismiss(slot);
    else
      root._drop(key);
  }

  // Hides every toast of a notification
  function hideNotification(notification) {
    root.toasts.filter(t => t.notification === notification).forEach(t => root.hide(t.key));
  }

  function _drop(key) {
    const notification = root.toasts.find(t => t.key === key)?.notification ?? null;
    root.toasts = root.toasts.filter(t => t.key !== key);
    root.dropped(notification);
    root._leaving = Utils.withEntry(root._leaving, key, undefined);
    root._heights = Utils.withEntry(root._heights, key, undefined);
  }

  // -- Layout --

  // The stack as one set request (the placement engine's `slots`,
  // `footprints`, window and slide edge, EdgePlacement): its staying toasts
  // newest first, each a row of the box in its axes (`length` along the edge,
  // `depth` across), at their tallest until they draw (_heightOf). With none
  // staying, the empty stack at its start (`empty`, 0 long), and the toast to
  // come while nothing shows (`next`)
  EdgePlacement {
    id: placement
    screen: root.screen
    surfaceKind: "toast"
    edge: NotificationsConfig.edge
    detached: NotificationsConfig.detached
    bare: !root.attached && root.fullscreen
    owner: root.claim.key
    inOverlayLayer: slot.inOverlayLayer
    claim: root.claim
    position: NotificationsConfig.position
    gap: NotificationsConfig.gap
    spacing: root.toasts.some(t => root._leaving[t.key] === undefined) ? root.spacing : 0
    toastSlideEdge: root.showing ? root._heldSlideEdge : (NotificationsConfig.motionStyle === "slide" && NotificationsConfig.motionDirection !== "auto" ? {
        "edgeName": NotificationsConfig.motionDirection
      } : null)
    contentRows: {
      const rowOf = (id, height) => placement.vertical ? {
          "id": id,
          "length": height,
          "depth": NotificationsConfig.width
        } : {
          "id": id,
          "length": NotificationsConfig.width,
          "depth": height
        };
      const staying = root.toasts.filter(t => root._leaving[t.key] === undefined);
      if (staying.length > 0)
        return staying.map(t => rowOf(t.key, root._heightOf(t.key)));
      return root.showing ? [rowOf("empty", 0)] : [rowOf("empty", 0), rowOf("next", Widget.px(80))];
    }
  }
  // The edge toasts slide from, picked while the stack is empty (the
  // engine's pick, or the one NotificationsConfig asks for) so it stays one
  // for all of them: the toast set asks it while showing
  property var _heldSlideEdge: null
  // The rows' length at rest, a leaving one's gone (the attached box's claim)
  readonly property real restLength: root.toasts.filter(t => root._leaving[t.key] === undefined).reduce((sum, t) => sum + root._heightOf(t.key), 0)

  // The window's slide-side margin: read from the insets, not the rows; held
  // while a toast shows
  property ClosedLatch _slideMargin: ClosedLatch {
    source: placement.window.margins[placement.slideEdge.edgeName]
    closed: !root.showing || jump.snapping
  }

  // Its place among the popouts (PopoutManager): under all of them
  // but a dock, so one shown over it hides it (`covered`) until it closes,
  // and one arriving under one waits (a dock under it gives way instead,
  // PopoutGeometry.resolve). Its footprint
  // counts toasts not drawn yet at their tallest (_heightOf); attached it is
  // the box's own at rest (restContentSize); while no toast stays, the empty stack's box, one rect that overlaps nothing, so the claim stays granted while the last toasts leave.
  property PopoutClaim claim: PopoutClaim {
    key: "toasts:" + root.screenName
    kind: "toast"
    screen: root.screenName
    edge: ScreenEdge.name(NotificationsConfig.edge)
    resident: true
    occupied: root.showing
    wanted: root.showing && placeOnScreen.settled
    footprint: root.attached && root.restLength > 0 ? box.claim.footprint : placement.footprint
  }
  // Its toasts show only while the claim is granted: under a popout
  // (yielded), or not yet placed among them (a toast just come), they
  // wait out of sight, drawing nothing and taking no input, their timers
  // paused
  readonly property bool covered: !root.claim.granted

  // Whether a showing toast offers a reply: its window takes the keyboard
  // when clicked
  readonly property bool replyable: root.toasts.some(t => t.notification?.hasInlineReply ?? false)

  // -- The detached window --

  // The free area: anchored to every side, its margins the placement
  // answer's (EdgePlacement.window: inside what the bars, border and other
  // panels reserve, the whole screen over a fullscreen window). Its input
  // mask is the toasts' box, so it takes no clicks elsewhere.
  PanelWindow {
    id: area
    screen: root.screen
    // Always mapped: it lends NotificationManager its image host
    // (LayerSlot: maps again if a window ordered before it, the page over a
    // fullscreen window, lands over it)
    visible: slot.shown
    LayerSlot {
      id: slot
      window: area
    }
    color: "transparent"
    anchors {
      top: true
      bottom: true
      left: true
      right: true
    }
    margins {
      top: placement.slideEdge.edgeName === "top" ? root._slideMargin.value : placement.window.margins.top
      bottom: placement.slideEdge.edgeName === "bottom" ? root._slideMargin.value : placement.window.margins.bottom
      left: placement.slideEdge.edgeName === "left" ? root._slideMargin.value : placement.window.margins.left
      right: placement.slideEdge.edgeName === "right" ? root._slideMargin.value : placement.window.margins.right
    }
    WlrLayershell.layer: slot.layer
    readonly property string layerNamespace: "axiom-notifications"
    WlrLayershell.namespace: area.layerNamespace
    WlrLayershell.keyboardFocus: root.replyable && !root.attached ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: placement.window.exclusion === "ignore" ? ExclusionMode.Ignore : ExclusionMode.Normal
    exclusiveZone: 0
    focusable: false

    readonly property point origin: placeOnScreen.placed
    LayerOrigin {
      id: placeOnScreen
      window: area
      layer: slot.layer
    }

    mask: Region {
      item: root.attached || !root.showing || root.covered ? null : bounds
    }

    // Every toast's box, for the input mask
    Item {
      id: bounds
      readonly property var _boxes: root.toasts.map(t => root._cards[t.key]).filter(i => i && i.visible)
      readonly property bool _any: bounds._boxes.length > 0
      x: bounds._any ? Math.min(...bounds._boxes.map(i => i.x)) : 0
      y: bounds._any ? Math.min(...bounds._boxes.map(i => i.y)) : 0
      width: bounds._any ? Math.max(...bounds._boxes.map(i => i.x + i.width)) - x : 0
      height: bounds._any ? Math.max(...bounds._boxes.map(i => i.y + i.height)) - y : 0
    }

    // Where NotificationManager renders images to cache them: grabbing
    // needs an item in a window. The first stack lends it; another takes
    // over if that one goes.
    Item {
      id: imageHost
      x: 1
    }

    // Detached, each toast a card at its place, its fill drawn by the
    // backing window while that backs it
    Repeater {
      model: ScriptModel {
        values: root.attached ? [] : root.toasts
        objectProp: "key"
      }

      ToastItem {
        id: toastCard
        required property var modelData
        readonly property string key: toastCard.modelData.key
        // Its member's slot, the one it had as it started to leave (none
        // while it is torn down after it is dropped)
        readonly property var toastSlot: root._leaving[toastCard.key]?.slot ?? placement.slots[toastCard.key]
        readonly property point place: toastCard.toastSlot ? Qt.point(toastCard.toastSlot.x - area.origin.x, toastCard.toastSlot.y - area.origin.y) : Qt.point(0, 0)
        // Where its slide in from off the screen crosses the bars: the part
        // over them it draws itself, the part past them the backing window
        // fills (PlacementEngine.overBarsOf, split from its own footprint)
        readonly property var overBars: PlacementEngine.overBarsOf({
          "result": placement.result,
          "docks": placement.dockFootprints,
          "footprint": root._leaving[toastCard.key]?.footprint ?? placement.footprints[toastCard.key]
        })

        notification: toastCard.modelData.notification
        uid: toastCard.modelData.uid
        motionStyle: NotificationsConfig.motionStyle
        hiddenShift: toastCard.toastSlot?.hidden ?? Qt.point(0, 0)
        maxHeight: root.toastMaxHeight
        width: implicitWidth
        height: implicitHeight
        screenName: root.screenName
        covered: root.covered
        backed: BlurManager.backsOn(root.screen, slot.inOverlayLayer) && placeOnScreen.origin !== null
        ownFillRect: toastCard.overBars ? PopoutGeometry.offset([toastCard.overBars.over], {
          "x": -(area.origin.x + toastCard.x),
          "y": -(area.origin.y + toastCard.y)
        })[0] : null

        x: toastCard.place.x
        y: toastCard.place.y
        // Glides as the stack reflows; not on arrival, which slides it in,
        // nor as it jumps over a fullscreen window or back (jump.jumping)
        property bool _placed: false
        Glide on y {
          enabled: toastCard._placed && !jump.jumping
          duration: Appearance.animNormal
        }

        Component.onCompleted: {
          root._cards = Utils.withEntry(root._cards, toastCard.key, toastCard);
          root._heights = Utils.withEntry(root._heights, toastCard.key, toastCard.height);
          Qt.callLater(() => toastCard._placed = true);
        }
        Component.onDestruction: {
          if (root._cards[toastCard.key] === toastCard)
            root._cards = Utils.withEntry(root._cards, toastCard.key, undefined);
        }
        onHeightChanged: root._heights = Utils.withEntry(root._heights, toastCard.key, toastCard.height)
        onFinished: root._drop(toastCard.key)
        onTimedOut: root.hide(toastCard.key)
        onUserClosed: root.userClosed(toastCard.notification)

        BlurShape {
          source: toastCard.box
          kind: "rect"
          screen: root.screenName
          x: area.origin.x + toastCard.x + toastCard.shiftX
          y: area.origin.y + toastCard.y + toastCard.shiftY
          color: Style.surfacePage
          strokeColor: toastCard.strokeColor
          paintRank: PaintOrder.rankOf("toast")
          fade: toastCard.opacity
          // (out of sight, faded or slid, it blurs nothing: a covered
          // toast draws nothing)
          shown: toastCard.backed && toastCard.visible && !toastCard.gone && toastCard.opacity > 0
          clipRect: Qt.rect(area.origin.x, area.origin.y, area.width, area.height)
          overBars: toastCard.overBars
        }
      }
    }
  }

  Component.onCompleted: {
    if (!NotificationManager.imageHost)
      NotificationManager.imageHost = imageHost;
  }
  Component.onDestruction: {
    if (NotificationManager.imageHost === imageHost)
      NotificationManager.imageHost = null;
  }
  Connections {
    target: NotificationManager
    function onImageHostChanged() {
      if (!NotificationManager.imageHost)
        NotificationManager.imageHost = imageHost;
    }
  }

  // -- Attached: one box grown out of the edge --

  EdgePopout {
    id: box
    screen: root.screen
    edge: NotificationsConfig.edge
    position: NotificationsConfig.position
    paintRank: PaintOrder.rankOf("toast")
    triggerEnabled: false
    claimKey: ""
    keyboardOnDemand: root.replyable
    // Room for a full stack across a top or bottom edge, so the window
    // never grows while it shows
    maxContentDepth: placement.vertical ? NotificationsConfig.width : root.toastMaxHeight * NotificationsConfig.maxToasts
    // The box at rest, which its claim covers before its rows draw
    restContentSize: Qt.size(NotificationsConfig.width, root.restLength)

    content: Component {
      Item {
        id: rows
        // Toasts stay until they time out or are closed, hovered or not
        readonly property bool autoDismiss: false
        implicitWidth: NotificationsConfig.width
        implicitHeight: root.attachedLength
        clip: true

        // Each toast a row of the box, with a divider before all but the
        // first; a leaving one collapses as it slides toward the edge
        Repeater {
          model: ScriptModel {
            values: root.attached || box.occupied ? root.toasts : []
            objectProp: "key"
          }

          Item {
            id: row
            width: rows.width
            required property var modelData
            required property int index
            readonly property string key: row.modelData.key
            // Its member's slot, the one it had as it started to leave (none
            // while it is torn down after it is dropped)
            readonly property var toastSlot: root._leaving[row.key]?.slot ?? placement.slots[row.key]
            // Newest at the edge: first on a top edge or growing down, last else
            readonly property bool fromEnd: placement.growth.direction === "up"
            readonly property bool leaving: toast.leaving

            // Grows in from nothing and collapses as it leaves: the box's
            // length is the rows', and each row's place follows the heights
            // before it, so the box and the rows move as one
            property bool _born: false
            height: row._born && !row.leaving ? toast.implicitHeight : 0
            clip: true
            Glide on height {
              duration: Appearance.animNormal
            }
            onHeightChanged: root._rowHeights = Utils.withEntry(root._rowHeights, row.key, row.height)
            Component.onCompleted: {
              root._rowHeights = Utils.withEntry(root._rowHeights, row.key, row.height);
              Qt.callLater(() => row._born = true);
            }

            y: {
              void root._rowHeights;
              const before = root.toasts.slice(0, row.index).reduce((sum, t) => sum + (root._rowHeights[t.key] ?? 0), 0);
              return row.fromEnd ? root.attachedLength - before - row.height : before;
            }

            StyledSeparator {
              visible: row.index > 0
              backTone: "page"
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.margins: Widget.padding
              y: row.fromEnd ? parent.height - height : 0
            }

            ToastItem {
              id: toast
              width: row.width
              height: implicitHeight
              card: false
              notification: row.modelData.notification
              uid: row.modelData.uid
              motionStyle: NotificationsConfig.motionStyle
              // Out of the row's clip
              hiddenShift: row.toastSlot?.hidden ?? Qt.point(0, 0)
              maxHeight: root.toastMaxHeight
              screenName: root.screenName
              covered: root.covered

              Component.onCompleted: {
                root._rows = Utils.withEntry(root._rows, row.key, toast);
                root._heights = Utils.withEntry(root._heights, row.key, toast.implicitHeight);
              }
              onImplicitHeightChanged: root._heights = Utils.withEntry(root._heights, row.key, toast.implicitHeight)
              // (a row built again for the same toast, as the box comes
              // back, has taken its place by now)
              Component.onDestruction: {
                if (root._rows[row.key] !== toast)
                  return;
                root._rows = Utils.withEntry(root._rows, row.key, undefined);
                root._rowHeights = Utils.withEntry(root._rowHeights, row.key, undefined);
              }
              onFinished: root._drop(row.key)
              onTimedOut: root.hide(row.key)
              onUserClosed: root.userClosed(toast.notification)
            }
          }
        }
      }
    }
  }
  readonly property bool _attachedShowing: root.attached && !root.covered && root.toasts.some(t => root._leaving[t.key] === undefined)
  on_AttachedShowingChanged: {
    if (root._attachedShowing)
      box.show();
    else
      box.hide();
  }
  // The rows' length, a leaving one's as it collapses
  property var _rowHeights: ({})
  readonly property real attachedLength: Object.keys(root._rowHeights).reduce((sum, k) => sum + root._rowHeights[k], 0)
}
