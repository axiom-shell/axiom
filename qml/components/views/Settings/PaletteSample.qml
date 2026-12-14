pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services.core
import qs.components.methods
import qs.components.reusable

// The Theme integrations tile's picture: the running theme's palette as
// dots (as the onboarding's example screen shows a theme's).
Item {
  id: root

  readonly property var _preview: ThemeFamilies.previewOf(ThemeManager.themeFamilies, ThemeManager.activeTheme) ?? ({})

  enabled: false

  PaletteDots {
    anchors.centerIn: parent
    height: Widget.px(14)
    colors: root._preview.colors ?? []
  }
}
