pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.ui
import qs.components.reusable
import qs.components.forms

// The layouts detail's Monitor popdown body: which of the desktop's layouts is
// edited (all monitors, the primary one, a monitor), whether it shows, and a
// monitor's own layout added or taken away; under the desktop's description.
ColumnLayout {
  id: root

  // The desktop's ScreenLayoutTarget (Layouts)
  required property var screenTarget
  readonly property var screenLayout: root.screenTarget?.layout ?? null
  // A monitor of the desktop's (not all monitors or the primary one)
  readonly property bool isDesktopMonitor: DesktopManager.isMonitorTarget(DesktopManager.selectedTarget)

  Layout.fillWidth: true
  spacing: Widget.spacing

  FieldGroup {
    title: I18n.tr("Desktop")
    description: root.screenTarget?.description ?? ""

    FormRow {
      bodyHeight: targetCombo.implicitHeight

      StyledComboEntry {
        id: targetCombo
        width: parent.width
        icon: "monitor"
        options: DesktopManager.targets.map(target => ({
              "value": target.key,
              "label": I18n.tr("{0} — {1}", target.label, target.status)
            }))
        value: DesktopManager.selectedTarget
        onPicked: value => DesktopManager.selectTarget(value)
      }
    }

    SwitchRow {
      shown: root.screenLayout !== null
      label: root.isDesktopMonitor ? I18n.tr("Show on this monitor") : I18n.tr("Show on the desktop")
      description: root.isDesktopMonitor ? I18n.tr("Off leaves this monitor's desktop empty.") : ""
      checked: root.screenLayout?.enabled ?? false
      onToggled: newValue => DesktopManager.setEnabled(newValue)
    }

    StyledTextButton {
      visible: root.isDesktopMonitor && root.screenLayout === null
      Layout.topMargin: Style.space2
      iconText: "add"
      text: I18n.tr("Give it its own layout")
      onClicked: DesktopManager.createForTarget()
    }

    StyledTextButton {
      visible: root.isDesktopMonitor && root.screenLayout !== null
      Layout.topMargin: Style.space2
      iconText: "delete"
      text: I18n.tr("Remove its own layout")
      onClicked: DesktopManager.removeTarget()
    }
  }
}
