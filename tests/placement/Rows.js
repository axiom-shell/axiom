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
  },
  {
    "id": "PL-58",
    "why": "a spot puts the box's top-left there, clamped",
    "call": "freePlace",
    "input": {
      "width": 1000,
      "height": 600,
      "insets": {
        "top": 50,
        "bottom": 10,
        "left": 10,
        "right": 10
      },
      "box": {
        "width": 200,
        "height": 100
      },
      "opener": null,
      "anchor": {
        "at": "centre"
      },
      "cursor": null,
      "spot": {
        "x": 120,
        "y": 200
      }
    },
    "expect": {
      "x": 120,
      "y": 200,
      "slideFrom": "left",
      "rule": "spotPlacesIt"
    }
  },
  {
    "id": "PL-59",
    "why": "an opener on a known edge: centred on it, flush with the inset, sliding from that edge",
    "call": "freePlace",
    "input": {
      "width": 1000,
      "height": 600,
      "insets": {
        "top": 50,
        "bottom": 10,
        "left": 10,
        "right": 10
      },
      "box": {
        "width": 200,
        "height": 100
      },
      "opener": {
        "x": 860,
        "y": 5,
        "width": 30,
        "height": 30,
        "edge": "top"
      },
      "anchor": {
        "at": "centre"
      },
      "cursor": null,
      "spot": null
    },
    "expect": {
      "x": 775,
      "y": 50,
      "slideFrom": "top",
      "rule": "openerPlacesIt"
    }
  },
  {
    "id": "PL-60",
    "why": "a cursor anchor with the cursor known centres on it, clamped",
    "call": "freePlace",
    "input": {
      "width": 1000,
      "height": 600,
      "insets": {
        "top": 50,
        "bottom": 10,
        "left": 10,
        "right": 10
      },
      "box": {
        "width": 200,
        "height": 100
      },
      "opener": null,
      "anchor": {
        "at": "cursor"
      },
      "cursor": {
        "x": 900,
        "y": 550
      },
      "spot": null
    },
    "expect": {
      "x": 790,
      "y": 490,
      "slideFrom": "bottom",
      "rule": "cursorCentersIt"
    }
  },
  {
    "id": "PL-61",
    "why": "a point anchor centres on that % of the screen",
    "call": "freePlace",
    "input": {
      "width": 1000,
      "height": 600,
      "insets": {
        "top": 50,
        "bottom": 10,
        "left": 10,
        "right": 10
      },
      "box": {
        "width": 200,
        "height": 100
      },
      "opener": null,
      "anchor": {
        "at": "point",
        "x": 80,
        "y": 70
      },
      "cursor": null,
      "spot": null
    },
    "expect": {
      "x": 700,
      "y": 370,
      "slideFrom": "bottom",
      "rule": "pointCentersIt"
    }
  },
  {
    "id": "PL-62",
    "why": "a cursor anchor before the cursor is known centres on the free area",
    "call": "freePlace",
    "input": {
      "width": 1000,
      "height": 600,
      "insets": {
        "top": 50,
        "bottom": 10,
        "left": 10,
        "right": 10
      },
      "box": {
        "width": 200,
        "height": 100
      },
      "opener": null,
      "anchor": {
        "at": "cursor"
      },
      "cursor": null,
      "spot": null
    },
    "expect": {
      "x": 400,
      "y": 270,
      "slideFrom": "bottom",
      "rule": "freeAreaCentersIt"
    }
  },
  {
    "id": "PL-63",
    "why": "the editor's call (centre anchor, no opener, cursor or spot) centres on the free area",
    "call": "freePlace",
    "input": {
      "width": 1000,
      "height": 600,
      "insets": {
        "top": 50,
        "bottom": 10,
        "left": 10,
        "right": 10
      },
      "box": {
        "width": 200,
        "height": 100
      },
      "opener": null,
      "anchor": {
        "at": "centre"
      },
      "cursor": null,
      "spot": null
    },
    "expect": {
      "x": 400,
      "y": 270,
      "slideFrom": "bottom",
      "rule": "freeAreaCentersIt"
    }
  }
];
