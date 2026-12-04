.pragma library
// PlacementEngine's contract rows (tests/EngineRows.qml): what each extra
// answers, one row per decision.

var rows = [
  {
    "id": "PL-56",
    "why": "within attachSnap it attaches",
    "call": "attachedAt",
    "input": {
      "edgeName": "top",
      "spot": {
        "x": 0.5,
        "y": 0.02
      },
      "floats": true
    },
    "expect": {
      "edgeName": "top",
      "detached": false,
      "rule": "attachSnap"
    }
  },
  {
    "id": "PL-57",
    "why": "past attachSnap it detaches at that distance",
    "call": "attachedAt",
    "input": {
      "edgeName": "top",
      "spot": {
        "x": 0.5,
        "y": 0.05
      },
      "floats": true
    },
    "expect": {
      "detached": true,
      "across": 0.05,
      "rule": "attachSnap"
    }
  }
];
