pragma Singleton

import QtQuick

// The Look's statement of what the Paint layer paints for a style: what its
// box paints (`box`), which part takes the bar gradient (`gradientPart`) and
// what an Auto color is seen against (`autoContrast`), as one cell table
// (`paintRows`) read by BarLook.traitsOf. A row's `then` is the value, or the
// name of a function here called with the look. Pure.
QtObject {
  id: root

  // The paint traits of each widget style (BarStyle.widgetStyle's enum), and
  // of a Workspaces cell's solid box (`solid`), read by BarLook.traitsOf; a
  // row's `then` is the value, or the name of a function here called with
  // the look:
  //   box             what a box of the style paints each part in ({ fill,
  //                   stroke, indicator, text, icon }): "color" (its own
  //                   color), "tint" (that at the look's tint), "unfilled"
  //                   (clear: its color cleared where it fills on hover),
  //                   "own" (what reads on its color: its content reads on
  //                   its own fill), "bar" (the bar's text), or null
  //                   (nothing); `keepsIcon`, the icon keeps its color under
  //                   the bar's text color (it carries the state). Null for
  //                   a style that draws parts apart instead (iconPart)
  //   gradientPart(look)  what of a widget's background takes the bar's
  //                   gradient ({ part, alpha }), or null: none
  //   autoContrast(look)  what an Auto color is seen against and how much
  //                   it must stand out ({ onRun, minContrast }): onRun,
  //                   a merged run's background instead of the bar; a
  //                   fill need only show (1.3), text, strokes and icons
  //                   must read (3)

  readonly property var axes: ({
      "style": ["filled", "tinted", "outline", "split", "underline", "accentText", "plain", "solid"],
      "trait": ["box", "gradientPart", "autoContrast"]
    })

  readonly property var paintRows: [
    {
      "id": "filledBoxPaintsItsColor",
      "when": {
        "style": "filled",
        "trait": "box"
      },
      "then": {
        "fill": "color",
        "stroke": null,
        "indicator": null,
        "text": "own",
        "icon": "own",
        "keepsIcon": false
      },
      "why": "A filled box paints its color, and its content reads on it."
    },
    {
      "id": "tintedBoxPaintsATint",
      "when": {
        "style": "tinted",
        "trait": "box"
      },
      "then": {
        "fill": "tint",
        "stroke": null,
        "indicator": null,
        "text": "color",
        "icon": "color",
        "keepsIcon": false
      },
      "why": "A tinted box paints a tint of its color."
    },
    {
      "id": "outlineBoxPaintsItsStroke",
      "when": {
        "style": "outline",
        "trait": "box"
      },
      "then": {
        "fill": "unfilled",
        "stroke": "color",
        "indicator": null,
        "text": "color",
        "icon": "color",
        "keepsIcon": false
      },
      "why": "An outline box paints its stroke in its color and leaves the fill clear."
    },
    {
      "id": "splitPaintsItsParts",
      "when": {
        "style": "split",
        "trait": "box"
      },
      "then": null,
      "why": "Split draws its parts apart instead (iconPart)."
    },
    {
      "id": "underlinePaintsItsLine",
      "when": {
        "style": "underline",
        "trait": "box"
      },
      "then": {
        "fill": null,
        "stroke": null,
        "indicator": "color",
        "text": "bar",
        "icon": "bar",
        "keepsIcon": false
      },
      "why": "Underline paints its line in its color and its content in the bar's text."
    },
    {
      "id": "accentTextPaintsItsIcon",
      "when": {
        "style": "accentText",
        "trait": "box"
      },
      "then": {
        "fill": null,
        "stroke": null,
        "indicator": null,
        "text": "bar",
        "icon": "color",
        "keepsIcon": true
      },
      "why": "Colored icons carry the state, the label the bar's text."
    },
    {
      "id": "plainPaintsTheBarText",
      "when": {
        "style": "plain",
        "trait": "box"
      },
      "then": {
        "fill": null,
        "stroke": null,
        "indicator": null,
        "text": "bar",
        "icon": "bar",
        "keepsIcon": false
      },
      "why": "Plain text paints in the bar's text color."
    },
    {
      "id": "solidBoxPaintsEveryPart",
      "when": {
        "style": "solid",
        "trait": "box"
      },
      "then": {
        "fill": "color",
        "stroke": "color",
        "indicator": "color",
        "text": "own",
        "icon": "own",
        "keepsIcon": false
      },
      "why": "A solid box is filled whatever the bar's style, its outline and line in its color too."
    },
    {
      "id": "gradientOnTheFill",
      "when": {
        "style": ["filled", "solid"],
        "trait": "gradientPart"
      },
      "then": {
        "part": "fill",
        "alpha": 1
      },
      "why": "The bar gradient colors the fill."
    },
    {
      "id": "gradientOnTheTint",
      "when": {
        "style": "tinted",
        "trait": "gradientPart"
      },
      "then": "tintGradient",
      "why": "The bar gradient colors the fill at the tint's opacity."
    },
    {
      "id": "gradientOnTheStroke",
      "when": {
        "style": "outline",
        "trait": "gradientPart"
      },
      "then": {
        "part": "stroke",
        "alpha": 1
      },
      "why": "The bar gradient colors the stroke."
    },
    {
      "id": "gradientOnTheIconPart",
      "when": {
        "style": "split",
        "trait": "gradientPart"
      },
      "then": {
        "part": "iconFill",
        "alpha": 1
      },
      "why": "The bar gradient colors the icon part's fill."
    },
    {
      "id": "gradientOnTheLine",
      "when": {
        "style": "underline",
        "trait": "gradientPart"
      },
      "then": {
        "part": "indicator",
        "alpha": 1
      },
      "why": "The bar gradient colors the line."
    },
    {
      "id": "noGradientPart",
      "when": {
        "style": ["accentText", "plain"],
        "trait": "gradientPart"
      },
      "then": null,
      "why": "No background part takes the bar gradient."
    },
    {
      "id": "filledAutoOnRunOrFill",
      "when": {
        "style": "filled",
        "trait": "autoContrast"
      },
      "then": "filledContrast",
      "why": "An Auto color is seen against a merged run's background, else against the fill."
    },
    {
      "id": "autoTextReadsOnTheBar",
      "when": {
        "style": ["tinted", "outline", "underline", "accentText", "plain"],
        "trait": "autoContrast"
      },
      "then": {
        "onRun": false,
        "minContrast": 3
      },
      "why": "Text, strokes and icons on the bar must read."
    },
    {
      "id": "splitAutoOnRunOrLabel",
      "when": {
        "style": "split",
        "trait": "autoContrast"
      },
      "then": "splitContrast",
      "why": "An Auto color is seen against a merged run or the bar, by the label's fill."
    },
    {
      "id": "solidAutoFillShows",
      "when": {
        "style": "solid",
        "trait": "autoContrast"
      },
      "then": {
        "onRun": false,
        "minContrast": 1.3
      },
      "why": "A fill need only show."
    }
  ]

  // A tint's gradient, at the tint's opacity
  function tintGradient(look) {
    return {
      "part": "fill",
      "alpha": look.tint
    };
  }

  // What an Auto color on a filled look is seen against: a merged run, or
  // the bar
  function filledContrast(look) {
    return look.grouping === "merged" ? {
      "onRun": true,
      "minContrast": 3
    } : {
      "onRun": false,
      "minContrast": 1.3
    };
  }

  // What an Auto color on a split look is seen against: a merged run, or the
  // bar, and how much it must stand out (the label's fill is a color of its
  // own when it is "color")
  function splitContrast(look) {
    const mergedLook = look.grouping === "merged";
    return {
      "onRun": mergedLook,
      "minContrast": mergedLook || look.split.label === "color" ? 1.3 : 3
    };
  }
}
