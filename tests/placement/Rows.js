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
  },
  {
    "id": "PL-64",
    "why": "a placed anchor at 0, 0 centres the box on its grid, within half a cell of the centre anchor",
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
        "height": 110
      },
      "opener": null,
      "anchor": {
        "at": "placed",
        "x": 0,
        "y": 0
      },
      "cursor": null,
      "spot": null,
      "grid": {
        "unit": 160,
        "gap": 20,
        "pad": 20,
        "cols": 4,
        "rows": 2
      }
    },
    "expect": {
      "x": 378,
      "y": 245,
      "slideFrom": "top",
      "rule": "gridPlacesIt"
    }
  },
  {
    "id": "PL-65",
    "why": "a placed anchor's cells count from centred: three right, two up",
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
        "height": 110
      },
      "opener": null,
      "anchor": {
        "at": "placed",
        "x": 3,
        "y": -2
      },
      "cursor": null,
      "spot": null,
      "grid": {
        "unit": 160,
        "gap": 20,
        "pad": 20,
        "cols": 4,
        "rows": 2
      }
    },
    "expect": {
      "x": 513,
      "y": 155,
      "slideFrom": "top",
      "rule": "gridPlacesIt"
    }
  },
  {
    "id": "PL-66",
    "why": "past the lattice it keeps to the first cells; down, a cell under the top inset is clamped clear of it",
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
        "height": 110
      },
      "opener": null,
      "anchor": {
        "at": "placed",
        "x": -100,
        "y": -100
      },
      "cursor": null,
      "spot": null,
      "grid": {
        "unit": 160,
        "gap": 20,
        "pad": 20,
        "cols": 4,
        "rows": 2
      }
    },
    "expect": {
      "x": 18,
      "y": 50,
      "slideFrom": "top",
      "rule": "gridPlacesIt"
    }
  },
  {
    "id": "PL-67",
    "why": "the cells of a spot on the grid are PL-65's: its fixed point in one step",
    "call": "freeCells",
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
        "height": 110
      },
      "grid": {
        "unit": 160,
        "gap": 20,
        "pad": 20,
        "cols": 4,
        "rows": 2
      },
      "spot": {
        "x": 513,
        "y": 155
      }
    },
    "expect": {
      "x": 3,
      "y": -2,
      "rule": "placedCellsOf"
    }
  },
  {
    "id": "PL-68",
    "why": "a spot off the grid gives the nearest cells",
    "call": "freeCells",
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
        "height": 110
      },
      "grid": {
        "unit": 160,
        "gap": 20,
        "pad": 20,
        "cols": 4,
        "rows": 2
      },
      "spot": {
        "x": 500,
        "y": 160
      }
    },
    "expect": {
      "x": 3,
      "y": -2
    }
  },
  {
    "id": "PL-69",
    "why": "a spot past the start gives the nearest cells whose box is wholly in the free area, never under the top inset",
    "call": "freeCells",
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
        "height": 110
      },
      "grid": {
        "unit": 160,
        "gap": 20,
        "pad": 20,
        "cols": 4,
        "rows": 2
      },
      "spot": {
        "x": 0,
        "y": 0
      }
    },
    "expect": {
      "x": -8,
      "y": -4
    }
  },
  {
    "id": "PL-70",
    "why": "a spot past the end gives the last cells inside",
    "call": "freeCells",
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
        "height": 110
      },
      "grid": {
        "unit": 160,
        "gap": 20,
        "pad": 20,
        "cols": 4,
        "rows": 2
      },
      "spot": {
        "x": 950,
        "y": 590
      }
    },
    "expect": {
      "x": 9,
      "y": 5
    }
  },
  {
    "id": "PL-71",
    "why": "a placed anchor with no grid falls to the free area's centre",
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
        "height": 110
      },
      "opener": null,
      "anchor": {
        "at": "placed",
        "x": 3,
        "y": -2
      },
      "cursor": null,
      "spot": null,
      "grid": null
    },
    "expect": {
      "x": 400,
      "y": 265,
      "slideFrom": "bottom",
      "rule": "freeAreaCentersIt"
    }
  }
];
