pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.reusable
import qs.services.apps
import qs.components.content.parts
import qs.components.content.base

// Current weather, plus the next hours and days where they fit (the days
// beside it in wide slots), centred as one block; compact, the figure (in
// a row along a strip). Its place and unit are its own `location` and
// `units`, empty and default: the Weather settings'. The copy target for
// data that arrives after build: a Skeleton while there is none and no error,
// an EmptyState for the error, a spinner only for an action in progress.
// properties (card): { showHourly, showDaily, showDetails, location, units }
Card {
  id: root

  // Re-acquiring replaces the old request
  readonly property var weatherRequest: ({
      "location": root.properties.location,
      "units": root.properties.units
    })
  onWeatherRequestChanged: WeatherManager.acquire(root, weatherRequest)
  Component.onCompleted: WeatherManager.acquire(root, weatherRequest)
  Component.onDestruction: WeatherManager.release(root)

  // Null while loading; with an error, a state with no weather
  readonly property var weatherState: WeatherManager.stateFor(root.weatherRequest)
  readonly property string weatherError: root.weatherState?.error ?? ""
  readonly property var current: root.weatherState?.weather?.current ?? null
  readonly property var daily: root.weatherState?.weather?.daily ?? null
  readonly property var condition: WeatherManager.conditionOf(root.weatherState?.weather ?? null)
  // What each section needs (px), and what fits in the room inside
  readonly property real currentHeight: Appearance.fontSize * 6
  readonly property real hourlyHeight: Appearance.fontSize * 4.2
  readonly property real dailyHeight: Appearance.fontSize * 1.5 * (root.daily?.time?.length ?? 0)
  readonly property real sectionGap: Widget.spacing * 3
  // Wide slots put the days beside the current weather
  readonly property bool sideBySide: !root.compact && root.innerWidth >= Appearance.fontSize * 36 && root.innerHeight >= root.dailyHeight
  readonly property bool showDaily: root.properties.showDaily && !root.compact && (root.sideBySide || root.innerHeight >= root.currentHeight + root.sectionGap + root.dailyHeight)
  readonly property bool showHourly: root.properties.showHourly && !root.compact && root.innerWidth >= Appearance.fontSize * 12 && root.innerHeight >= (root.sideBySide ? Math.max(root.currentHeight, root.dailyHeight) : root.currentHeight + (root.showDaily ? root.sectionGap + root.dailyHeight : 0)) + root.sectionGap + root.hourlyHeight
  // Room to spare: a bigger hero and airier days
  readonly property bool roomy: root.innerHeight >= Appearance.fontSize * 30
  // The current weather stacked and centred (tall, narrow and side by side
  // slots), else icon beside the figures
  readonly property bool stacked: !root.compact && (root.shape === "vertical" || root.sideBySide)
  readonly property real heroScale: root.roomy ? 1.5 : 1
  // Most a gap between sections grows; what's left centres the whole block
  readonly property real maxGap: root.pad * 2

  fullMinWidth: Appearance.fontSize * 9
  fullMinHeight: Appearance.fontSize * 6
  // The week's range, which each day's bar is drawn against
  readonly property real weekMin: root.daily ? Math.min(...root.daily.temperature_2m_min) : 0
  readonly property real weekMax: root.daily ? Math.max(...root.daily.temperature_2m_max) : 1

  Skeleton {
    anchors.centerIn: parent
    width: Math.min(root.innerWidth, Widget.px(260))
    visible: !root.current && root.weatherError === ""
    lines: 2
    avatar: true
  }

  EmptyState {
    anchors.centerIn: parent
    visible: !root.current && root.weatherError !== ""
    maxWidth: root.innerWidth
    availableHeight: root.innerHeight
    icon: "cloud_off"
    text: I18n.tr("Couldn't load the weather: {0}", root.weatherError)
  }

  // Compact: the condition and temperature
  // (until it's loaded, a cloud)
  compactContent: CompactFigure {
    icon: root.current ? (root.condition?.icon ?? "") : "cloud"
    value: root.current ? `${Math.round(root.current.temperature_2m)}°` : ""
    label: root.condition?.label ?? ""
  }

  // A flexible gap between sections, up to maxGap
  component Gap: Item {
    Layout.fillHeight: true
    Layout.maximumHeight: root.maxGap
    Layout.minimumHeight: Widget.spacing * 1.5
  }

  // The next days: name, icon, low, the day's range against the week's
  // (where there's room), high
  component DailyList: ColumnLayout {
    id: list
    readonly property bool bars: list.width >= Appearance.fontSize * 15
    spacing: root.roomy ? Widget.spacing * 1.5 : Widget.spacing / 2
    Repeater {
      model: root.showDaily ? (root.daily?.time?.length ?? 0) : 0
      RowLayout {
        id: day
        required property int index
        readonly property real low: root.daily.temperature_2m_min[index]
        readonly property real high: root.daily.temperature_2m_max[index]
        Layout.fillWidth: true
        spacing: Widget.spacing * 1.5
        StyledLabel {
          Layout.preferredWidth: Appearance.fontSize * 3.5
          text: WeatherManager.dayLabel(root.daily, day.index)
        }
        StyledIcon {
          Layout.preferredWidth: Appearance.fontSize * 1.5
          horizontalAlignment: Text.AlignHCenter
          text: WeatherManager.conditionFor(root.daily.weather_code[day.index], 1).icon
        }
        Item {
          Layout.fillWidth: true
        }
        StyledLabel {
          Layout.preferredWidth: Appearance.fontSize * 2.2
          horizontalAlignment: Text.AlignRight
          text: `${Math.round(day.low)}°`
          tone: "faint"
        }
        Rectangle {
          visible: list.bars
          Layout.preferredWidth: list.width * 0.35
          Layout.preferredHeight: Widget.px(4)
          radius: height / 2
          color: Style.trough // style-exempt: a low-to-high range, not a level meter
          Rectangle {
            readonly property real span: Math.max(1, root.weekMax - root.weekMin)
            x: parent.width * (day.low - root.weekMin) / span
            width: Math.max(parent.height, parent.width * (day.high - day.low) / span)
            height: parent.height
            radius: height / 2
            gradient: Gradient {
              orientation: Gradient.Horizontal
              GradientStop {
                position: 0
                color: Style.info
              }
              GradientStop {
                position: 1
                color: Style.warning
              }
            }
          }
        }
        StyledLabel {
          Layout.preferredWidth: Appearance.fontSize * 2.2
          horizontalAlignment: Text.AlignRight
          text: `${Math.round(day.high)}°`
          font.weight: Style.weightStrong
        }
      }
    }
  }

  // The sections, centred as one block with gaps of at most maxGap
  ColumnLayout {
    visible: root.current !== null
    anchors.fill: parent
    anchors.margins: root.pad
    spacing: 0

    Item {
      Layout.fillHeight: true
    }

    RowLayout {
      Layout.fillWidth: true
      spacing: root.pad * 2
      WeatherCurrent {
        weatherState: root.weatherState
        showDetails: root.properties.showDetails
        stacked: root.stacked
        iconSize: Style.typeBody * (root.stacked ? 4 * root.heroScale : 3) // fitted: the hero
        temperatureSize: Style.typeBody * (root.stacked ? 2.4 * root.heroScale : 2) // fitted: the hero
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.alignment: Qt.AlignVCenter
      }
      DailyList {
        visible: root.sideBySide
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.alignment: Qt.AlignVCenter
      }
    }

    Gap {
      visible: hours.visible || days.visible
    }
    StyledSeparator {
      accent: true
      visible: hours.visible || days.visible
      Layout.fillWidth: true
    }
    Gap {
      visible: hours.visible
    }

    // Next hours, evenly spread
    Row {
      id: hours
      visible: root.showHourly
      Layout.fillWidth: true
      readonly property int count: root.showHourly ? Math.max(0, Math.min(12, Math.floor(root.innerWidth / (Appearance.fontSize * 3.5)))) : 0

      Repeater {
        model: hours.count
        Column {
          required property int index
          readonly property var hourly: root.weatherState?.weather?.hourly
          width: hours.width / Math.max(1, hours.count)
          spacing: 2
          StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: parent.hourly ? I18n.formatHour(new Date(parent.hourly.time[parent.index]), I18n.use24Hour, I18n.use24Hour) : ""
            role: "caption"
            tone: "muted"
          }
          StyledIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            text: parent.hourly ? WeatherManager.conditionFor(parent.hourly.weather_code[parent.index], parent.hourly.is_day[parent.index]).icon : ""
            size: "md"
          }
          StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: parent.hourly ? `${Math.round(parent.hourly.temperature_2m[parent.index])}°` : ""
            role: "caption"
          }
        }
      }
    }

    Gap {
      visible: days.visible
    }

    DailyList {
      id: days
      visible: root.showDaily && !root.sideBySide
      Layout.fillWidth: true
    }

    Item {
      Layout.fillHeight: true
    }
  }
}
