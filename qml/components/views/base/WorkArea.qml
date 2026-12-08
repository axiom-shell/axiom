pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.reusable
import qs.components.content.base

// An editor's work surface: a box (`surface`, none with `embedded`, set
// only where this is its pane's only main content) with a header, an
// the hint and status under it (`hintWhenIdle` while `idle`, then the
// `status` rows; `statusLines` gives them a fixed room, `statusRoom` tall, in
// which the hint keeps its line) and a sunken well holding the work (children). The
// header's tools sit at the right in a fixed order: `undoRedo`, `tools`, then
// Save and Discard (`showActions`, `dirty`, `canSave`; signals `save` and `reset`).
// An embedded work area with no `title` draws no header at all.
// The header is a CardHeader (`icon`, `title`, `count`, `help`), the tools its
// `trailingTools`. `extras` sit just after the title (`extrasRoom` the width
// they have before the title elides); `tools` at the right.
Surface {
  id: root

  property bool embedded: false
  property string icon: ""
  property string title: ""
  property int count: -1
  property string help: ""
  property bool showActions: true
  property bool dirty: false
  property bool canSave: true
  property alias undoRedo: undoRow.data
  property alias tools: toolsRow.data
  // Controls just after the title, within `extrasRoom`
  property alias extras: header.extras
  readonly property alias extrasRoom: header.extrasRoom
  // Rows under the hint (fit, nudge, crowded widgets); each elides its own text
  property alias status: statusRow.data
  // Shown above the status while `idle`
  property string hintWhenIdle: ""
  property bool idle: false
  // While above 0, the hint and the status take exactly this many caption
  // lines, shown or not: the hint elided to one line, anything past the
  // room cut (a status row elides its own text), so the well never moves
  // as they come and go (as PreviewTile.captionLines). 0: they take what
  // they need
  property int statusLines: 0
  // That room's height, px: `statusLines` caption lines; a host whose rows
  // aren't text lines sets it
  property real statusRoom: root.statusLines * statusMetrics.lineSpacing + (root.statusLines - 1) * Widget.spacing / 2
  default property alias content: well.data

  signal save
  signal reset

  FontMetrics {
    id: statusMetrics
    font.family: Appearance.fontFamily
    font.pixelSize: Style.typeCaption
  }

  tone: "surface"
  implicitHeight: column.implicitHeight + (root.embedded ? 0 : Widget.padding * 2)

  // Embedded: no box, the pane it sits in is the same tone (`color` and
  // `outlined` return to Surface's own on leaving the state)
  states: State {
    when: root.embedded
    PropertyChanges {
      root.color: "transparent"
      root.outlined: false
    }
  }

  ColumnLayout {
    id: column
    anchors.fill: parent
    anchors.margins: root.embedded ? 0 : Widget.padding
    spacing: Widget.spacing

    CardHeader {
      id: header
      visible: !root.embedded || root.title !== ""
      icon: root.icon
      title: root.title
      count: root.count
      help: root.help
      showActions: root.showActions
      dirty: root.dirty
      canSave: root.canSave
      onSave: root.save()
      onReset: root.reset()

      trailingTools: [
        RowLayout {
          id: undoRow
          visible: children.length > 0
          spacing: 0
        },
        RowLayout {
          id: toolsRow
          visible: children.length > 0
          spacing: Widget.spacing / 2
        },
        StyledSeparator {
          Layout.preferredHeight: Widget.height / 2
          Layout.preferredWidth: Style.dividerWidth
          Layout.alignment: Qt.AlignVCenter
          visible: root.showActions && root.dirty && (undoRow.visible || toolsRow.visible)
        }
      ]
    }

    // Never hidden (its status children would read hidden and it would stay so): with nothing showing, a negative margin takes back the gap the column puts after it
    Item {
      id: statusBox
      Layout.fillWidth: true
      Layout.preferredHeight: root.statusLines > 0 ? root.statusRoom : statusColumn.implicitHeight
      Layout.bottomMargin: root.statusLines > 0 || root.idle && root.hintWhenIdle !== "" || statusRow.visibleChildren.length > 0 ? 0 : -Widget.spacing
      clip: root.statusLines > 0

      ColumnLayout {
        id: statusColumn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 0

        StyledText {
          id: hint
          visible: root.hintWhenIdle !== "" && (root.idle || root.statusLines > 0)
          // With a fixed room it keeps its line while not idle, blank: the rows under it stay put
          opacity: root.idle ? 1 : 0
          Layout.fillWidth: true
          role: "caption"
          tone: "muted"
          overflow: root.statusLines > 0 ? "line" : "wrap"
          text: root.hintWhenIdle
        }
        RowLayout {
          id: statusRow
          Layout.fillWidth: true
          Layout.topMargin: hint.visible && statusRow.visibleChildren.length > 0 ? Widget.spacing / 2 : 0
          spacing: Widget.spacing
        }
      }
    }

    // The well: the work sits on it
    Surface {
      id: wellBox
      Layout.fillWidth: true
      Layout.fillHeight: true
      tone: "sunken"
      clip: true

      Item {
        id: well
        anchors.fill: parent
      }
    }
  }
}
