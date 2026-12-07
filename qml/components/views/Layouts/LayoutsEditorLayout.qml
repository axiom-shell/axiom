pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.components.hosts.overlay

// The layouts editor's canvas layout: the modules being edited drawn on a
// GridCanvas above the EditorInspector, filling this item (the layouts
// detail's right column, beside TargetSettings); the drag layer covers all
// of it. The two are `OverlayConfig.cardSpacing` apart.
GridDragLayer {
  id: root

  // The overlay page's card grid (BaseView.grid)
  required property OverlayGrid grid

  // The canvas and the inspector, for the caller to fill in (what's
  // edited and how it's headed: see GridCanvas, EditorInspector)
  readonly property alias canvas: canvas
  readonly property alias inspector: inspector

  // The canvas and inspector's width (BaseView.editorWidth)
  required property real mainWidth
  readonly property real canvasHeight: Math.round((root.height - OverlayConfig.cardSpacing) * 0.6)

  implicitWidth: root.mainWidth

  Item {
    width: root.width
    height: root.canvasHeight

    GridCanvas {
      id: canvas
      dragLayer: root
      // Save and Discard are the detail's
      showActions: false
    }
  }

  EditorInspector {
    id: inspector
    y: root.canvasHeight + OverlayConfig.cardSpacing
    width: root.width
    height: root.height - root.canvasHeight - OverlayConfig.cardSpacing
    dragLayer: root
  }
}
