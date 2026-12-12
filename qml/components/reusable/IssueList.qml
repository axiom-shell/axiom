pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config

// Problems found in an editor's draft, one per line (or each elided to one:
// `overflow`): an icon and the text, red for errors, amber for warnings and
// accent for info. Modelled by count, so a fresh `issues` array rebinds the
// lines instead of rebuilding them.
ColumnLayout {
  id: root

  // [{ level: "error" | "warning" | "info", text }]
  property var issues: []
  property real textSize: Style.typeBody
  // "wrap": each issue on as many lines as it needs; "line": one line
  // each, elided, the row the text's line high
  property string overflow: "wrap"

  Layout.fillWidth: true
  spacing: Widget.spacing / 2
  visible: root.issues.length > 0

  Repeater {
    model: root.issues.length

    delegate: RowLayout {
      id: issue
      required property int index
      readonly property var entry: root.issues[issue.index] ?? {
        "level": "warning",
        "text": ""
      }
      Layout.fillWidth: true
      spacing: Widget.spacing / 2

      IssueIcon {
        id: icon
        // One line each: the icon centred on the text's line, never taller
        Layout.alignment: root.overflow === "line" ? Qt.AlignVCenter : Qt.AlignTop
        Layout.maximumHeight: root.overflow === "line" ? issueText.implicitHeight : Number.POSITIVE_INFINITY
        verticalAlignment: Text.AlignVCenter
        level: issue.entry.level
        textSize: root.textSize
      }

      StyledText {
        id: issueText
        text: issue.entry.text
        tone: icon.tone
        textSize: root.textSize
        overflow: root.overflow
        Layout.fillWidth: true
      }
    }
  }
}
