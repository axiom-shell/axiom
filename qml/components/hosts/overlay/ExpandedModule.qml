pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

import qs.config
import qs.components.reusable
import qs.components.methods

// A module's detail grown over its grid (ModuleGrid.expand): an ExpandFrame
// opening out of the tile or strip that asked for it to the grid less
// `inset` on every side (the modules stay dimmed beneath it), with a back
// button over content/<type>.qml (which names itself). The content sits
// at its full size from the first frame, revealed by the box rather than
// resized (as a popout's is), so it lays out once. Back, Escape or
// collapse() shrink it into where it came from; `closed` then drops it.
ExpandFrame {
  id: root

  // { type, properties, from: [x, y, w, h] px in the grid }, or null
  property var request: null
  // Where the grid is shown, handed on to the content
  property var host: ({
      "kind": "overlay"
    })
  // The whole grid in units, the content's slot (so it isn't compact)
  property var slotRect: [0, 0, 4, 4]
  // The content's padding, which the back button lines up with
  readonly property real pad: OverlayConfig.cardPad(false, false)
  // The surface's zoom (ModuleGrid.zoom); the content is drawn at it times
  // the opener's Content size (the request's `contentSize`)
  property real zoom: 1
  readonly property real _zoom: Sizing.moduleZoom(root.zoom, root._shownRequest?.contentSize ?? null)

  // The request being shown, kept through the shrink after it's dropped
  property var _shownRequest: null

  onRequestChanged: {
    if (!root.request)
      return;
    root._shownRequest = root.request;
    root.open(root.request.from ?? null);
  }

  // Dropped once it's back in the tile
  onClosed: root._shownRequest = null

  Keys.onEscapePressed: root.collapse()

  // `content/<type>.qml` at the grown box's size, scaled by the zoom
  Item {
    id: zoomHost
    width: (root.width - root.inset * 2) / root._zoom
    height: (root.height - root.inset * 2) / root._zoom
    scale: root._zoom
    transformOrigin: Item.TopLeft
    readonly property real contentZoom: root._zoom
    readonly property real drawnZoom: zoomHost.contentZoom * TextRender.zoomAt(zoomHost.parent)
    readonly property var inkHostAbove: InkHost.find(zoomHost.parent)

    RowLayout {
      id: header
      anchors.top: parent.top
      anchors.left: parent.left
      anchors.right: parent.right
      // The button's icon in line with the content's edge
      anchors.margins: Math.max(0, root.pad - Widget.spacing)
      spacing: Widget.spacing

      FlatIconButton {
        iconText: "arrow_back"
        tooltipText: I18n.tr("Back")
        onClicked: root.collapse()
      }
      Item {
        Layout.fillWidth: true
      }
    }

    Item {
      anchors.top: header.bottom
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      // Tucked up under the button's row, unless the content draws a
      // box of its own (a blurred cover) the button would sit over
      anchors.topMargin: loader.drawsBox ? 0 : -root.pad / 2

      Loader {
        id: loader
        anchors.fill: parent
        active: root._shownRequest !== null
        opacity: root.shown ? 1 : 0
        Glide on opacity {
          duration: Appearance.animNormal
        }

        // The content draws a box of its own (SlotContext.drawsBox)
        readonly property var content: loader.item
        readonly property bool drawsBox: loader.content?.drawsBox ?? false
        readonly property string componentPath: root._shownRequest?.type ? Paths.contentUrl(root._shownRequest.type) : ""
        onComponentPathChanged: {
          if (!loader.componentPath)
            return;
          // Bare (the box above is its card) but padded as a card is
          loader.setSource(loader.componentPath, {
            "properties": root._shownRequest.properties ?? {},
            "slotRect": root.slotRect,
            "embedded": true,
            "host": Object.assign({}, root.host, {
              "bare": true,
              "padded": true
            })
          });
        }
      }
    }
  }
}
