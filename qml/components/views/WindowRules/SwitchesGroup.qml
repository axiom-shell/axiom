pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.core
import qs.services.compositor
import qs.components.methods
import qs.components.reusable
import qs.components.forms

// The games popup's fields in Settings › Window rules: where Send games to a
// special workspace sends them (its on/off is the popup header's), and the
// switch's problems under them.
FieldGroup {
  id: root

  readonly property var editor: WindowRulesManager.editor
  readonly property var gamesSchema: ConfigManager.configSchema.properties.WindowRules.properties.switches.properties.gamesSpecial
  readonly property var problems: WindowRuleIssues.of(root.editor.report, "").map(issue => ({
        "level": "error",
        "text": root.editor.issueText(issue)
      }))

  SchemaPropertiesForm {
    Layout.fillWidth: true
    propertiesSchema: Utils.pick(root.gamesSchema.properties, ["special"])
    order: ["special"]
    values: root.editor.switches.gamesSpecial ?? ({})
    onEdited: (path, value) => root.editor.setSwitch(["gamesSpecial"].concat(path), value)
  }

  IssueList {
    Layout.topMargin: Style.space2
    issues: root.problems
  }
}
