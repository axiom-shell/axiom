pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services.core
import qs.services.ui
import qs.components.surfaces.wallpaper.design

// The layouts editor on the desktop (DesktopManager's draft of the Desktop
// section): the layout of the target picked in the detail's Monitor popdown
// (DesktopMonitorForm: all monitors, the primary monitor, or one monitor),
// fitted inside the bars and border of the screen it's laid out on. A
// monitor without a layout of its own has nothing to edit until it's given
// one.
ScreenLayoutTarget {
  id: root

  readonly property var target: DesktopManager.targets.find(t => t.key === DesktopManager.selectedTarget) ?? null

  screenEditor: DesktopManager.editor
  fieldGroups: DesktopConfig.fieldGroups
  // The wallpaper the desktop shows: its layout has no background of its own
  backdrop: Component {
    ScreenBackground {
      anchors.fill: parent
      wallpaper: root.screenEditor.screen ? ThemeManager.wallpaperFor(root.screenEditor.screen.name) : ""
    }
  }
  icon: "desktop_windows"
  // As DesktopWindow hosts its modules
  moduleHost: ({
      "kind": "desktop",
      "preview": false,
      "screen": root.screenEditor.screen?.name ?? "",
      "bare": !(root.layout?.moduleBorders ?? false)
    })
  description: I18n.tr("Modules on the desktop, under your windows. They take clicks but not typing. A monitor shows its own layout if it has one, else the primary monitor's, else the one for all monitors.")
  emptyText: root.target ? I18n.tr("{0}: give it a layout of its own to edit it here.", root.target.status) : ""
  // Nothing to set until it has a layout: the canvas's reason
  settingsHint: root.layout === null ? root.emptyText : ""
  fitText: !root.layout ? "" : !root.layout.enabled ? I18n.tr("Turned off: the desktop doesn't show it") : root.screenEditor.shrunk ? root.shrinkText : I18n.tr("{0} × {1} units, fitted to {2} × {3} px inside the bars and border; modules keep to their nearest edge on other monitors", root.grid.cols, root.grid.rows, Math.round(root.screenEditor.room.width), Math.round(root.screenEditor.room.height))
  fitWarning: root.layout !== null && (!root.layout.enabled || root.screenEditor.shrunk)
}
