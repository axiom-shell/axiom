pragma Singleton
import QtQuick

// A bar's widget style resolved once (`resolve`: barConfig.look): the
// shared BarStyle and the bar's own style merged, every "as drawn" rule
// applied, and the style's traits from its trait tables (BarLookFlags,
// BarLookPaints). What a style
// is lives here alone: nothing else compares a widgetStyle name. No
// colors (BarWidgetStyle, BarPalette) and no geometry beyond what the look's own
// fields need (BarShapes). As drawn: an unboxed style draws rounded and
// separate; a powerline draws as separate where there's nothing to chain (a
// badge, tabs); a separate badge saved as a tab draws rounded; the
// separators draw none in a powerline, where widgets touch; plain text has
// no gradient. The shadow stays flat on barConfig (shadow / shadowColor /
// shadowSize, `merge`): popouts, the border, the blur backing and
// WindowLookConfig read it, and it isn't widget styling.
QtObject {
  id: root

  // The style whose rows decide `name`'s traits: an unknown style is
  // filled's
  function _traitStyleOf(name) {
    return BarLookFlags.axes.style.indexOf(name) >= 0 ? name : "filled";
  }

  // One trait of a style on `look`: `{ value, rule }` from the row of its
  // trait tables that holds the cell. A `then` naming a function of the
  // row's file is called with `look`, any other is the value
  function _traitOf(style, trait, look) {
    const flag = BarLookFlags.axes.trait.indexOf(trait) >= 0;
    const file = flag ? BarLookFlags : BarLookPaints;
    const rows = flag ? BarLookFlags.flagRows : BarLookPaints.paintRows;
    const row = rows.find(candidate => candidate.when.trait === trait && [].concat(candidate.when.style).indexOf(style) >= 0);
    return {
      "value": typeof row.then === "string" && typeof file[row.then] === "function" ? file[row.then](look) : row.then,
      "rule": row.id
    };
  }

  // A style's traits for `look` (every trait of BarLookFlags and
  // BarLookPaints, their functions evaluated), and `rules`: the id of the
  // row that decided each. An unknown style is filled's
  function traitsOf(name, look) {
    const style = root._traitStyleOf(name);
    const traits = {};
    const rules = {};
    for (const trait of BarLookFlags.axes.trait.concat(BarLookPaints.axes.trait)) {
      const decided = root._traitOf(style, trait, look);
      traits[trait] = decided.value;
      rules[trait] = decided.rule;
    }
    traits.rules = rules;
    return traits;
  }

  // A Workspaces cell's traits on `look`: a solid box's (`solidTraits`),
  // else the look's own
  function cellTraits(look, solid) {
    return solid ? look.solidTraits : look.traits;
  }

  // A bar's BarStyle values: its own style's (`own`), each key it leaves
  // null the shared one's (`section`, BarStyle.values), the shadow as flat
  // shadow / shadowColor / shadowSize
  function merge(section, own) {
    const values = {};
    for (const key in section) {
      if (key === "shadow")
        continue;
      values[key] = own[key] ?? section[key];
    }
    const shadow = own.shadow ?? {};
    values.shadow = shadow.enabled ?? section.shadow.enabled;
    values.shadowColor = shadow.color ?? section.shadow.color;
    values.shadowSize = shadow.size ?? section.shadow.size;
    return values;
  }

  // A bar's look (barConfig.look) from the shared style (`section`) and
  // its own (`own`, merge), on a bar of `barConfig`'s geometry ({ thickness,
  // innerPadding, innerGap (as scaled), radius (the interior radius, for a
  // look with no widget radius), far (its outer edge is at the far side:
  // a bottom or right bar) }, or null for the look alone, its geometry's
  // fields then null):
  //   values      the merged BarStyle values, as saved
  //   style       widgetStyle
  //   traits      its traits (traitsOf)
  //   solidTraits a Workspaces cell's solid box's traits on this look
  //               (traitsOf)
  //   radius      the widgets' corner radius
  //   textScale   the text size (%)
  //   tint        a tint's opacity (0-1)
  //   textColor   one text color for every widget (a name), "" for Auto
  //   hoverFill   "Fill on hover", as drawn: on, for a style it applies to
  //   outline     { width, stroke }: an outline's, or null
  //   line        { width, side, farSide (the side further from the bar's
  //               outer edge, in item coordinates) }: underline's, or null
  //   shape       { name (as drawn: rounded for an unboxed style, and for
  //               a separate split badge saved as a tab), ends,
  //               tabCorners, tabFillet (BarTabs.tabFillet: the bar
  //               fills it in, BarEngine.model; else 0),
  //               radius (the look's), outline (the look's), capped (a
  //               box is drawn at a widget's or run's ends: not for an
  //               unboxed style, nor a badge but in a merged run) }: what
  //               BarShapes.segment keeps content clear of
  //   grouping    as drawn: separate for unboxed styles, and a powerline
  //               of what can't chain (a badge, tabs)
  //   split       { icon, label (the label's fill as drawn: a badge's
  //               none), labelColor (a name), cap (BarShapes.dividerCap
  //               of the shape and the divider), room
  //               (BarShapes.splitRoom), badgePad }: an icon part's
  //               (split's), or null. Only a widget showing an icon part
  //               and a label splits (BarShapes.iconTextSplit)
  //   group       { color, strokeColor }: a merged run's (names)
  //   gradient    the bar gradient's colors (names, start to end), or
  //               null: none, or a style with no color of its own to show
  //               (`colored`: plain text)
  //   separators  { style (as drawn: none in a powerline, where widgets
  //               touch), color, thickness, gap }
  //   accentLine  { side, color, fade, width }, or null for none
  function resolve(section, own, barConfig) {
    const values = root.merge(section, own);
    const style = values.widgetStyle;
    const traitStyle = root._traitStyleOf(style);
    const look = {
      "values": values,
      "style": style,
      "radius": values.widgetRadius ?? barConfig?.radius ?? null,
      "textScale": values.textScale,
      "tint": values.tintOpacity / 100,
      "textColor": values.widgetTextColor,
      "split": root._splitOf(values, traitStyle, barConfig),
      "group": {
        "color": values.groupColor,
        "strokeColor": values.groupStrokeColor
      },
      "gradient": root._gradientColors(values, traitStyle),
      "accentLine": values.accentLine !== "none" ? {
        "side": values.accentLine,
        "color": values.accentLineColor,
        "fade": values.accentLineFade,
        "width": values.accentLineWidth
      } : null
    };
    look.grouping = root._groupingOf(look, traitStyle);
    look.shape = {
      "name": root._traitOf(traitStyle, "boxed", look).value ? root._shapeOf(look, traitStyle) : "rounded",
      "ends": values.widgetEnds,
      "tabCorners": values.tabCorners,
      "tabFillet": 0,
      "radius": look.radius,
      "outline": null,
      "capped": false
    };
    look.traits = root.traitsOf(style, look);
    look.solidTraits = root.traitsOf("solid", look);
    look.hoverFill = values.hoverFill && look.traits.hoverFills;
    look.outline = look.traits.stroke ? {
      "width": values.outlineWidth,
      "stroke": values.outlineStroke
    } : null;
    look.shape.capped = look.traits.boxed && (look.traits.hasBox || look.grouping === "merged");
    look.shape.outline = look.outline;
    look.line = look.traits.line ? {
      "width": values.lineWidth,
      "side": values.lineSide,
      "farSide": (values.lineSide === "inner") !== (barConfig?.far ?? false)
    } : null;
    look.separators = {
      "style": look.grouping === "powerline" ? "none" : values.separatorStyle,
      "color": values.separatorColor,
      "thickness": values.separatorThickness,
      "gap": values.separatorGap
    };
    return look;
  }

  // Grouping as drawn: a powerline draws as separate where there's
  // nothing to chain: an unboxed style, a split badge (no box), tabs
  // (each hangs from the edge; the option is hidden for them)
  function _groupingOf(look, style) {
    const grouping = look.values.widgetGrouping;
    if (!root._traitOf(style, "boxed", look).value)
      return "separate";
    if (grouping !== "powerline")
      return grouping;
    return !root._traitOf(style, "hasBox", look).value || look.values.widgetShape === "tab" ? "separate" : "powerline";
  }

  // The shape as drawn of a boxed look: a separate split badge has no box
  // to hang from the edge, so a tab saved with it draws rounded (the
  // option is hidden there); a merged run of badges is one tab still
  function _shapeOf(look, style) {
    const shape = look.values.widgetShape;
    return !root._traitOf(style, "hasBox", look).value && root._traitOf(style, "boxed", look).value && look.values.widgetGrouping !== "merged" && shape === "tab" ? "rounded" : shape;
  }

  // A split look's icon part and label (look.split) on a bar of
  // `barConfig`'s geometry, or null for a style with no icon part
  function _splitOf(values, style, barConfig) {
    if (!root._traitOf(style, "iconPart", null).value)
      return null;
    const thickness = barConfig?.thickness ?? null;
    const splitCap = BarShapes.dividerCap(values.widgetShape, values.splitDivider);
    return {
      "icon": values.splitIcon,
      "label": values.splitIcon === "badge" ? "none" : values.splitLabelFill,
      "labelColor": values.splitLabelColor,
      "cap": splitCap,
      "room": barConfig ? BarShapes.splitRoom({
        "icon": values.splitIcon,
        "cap": splitCap,
        "thickness": thickness,
        "padding": barConfig.innerPadding,
        "spacing": barConfig.iconGap,
        "badgePad": barConfig.innerGap
      }) : -1,
      "badgePad": barConfig?.innerGap ?? null
    };
  }

  // The bar gradient's colors (look.gradient), start to end, or null: none,
  // or a style with no color of its own to show
  function _gradientColors(values, style) {
    if (!values.gradient || !root._traitOf(style, "colored", null).value)
      return null;
    const via = values.gradientVia ? [values.gradientVia] : [];
    return [values.gradientFrom].concat(via, [values.gradientTo]);
  }
}
