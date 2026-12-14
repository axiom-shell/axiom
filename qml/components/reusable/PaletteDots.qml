pragma ComponentBehavior: Bound
import QtQuick
import qs.config

// A theme's colours as a row of round dots, one per colour, each as tall
// as the row: the example screen's palette, the theme picker's tiles, the
// Settings tiles' pictures. Sized by `implicitHeight` and `spacing`.
Item {
  id: root

  // The colours, as CSS strings
  property var colors: []
  property real spacing: Widget.spacing / 2

  implicitWidth: row.implicitWidth
  implicitHeight: Widget.px(10)

  Row {
    id: row

    height: root.height
    spacing: root.spacing

    Repeater {
      model: root.colors

      delegate: Rectangle {
        required property string modelData
        width: row.height
        height: row.height
        radius: width / 2
        color: modelData
      }
    }
  }
}
