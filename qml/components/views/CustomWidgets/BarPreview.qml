pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services.core
import qs.services.ui
import qs.components.methods.bar
import qs.components.surfaces.bar.look

// The real bar widget on a bar's look, standing on its group's background
// (a lone widget's caps: the bar's widget style and shape, the pill's fill):
// custom widget `widgetId` on the bar `barConfig` (across, or down the side
// as that config says). Draws nothing while either is unset.
Item {
  id: root

  property var barConfig: null
  property string widgetId: ""
  // The widget's own settings in a bar, with this definition, its Auto
  // colours picked as that bar picks a lone widget's
  readonly property var widgetProperties: BarManager.previewWidgetOf(ConfigManager.withDefaults({
    "id": "preview",
    "type": "CustomWidget",
    "properties": {
      "definition": root.widgetId,
      "popout": {
        "enabled": false
      }
    }
  }, "BarWidget"))
  readonly property bool vertical: root.barConfig?.vertical ?? false
  readonly property var item: widget.item
  readonly property var segment: root.barConfig ? BarShapes.segment({
    "shape": root.barConfig.look.shape,
    "grouping": "separate",
    "opaque": true,
    "index": 0,
    "count": 1,
    "thickness": root.barConfig.thickness,
    "content": root.item?.contentDepth
  }) : null
  // The room its caps keep clear of its content (BarWidget's
  // contentDepth), as its BarWidgetHost adds
  readonly property real ends: root.segment ? root.segment.lead + root.segment.trail : 0
  implicitWidth: root.vertical ? (root.barConfig?.thickness ?? 0) + Widget.padding * 2 : Math.max(Appearance.fontSize * 10, (root.item?.implicitWidth ?? 0) + root.ends + Widget.padding * 2)
  implicitHeight: root.vertical ? Math.max(Appearance.fontSize * 8, (root.item?.implicitHeight ?? 0) + root.ends + Widget.padding * 2) : (root.barConfig?.thickness ?? 0) + Widget.padding * 2

  Loader {
    anchors.centerIn: parent
    active: root.item !== null && root.segment !== null
    sourceComponent: WidgetBackground {
      width: root.item.width + (root.vertical ? 0 : root.ends)
      height: root.item.height + (root.vertical ? root.ends : 0)
      barConfig: root.barConfig
      colors: root.item.hasBackground ? root.item.colors : null
      startCap: root.segment.startCap
      endCap: root.segment.endCap
      shownStart: root.segment.shownStart
      backgroundLevel: root.item.backgroundLevel
      backgroundLevelColor: root.item.backgroundLevelColor
    }
  }

  Loader {
    id: widget
    anchors.centerIn: parent
    active: root.barConfig !== null && root.widgetId !== ""
    Component.onCompleted: widget.setSource(Paths.widgetUrl("CustomWidget"), {
      "barConfig": Qt.binding(() => root.barConfig),
      "properties": Qt.binding(() => root.widgetProperties),
      "window": null,
      "screen": null
    })
  }
}
