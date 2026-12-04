pragma ComponentBehavior: Bound
import QtQuick

import qs.config
import qs.components.methods.bar

// What a bar widget draws in on its bar (BarColors.widgetColors, memoised): its
// color for its state, whether that's its Auto own color, where it sits
// along the bar for the bar's gradient, and from those `colors` (muted and
// pressed as set), `drawnColors` (and a pulse between it and its muted
// self) and `paint`, the colors its parts draw in. BarWidget's, which
// passes its inputs through as its own. Fill on hover is one output: every
// part with nothing to draw (fill, stroke, indicator of a widget or cell)
// rests on the colour it fades to at alpha 0, never on bare transparent, so
// the fill fades in from nothing rather than through black.
QtObject {
  id: root

  required property var barConfig
  property var properties
  // Its widget's length along the bar
  property real length: 0
  // The color field its accentColor shows for its state ("" for none or a
  // color of its own), and that color. A state names its color (`stateColorName`:
  // a failure's "error") in place of the field's. Only its Auto own color
  // (`accentAuto`) gives way to the bar's gradient.
  property string accentField: ""
  property string stateColorName: ""
  property color accentColor: BarColors.resolve(root.stateColorName !== "" ? root.stateColorName : root.properties?.[root.accentField] ?? "")
  // Its Auto fields ({ key: { role, gradient } }, BarsConfig.withAutoColors), and where it sits
  // along its bar as laid out, for the bar's gradient (set by its host)
  property var autoColors: ({})
  property real barOffset: 0
  property real barLength: 0
  // It shows an icon part and a label apart (split), and the pointer is
  // over it (Fill on hover)
  property bool splits: false
  property bool hovered: false
  // It draws a pill level (its background filled to its value)
  property bool level: false
  // It is dimmed (an off lock key, a paused timer), pressed, and
  // pulsing: `pulse` (0-1) is how far it is between itself and its muted
  // self while it does
  property bool muted: false
  property bool pressed: false
  property bool pulsing: false
  property real pulse: 0
  // Its text color's name: a widget with no field for it (the tray,
  // Workspaces: their heads) the field's default
  readonly property string _foreground: root.properties?.foregroundColor ?? "base00"

  // Its color for its state is its Auto own color (a named state color
  // is never)
  readonly property bool accentAuto: root.stateColorName === "" && root.autoColors[root.accentField]?.gradient === true
  // Where its middle sits along the bar (0-1), or -1 without a gradient
  readonly property real barSpot: BarGradient.spot(0, root.length, root.barOffset, root.barLength)
  // (These read only config, the state colour, where it sits and its flags:
  // never what it draws, which reads them.)
  readonly property var colors: BarColors.widgetColors(root.barConfig, root.accentColor, BarColors.resolve(root._foreground), {
    "splits": root.splits,
    "hovered": root.hovered,
    "spot": root.barSpot,
    "auto": root.accentAuto,
    "level": root.level,
    "muted": root.muted,
    "pressed": root.pressed
  })
  // Its muted self, only while it pulses
  readonly property var mutedColors: root.pulsing ? BarColors.widgetColors(root.barConfig, root.accentColor, BarColors.resolve(root._foreground), {
    "splits": root.splits,
    "hovered": root.hovered,
    "spot": root.barSpot,
    "auto": root.accentAuto,
    "level": root.level,
    "muted": true,
    "pressed": root.pressed
  }) : null
  // How far along its pulse ladder it is (an int: it changes 32 times a
  // cycle, not every frame)
  readonly property int _pulseStep: root.pulsing ? Math.round(root.pulse * BarPalette.pulseSteps) : 0
  // The steps of its pulse from `colors` to `mutedColors`, only while it pulses
  readonly property var _ladder: root.pulsing && root.mutedColors !== null ? BarColors.pulseLadder(root.colors, root.mutedColors) : null
  // `colors` as drawn: a pulse's step along the ladder
  readonly property var drawnColors: root._ladder === null || root._pulseStep <= 0 ? root.colors : root._ladder[root._pulseStep]
  // `name`'s color as set on the widget (resolved, "" for none)
  function own(name) {
    return BarColors.resolve(root.properties?.[name] ?? "");
  }

  // `name`'s color before it is read on its part: the bar's gradient where
  // the field is Auto and gives way to it, the bar's text color under
  // an Auto field's neutral or active role, else the widget's own
  function fieldColor(name) {
    return BarPalette.fieldColor({
      "palette": root.barConfig.palette,
      "spot": root.barSpot,
      "color": root.own(name),
      "givesWay": root.autoColors[name]?.gradient === true,
      "role": root.autoColors[name]?.role ?? ""
    });
  }

  // `name`'s color on its `part` ("text" | "icon" | "mark" | "headText"),
  // read where that part sits
  function field(name, part) {
    return BarPalette.content(root.drawnColors, root.fieldColor(name), part);
  }

  // `color` dimmed to sit back where `part` ("text" | "icon" | "headText")
  // sits
  function mutedOf(part, color) {
    return BarPalette.muted(part === "text" ? root.drawnColors.textBack : root.drawnColors.iconBack, color);
  }

  // The colors its parts draw in: text, icon, headText and graphic (a
  // ring's or bar's line, track, caption), and the functions that read a
  // color of its own on them (field, muted) or give one as set (line)
  readonly property var paint: ({
      "text": root.drawnColors.text,
      "icon": root.drawnColors.icon,
      "headText": root.drawnColors.headText,
      "graphic": root.drawnColors.graphic,
      "muted": (part, color) => root.mutedOf(part, color ?? ({
            "text": root.drawnColors.text,
            "icon": root.drawnColors.icon,
            "headText": root.drawnColors.headText
          })[part]),
      // a graphic in a part's own icon and text colours (a segment in a
      // field of its own)
      "graphicOf": (icon, text) => BarPalette.graphic(root.drawnColors.iconBack, icon, text),
      "field": (name, part) => root.field(name, part),
      // whether `part` sits on the widget's own fill
      "onFill": part => BarPalette.onOwnFill(root.drawnColors, part),
      "line": name => root.own(name)
    })
}
