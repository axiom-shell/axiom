pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.reusable

// The note for a body with nothing yet: a round accent badge holding an
// hourglass over "Coming soon", and no other text. It has no properties; it
// places itself centred in its parent, which fills the body. An EntryPage's
// coming-soon tab shows one.
Item {
  id: root

  anchors.centerIn: parent
  implicitWidth: column.implicitWidth
  implicitHeight: column.implicitHeight

  ColumnLayout {
    id: column
    anchors.fill: parent
    spacing: Widget.spacing

    Rectangle {
      Layout.alignment: Qt.AlignHCenter
      Layout.preferredWidth: Widget.px(64)
      Layout.preferredHeight: Widget.px(64)
      radius: width / 2
      color: Style.accentWash

      StyledIcon {
        anchors.centerIn: parent
        text: "hourglass_empty"
        size: "xl"
        tone: "accent"
      }
    }

    StyledText {
      Layout.alignment: Qt.AlignHCenter
      role: "title"
      text: I18n.tr("Coming soon")
    }
  }
}
