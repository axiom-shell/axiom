pragma Singleton
import QtQuick
import qs.components.methods

// A bar's palette, a widget's state and its content's colours (pure kit): the
// look's colours resolved once, what of a widget its colours depend on,
// mixing, and content nudged to read on its fill. The box layer
// (BarWidgetStyle) asks it for each widget's and cell's colours.
//
// `palette` is the look's colors resolved once (palette(),
// barConfig.palette): barText (what reads on the bar itself: the
// theme's foreground), background (the theme's background), override (the
// bar's text color, replacing the automatic one, or null), labelColor
// (split's label color, or null), group and groupStroke (a merged run's
// background and outline), gradientStops (the bar gradient's colors, or
// null), and the bar's other colors resolved once: separator (the
// dividers between widgets), accentLine ({ startColor, endColor }, the bar's accent
// line, or null), hoverOutline (a hovered widget's outline), cellHover (a
// hovered cell's box) and highlight (the bar editor's highlight of the
// selected widget: the theme's accent). Over a wallpaper (BarEnrich) it
// also holds backs (the opaque colors the bar's content reads on: the
// wallpaper's mean, darkest and brightest under it, with any shade) and
// scrim (the shade's alpha), which stand in for the background: absent, the
// bar reads on `background` alone. A user's color is taken as set, never
// graded.
//
// `state` is what of the widget itself its colors depend on (state()):
//   splits    it shows an icon part and a label apart (split: an icon or a
//             lead graphic, and a label); without, a split bar draws it
//             filled (the style's `fallback`)
//   hovered   the pointer is over it (its hit area): a tinted or outlined
//             widget then draws as filled (Fill on hover)
//   gradient  the bar gradient's color where it sits (its middle), or
//             null: no gradient (or no place on a bar, a preview)
//   auto      its color is an Auto field that gives way to the bar's
//             gradient (`x-autoGradient`, `accent` implied;
//             BarsConfig.withAutoColors). A color set on the widget and
//             the state colors that don't give way keep theirs.
//   run       it's a merged run's own background (runColors)
//   group     it sits in a merged run, which draws its background
//   solid     (a cell) a filled box whatever the bar's style
//   level     it draws a pill level (the widget's background filled to
//             its value), which its content must read on too
//   muted     it is dimmed: its accent mixed toward the bar's background
//             (mutedMix), and content that doesn't sit on a fill mixed
//             toward its backdrop and floored at mutedContrast, in the
//             place of any opacity (an off lock key, a paused timer)
//   pressed   it is pressed: its content mixed pressMix toward its
//             backdrop, then nudged back to its floor
//   hover     (a cell) the color of its hover box, or null: the
//             palette's cellHover
//   under     (a cell) what the widget's text sits on (its `textBack`), the
//             cell's own content reading on it; none: the bar
//
// Content (text, icons, graphics, badges) is nudged to be readable: mixed
// toward white or black by the least that reaches 4.5 for text and 3 for
// the rest, against what it sits on (`textBack`, `iconBack`: opaque
// colors, a tint or translucent fill composited over the bar's
// background). A widget's own content colours are still nudged; the override itself
// (palette.override) never is, unless it is muted or pressed. Fills,
// strokes and lines are never nudged.
//
// The math (mixing, compositing, contrast, nudging, readableOn) is
// methods/Tone's, the shell's one copy (docs/dev/ui.md).
QtObject {
  id: root

  // WCAG contrast the content must reach: text, and icons and graphics
  readonly property real textContrast: Tone.textContrast
  readonly property real iconContrast: Tone.iconContrast
  // Muted: how far its color is mixed toward its backdrop, and the
  // contrast it keeps there; an empty cell's mix; and how far a press
  // mixes content toward its backdrop
  readonly property real mutedMix: 0.45
  readonly property real mutedContrast: Tone.mutedContrast
  readonly property real emptyMix: 0.6
  readonly property real pressMix: 0.2

  // The look's colors resolved (`palette` above): `resolve` maps a color
  // name to a color (Style.resolve, through BarColors); `barText` reads on the bar (the
  // theme's foreground), `background` is the theme's
  function palette(look, resolve, barText, background) {
    const line = look.accentLine;
    return {
      "barText": barText,
      "background": background,
      "override": look.textColor ? resolve(look.textColor) : null,
      "labelColor": look.split ? resolve(look.split.labelColor) : null,
      "group": resolve(look.group.color),
      "groupStroke": resolve(look.group.strokeColor),
      "gradientStops": look.gradient ? look.gradient.map(name => resolve(name)) : null,
      "separator": resolve(look.separators.color),
      "accentLine": line ? {
        "startColor": resolve(line.color),
        "endColor": line.fade ? resolve(line.fade) : resolve(line.color)
      } : null,
      "hoverOutline": resolve("border"),
      "cellHover": resolve("backgroundHighlight"),
      "highlight": resolve("accent")
    };
  }

  // A widget's or cell's `state` (above) from what of it its look
  // depends on, each left out false or none: `spot`, where its middle
  // sits along the bar (0-1, -1 for nowhere: BarGradient.spot), stands for
  // `gradient`
  function state(palette, widget) {
    const spot = widget?.spot ?? -1;
    const stops = spot >= 0 ? palette.gradientStops : null;
    return {
      "gradient": stops ? BarGradient.gradientAt(stops, spot) : null,
      "splits": widget?.splits === true,
      "hovered": widget?.hovered === true,
      "auto": widget?.auto === true,
      "run": widget?.run === true,
      "group": widget?.group === true,
      "solid": widget?.solid === true,
      "level": widget?.level === true,
      "under": widget?.under ?? null,
      "muted": widget?.muted === true,
      "pressed": widget?.pressed === true,
      "hover": widget?.hover ?? null
    };
  }

  // `color` dimmed to sit back on `backs` (opaque colors): mixed mutedMix
  // toward the first, then nudged to read at least mutedContrast on all
  function muted(backs, color) {
    return Tone.nudged(backs, Tone.toward(color, backs[0], root.mutedMix), root.mutedContrast);
  }

  // `colors` mixed `amount` of the way to `toward`, each color in them
  // (colors() or cell() results: a pulse between a widget and its muted
  // self); the rest of `colors` kept. Their backdrops (lists of colors) are
  // mixed too. Content that differs is nudged again to mutedContrast on
  // those, as a mix of two colors that read can fall short. `keys` (a list,
  // or null for all of them) limits it to those fields of `colors`, which a
  // caller drawing
  // only some of them mixes each frame without the rest's cost.
  function mixColors(colors, toward, amount, keys = null) {
    if (amount <= 0)
      return colors;
    if (amount >= 1)
      return toward;
    const isColor = v => (typeof v === "string" && /^(#[0-9a-fA-F]+|transparent)$/.test(v)) || (typeof v === "object" && v !== null && v.r !== undefined);
    const out = {};
    for (const key of keys ?? Object.keys(colors)) {
      const x = colors[key];
      const y = toward[key];
      if (isColor(x) && isColor(y))
        out[key] = Qt.colorEqual(x, y) ? x : Tone.mix(x, y, amount);
      else if (Array.isArray(x) && Array.isArray(y) && x.length === y.length && x.every(isColor))
        out[key] = x.map((c, i) => Tone.mix(c, y[i], amount));
      else if (x !== null && typeof x === "object" && !Array.isArray(x) && y !== null && typeof y === "object" && x.r === undefined)
        out[key] = root.mixColors(x, y, amount, null);
      else
        out[key] = x;
    }
    const backs = {
      "text": "textBack",
      "icon": "iconBack",
      "headText": "iconBack",
      "mark": "iconBack",
      "content": "back"
    };
    for (const key in backs)
      if (key in out && out[backs[key]] && !Qt.colorEqual(out[key], colors[key]) && !Qt.colorEqual(out[key], toward[key]))
        out[key] = Tone.nudged(out[backs[key]], out[key], root.mutedContrast);
    if (colors.gradient && toward.gradient && (keys === null || "gradient" in out))
      out.gradient = root.gradientPart(colors.gradient.part, colors.gradient.alpha + (toward.gradient.alpha - colors.gradient.alpha) * amount);
    if (out.graphic && out.iconBack) {
      out.graphic.line = Tone.nudged(out.iconBack, out.graphic.line, root.mutedContrast);
      out.graphic.subcaption = Tone.nudged(out.iconBack, out.graphic.subcaption, root.mutedContrast);
    }
    return out;
  }

  // How many steps a pulse takes between a look and its muted self: parts
  // glide between them
  readonly property int pulseSteps: 16

  // The steps of a pulse from `colors` to `toward`: `steps + 1` entries, [0]
  // being `colors` and [steps] `toward` (with `keys`, `colors` with
  // `toward`'s fields over it), between them mixColors(colors, toward,
  // k / steps, keys) (with `keys`, over `colors`'s other fields)
  function pulseLadder(colors, toward, steps, keys = null) {
    const ladder = [];
    for (let k = 0; k <= steps; k++) {
      if (k === 0)
        ladder.push(colors);
      else if (k === steps)
        ladder.push(keys === null ? toward : Object.assign({}, colors, toward));
      else
        ladder.push(keys === null ? root.mixColors(colors, toward, k / steps) : Object.assign({}, colors, root.mixColors(colors, toward, k / steps, keys)));
    }
    return ladder;
  }

  // A color of a widget's own field as it is drawn (a state color, a
  // mark's, a part's): the gradient's color at `spot` (0-1, -1 for none)
  // where it `givesWay` to it (an Auto field, active) and the bar has
  // one, else `color`. Under the bar's text color (palette.override) an
  // Auto field (its `role`: accent, alt, off or neutral) takes it; a state
  // color (warning, critical, rise, fall), which keeps its state meaning,
  // and one the user set (role "") keep their own. The caller nudges it (content()).
  function fieldColor(input) {
    const {
      palette,
      spot,
      color,
      givesWay,
      role
    } = input;
    if (palette.override !== null && role !== "" && role !== "warning" && role !== "critical" && role !== "rise" && role !== "fall")
      return palette.override;
    if (givesWay && spot >= 0 && palette.gradientStops)
      return BarGradient.gradientAt(palette.gradientStops, spot);
    return color;
  }

  // The bar editor's highlight of the selected widget: the palette's
  // highlight, tinted, and its outline's width. Fixed pixels: an editor
  // marker that doesn't scale with the bar's or the widget's size
  function selectionFill(palette) {
    return root.faded(palette.highlight, 0.15);
  }
  readonly property int selectionStroke: 2

  // `color` at `alpha` of its own opacity: a clear color (a widget with no
  // color of its own, Workspaces' box with its background off) stays
  // clear, where Qt.alpha would make it black at that opacity
  function faded(color, alpha) {
    return Tone.faded(color, alpha);
  }

  // A gradient's `part` at `alpha`, as a look (its `gradientPart` trait) and a
  // colour set (`gradient`) carry it
  function gradientPart(part, alpha) {
    return {
      "part": part,
      "alpha": alpha
    };
  }

  // `result` (_widget's) with its level color from its icon, its
  // backdrops under the level where it draws one, and its text, icon and
  // the rest of its content read on them (_read)
  function withContent(palette, state, result) {
    result.level = root._level(state, result);
    if (state.level) {
      result.textBack = result.textBack.concat(result.textBack.map(b => Tone.over(result.level, b)));
      result.iconBack = result.iconBack.concat(result.iconBack.map(b => Tone.over(result.level, b)));
    }
    const flags = {
      "override": palette.override,
      "muted": state.muted,
      "pressed": state.pressed
    };
    const head = result.icon;
    result.textOwnFill = result.textOnFill && Qt.color(result.fill).a > 0;
    result.iconOwnFill = result.iconOnFill && (Qt.color(result.fill).a > 0 || Qt.color(result.iconFill).a > 0);
    result.text = root._read(flags, result.textBack, result.text, root.textContrast, result.textOwnFill);
    result.headText = root._read(flags, result.iconBack, head, root.textContrast, result.iconOwnFill);
    result.icon = root._read(flags, result.iconBack, result.icon, root.iconContrast, result.iconOwnFill);
    result.mark = result.icon;
    result.graphic = root.graphic(result.iconBack, result.icon, result.text);
    Object.assign(result, flags);
    return result;
  }

  // `color` as content that sits on `backs` (opaque): at least `min`
  // contrast on all of them. The bar's text color (`flags.override`) is
  // never nudged, but for a muted or pressed one. Muted (`flags.muted`),
  // content not on the widget's own fill (`onFill`; one on a run's is) is
  // dimmed (muted(), floor mutedContrast); pressed, mixed pressMix toward
  // the first backdrop and nudged back to its floor.
  function _read(flags, backs, color, min, onFill) {
    const fixed = flags.override !== null && Qt.colorEqual(color, flags.override);
    const dimmed = flags.muted && !onFill;
    let c = color;
    if (dimmed)
      c = root.muted(backs, c);
    if (flags.pressed)
      c = Tone.toward(c, backs[0], root.pressMix);
    if (fixed && !dimmed && !flags.pressed)
      return c;
    return Tone.nudged(backs, c, dimmed ? root.mutedContrast : min);
  }

  // The pill's level color: the icon's, faded to 35%. Where the widget
  // draws a level, content must read on it as well as on what it sits on,
  // so where no pole (white or black) does with the icon's color, a white
  // or black sheen at the same strength (a lighter or darker shade of the
  // fill's own hue), the one the text doesn't use first; else the icon's
  // color weaker, by the most that does.
  function _level(state, result) {
    const plain = root.faded(result.icon, 0.35);
    if (!state.level)
      return plain;
    const poles = ["#ffffff", "#000000"];
    const reads = level => [result.textBack, result.iconBack].every(backs => poles.some(p => backs.every(b => Tone.contrast(b, p) >= root.textContrast && Tone.contrast(Tone.over(level, b), p) >= root.textContrast)));
    if (reads(plain))
      return plain;
    const text = Tone.contrast(result.textBack[0], "#ffffff") >= Tone.contrast(result.textBack[0], "#000000") ? "#ffffff" : "#000000";
    const sheens = [text === "#ffffff" ? "#000000" : "#ffffff", text].map(p => Qt.alpha(p, 0.35));
    const sheen = sheens.find(reads);
    if (sheen !== undefined)
      return sheen;
    let low = 0;
    let high = 0.35;
    for (let i = 0; i < 12; i++) {
      const middle = (low + high) / 2;
      if (reads(root.faded(result.icon, middle)))
        low = middle;
      else
        high = middle;
    }
    return root.faded(result.icon, low);
  }

  // What a ring, bar or sparkline draws in, all opaque: its `line` (on
  // `backs`), a `track` and an `area` of it faded over them, its
  // `caption` (text over it, `text`'s) and a `subcaption` (the caption
  // dimmed 30% toward the first backdrop, floored at mutedContrast); also a
  // part's own colours (WidgetLook.paint.graphicOf: a segment in a field of
  // its own)
  function graphic(backs, line, text) {
    const caption = Tone.over(text, backs[0]);
    return {
      "line": Tone.over(line, backs[0]),
      "track": Tone.over(root.faded(line, 0.2), backs[0]),
      "area": Tone.over(root.faded(line, 0.35), backs[0]),
      "caption": caption,
      "subcaption": Tone.nudged(backs, Tone.toward(caption, backs[0], 0.3), root.mutedContrast)
    };
  }

  // A color of a widget's own on its `part` ("text" | "icon" | "mark" |
  // "headText"), read where that part sits (`colors`, colors()): to
  // textContrast for text (iconContrast for an icon or a mark), dimmed
  // where the widget is muted and pressed where it is. The bar's text
  // color itself is left as it is.
  function content(colors, color, part) {
    const text = part === "text";
    const backs = text ? colors.textBack : colors.iconBack;
    const min = text || part === "headText" ? root.textContrast : root.iconContrast;
    return root._read(colors, backs, color, min, root.onOwnFill(colors, part));
  }

  // Whether `part` ("text" | "icon" | "headText" | "mark") sits on the
  // widget's own fill (`colors`, colors())
  function onOwnFill(colors, part) {
    return part === "text" ? colors.textOwnFill : colors.iconOwnFill;
  }
}
