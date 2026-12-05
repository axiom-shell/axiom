.pragma library
// ChromeEngine's contract rows (tests/EngineRows.qml): what each extra
// answers, one row per decision.

var rows = [
  {
    "id": "CH-01",
    "why": "an opening rounds inward to whole pixels, the start up and the end down, so neither the stroke nor a fillet half-covers one",
    "call": "opening",
    "input": {
      "start": 10.4,
      "end": 50.6
    },
    "expect": {
      "start": 11,
      "end": 50,
      "rule": "openingOnWholePixels"
    }
  },
  {
    "id": "CH-02",
    "why": "a fillet at an end takes no more than the room, the start's first and the end's from what is left",
    "call": "opening",
    "input": {
      "start": 0,
      "end": 30,
      "startFillet": 24,
      "endFillet": 24
    },
    "expect": {
      "start": 0,
      "end": 30,
      "startFillet": 24,
      "endFillet": 6,
      "rule": "filletFitsOpening"
    }
  },
  {
    "id": "CH-03",
    "why": "when rounding leaves no room (the end at or before the start), nothing is left open, so the answer is null",
    "call": "opening",
    "input": {
      "start": 5.5,
      "end": 5.2
    },
    "expect": null
  },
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
  },
  {
    "id": "CH-06",
    "why": "a stroke hole lies across the stroke's own width with a pixel of anti-aliased fringe either side",
    "call": "strokeHoleAcross",
    "input": {
      "near": 8,
      "strokeWidth": 2
    },
    "expect": {
      "near": 7,
      "far": 11,
      "rule": "strokeAndFringe"
    }
  }
]
