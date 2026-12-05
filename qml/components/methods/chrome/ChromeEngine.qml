pragma Singleton
import QtQuick

// Role: what chrome draws is made of: a surface's outline and the screen
// border's frame, the paint order and who draws a shape (pure). Hosts apply
// the answers (hosts/popout); the backing window draws them.
//
// Inputs: `filletMargin` takes a stroke width and a fillet radius, in px.
//
// Stages: none yet, extras only (`filletMargin`); the kits SurfaceOutline,
// FrameOutline, PaintOrder and BackingRule are still read directly.
//
// Invariants: fillet margins fall on whole pixels, so a surface's item,
// fillet ends and walls sit on whole pixels with its content.
//
// Known gaps: hosts still read SurfaceOutline, FrameOutline, PaintOrder and
// BackingRule directly (engines-baseline.json lists each read) until the
// stages that own those answers land; `tuning` is empty.
QtObject {
  id: root

  // The API: each extra's input keys and each output path's producer
  readonly property var api: ({
      "filletMargin": {
        "in": ["strokeWidth", "radius"],
        "out": {
          "": "SurfaceOutline.filletMarginOnWholePixel"
        },
        "extra": true
      }
    })
  // Nothing tunable yet
  readonly property var tuning: ({})

  // The room a side wall's fillet takes along the edge: `{ margin, rule }`
  function filletMargin(input) {
    const {
      strokeWidth,
      radius
    } = input;
    return SurfaceOutline.filletMarginOnWholePixel(input);
  }
}
