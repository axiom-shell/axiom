pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.ui
import qs.components.reusable

// How the selected bar fits, as one wrapping row of the running bar's live
// reports: "Fits <screen>" per screen with room, "No room on <screen> for"
// and a button selecting each widget it has no room for per screen without,
// "Turned off" for a bar that is off. A selected widget with no room
// somewhere (selectedCrowdedOn, the narrowest such screen) leads the row with
// Raise priority (it drops last: one above every other widget's) and, for an
// elastic one, Set max length (fittingMax, from the report's sections and the
// selected measure; not offered when no cap would do). `narrowest` is the
// screen with the least room in all, whose fit the lanes' meters show. A
// widget button selects, then hands the work surface its keys back
// (`returnKeys`).
ColumnLayout {
  id: root

  required property var dragLayer
  // Hands the work surface its keys back after a widget button selects
  property var returnKeys: () => {}

  // The selected bar as it's running, one report per screen
  readonly property var reports: BarManager.liveReports()
  // Per screen, the widgets ({zone, index}) hidden there for want of room
  readonly property var crowded: root.reports.map(report => ({
        "screen": report.screen,
        "widgets": [].concat(...Object.keys(report.hidden).map(zone => report.hidden[zone].map(index => ({
                "zone": zone,
                "index": index
              }))))
      })).filter(screen => screen.widgets.length > 0)
  readonly property bool turnedOff: BarManager.selectedBar()?.enabled === false
  // The narrowest screen the bar is on (the least room in all), whose
  // fit the lanes' meters show
  readonly property var narrowest: root._narrowestOf(root.reports)
  // The narrowest screen with no room for the selected widget, where its
  // actions make it fit (null when it fits everywhere)
  readonly property var selectedCrowdedOn: {
    const sel = BarManager.selectedWidget;
    return root._narrowestOf(root.reports.filter(report => (report.hidden[sel.zone] ?? []).includes(sel.index)));
  }
  // The length to cap the selected (elastic) widget at so its section
  // fits there, or 0 when no cap would do
  readonly property int fittingMax: {
    const report = root.selectedCrowdedOn;
    const measure = report?.selected;
    const fit = report?.sections?.[BarManager.selectedWidget.zone];
    if (!measure || !fit)
      return 0;
    return Math.max(0, measure.preferred - (fit.used - fit.room));
  }
  readonly property bool selectedElastic: root.dragLayer.typeInfo(BarManager.selectedWidgetConfig()?.type ?? "")?.elastic ?? false
  // The row's entries in order, one flat list so each wraps on its own:
  // {kind: "off"}, or per report {kind: "fits", screen} or {kind: "none",
  // screen} and a {kind: "widget", zone, index} per widget without room
  readonly property var _items: {
    if (root.turnedOff)
      return [
        {
          "kind": "off"
        }
      ];
    return root.reports.reduce((items, report) => {
      const screen = root.crowded.find(entry => entry.screen === report.screen);
      if (!screen)
        return items.concat([
          {
            "kind": "fits",
            "screen": report.screen
          }
        ]);
      return items.concat([
        {
          "kind": "none",
          "screen": report.screen
        }
      ], screen.widgets.map(widget => ({
            "kind": "widget",
            "zone": widget.zone,
            "index": widget.index
          })));
    }, []);
  }

  visible: root.turnedOff || root.reports.length > 0
  spacing: Widget.spacing / 2

  function _narrowestOf(reports) {
    const room = report => Object.values(report.sections ?? {}).reduce((sum, section) => sum + section.room, 0);
    return reports.reduce((best, report) => best === null || room(report) < room(best) ? report : best, null);
  }

  Flow {
    Layout.fillWidth: true
    spacing: Widget.spacing / 2

    StyledTextButton {
      visible: !root.turnedOff && root.selectedCrowdedOn !== null
      iconText: "keyboard_double_arrow_up"
      text: I18n.tr("Raise priority")
      textSize: Style.typeCaption
      textPadding: Widget.smallPadding
      tooltipText: I18n.tr("Drop it last when the bar is crowded")
      onClicked: BarManager.raiseWidgetPriority(BarManager.selectedWidget.zone, BarManager.selectedWidget.index)
    }

    StyledTextButton {
      visible: !root.turnedOff && root.selectedCrowdedOn !== null && root.selectedElastic && root.fittingMax > 0
      iconText: "width"
      text: I18n.tr("Set max length")
      textSize: Style.typeCaption
      textPadding: Widget.smallPadding
      tooltipText: I18n.tr("Cap it at {0} px, so it fits on {1}", root.fittingMax, root.selectedCrowdedOn?.screen ?? "")
      onClicked: BarManager.updateWidgetLayout(BarManager.selectedWidget.zone, BarManager.selectedWidget.index, "maxSize", root.fittingMax)
    }

    Repeater {
      model: root._items.length

      delegate: Loader {
        id: slot
        required property int index
        readonly property var entry: root._items[slot.index] ?? ({})
        sourceComponent: slot.entry.kind === "widget" ? widgetButton : fitLabel

        Component {
          id: fitLabel

          StyledLabel {
            height: Widget.height
            verticalAlignment: Text.AlignVCenter
            text: slot.entry.kind === "off" ? I18n.tr("Turned off") : slot.entry.kind === "fits" ? I18n.tr("Fits {0}", slot.entry.screen) : I18n.tr("No room on {0} for", slot.entry.screen)
            role: "caption"
            tone: slot.entry.kind === "none" ? "warning" : "muted"
            overflow: "none"
          }
        }

        Component {
          id: widgetButton

          StyledTextButton {
            readonly property bool isSelected: BarManager.selectedWidget.zone === slot.entry.zone && BarManager.selectedWidget.index === slot.entry.index
            text: root.dragLayer.widgetLabel(BarManager.selectedBar()?.widgets?.[slot.entry.zone]?.[slot.entry.index])
            kind: isSelected ? "primary" : "tonal"
            textSize: Style.typeCaption
            textPadding: Widget.smallPadding
            tooltipText: I18n.tr("Select it")
            onClicked: {
              BarManager.selectWidget(slot.entry.zone, slot.entry.index);
              root.returnKeys();
            }
          }
        }
      }
    }
  }
}
