pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.config
import qs.services.compositor
import qs.services.ui
import qs.components.methods
import qs.components.methods.chrome
import qs.components.hosts.chrome
import qs.components.hosts.popout
import qs.components.reusable
import qs.components.hosts.window

// An integrated edge menu: a Top-layer strip along the whole edge whose
// exclusive zone is arranged before everything else's (its LayerStack
// order, axiom-edge-menu: mapped before them), so it sits outermost and the
// border, bars and windows move inwards while it's open. The zone is set
// once when it opens (windows retile in one step), then the strip slides
// in; closing slides it out before the zone goes. With `frame` on, a
// rounded box runs the strip's whole length (its stroke ending the screen
// margin in from its edges, lining up with the screen border's) and the
// modules sit in it, `padding` in from its stroke. Along the edge they
// span it from its start, as the strip does (GridPlacement.menuFillsEdge,
// menuModules).
//
// Open/close and hover-loss dismissal are PopoutWrapperBase's, as for the
// popouts.
// An integrated edge menu holds no popout claim: it takes no part in
// resolving which popouts give way to which (PopoutManager's); its exclusive
// zone pushes the others inwards instead.
// It reports its zone, and takes its exclusive zone, at its depth from config
// (MenusConfig.stripDepthOf), so a module that grows draws over the windows
// and moves nothing (ScreenEdgeManager.setZone: one that moves edge or
// screen leaves nothing behind, and menus on one edge add up).
// It has no SubPopout, so Submenu rows are inert here. Its framed box
// keeps its fill and stroke in the menu window in every mode, the one
// exception to a backed chrome drawing its content only.
PopoutWrapperBase {
  id: root

  required property var menu
  required property ShellScreen screen

  readonly property int edge: MenusConfig.edgeOf(root.menu)
  readonly property bool vertical: root.edge === ScreenEdge.Left || root.edge === ScreenEdge.Right

  readonly property bool framed: root.menu.frame
  readonly property int padding: PopoutsConfig.padding
  readonly property var colors: MenusConfig.colorsOf(root.menu)
  // The frame's inset from the strip's edges (0 without one): the screen
  // margin reaches its stroke's inner edge, as the screen border's does, so
  // the two strokes line up
  readonly property int frameInset: MenusConfig.frameInsetOf(root.menu)
  // From the strip's edges to the cards: the frame and its stroke, then
  // the padding
  readonly property int pad: MenusConfig.outerPadOf(root.menu) + root.padding
  // With the screen border off, the strip's own inner stroke (with it on,
  // the border's strip inside this one draws it)
  readonly property int innerStroke: MenusConfig.innerStroke
  readonly property real edgeLength: root.vertical ? root.screen?.height ?? 0 : root.screen?.width ?? 0
  readonly property real bodyDepth: root.vertical ? (loader.item?.implicitWidth ?? 0) : (loader.item?.implicitHeight ?? 0)
  readonly property int depth: Math.ceil(root.bodyDepth + root.pad * 2 + root.innerStroke)
  // Its grid on its screen (MenusConfig.layoutOf)
  readonly property var layout: MenusConfig.layoutOf(root.menu)
  // Its card size
  readonly property int unit: root.layout.unit
  readonly property real cardGap: root.layout.gap
  // Where the modules start along the edge: its start, as it always takes
  // the whole edge (GridPlacement.menuFillsEdge), stretched along it
  readonly property real alongPos: GridPlacement.menuAlong(root.menu, root.edgeLength, root.unit, root.pad, root.pad, root.cardGap)

  // Where the modules can sit, for the layouts editor (MenuManager.frames)
  readonly property var frame: ({
      "screen": root.screen?.name ?? "",
      "startPad": root.pad,
      "endPad": root.pad,
      "across": root.pad,
      "before": 0,
      "after": root.pad + root.innerStroke,
      "reserves": true
    })

  autoDismiss: sync.autoDismiss
  dismissDelay: root.menu.close.delay
  keepAlive: panelHover.hovered || trigger.containsMouse
  window: panel

  MenuSync {
    id: sync
    host: root
    menu: root.menu
    screen: root.screen
    window: root.window
    triggerWindow: trigger
    frame: root.frame
    onWarpRequested: CompositorManager.warpCursorToLayer("axiom-edge-menu", root.screen?.name ?? "", panel.width, panel.height, loader.x + loader.width / 2, loader.y + loader.height / 2)
  }
  Component.onDestruction: ScreenEdgeManager.dropZone(root)

  // Report the space taken, for surfaces laid out against this edge
  readonly property string _edgeName: ScreenEdge.name(root.edge)
  // The strip's depth from config: its zone and exclusive zone (`depth` only
  // sizes and draws the window)
  readonly property int zoneDepth: MenusConfig.stripDepthOf(root.menu, root.screen)
  readonly property int reserved: panel.visible && !menuSlot.idle ? root.zoneDepth : 0
  readonly property var _zone: ({
      "id": "menu:" + root.menu.id,
      "kind": "menu",
      "screenName": root.screen?.name ?? "",
      "edgeName": root._edgeName,
      "size": root.reserved
    })
  on_ZoneChanged: ScreenEdgeManager.setZone(root, root._zone)

  EdgeTriggerWindow {
    id: trigger
    screen: root.screen
    slotWanted: root.menu.open.onHover
    edge: root.edge
    // On the modules, which span the whole edge as the strip does
    centre: root.edgeLength / 2
    // Not its own zone, and the strip spans the whole edge regardless of
    // the others
    zone: Math.max(0, ScreenEdgeManager.sceneOn(root.screen?.name ?? "").edges[root._edgeName].menuZone - root.reserved)
    startInset: 0
    endInset: 0
    triggerLength: sync.triggerLength(root.vertical, root.pad, root.edgeLength)
    onTriggered: root.show()
  }

  PanelWindow {
    id: panel
    screen: root.screen
    // Mapped only while open: the zone (and the windows moving) goes with
    // it; once the windows before it in the stack have mapped
    visible: menuSlot.shown
    LayerSlot {
      id: menuSlot
      window: panel
      wanted: root.occupied && loader.status === Loader.Ready
      // Where map order alone stacks: mapped from the start, a pixel deep,
      // reserving nothing while closed, so opening never maps it after
      // the bars and border it pushes inwards
      held: true
    }
    color: "transparent"

    WlrLayershell.layer: menuSlot.layer
    readonly property string layerNamespace: "axiom-edge-menu"
    WlrLayershell.namespace: panel.layerNamespace
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: menuSlot.idle ? 0 : root.zoneDepth
    // No input while idle (LayerSlot.held)
    mask: menuSlot.idle ? panel._noInput : null
    property Region _noInput: Region {}

    anchors {
      top: root.edge === ScreenEdge.Top || root.vertical
      bottom: root.edge === ScreenEdge.Bottom || root.vertical
      left: root.edge === ScreenEdge.Left || !root.vertical
      right: root.edge === ScreenEdge.Right || !root.vertical
    }

    implicitWidth: root.vertical ? (menuSlot.idle ? 1 : root.depth) : 0
    implicitHeight: root.vertical ? 0 : (menuSlot.idle ? 1 : root.depth)

    // Where the window is on screen: the blur window draws the strip's
    // fill (BlurManager) from there, as it slides
    LayerOrigin {
      id: placeOnScreen
      window: panel
      layer: menuSlot.layer
      edge: root.edge
    }
    readonly property bool backed: BlurManager.backsOn(root.screen, menuSlot.inOverlayLayer) && placeOnScreen.origin !== null
    // Its top-left on its screen, or null while unknown (a wallpaper
    // picker's click point)
    readonly property var screenOrigin: placeOnScreen.origin

    SlideAnimation {
      id: slide
      anchors.fill: parent
      visible: !menuSlot.idle
      active: root.isOpen
      slideFromLeft: root.edge === ScreenEdge.Left
      slideFromRight: root.edge === ScreenEdge.Right
      slideFromTop: root.edge === ScreenEdge.Top
      slideFromBottom: root.edge === ScreenEdge.Bottom

      // One item, since the slide's content takes items only
      Item {
        anchors.fill: parent

        HoverHandler {
          id: panelHover
        }

        // The strip, in the border's colours: the screen frame grown by the
        // menu (without a frame, the menu's own background)
        Rectangle {
          id: strip
          anchors.fill: parent
          color: panel.backed ? "transparent" : Style.edgeFill(root.framed ? Style.surfacePage : root.colors.fill, BlurManager.opaqueOn(root.screen))

          BlurShape {
            source: strip
            kind: "rect"
            color: root.framed ? Style.surfacePage : root.colors.fill
            screen: root.screen?.name ?? ""
            x: (placeOnScreen.origin?.x ?? 0) + slide.slideX
            y: (placeOnScreen.origin?.y ?? 0) + slide.slideY
            shown: panel.backed && panel.visible
            paintRank: PaintOrder.rankOf("base")
          }
        }

        // The frame: a rounded box along the whole strip
        Rectangle {
          visible: root.framed
          // Clear of the strip's inner stroke, which is at its start on a
          // right or bottom strip
          x: root.frameInset + (root.edge === ScreenEdge.Right ? root.innerStroke : 0)
          y: root.frameInset + (root.edge === ScreenEdge.Bottom ? root.innerStroke : 0)
          width: parent.width - root.frameInset * 2 - (root.vertical ? root.innerStroke : 0)
          height: parent.height - root.frameInset * 2 - (root.vertical ? 0 : root.innerStroke)
          radius: Appearance.borderRadius
          color: Style.edgeFill(root.colors.fill, BlurManager.opaqueOn(root.screen))
          border.color: root.colors.stroke
          border.width: Appearance.borderWidth
        }

        // With the screen border off, nothing inside draws the frame's stroke
        // (drawn by the backing window while it backs: its BlurShape, a
        // stroke alone over the strip's fill)
        Rectangle {
          id: borderOffLine
          visible: !Appearance.screenBorder
          color: panel.backed ? "transparent" : Style.frameStroke
          width: root.vertical ? Appearance.borderWidth : parent.width
          height: root.vertical ? parent.height : Appearance.borderWidth
          x: root.edge === ScreenEdge.Left ? parent.width - width : 0
          y: root.edge === ScreenEdge.Top ? parent.height - height : 0

          BlurShape {
            source: borderOffLine
            kind: "rect"
            color: "transparent"
            strokeColor: Style.frameStroke
            paintRank: PaintOrder.rankOf("frame")
            screen: root.screen?.name ?? ""
            x: (placeOnScreen.origin?.x ?? 0) + slide.slideX + borderOffLine.x
            y: (placeOnScreen.origin?.y ?? 0) + slide.slideY + borderOffLine.y
            shown: panel.backed && panel.visible && !Appearance.screenBorder
          }
        }

        Loader {
          id: loader
          active: root.occupied

          readonly property real across: root.pad + (root.edge === ScreenEdge.Right || root.edge === ScreenEdge.Bottom ? root.innerStroke : 0)

          x: root.vertical ? across : root.alongPos
          y: root.vertical ? root.alongPos : across

          sourceComponent: MenuBody {
            menu: root.menu
            vertical: root.vertical
            maxLength: root.edgeLength - root.pad * 2
          }

          onLoaded: root.updateDismissTimer()
        }
      }
    }
  }
}
