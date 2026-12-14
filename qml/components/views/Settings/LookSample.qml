pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.components.reusable

// The Look & Feel tile's picture: the accents as dots, "Aa" in the UI font
// and a box corner at the shell's outer radius.
Item {
  id: root

  enabled: false

  Column {
    anchors.centerIn: parent
    spacing: Widget.spacing

    Row {
      spacing: Widget.spacing

      StyledLabel {
        anchors.verticalCenter: parent.verticalCenter
        text: I18n.tr("Aa")
        role: "display"
      }

      Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: Widget.px(28)
        height: Widget.px(28)
        radius: Style.radiusOuter
        color: Style.accentContainer
        border.color: Style.accent
        border.width: Style.hairline
      }
    }

    PaletteDots {
      anchors.horizontalCenter: parent.horizontalCenter
      colors: [Style.accent, Style.accentAlt, Style.accentContainer]
    }
  }
}
