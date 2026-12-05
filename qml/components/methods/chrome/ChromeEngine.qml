pragma Singleton
import QtQuick

// Role: what chrome draws is made of: a surface's outline and the screen
// border's frame, the paint order and who draws a shape (pure). Hosts apply
// the answers (hosts/popout); the backing window draws them.
//
// Inputs: `opening` takes the stretch of a stroke to leave open and the
// radius a surface curves into it with at each end; `filletMargin` a stroke
// width and a fillet radius; all in px.
//
// Stages: none yet, extras only (`opening`, `filletMargin`); the kits SurfaceOutline,
// FrameOutline, PaintOrder and BackingRule are still read directly.
//
// Invariants: openings and fillet margins fall on whole pixels, so a
// surface's item, fillet ends and walls sit on whole pixels with its content.
//
// Known gaps: hosts still read SurfaceOutline, FrameOutline, PaintOrder and
// BackingRule directly (engines-baseline.json lists each read) until the
// stages that own those answers land; `tuning` is empty.
QtObject {
  id: root

  // The API: each extra's input keys and each output path's producer
  readonly property var api: ({
      "opening": {
        "in": ["start", "end", "startFillet", "endFillet"],
        "out": {
          "": "SurfaceOutline.openingOnWholePixels"
        },
        "extra": true
      },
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

  // A stretch of a stroke left open: `{ start, end, startFillet?, endFillet?, rule }`, or null when nothing is left
  function opening(input) {
    const {
      start,
      end,
      startFillet,
      endFillet
    } = input;
    return SurfaceOutline.openingOnWholePixels(input);
  }

  // The room a side wall's fillet takes along the edge: `{ margin, rule }`
  function filletMargin(input) {
    const {
      strokeWidth,
      radius
    } = input;
    return SurfaceOutline.filletMarginOnWholePixel(input);
  }
}
