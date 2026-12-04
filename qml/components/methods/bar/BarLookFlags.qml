pragma Singleton

import QtQuick

// A widget style's flag traits (each a boolean, `fallback` a style name) as
// one cell table (`flagRows`) read by BarLook.traitsOf: a row's `then` is the
// value, or the name of a function here called with the look. Pure.
QtObject {
  id: root

  // The flag traits of each widget style (BarStyle.widgetStyle's enum), and
  // of a Workspaces cell's solid box (`solid`), read by BarLook.traitsOf; a
  // row's `then` is the value, or the name of a function here called with
  // the look. Never a bar's style, `solid`: its widget traits are a filled
  // box's. A `fallback` row's style name is never called.
  //   boxed           each widget sits on a box of its own: only these
  //                   styles have shapes, grouping and runs
  //   hasBox(look)    that box can chain in a powerline or hang from the
  //                   edge as a tab (split's badge has none)
  //   hoverFills      "Fill on hover" applies: a boxed style that isn't
  //                   filled already
  //   opaque(look)    a powerline segment's fill hides what's under it, so
  //                   the next starts square beneath its end cap
  //   cellOpaque      a cell's box hides what's under it (cells chained in
  //                   a powerline)
  //   boxedInRun      a widget or cell in a merged run still draws a box of
  //                   its own (split's: a widget that doesn't split, and a
  //                   cell; solid's)
  //   groupCell       a cell in a merged run draws no box: its color moves
  //                   to its content
  //   iconPart        draws an icon part filled in its color and a label
  //                   apart (split: the label's fill is the look's
  //                   split.label)
  //   runTints        a merged run's strip of the bar gradient is a tint
  //                   (its labels'), under icon parts in their own slices
  //   colored         its widgets' own colors show at all: plain text tells
  //                   a cell's states apart by fading alone, and has
  //                   nothing for the bar gradient to color
  //   tints           its box is a see-through tint of its color (a box
  //                   at rest under another shows through it)
  //   line            draws a line along one side (underline)
  //   stroke          draws an outline (outline)
  //   fallback        the style a widget that can't draw this one draws
  //                   in (split's, for a widget that doesn't split), or null

  readonly property var axes: ({
      "style": ["filled", "tinted", "outline", "split", "underline", "accentText", "plain", "solid"],
      "trait": ["boxed", "hasBox", "hoverFills", "opaque", "cellOpaque", "boxedInRun", "groupCell", "iconPart", "runTints", "colored", "tints", "line", "stroke", "fallback"]
    })

  readonly property var flagRows: [
    {
      "id": "boxedStylesSitOnBoxes",
      "when": {
        "style": ["filled", "tinted", "outline", "split", "solid"],
        "trait": "boxed"
      },
      "then": true,
      "why": "Each widget sits on a box of its own: only these styles have shapes, grouping and runs."
    },
    {
      "id": "unboxedStylesDrawNoBox",
      "when": {
        "style": ["underline", "accentText", "plain"],
        "trait": "boxed"
      },
      "then": false,
      "why": "An unboxed style has no box, so no shape, grouping or runs."
    },
    {
      "id": "boxesChainAndHang",
      "when": {
        "style": ["filled", "tinted", "outline", "solid"],
        "trait": "hasBox"
      },
      "then": true,
      "why": "The box chains in a powerline or hangs from the edge as a tab."
    },
    {
      "id": "splitBadgeHasNoBox",
      "when": {
        "style": "split",
        "trait": "hasBox"
      },
      "then": "splitHasBox",
      "why": "Split's icon part has a box unless it is a badge."
    },
    {
      "id": "noBoxToChain",
      "when": {
        "style": ["underline", "accentText", "plain"],
        "trait": "hasBox"
      },
      "then": false,
      "why": "With no box there is nothing to chain or hang."
    },
    {
      "id": "unfilledBoxesFillOnHover",
      "when": {
        "style": ["tinted", "outline"],
        "trait": "hoverFills"
      },
      "then": true,
      "why": "\"Fill on hover\" applies to a boxed style that isn't filled already."
    },
    {
      "id": "noFillOnHover",
      "when": {
        "style": ["filled", "split", "underline", "accentText", "plain", "solid"],
        "trait": "hoverFills"
      },
      "then": false,
      "why": "A style filled already, or with no box, has nothing to fill on hover."
    },
    {
      "id": "filledSegmentsHideBeneath",
      "when": {
        "style": ["filled", "solid"],
        "trait": "opaque"
      },
      "then": true,
      "why": "A powerline segment's fill hides what's under it, so the next starts square beneath its end cap."
    },
    {
      "id": "splitHidesBeneathOnAColor",
      "when": {
        "style": "split",
        "trait": "opaque"
      },
      "then": "splitOpaque",
      "why": "Split's segment hides what's under it where its label is filled in its color."
    },
    {
      "id": "segmentsShowThrough",
      "when": {
        "style": ["tinted", "outline", "underline", "accentText", "plain"],
        "trait": "opaque"
      },
      "then": false,
      "why": "The segment shows what's under it."
    },
    {
      "id": "filledCellsHideBeneath",
      "when": {
        "style": ["filled", "split", "solid"],
        "trait": "cellOpaque"
      },
      "then": true,
      "why": "A cell's box hides what's under it."
    },
    {
      "id": "cellsShowThrough",
      "when": {
        "style": ["tinted", "outline", "underline", "accentText", "plain"],
        "trait": "cellOpaque"
      },
      "then": false,
      "why": "A cell's box shows what's under it."
    },
    {
      "id": "runKeepsEachBox",
      "when": {
        "style": ["split", "solid"],
        "trait": "boxedInRun"
      },
      "then": true,
      "why": "A widget or cell in a merged run still draws a box of its own."
    },
    {
      "id": "runDrawsOneBox",
      "when": {
        "style": ["filled", "tinted", "outline", "underline", "accentText", "plain"],
        "trait": "boxedInRun"
      },
      "then": false,
      "why": "The merged run draws the one box."
    },
    {
      "id": "runCellsGiveUpTheirBox",
      "when": {
        "style": ["filled", "tinted", "outline"],
        "trait": "groupCell"
      },
      "then": true,
      "why": "A cell in a merged run draws no box: its color moves to its content."
    },
    {
      "id": "runCellsKeepTheirBox",
      "when": {
        "style": ["split", "underline", "accentText", "plain", "solid"],
        "trait": "groupCell"
      },
      "then": false,
      "why": "A cell keeps its own look in a merged run."
    },
    {
      "id": "splitDrawsAnIconPart",
      "when": {
        "style": "split",
        "trait": "iconPart"
      },
      "then": true,
      "why": "Split draws an icon part filled in its color and a label apart."
    },
    {
      "id": "noIconPart",
      "when": {
        "style": ["filled", "tinted", "outline", "underline", "accentText", "plain", "solid"],
        "trait": "iconPart"
      },
      "then": false,
      "why": "Every other style is one box with no parts."
    },
    {
      "id": "splitRunsTint",
      "when": {
        "style": "split",
        "trait": "runTints"
      },
      "then": true,
      "why": "A merged run's strip of the bar gradient is split's labels' tint."
    },
    {
      "id": "runsTakeNoTint",
      "when": {
        "style": ["filled", "tinted", "outline", "underline", "accentText", "plain", "solid"],
        "trait": "runTints"
      },
      "then": false,
      "why": "A merged run's strip of the bar gradient is no tint."
    },
    {
      "id": "plainShowsNoColor",
      "when": {
        "style": "plain",
        "trait": "colored"
      },
      "then": false,
      "why": "Plain text tells states apart by fading alone and has nothing for the bar gradient to color."
    },
    {
      "id": "stylesShowTheirColor",
      "when": {
        "style": ["filled", "tinted", "outline", "split", "underline", "accentText", "solid"],
        "trait": "colored"
      },
      "then": true,
      "why": "The widgets' own colors show."
    },
    {
      "id": "tintedBoxesShowThrough",
      "when": {
        "style": "tinted",
        "trait": "tints"
      },
      "then": true,
      "why": "A tinted box is a see-through tint of its color."
    },
    {
      "id": "boxesDoNotTint",
      "when": {
        "style": ["filled", "outline", "split", "underline", "accentText", "plain", "solid"],
        "trait": "tints"
      },
      "then": false,
      "why": "The box is not a tint of its color."
    },
    {
      "id": "underlineDrawsALine",
      "when": {
        "style": "underline",
        "trait": "line"
      },
      "then": true,
      "why": "Underline draws a line along one side."
    },
    {
      "id": "noLine",
      "when": {
        "style": ["filled", "tinted", "outline", "split", "accentText", "plain", "solid"],
        "trait": "line"
      },
      "then": false,
      "why": "Every other style draws no line."
    },
    {
      "id": "outlineDrawsAStroke",
      "when": {
        "style": "outline",
        "trait": "stroke"
      },
      "then": true,
      "why": "Outline draws an outline."
    },
    {
      "id": "noStroke",
      "when": {
        "style": ["filled", "tinted", "split", "underline", "accentText", "plain", "solid"],
        "trait": "stroke"
      },
      "then": false,
      "why": "Every other style draws no outline."
    },
    {
      "id": "splitFallsBackToFilled",
      "when": {
        "style": "split",
        "trait": "fallback"
      },
      "then": "filled",
      "why": "A widget that doesn't split draws as filled."
    },
    {
      "id": "noFallback",
      "when": {
        "style": ["filled", "tinted", "outline", "underline", "accentText", "plain", "solid"],
        "trait": "fallback"
      },
      "then": null,
      "why": "Every widget draws the style itself."
    }
  ]

  // Split's icon part has a box unless it is a badge
  function splitHasBox(look) {
    return look.split.icon !== "badge";
  }

  // Split's segment hides what's under it where its label is filled in its
  // color
  function splitOpaque(look) {
    return look.split.label === "color";
  }
}
