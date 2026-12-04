pragma Singleton
import QtQuick
import qs.components.methods

// Paint (the box layer): which color each part of a bar widget, or of a cell
// inside one (a workspace), takes on a bar's look (BarLook.resolve,
// barConfig.look) for its state. What a style is (boxed, filled on hover, what
// takes the gradient, …) is the look's traits; this only colors. A look's
// palette, a widget's state and its content's colours are BarPalette's.
//
// The math (mixing, compositing, contrast, nudging, readableOn) is
// methods/Tone's, the shell's one copy (docs/dev/ui.md).
QtObject {
  id: root

  // A badge's { fill, text, ring } in `color`. On a fill (`colors.iconOnFill`:
  // filled, split's icon parts, a merged run's fill, filled on hover) the
  // badge is cut out of it: a ring in the fill's color (iconBack[0]) round
  // it, and its own fill read on that backdrop alone (contrast iconContrast,
  // which a mix of white or black always reaches on one opaque backdrop, so
  // its hue is kept). Elsewhere there is no ring and the fill reads on
  // iconBack and the bar. The text is what reads on the fill (readableOn,
  // the palette's colors).
  function badge(palette, colors, color) {
    const cut = colors.iconOnFill === true;
    const backs = cut ? colors.iconBack : colors.iconBack.concat(root._bar(palette));
    const fill = Tone.nudged(backs, color, BarPalette.iconContrast);
    return {
      "fill": fill,
      "text": Tone.readableOn(Tone.over(fill, palette.background), palette.barText, [palette.background]),
      "ring": cut ? colors.iconBack[0] : "transparent"
    };
  }

  // What a widget draws in: { fill, stroke, indicator, text, icon,
  // iconFill, gradient, textOnFill, textBack, iconBack, iconOnFill,
  // level, accent, headText, mark, graphic, override, muted, pressed }.
  // `accent` (the result's): its color for its state as drawn: the
  // gradient's where it gives way, else its own (muted, where it is). The
  // `accent` argument is its own color for its state (its background
  // while filled), `own` its text color (picked to read on that
  // background). `iconFill` is split's icon part (its icon or
  // badge), else transparent; `gradient` what of its background draws the
  // bar's gradient ({ part, alpha }: the look's `gradientPart` trait), else
  // null. `textOnFill`: its text sits on a fill it must read on (filled; in
  // a merged run on a filled or split bar, the run's; split's label on a
  // color of its own; filled on hover). `textBack` and `iconBack` are the opaque colors the
  // text and the icon sit on (lists: a pill's level adds a second), which
  // `text` and `icon` are nudged to read on; `iconOnFill`: the icon sits on
  // a fill it must read on too; `level`: the pill's color, from the icon's.
  // `headText`: the text of its icon part (the icon's color, read at the
  // text's floor on `iconBack`); `mark`: a mark's neutral color (the
  // icon's); `graphic` { line, track, area, caption } what a ring, bar or
  // sparkline draws in, all opaque (its line the icon's).
  // `override`, `muted` and `pressed` are the palette's and state's, which
  // content() reads; `textOwnFill` and `iconOwnFill`: the text or the icon
  // sits on the widget's own fill (a muted one leaves such content to its
  // fill; one on a merged run's is dimmed itself).
  function colors(input) {
    const {
      look,
      palette,
      state,
      accent,
      own
    } = input;
    const graded = state.gradient !== null && state.auto;
    const base = graded ? state.gradient : accent;
    const color = state.muted ? Tone.toward(base, root._bar(palette)[0], BarPalette.mutedMix) : base;
    const result = root._widget(look, palette, state, color, root._readable(palette, color, own), graded);
    result.gradient = graded ? root._dimmedGradient(state, root._widgetGradient(look, state)) : null;
    result.accent = color;
    return BarPalette.withContent(palette, state, result);
  }

  // What a bar widget draws in on its bar (colors() on the bar's look and
  // palette, `barConfig`: an enriched bar): `accent` is its color for its
  // state, `own` the text color it's configured with (resolved), `widget`
  // what of the widget itself its look depends on (state()'s: splits,
  // hovered, spot, auto, level; left out, none of it). In a merged run on
  // a merged bar.
  function widgetColors(barConfig, accent, own, widget) {
    const palette = barConfig.palette;
    return root.colors({
      "look": barConfig.look,
      "palette": palette,
      "state": BarPalette.state(palette, {
        "splits": widget?.splits,
        "hovered": widget?.hovered,
        "spot": widget?.spot,
        "auto": widget?.auto,
        "level": widget?.level,
        "group": barConfig.look.grouping === "merged",
        "muted": widget?.muted,
        "pressed": widget?.pressed
      }),
      "accent": accent,
      "own": own
    });
  }

  // What a merged run's shared background draws in (colors() as the run):
  // its group color (an outline run's line its stroke color), or with a
  // gradient on the bar one strip of it (`spot`: the run's middle, -1 for
  // none)
  function runColors(look, palette, spot) {
    const group = look.traits.stroke ? palette.groupStroke : palette.group;
    return root.colors({
      "look": look,
      "palette": palette,
      "state": BarPalette.state(palette, {
        "spot": spot,
        "auto": true,
        "run": true
      }),
      "accent": group,
      "own": root._readable(palette, group, palette.barText)
    });
  }

  // A cell inside a widget (a workspace) in the same look: { fill, stroke,
  // indicator, content, showsHover, gradient }; a solid one (`state.solid`)
  // is a filled box whatever the bar's style, its outline and line (where
  // the bar draws them) its color too. `color` is the cell's color for its
  // state, `own` what reads on it filled, `cellState` "active" |
  // "occupied" | "urgent" | "empty". Where the content sits on the bar
  // rather than on the cell's color, an empty cell's is the bar's text
  // dimmed (its own color is meant to barely show), and plain text tells
  // the states apart by fading alone, but for an urgent cell, whose
  // content takes its color. `showsHover`: hovered, it's filled (Fill on
  // hover), so the cell draws no hover box of its own. An Auto color
  // (`state.auto`) gives way to the bar gradient's where the cell sits, as
  // a widget's does. In a merged run (`state.group`) the run draws the
  // background, as for a widget: a cell whose style's `groupCell` trait
  // holds draws no box, its color moving to its content (an empty one's
  // faded, reading on the run); a solid cell stays a filled box, and a
  // split one fills its box, a tab in the row as a widget that doesn't
  // split (the `boxedInRun` trait).
  // `back`: the opaque colors its content sits on; `hover`: its hover
  // box's color (state.hover, else the palette's cellHover). A muted cell
  // (`state.muted`) is dimmed as a widget is; an empty one's content is
  // always mixed emptyMix toward its backdrop, floored at mutedContrast.
  function cell(input) {
    const {
      look,
      palette,
      state,
      color,
      own,
      cellState
    } = input;
    const graded = state.gradient !== null && state.auto;
    const base = graded ? state.gradient : color;
    const fill = state.muted ? Tone.toward(base, root._bar(palette)[0], BarPalette.mutedMix) : base;
    const result = root._cell(look, palette, state, fill, root._readable(palette, fill, own), cellState);
    result.gradient = graded ? root._dimmedGradient(state, root._cellGradient(look, state, result)) : null;
    result.hover = state.hover ?? palette.cellHover;
    if (state.muted && !result.onFill)
      result.content = BarPalette.muted(result.back, result.content);
    return result;
  }

  // `gradient` (a { part, alpha } or null) as a muted widget draws it: its
  // alpha cut by mutedMix, which over the opaque background is the
  // gradient's color mixed that far toward it
  function _dimmedGradient(state, gradient) {
    return gradient && state.muted ? BarPalette.gradientPart(gradient.part, gradient.alpha * (1 - BarPalette.mutedMix)) : gradient;
  }

  // The traits a widget draws in: its look's, or its style's `fallback`'s
  // where it can't draw that (split's, for a widget that doesn't split)
  function _drawn(look, state) {
    return root._fallback(look, look.traits, !state.splits);
  }

  // The traits a cell draws in: a solid box's or its look's (cellTraits),
  // their `fallback`'s where they have one (split's filled: a cell has no
  // label apart)
  function _cellDrawn(look, state) {
    return root._fallback(look, BarLook.cellTraits(look, state.solid), true);
  }

  function _fallback(look, traits, falls) {
    return traits.fallback && falls ? BarLook.traitsOf(traits.fallback, look) : traits;
  }

  // Whether a box drawn in `traits` holds its content on its own fill
  // (the `box` trait's text reads on its color), so a merged run of them
  // is a fill its labels read on too
  function _onFill(traits) {
    return traits.box?.text === "own";
  }

  // A box drawn in `traits` (their `box` trait) in `color` and what reads
  // in it, before the bar's text color: { fill, stroke, indicator, text,
  // icon, onFill, keepsIcon }. `onFill`: the content reads on the box's
  // own fill (`own`), not on the bar; `keepsIcon`: the icon keeps its
  // color under the bar's text color (colored icons: it carries the
  // state). An unfilled box's fill is its color cleared (Tone.cleared), so
  // where it fills on hover the fill fades in from nothing rather than
  // through black. A widget's and a cell's boxes are the same; an icon
  // part and a label apart (iconPart) are the widget's alone (_widget).
  function _box(traits, look, palette, color, own) {
    const b = traits.box;
    const of = role => {
      switch (role) {
      case "color":
        return color;
      case "tint":
        return BarPalette.faded(color, look.tint);
      case "own":
        return own;
      case "bar":
        return palette.barText;
      default:
        // "unfilled" and any other: the color, cleared
        return Tone.cleared(color);
      }
    };
    return {
      "fill": of(b.fill),
      "stroke": of(b.stroke),
      "indicator": of(b.indicator),
      "text": of(b.text),
      "icon": of(b.icon),
      "onFill": root._onFill(traits),
      "keepsIcon": b.keepsIcon,
      "fillRole": b.fill
    };
  }

  function _widget(look, palette, state, accent, own, graded) {
    // A part with nothing to draw rests on the colour it fades to, at alpha 0
    // (a glide to transparent black dips through grey)
    const none = Tone.cleared(accent);
    const text = c => palette.override ?? c;
    const drawn = root._drawn(look, state);
    const fills = look.hoverFill;
    // What content sits on, opaque: the bar, a color over it, a tint of
    // the accent over it
    const bar = root._bar(palette);
    const on = c => bar.map(b => Tone.over(c, b));
    const tint = on(BarPalette.faded(accent, look.tint));
    if (state.hovered && fills)
      // Filled in its own color, its text and icon reading on it; an
      // outline keeps its stroke (unseen on the fill) so it doesn't fade
      // out and back. In a merged run, the widget's own part alone
      return root._make(accent, drawn.stroke && !state.group ? accent : none, none, text(own), text(own), none, true, on(accent), on(accent), true);
    if (state.run && graded && look.traits.runTints)
      // A split run's strip of the gradient is its labels' tint, under
      // icon parts each in their own slice of it
      return root._make(BarPalette.faded(accent, look.tint), none, none, text(own), text(own), none, false, tint, tint, false);
    if (state.group) {
      // The run draws the background: the icon keeps the state, the label
      // reads on the run (or on the bar, through a tint or outline). A
      // split icon part keeps its own fill on the run, its label on the
      // run's color, or on a gradient's tint in the widget's color. On a
      // gradient run the run's color is the gradient's where the widget
      // sits, and an Auto icon reads on it as the label does (through a
      // tint or outline it takes that color)
      // (A split run with a gradient is its labels' tint, not a fill)
      if (drawn.iconPart)
        return state.gradient ? root._make(none, none, none, text(accent), text(own), accent, false, tint, on(accent), true) : root._make(none, none, none, text(root._readable(palette, palette.group, palette.barText)), text(own), accent, true, on(palette.group), on(accent), true);
      if (look.traits.boxedInRun)
        // One that doesn't split fills its own box in the run, a tab in
        // the row of them
        return root._make(accent, none, none, text(own), text(own), none, true, on(accent), on(accent), true);
      const group = state.gradient ?? palette.group;
      const onRun = root._onFill(drawn);
      const label = text(onRun ? root._readable(palette, group, palette.barText) : palette.barText);
      const runBack = onRun ? on(group) : bar;
      return root._make(none, none, none, label, graded && onRun ? label : accent, none, onRun, runBack, runBack, onRun);
    }
    if (drawn.iconPart) {
      // The icon part filled, the label on a tint of it, on a color of
      // its own (reading on it) or on the bar; a badge's always on the bar
      const label = look.split.label;
      if (label === "color")
        return root._make(palette.labelColor, none, none, text(root._readable(palette, palette.labelColor, palette.barText)), text(own), accent, true, on(palette.labelColor), on(accent), true);
      if (label === "tint")
        return root._make(BarPalette.faded(accent, look.tint), none, none, text(accent), text(own), accent, false, tint, on(accent), true);
      return root._make(none, none, none, text(accent), text(own), accent, false, bar, on(accent), true);
    }
    const box = root._box(drawn, look, palette, accent, own);
    const back = ({
        "color": on(accent),
        "tint": tint
      })[box.fillRole] ?? bar;
    return root._make(box.fill, box.stroke, box.indicator, text(box.text), box.keepsIcon ? box.icon : text(box.icon), none, box.onFill, back, back, box.fillRole === "color");
  }

  // What of a widget's background takes the bar's gradient: filled on
  // hover, its fill in full; a run's strip that tints (runTints), at the
  // tint; in a merged run (which draws it) none, but for an icon part or
  // the box of one boxed in the run; else its drawn traits' `gradientPart`
  function _widgetGradient(look, state) {
    const drawn = root._drawn(look, state);
    if (state.hovered && look.hoverFill)
      return BarPalette.gradientPart("fill", 1);
    if (state.run && look.traits.runTints)
      return BarPalette.gradientPart("fill", look.tint);
    if (state.group) {
      if (drawn.iconPart)
        return BarPalette.gradientPart("iconFill", 1);
      return look.traits.boxedInRun ? BarPalette.gradientPart("fill", 1) : null;
    }
    return drawn.gradientPart;
  }

  function _cell(look, palette, state, color, own, cellState) {
    const none = Tone.cleared(color);
    const text = c => palette.override ?? c;
    const traits = BarLook.cellTraits(look, state.solid);
    const drawn = root._cellDrawn(look, state);
    const fills = look.hoverFill && traits.hoverFills;
    const merged = state.group && traits.groupCell;
    // What the content sits on, opaque: the run's color where it's filled,
    // else the bar (through a tint or an outline)
    const under = merged && root._onFill(drawn) ? root._readable(palette, palette.group, palette.barText) : palette.barText;
    // Behind it, opaque: what the widget's text sits on (`state.under`,
    // else the bar), or the run's fill; its state color is nudged to read
    // there (not under the bar's text color), over its box's fill
    const behind = merged && root._onFill(drawn) ? [Tone.over(palette.group, palette.background)] : state.under ?? root._bar(palette);
    const over = (c, backs) => backs.map(b => Tone.over(c, b));
    if (state.hovered && fills)
      return root._makeCell(color, drawn.stroke && !state.group ? color : none, none, text(own), true, true, over(color, behind));
    const nudge = (c, backs) => Tone.nudged(backs, c, BarPalette.textContrast);
    // An empty cell's content: the text mixed toward what it sits on
    const empty = backs => Tone.nudged(backs, Tone.toward(text(under), backs[0], BarPalette.emptyMix), BarPalette.mutedContrast);
    const onBar = (c, backs) => cellState === "empty" ? empty(backs) : palette.override ?? nudge(c, backs);
    if (merged)
      return root._makeCell(none, none, none, onBar(color, behind), false, false, behind);
    const box = root._box(drawn, look, palette, color, own);
    if (!drawn.colored) {
      let plain = empty(behind);
      if (cellState === "active")
        plain = text(palette.barText);
      else if (cellState === "urgent")
        plain = nudge(color, behind);
      else if (cellState === "occupied")
        plain = nudge(Tone.toward(text(palette.barText), behind[0], 0.3), behind);
      return root._makeCell(box.fill, box.stroke, box.indicator, plain, false, false, behind);
    }
    const back = over(box.fill, behind);
    return root._makeCell(box.fill, box.stroke, box.indicator, box.onFill ? text(box.icon) : onBar(box.icon, back), false, box.onFill, back);
  }

  // What of a cell's box takes the bar's gradient (cell): filled on hover
  // its fill; in a merged run that draws its box, none; else its drawn
  // traits' `gradientPart`
  function _cellGradient(look, state, result) {
    if (result.showsHover)
      return BarPalette.gradientPart("fill", 1);
    if (state.group && BarLook.cellTraits(look, state.solid).groupCell)
      return null;
    return root._cellDrawn(look, state).gradientPart;
  }

  // What content on the bar itself reads on, opaque: the bar's background,
  // or over a wallpaper (`palette.backs`, BarEnrich) the colors under it at
  // its mean, darkest and brightest, with any shade the bar draws. [0] is
  // the mean, which mixes (muted, pressed) go toward.
  function _bar(palette) {
    return palette.backs ?? [root._opaque(palette.background)];
  }

  // `color` taken opaque
  function _opaque(color) {
    return Qt.alpha(color, 1);
  }

  // What reads on a fill the widget or run paints (`background`):
  // `preferred` or, where it doesn't read, the palette's foreground or
  // background, or black or white (readableOn). On a clear fill (a widget
  // with no color of its own) the text is on the bar: `preferred`.
  function _readable(palette, background, preferred) {
    if (Qt.color(background).a === 0)
      return preferred;
    return Tone.readableOn(background, preferred, [palette.barText, palette.background]);
  }

  function _makeCell(fill, stroke, indicator, content, showsHover, onFill, back) {
    return {
      "fill": fill,
      "stroke": stroke,
      "indicator": indicator,
      "content": content,
      "showsHover": showsHover,
      "onFill": onFill,
      "back": back
    };
  }

  function _make(fill, stroke, indicator, text, icon, iconFill, textOnFill, textBack, iconBack, iconOnFill) {
    return {
      "fill": fill,
      "stroke": stroke,
      "indicator": indicator,
      "text": text,
      "icon": icon,
      "iconFill": iconFill,
      "textOnFill": textOnFill,
      "textBack": textBack,
      "iconBack": iconBack,
      "iconOnFill": iconOnFill,
      "level": "transparent",
      "accent": "transparent"
    };
  }
}
