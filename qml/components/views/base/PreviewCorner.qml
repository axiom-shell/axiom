pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.methods
import qs.components.reusable

// A live preview card floating over the top-right corner of a canvas's well
// (fill the well with this item): one opaque card holding a header line (the
// title, the fold button) and the content put inside it. Its `fitZoom(size)` is every preview card's fit: 40 % of the canvas each way. Folded, only a small
// button is built and the canvas under the corner stays reachable. The card
// takes presses and hover itself (`takesInput`), so none reach the canvas
// under it. The fold is the owner's (`folded`, `setFolded`: EditsManager keeps
// it across restarts).
Item {
  id: root

  // The header's title
  required property string title
  // Whether it is folded to the button, and setting it: setFolded(value)
  required property bool folded
  required property var setFolded
  // What the card holds under the header (laid out in a column)
  default property Component content

  // The zoom a preview of `size` ({ width, height } px) is drawn at to fit
  // 40 % of the canvas each way, never past 1:1 (CustomWidgetData.fitZoom)
  function fitZoom(size) {
    return CustomWidgetData.fitZoom(size, root.width * 0.4, root.height * 0.4);
  }

  anchors.fill: parent

  SquareIconButton {
    visible: root.folded
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.margins: Widget.spacing
    iconText: "preview"
    tooltipText: I18n.tr("Show the previews")
    onClicked: root.setFolded(false)
  }

  // The open panel, built only while open (folded, only the button above is)
  StreamedLoader {
    anchors.fill: parent
    wanted: !root.folded
    label: "preview corner"

    sourceComponent: Item {
      InspectorCard {
        id: box

        scrolls: false
        solid: true
        takesInput: true
        shadowed: true
        radius: Style.radius
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: Widget.spacing
        width: Math.min(root.width - 2 * Widget.spacing, Widget.padding * 2 + Math.max(headerRow.implicitWidth, body.implicitWidth))
        height: box.fullHeight

        header: RowLayout {
          id: headerRow
          Layout.fillWidth: true
          spacing: Widget.spacing

          StyledText {
            Layout.alignment: Qt.AlignVCenter
            text: root.title
            role: "label"
          }
          Item {
            Layout.fillWidth: true
          }
          SquareIconButton {
            iconText: "expand_less"
            tooltipText: I18n.tr("Hide the previews")
            onClicked: root.setFolded(true)
          }
        }

        Loader {
          id: body
          Layout.fillWidth: true
          sourceComponent: root.content
        }
      }
    }
  }
}
