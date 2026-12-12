pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services.core
import qs.components.methods
import qs.components.surfaces.wallpaper.design

// The layouts editor on a screen layout (a ScreenLayoutEditor's draft:
// the desktop's, the lock screen's, the greeter's): its modules on the
// grid that fits the screen it's edited on at its card size, inside that
// screen's outline; other monitors fit their own, the modules keeping to
// their nearest edge. DesktopTarget, LockscreenTarget and GreeterTarget
// name it and hand in its editor and field groups.
EditTarget {
  id: root

  // The ScreenLayoutEditor being edited
  required property var screenEditor
  // What it is: over its fields in TargetSettings, the desktop's in its monitor popdown (DesktopMonitorForm)
  property string description: ""
  // Its layout's own fields in groups (`x-group`), for TargetSettings
  required property var fieldGroups
  readonly property var layout: root.screenEditor.localLayout
  readonly property var grid: root.screenEditor.grid
  // The fit line for a layout fitted to each monitor, "" without one
  readonly property string stretchText: !root.layout ? "" : root.screenEditor.shrunk ? root.shrinkText : I18n.tr("{0} × {1} units on {2}; modules keep to their nearest edge on other monitors", root.grid.cols, root.grid.rows, root.screenEditor.screen?.name ?? "")
  // When its modules don't fit the screen at their Card size
  readonly property string shrinkText: root.shrinkClause(root.screenEditor.shrunkTo, root.screenEditor.screen?.name ?? "") + " · " + I18n.tr("Move modules closer together or lower Card size")

  settingsTitle: I18n.tr("Screen settings")
  editor: root.screenEditor.layout
  sizing: root.layout?.sizing ?? null
  // To its screen (the editor's fitScale)
  sizingFit: root.layout ? ({
      "screen": root.screenEditor.screen?.name ?? "",
      "scale": root.screenEditor.fitScale,
      "capped": false,
      "card": null
    }) : null
  modules: root.layout ? root.layout.modules : null
  // The whole screen it's edited on, round the grid at its card size
  // (ScreenLayoutEditor.lattice)
  fitBox: root.screenEditor.lattice && root.screenEditor.screen ? GridPlacement.layoutScreenBox(root.screenEditor.lattice, root.screenEditor.insets, root.screenEditor.screen.width, root.screenEditor.screen.height) : ({
      "x": 0,
      "y": 0,
      "w": root.grid.cols,
      "h": root.grid.rows
    })
  // The screen as it really shows: at the shrunk step while the modules
  // don't fit it at their Card size (the units they are drawn in), else the
  // frame itself. The frame and the modules never follow it
  backdropBox: root.screenEditor.shrunk && root.screenEditor.screen ? GridPlacement.layoutScreenBox(root.screenEditor.arrangement, root.screenEditor.insets, root.screenEditor.screen.width, root.screenEditor.screen.height) : root.fitBox
  // The arranged grid, unstretched: the card, gap and content zoom the
  // screen really shows
  realGrid: root.screenEditor.arrangement ? ({
      "unit": root.screenEditor.arrangement.unit,
      "gap": root.screenEditor.arrangement.gap,
      "zoom": root.screenEditor.arrangement.zoom
    }) : null
  // The layout's background (OverlayConfig.screenBackground: its source,
  // colour, blur and Dim, in fractions)
  readonly property var layoutBackground: OverlayConfig.screenBackground(root.layout)
  // It, on the wallpaper the screen shows (the login screen shows the one
  // exported from it: GreeterManager)
  backdrop: Component {
    ScreenBackground {
      anchors.fill: parent
      source: root.layoutBackground.source
      color: root.layoutBackground.color
      wallpaper: root.screenEditor.screen ? ThemeManager.wallpaperFor(root.screenEditor.screen.name) : ""
      blur: root.layoutBackground.blur
      blurAmount: root.layoutBackground.blurAmount
      dim: root.layoutBackground.dim
    }
  }
  screenSize: root.screenEditor.screen ? ({
      "width": root.screenEditor.screen.width,
      "height": root.screenEditor.screen.height
    }) : null
  barInsets: root.screenEditor.insets
  screenBox: root.layout ? ({
      "x": 0,
      "y": 0,
      "w": root.grid.cols,
      "h": root.grid.rows
    }) : null
  fitText: root.stretchText
  editable: root.layout !== null
  // Show on screen (the editor's startPreview): not for a draft that already
  // shows live (`previewSection`)
  canPreview: root.screenEditor.previewSection === ""
  previewing: root.screenEditor.previewing

  function togglePreviewing() {
    root.screenEditor.startPreview();
  }
}
