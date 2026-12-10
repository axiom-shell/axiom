pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.ui
import qs.components.methods
import qs.components.reusable
import qs.components.hosts.overlay
import qs.components.views.base

// The layouts editor's Previews card: the selected module live, at its real
// look (its place's real size, its target's host and content zoom), zoomed to
// fit 40 % of the canvas each way, in a PreviewCorner floating over the
// canvas's top-right corner (fill the canvas with this item). With nothing
// selected, or a group, the card stays and says so; its fold is EditsManager's
// `layoutPreviewsFolded`, kept across restarts. Its module takes no input
// (clicks, hover or the wheel): it is a picture, and a button there would run.
Item {
  id: root

  // What's edited (EditTarget): its modules, real grid and module host
  required property EditTarget target
  // The editor's drag layer: its editor holds the selection
  required property var dragLayer
  // A place's real px ({ width, height }) or null (GridCanvas.realSizeOf)
  required property var realSizeOf

  readonly property var editor: root.dragLayer.editor
  // The one selected module (null: none, or a group)
  readonly property var module: root.editor.group.length === 0 ? root.editor.selectedModule() : null
  // Its real px, { width, height } (null: none selected)
  readonly property var realSize: root.module ? root.realSizeOf(root.module.place) : null
  // The zoom the module's real size fits 40 % of the canvas each way, never past it
  readonly property real zoom: root.realSize ? previewCorner.fitZoom(root.realSize) : 1

  anchors.fill: parent

  PreviewCorner {
    id: previewCorner
    title: I18n.tr("Previews")
    folded: EditsManager.layoutPreviewsFolded
    setFolded: EditsManager.setLayoutPreviewsFolded

    ColumnLayout {
      spacing: Widget.spacing

      StyledText {
        visible: root.module === null
        Layout.fillWidth: true
        text: I18n.tr("Select a module to see it live.")
        role: "caption"
        color: Style.textMuted
        overflow: "wrap"
      }

      // The module sits on the overlay's page colour, as on a real page
      ZoomFrame {
        visible: root.module !== null
        Layout.preferredWidth: root.realSize ? root.realSize.width * root.zoom : 0
        Layout.preferredHeight: root.realSize ? root.realSize.height * root.zoom : 0
        naturalWidth: root.realSize?.width ?? 0
        naturalHeight: root.realSize?.height ?? 0
        minZoom: 0.05
        takesInput: true

        Surface {
          anchors.fill: parent
          tone: "page"

          OverlaySlot {
            config: root.module
            rect: GridPlacement.rectOf(root.module?.place)
            host: root.target.moduleHost
            zoom: Sizing.moduleZoom(root.target.realGrid.zoom, root.module?.contentSize)
          }
        }
      }
    }
  }
}
