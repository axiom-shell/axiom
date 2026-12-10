pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.ui
import qs.components.reusable
import qs.components.surfaces.menu
import qs.components.views.base

// The layouts editor's Previews card on a menu: the whole menu live (its
// MenuBody at its natural length, never scrolling or stretched, without its
// buttons or keys), zoomed to fit 40 % of the canvas each way, inset by the
// menu's own padding on the overlay's page colour, with the selected
// module(s) outlined. A PreviewCorner floating over the canvas's top-right
// corner (fill the canvas with this item); its fold is EditsManager's
// `layoutPreviewsFolded`, the same card as SelectedModulePreview's. Its modules
// take no input (clicks, hover or the wheel): it is a picture.
Item {
  id: root

  // The menu being edited
  required property MenuTarget target
  // The editor's drag layer: its editor holds the selection
  required property var dragLayer

  // The menu's own padding, round the body
  readonly property real pad: MenuManager.frameOf(root.target.menu).across
  anchors.fill: parent

  PreviewCorner {
    id: previewCorner
    title: I18n.tr("Previews")
    folded: EditsManager.layoutPreviewsFolded
    setFolded: EditsManager.setLayoutPreviewsFolded

    ColumnLayout {
      id: column
      spacing: Widget.spacing

      // The zoom the menu fits 40 % of the canvas each way, never past it
      readonly property real zoom: previewCorner.fitZoom({
        "width": zoomFrame.naturalWidth,
        "height": zoomFrame.naturalHeight
      })

      ZoomFrame {
        id: zoomFrame
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: zoomFrame.naturalWidth * column.zoom
        Layout.preferredHeight: zoomFrame.naturalHeight * column.zoom
        // The body and its padding at their natural size, px
        naturalWidth: body.implicitWidth + 2 * root.pad
        naturalHeight: body.implicitHeight + 2 * root.pad
        minZoom: 0.05
        takesInput: true

        Surface {
          anchors.fill: parent
          tone: "page"

          MenuBody {
            id: body
            x: root.pad
            y: root.pad
            menu: root.target.menu
            vertical: root.target.free || root.target.vertical
            free: root.target.free
            screen: root.target.screen
            maxLength: 0
            showButtons: false
          }

          // The selection's outlines, over the cards (as MenuTile's radius)
          Repeater {
            model: root.target.modules.length

            Rectangle {
              required property int index
              readonly property var card: body.cardRects[index] ?? null
              visible: card !== null && root.dragLayer.editor.isSelected(index)
              x: body.x + (card?.x ?? 0)
              y: body.y + (card?.y ?? 0)
              width: card?.width ?? 0
              height: card?.height ?? 0
              color: "transparent"
              border.color: Style.accent
              border.width: Style.focusWidth / zoomFrame.zoom
              radius: Style.radius * body.layout.zoom
            }
          }
        }
      }
    }
  }
}
