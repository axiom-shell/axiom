pragma Singleton
import QtQuick
import qs.components.methods.bar

// Stand-in for qs.config BarsConfig in the layout harness: no saved bars and no field groups; the bar's sections as the shell's.
QtObject {
  readonly property var savedBars: []
  readonly property var sectionNames: BarSections.sectionNames
  readonly property var fieldGroups: []
}
