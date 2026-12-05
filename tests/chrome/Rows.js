.pragma library
// ChromeEngine's contract rows (tests/EngineRows.qml): what each extra
// answers, one row per decision.

var rows = [
  {
    "id": "CH-04",
    "why": "a radius under half the stroke is too tight for a fillet, so it takes no room",
    "call": "filletMargin",
    "input": {
      "strokeWidth": 2,
      "radius": 0.5
    },
    "expect": {
      "margin": 0,
      "rule": "tooTightForFillet"
    }
  },
  {
    "id": "CH-05",
    "why": "a fillet takes its arc's run from the stroke's edge to the wall's centre, rounded up to a whole pixel",
    "call": "filletMargin",
    "input": {
      "strokeWidth": 3,
      "radius": 10
    },
    "expect": {
      "margin": 9,
      "rule": "filletMarginOnWholePixel"
    }
  }
]
