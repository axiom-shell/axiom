pragma Singleton
import QtQuick

// A bar widget's display-style graphic (ValueGraphic): the style it
// draws as, and its extent across the bar, from config, for the room at a
// run's end (BarWidget.contentDepth)
QtObject {
  id: root

  // The sizes ValueGraphic draws at, which `depth` reads too: the ring's
  // side, of the thickness; the sparkline's inset either side across, of
  // the thickness; stacked's value and caption, of the bar's font, each
  // line about 1.2 of its font
  readonly property real ringScale: 0.62
  readonly property real sparklineInset: 0.2
  readonly property real stackedValueScale: 0.8
  readonly property real stackedCaptionScale: 0.6
  readonly property real lineHeight: 1.2
  readonly property real stackedLines: root.stackedValueScale + root.stackedCaptionScale

  // The style a widget's `style` draws as where it can't draw it: stacked
  // on a vertical bar is a label, a sparkline with no history a fill, and
  // a value style with no value (`ratio` below 0) a label
  function resolvedStyle(style, vertical, hasHistory, ratio) {
    if (style === "stacked" && vertical)
      return "label";
    if (style === "sparkline" && !hasHistory)
      style = "fill";
    if (["ring", "fill", "segments", "pill"].includes(style) && ratio < 0)
      return "label";
    return style;
  }

  // The room across a bar `thickness` thick inside a widget's box: the
  // thickness less the outline's stroke `band` either side
  // (BarShapes.boxBand), a tab's too: its outline is open along the edge
  // it hangs from, but what fits in the room is centred across the
  // thickness, so clearing its inner stroke takes the same margin on both
  // sides
  function boxRoom(thickness, band) {
    return Math.max(0, thickness - band * 2);
  }

  // The scale stacked's two lines shrink by to fit in `room` across the
  // bar (boxRoom) at `fontSize` (a text scale past 100%): 1 where they
  // fit or either size is unknown
  function stackedFit(room, fontSize) {
    return fontSize > 0 && room > 0 ? Math.min(1, room / (root.lineHeight * root.stackedLines * fontSize)) : 1;
  }

  // How far across the bar the graphic of `style` (resolved) reaches, in
  // px, on a bar `thickness` thick at `fontSize`, `room` of it inside the
  // widget's box (boxRoom); 0 for one no taller than a line at the font
  // size (fill, segments, the ticker's one line) or none. The ring is
  // 0.62 of the thickness; the sparkline 0.6 of it on a horizontal bar,
  // inset 0.2 either side, and the whole thickness on a vertical one (its
  // inset is along the bar there); stacked its two lines at their fit in
  // the room.
  function depth(input) {
    const {
      style,
      vertical,
      thickness,
      fontSize,
      room
    } = input;
    switch (style) {
    case "ring":
      return thickness * root.ringScale;
    case "sparkline":
      return vertical ? thickness : thickness * (1 - 2 * root.sparklineInset);
    case "stacked":
      return root.lineHeight * root.stackedLines * fontSize * root.stackedFit(room, fontSize);
    }
    return 0;
  }
}
