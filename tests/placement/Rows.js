.pragma library
// PlacementEngine's contract rows (tests/EngineRows.qml): what `model` and each
// extra answers, one row per decision.

var rows = [
  {
    "id": "PL-01",
    "why": "the user's bug: a wall end reaches where windows start, its fillet shrunk to the room there; a rule that keeps the radius fails",
    "call": "solve",
    "fixture": "userBar4Solve",
    "expect": {
      "ends": {
        "start": {
          "outcome": "wall",
          "line": 52,
          "rule": "wallFillet",
          "fillet": 12
        }
      }
    }
  },
  {
    "id": "PL-02",
    "why": "a fillet that fits keeps its radius",
    "call": "solve",
    "fixture": "userBar4Solve",
    "with": {
      "env": {
        "radius": 6
      }
    },
    "expect": {
      "ends": {
        "start": {
          "fillet": 6,
          "rule": "wallFillet"
        }
      }
    }
  },
  {
    "id": "PL-03",
    "why": "a radius larger than the room shrinks to the room, never straight",
    "call": "solve",
    "fixture": "userBar4Solve",
    "with": {
      "env": {
        "radius": 30
      }
    },
    "expect": {
      "ends": {
        "start": {
          "line": 52,
          "fillet": 8,
          "rule": "wallFillet"
        }
      }
    }
  },
  {
    "id": "PL-04",
    "why": "below the floor, the floor holds",
    "call": "solve",
    "fixture": "cornerSqueezeSolve",
    "expect": {
      "ends": {
        "start": {
          "fillet": 2,
          "rule": "wallFilletFloorWins"
        }
      }
    }
  },
  {
    "id": "PL-05",
    "why": "no radius, no fillet",
    "call": "solve",
    "fixture": "userBar4Solve",
    "with": {
      "env": {
        "radius": 0
      }
    },
    "expect": {
      "ends": {
        "start": {
          "fillet": 0,
          "outcome": "wall"
        }
      }
    }
  },
  {
    "id": "PL-06",
    "why": "the pill bar's exception to \"radii never shrink\": a join onto a pill shorter than its curve shrinks the curve to half the pill's length, the pill keeping its length",
    "call": "solve",
    "fixture": "pillTopShortSolve",
    "with": {
      "request": {
        "content": {
          "depth": 80
        }
      }
    },
    "expect": {
      "ends": {
        "start": {
          "fillet": 15,
          "rules": {
            "fillet": "pillFitRadii"
          }
        }
      }
    }
  },
  {
    "id": "PL-07",
    "why": "a hidden inner pill bar doesn't turn the border into a wall: the end looks past it",
    "call": "solve",
    "fixture": "hiddenPillInSolidBorderSolve",
    "expect": {
      "ends": {
        "start": {
          "outcome": "join",
          "rule": "faceOfInnermostShown"
        }
      }
    }
  },
  {
    "id": "PL-08",
    "why": "a hidden auto-hide solid bar isn't joinable: the end looks past it",
    "call": "solve",
    "fixture": "autoHideSolidTopSolve",
    "expect": {
      "ends": {
        "start": {
          "outcome": "join",
          "rule": "faceOfInnermostShown"
        }
      }
    }
  },
  {
    "id": "PL-09",
    "why": "a shown bar is never covered, whether or not it reserves space",
    "call": "solve",
    "fixture": "nonReservingTopSolve",
    "expect": {
      "ends": {
        "start": {
          "rule": "shownBarNeverCovered"
        }
      }
    }
  },
  {
    "id": "PL-10",
    "why": "past a transparent bar the box is its own, clear of the bar",
    "call": "solve",
    "fixture": "nonReservingTopSolve",
    "with": {
      "request": {
        "surface": "barPopout",
        "edgeName": "top",
        "anchor": {
          "barId": "top"
        },
        "follow": "opener"
      }
    },
    "expect": {
      "attach": {
        "detached": true,
        "rule": "detachedOnce"
      }
    }
  },
  {
    "id": "PL-11",
    "why": "one derivation of detached: a floating bar showing no islands",
    "call": "solve",
    "fixture": "floatingNoIslandsSolve",
    "with": {
      "request": {
        "edgeName": "top"
      }
    },
    "expect": {
      "attach": {
        "detached": true,
        "rule": "detachedOnce"
      }
    }
  },
  {
    "id": "PL-12",
    "why": "a widget's menu grows out of its own bar, not the one inside it",
    "call": "solve",
    "fixture": "pillsNoneTopSolve",
    "with": {
      "request": {
        "surface": "barPopout",
        "edgeName": "top",
        "anchor": {
          "barId": "pill"
        },
        "follow": "opener"
      }
    },
    "expect": {
      "attach": {
        "barId": "pill",
        "rule": "followOneBar"
      }
    }
  },
  {
    "id": "PL-13",
    "why": "a hidden bar is neither followed nor bare",
    "call": "solve",
    "fixture": "hiddenPillTopSolve",
    "with": {
      "request": {
        "edgeName": "top"
      }
    },
    "expect": {
      "attach": {
        "barId": "",
        "rule": "followOneBar"
      }
    }
  },
  {
    "id": "PL-14",
    "why": "pills inside a solid bar: the join is on the bar's stroke",
    "call": "drawn",
    "fixture": "solidPillsTopDrawn",
    "expect": {
      "contacts": [
        {
          "sink": "bar",
          "outcome": "join"
        },
        {
          "edgeName": "bottom",
          "sink": "screen",
          "outcome": "join"
        }
      ]
    }
  },
  {
    "id": "PL-15",
    "why": "with a strip open, the end joins the border",
    "call": "solve",
    "fixture": "stripTopSolve",
    "expect": {
      "ends": {
        "start": {
          "outcome": "join",
          "rule": "stripJoinsBorder"
        }
      }
    }
  },
  {
    "id": "PL-16",
    "why": "the pill join's fillet is decided at rest on the first call",
    "call": "solve",
    "fixture": "pillTopSolve",
    "expect": {
      "ends": {
        "start": {
          "fillet": {
            "$between": [
              1,
              26
            ]
          },
          "rules": {
            "fillet": "pillJoinFilleted"
          }
        }
      }
    }
  },
  {
    "id": "PL-17",
    "why": "a dock beside another edge's dock keeps clear of it",
    "call": "solve",
    "fixture": "dockBottomLeftSolve",
    "with": {
      "request": {
        "id": "dock:b",
        "surface": "dock",
        "anchor": {
          "at": 1100
        },
        "content": {
          "length": 300,
          "depth": 60
        }
      }
    },
    "expect": {
      "rules": {
        "box": "ownZoneExcluded"
      },
      "box": {
        "end": {
          "$less": 1380
        }
      }
    }
  },
  {
    "id": "PL-18",
    "why": "nothing is touched before the slide starts",
    "call": "drawn",
    "fixture": "userBar4Drawn",
    "with": {
      "motion": {
        "progress": 0
      }
    },
    "expect": {
      "contacts": {
        "$count": 0
      }
    }
  },
  {
    "id": "PL-19",
    "why": "at rest, contacts carry the end outcome",
    "call": "drawn",
    "fixture": "userBar4Drawn",
    "expect": {
      "contacts": [
        {
          "outcome": "wall",
          "rule": "wallFillet"
        },
        {
          "edgeName": "bottom",
          "outcome": "join",
          "rule": "borderJoins"
        }
      ]
    }
  },
  {
    "id": "PL-20",
    "why": "a stretch is pill-relative: it starts before the pill's own start when the box covers the whole pill",
    "call": "drawn",
    "fixture": "pillTopDrawn",
    "expect": {
      "stretch": [
        {
          "pillId": "p1",
          "start": {
            "$less": 1
          }
        }
      ]
    }
  },
  {
    "id": "PL-21",
    "why": "the cover is the box's own span at rest",
    "call": "drawn",
    "fixture": "pillTopDrawn",
    "expect": {
      "cover": {
        "start": 13,
        "end": 413
      }
    }
  },
  {
    "id": "PL-81",
    "why": "the border takes a joined end where no bar is",
    "call": "solve",
    "fixture": "userBar4Solve",
    "expect": {
      "ends": {
        "end": {
          "outcome": "join",
          "sink": "frame",
          "rule": "borderJoins"
        }
      }
    }
  },
  {
    "id": "PL-82",
    "why": "a reserving solid bar's stroke takes a joined end with the border off",
    "call": "solve",
    "fixture": "hyprSolve",
    "expect": {
      "ends": {
        "start": {
          "outcome": "join",
          "sink": "bar",
          "rule": "solidStrokeJoins"
        }
      }
    }
  },
  {
    "id": "PL-83",
    "why": "a bare screen edge takes a joined end straight off it",
    "call": "solve",
    "fixture": "nonReservingTopSolve",
    "expect": {
      "ends": {
        "end": {
          "outcome": "join",
          "sink": "screen",
          "rule": "bareEdgeJoins"
        }
      }
    }
  },
  {
    "id": "PL-84",
    "why": "an island's ends never join: a side runs flush into the island",
    "call": "solve",
    "fixture": "floatingIslandTopSolve",
    "with": {
      "request": {
        "surface": "barPopout",
        "edgeName": "top",
        "anchor": {
          "barId": "top"
        },
        "follow": "opener"
      }
    },
    "expect": {
      "ends": {
        "start": {
          "outcome": "flush",
          "rule": "islandEndsRunFlush"
        }
      }
    }
  },
  {
    "id": "PL-85",
    "why": "the own edge of a border lets the perpendicular cell decide",
    "call": "solve",
    "fixture": "userBar4Solve",
    "expect": {
      "ends": {
        "end": {
          "rules": {
            "own": "ownFaceLetsEndsJoin"
          }
        }
      }
    }
  },
  {
    "id": "PL-86",
    "why": "a stretch carries the box's fillets past its pill",
    "call": "drawn",
    "fixture": "pillTopDrawn",
    "expect": {
      "stretch": [
        {
          "rule": "stretchCarriesFillets"
        }
      ]
    }
  },
  {
    "id": "PL-22",
    "why": "windows start past the bars and the border, the compositor's gaps on: the work area is the screen less every windows line",
    "call": "model",
    "fixture": "userBar4Model",
    "expect": {
      "edges": {
        "top": {
          "windowsLine": 52,
          "bands": [
            {
              "owner": "top",
              "rule": "bandFromBar"
            }
          ]
        }
      },
      "workArea": {
        "x": 20,
        "y": 52,
        "width": 2520,
        "height": 1368,
        "rule": "workAreaInsideWindowsLines"
      }
    }
  },
  {
    "id": "PL-23",
    "why": "a bar of another program beside ours counts once: what the compositor reports less what ours reserved then",
    "call": "model",
    "fixture": "hyprModel",
    "with": {
      "state": {
        "reported": {
          "DP-1": {
            "reserved": {
              "top": 70
            },
            "ownAtReport": {
              "top": 40
            }
          }
        }
      }
    },
    "expect": {
      "edges": {
        "top": {
          "foreign": 30,
          "rule": "reportedLessOwn"
        }
      }
    }
  },
  {
    "id": "PL-24",
    "why": "a stale report never turns a removed bar of ours into other programs' space",
    "call": "model",
    "fixture": "hyprModel",
    "with": {
      "state": {
        "bars": []
      }
    },
    "expect": {
      "edges": {
        "top": {
          "foreign": 0,
          "windowsLine": 6
        }
      }
    }
  },
  {
    "id": "PL-25",
    "why": "a report behind our own layers is logged, not used",
    "call": "model",
    "fixture": "hyprModel",
    "with": {
      "state": {
        "reported": {
          "DP-1": {
            "ownAtReport": {
              "top": 60
            }
          }
        }
      }
    },
    "expect": {
      "edges": {
        "top": {
          "foreign": 0
        }
      },
      "problems": [
        {
          "code": "reportedLags"
        }
      ]
    }
  },
  {
    "id": "PL-26",
    "why": "niri reports only our own space: where the compositor doesn't say, no space is other programs'",
    "call": "model",
    "fixture": "niriModel",
    "expect": {
      "edges": {
        "top": {
          "foreign": 0,
          "rule": "foreignOnlyWhereReported"
        },
        "right": {
          "foreign": 0
        },
        "bottom": {
          "foreign": 0
        },
        "left": {
          "foreign": 0
        }
      }
    }
  },
  {
    "id": "PL-27",
    "why": "a band names its owner: a dock's zone is a band of the dock",
    "call": "model",
    "fixture": "dockBottomLeftModel",
    "expect": {
      "edges": {
        "bottom": {
          "bands": [
            {
              "owner": "dock:a",
              "rule": "bandFromZone"
            }
          ]
        }
      }
    }
  },
  {
    "id": "PL-28",
    "why": "windows start past the compositor's gaps, which are 0 without a backend, never past the islands' gaps, which keep the screen margin",
    "call": "model",
    "fixture": "noBackendModel",
    "expect": {
      "edges": {
        "top": {
          "windowsLine": 52
        }
      }
    }
  },
  {
    "id": "PL-29",
    "why": "a scene never refers to a bar it doesn't hold, whatever the reveal state still lists",
    "call": "model",
    "fixture": "staleRevealModel",
    "expect": {
      "edges": {
        "top": {
          "stack": [
            "b1"
          ],
          "bands": [
            {
              "owner": "b1"
            }
          ]
        }
      },
      "problems": {
        "$count": 0
      }
    }
  },
  {
    "id": "PL-59",
    "why": "a hidden auto-hiding bar is not on the frame line: what lies outside it is, the border's margin or nothing, until the bar is slid in",
    "call": "model",
    "fixture": "autoHideSolidTopModel",
    "steps": [
      {
        "with": {
          "env": {
            "border": true
          }
        },
        "expect": {
          "edges": {
            "top": {
              "frameLine": 8
            }
          }
        }
      },
      {
        "with": {
          "env": {
            "border": false
          }
        },
        "expect": {
          "edges": {
            "top": {
              "frameLine": 0
            }
          }
        }
      },
      {
        "with": {
          "state": {
            "revealedById": {
              "top": {
                "value": true
              }
            }
          }
        },
        "expect": {
          "edges": {
            "top": {
              "frameLine": 35
            }
          }
        }
      }
    ]
  },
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
    "id": "PL-62",
    "why": "a box sliding in from the bottom is drawn by itself over the bars and by the backing window past them",
    "call": "overBarsOf",
    "fixture": "overBarsRight",
    "with": {
      "result": {
        "slideEdge": {
          "edgeName": "bottom"
        },
        "footprint": [
          {
            "x": 300,
            "y": 460,
            "width": 300,
            "height": 80
          }
        ]
      }
    },
    "expect": {
      "over": {
        "x": 0,
        "y": 560,
        "width": 1000,
        "height": 40
      },
      "past": {
        "x": 0,
        "y": 0,
        "width": 1000,
        "height": 560
      },
      "rule": "overBarsAtFrameLine"
    }
  },
  {
    "id": "PL-63",
    "why": "from the top the part over the bars lies along the top edge",
    "call": "overBarsOf",
    "fixture": "overBarsRight",
    "with": {
      "result": {
        "slideEdge": {
          "edgeName": "top"
        },
        "footprint": [
          {
            "x": 300,
            "y": 60,
            "width": 300,
            "height": 80
          }
        ]
      }
    },
    "expect": {
      "over": {
        "x": 0,
        "y": 0,
        "width": 1000,
        "height": 40
      },
      "past": {
        "x": 0,
        "y": 40,
        "width": 1000,
        "height": 560
      }
    }
  },
  {
    "id": "PL-64",
    "why": "from the left the part over the bars lies down the left edge",
    "call": "overBarsOf",
    "fixture": "overBarsRight",
    "with": {
      "result": {
        "slideEdge": {
          "edgeName": "left"
        },
        "footprint": [
          {
            "x": 60,
            "y": 200,
            "width": 300,
            "height": 80
          }
        ]
      }
    },
    "expect": {
      "over": {
        "x": 0,
        "y": 0,
        "width": 40,
        "height": 600
      },
      "past": {
        "x": 40,
        "y": 0,
        "width": 960,
        "height": 600
      }
    }
  },
  {
    "id": "PL-65",
    "why": "from the right the part over the bars lies down the right edge",
    "call": "overBarsOf",
    "fixture": "overBarsRight",
    "with": {
      "result": {
        "footprint": [
          {
            "x": 600,
            "y": 50,
            "width": 300,
            "height": 80
          }
        ]
      }
    },
    "expect": {
      "over": {
        "x": 960,
        "y": 0,
        "width": 40,
        "height": 600
      },
      "past": {
        "x": 0,
        "y": 0,
        "width": 960,
        "height": 600
      }
    }
  },
  {
    "id": "PL-66",
    "why": "no bars and no border on the edge leave nothing to split",
    "call": "overBarsOf",
    "fixture": "overBarsRight",
    "with": {
      "result": {
        "frameLine": 0
      }
    },
    "expect": null
  },
  {
    "id": "PL-67",
    "why": "a shown dock the slide path crosses puts the line at the dock's inner side",
    "call": "overBarsOf",
    "fixture": "overBarsRight",
    "with": {
      "docks": [
        [
          {
            "x": 920,
            "y": 400,
            "width": 60,
            "height": 200
          }
        ]
      ]
    },
    "expect": {
      "over": {
        "x": 920,
        "y": 0,
        "width": 80,
        "height": 600
      },
      "past": {
        "x": 0,
        "y": 0,
        "width": 920,
        "height": 600
      },
      "rule": "overBarsAtDock"
    }
  },
  {
    "id": "PL-68",
    "why": "a box in the corner clear of the dock keeps the line at the bars' inner edge",
    "call": "overBarsOf",
    "fixture": "overBarsRight",
    "with": {
      "result": {
        "footprint": [
          {
            "x": 600,
            "y": 50,
            "width": 300,
            "height": 80
          }
        ]
      },
      "docks": [
        [
          {
            "x": 920,
            "y": 400,
            "width": 60,
            "height": 200
          }
        ]
      ]
    },
    "expect": {
      "over": {
        "x": 960,
        "y": 0,
        "width": 40,
        "height": 600
      }
    }
  },
  {
    "id": "PL-69",
    "why": "a path sharing only an edge with the dock does not cross it",
    "call": "overBarsOf",
    "fixture": "overBarsRight",
    "with": {
      "result": {
        "footprint": [
          {
            "x": 600,
            "y": 320,
            "width": 300,
            "height": 80
          }
        ]
      },
      "docks": [
        [
          {
            "x": 920,
            "y": 400,
            "width": 60,
            "height": 200
          }
        ]
      ]
    },
    "expect": {
      "over": {
        "x": 960,
        "y": 0,
        "width": 40,
        "height": 600
      }
    }
  },
  {
    "id": "PL-70",
    "why": "a dock on another edge the path does not reach is not crossed",
    "call": "overBarsOf",
    "fixture": "overBarsRight",
    "with": {
      "docks": [
        [
          {
            "x": 300,
            "y": 540,
            "width": 400,
            "height": 50
          }
        ]
      ]
    },
    "expect": {
      "over": {
        "x": 960,
        "y": 0,
        "width": 40,
        "height": 600
      }
    }
  },
  {
    "id": "PL-71",
    "why": "a dock on another edge whose end the path crosses puts the line at its inner side",
    "call": "overBarsOf",
    "fixture": "overBarsRight",
    "with": {
      "result": {
        "footprint": [
          {
            "x": 400,
            "y": 500,
            "width": 80,
            "height": 60
          }
        ]
      },
      "docks": [
        [
          {
            "x": 500,
            "y": 520,
            "width": 480,
            "height": 60
          }
        ]
      ]
    },
    "expect": {
      "over": {
        "x": 500,
        "y": 0,
        "width": 500,
        "height": 600
      }
    }
  },
  {
    "id": "PL-72",
    "why": "an attached surface grows from its bar and is not split",
    "call": "overBarsOf",
    "fixture": "overBarsRight",
    "with": {
      "result": {
        "attach": {
          "detached": false
        }
      },
      "docks": [
        [
          {
            "x": 920,
            "y": 400,
            "width": 60,
            "height": 200
          }
        ]
      ]
    },
    "expect": null
  },
  {
    "id": "PL-73",
    "why": "over a fullscreen window nothing lies under the box to split",
    "call": "overBarsOf",
    "fixture": "overBarsRight",
    "with": {
      "result": {
        "rules": {
          "ends": "edgesBareOverFullscreen"
        }
      },
      "docks": [
        [
          {
            "x": 920,
            "y": 400,
            "width": 60,
            "height": 200
          }
        ]
      ]
    },
    "expect": null
  },
  {
    "id": "PL-74",
    "why": "with no bar and no border the dock's inner side is the line",
    "call": "overBarsOf",
    "fixture": "overBarsRight",
    "with": {
      "result": {
        "frameLine": 0
      },
      "docks": [
        [
          {
            "x": 920,
            "y": 400,
            "width": 60,
            "height": 200
          }
        ]
      ]
    },
    "expect": {
      "over": {
        "x": 920,
        "y": 0,
        "width": 80,
        "height": 600
      }
    }
  },
  {
    "id": "PL-75",
    "why": "the farthest of several crossed docks sets the line",
    "call": "overBarsOf",
    "fixture": "overBarsRight",
    "with": {
      "docks": [
        [
          {
            "x": 920,
            "y": 400,
            "width": 60,
            "height": 200
          }
        ],
        [
          {
            "x": 880,
            "y": 420,
            "width": 40,
            "height": 40
          }
        ]
      ]
    },
    "expect": {
      "over": {
        "x": 880,
        "y": 0,
        "width": 120,
        "height": 600
      }
    }
  },
  {
    "id": "PL-76",
    "why": "a box resting nearer the edge than the frame line (on a transparent bar's inner accent line) puts the line at its near side",
    "call": "overBarsOf",
    "fixture": "overBarsRight",
    "with": {
      "result": {
        "slideEdge": {
          "edgeName": "bottom"
        },
        "footprint": [
          {
            "x": 300,
            "y": 522,
            "width": 300,
            "height": 40
          }
        ]
      }
    },
    "expect": {
      "over": {
        "x": 0,
        "y": 562,
        "width": 1000,
        "height": 38
      },
      "past": {
        "x": 0,
        "y": 0,
        "width": 1000,
        "height": 562
      }
    }
  },
  {
    "id": "PL-30",
    "why": "room is content-free: a room that read the content would change where the attach mode does (a box centred beside a pill crosses from between pills to on it at 301)",
    "call": "solve",
    "fixture": "pillTopSolve",
    "steps": [
      {
        "with": {
          "request": {
            "surface": "barPopout",
            "edgeName": "top",
            "anchor": {
              "kind": "centre",
              "at": 614,
              "barId": "top"
            },
            "follow": "opener",
            "content": {
              "length": 299,
              "depth": 200
            }
          }
        },
        "expect": {
          "attach": {
            "mode": "between"
          },
          "room": {
            "along": 2534,
            "across": 1388,
            "rule": "roomIgnoresContent"
          }
        }
      },
      {
        "with": {
          "request": {
            "content": {
              "length": 301
            }
          }
        },
        "expect": {
          "attach": {
            "mode": "pill"
          },
          "room": {
            "along": 2534,
            "across": 1388,
            "rule": "roomIgnoresContent"
          }
        }
      }
    ]
  },
  {
    "id": "PL-31",
    "why": "a popout longer than the screen stays on it: its box is the room along the edge",
    "call": "solve",
    "fixture": "userBar4Solve",
    "with": {
      "request": {
        "surface": "barPopout",
        "edgeName": "top",
        "anchor": {
          "at": 100,
          "barId": "top"
        },
        "follow": "opener",
        "content": {
          "length": 5000,
          "depth": 200
        }
      }
    },
    "expect": {
      "room": {
        "along": 2520
      },
      "box": {
        "start": 20,
        "end": 2540
      }
    }
  },
  {
    "id": "PL-35",
    "why": "one rest rule for every detached box, the dock included: both rest half a connector gap (26) past their attach edge",
    "call": "solve",
    "fixture": "userBar4Solve",
    "steps": [
      {
        "with": {
          "request": {
            "id": "dock:a",
            "surface": "dock",
            "edgeName": "top",
            "anchor": {
              "at": 400
            },
            "detached": {
              "distance": 0
            },
            "content": {
              "length": 300,
              "depth": 60
            }
          }
        },
        "expect": {
          "box": {
            "attachAt": 26,
            "near": 52,
            "far": 112
          }
        }
      },
      {
        "with": {
          "request": {
            "id": "p",
            "surface": "barPopout",
            "anchor": {
              "barId": "top"
            },
            "follow": "opener",
            "detached": null
          }
        },
        "expect": {
          "attach": {
            "detached": true
          },
          "box": {
            "attachAt": 26,
            "near": 52,
            "far": 112
          }
        }
      }
    ]
  },
  {
    "id": "PL-60",
    "why": "a transparent bar's detached box rests where windows would start with the bar reserving, whether or not it does, and slides in from the screen edge to that attach line: 22, the bar's inner side 34 less half a connector gap, the least push, in both steps",
    "call": "solve",
    "fixture": "nonReservingTopSolve",
    "steps": [
      {
        "with": {
          "request": {
            "id": "p",
            "surface": "barPopout",
            "edgeName": "top",
            "anchor": {
              "barId": "top",
              "at": 1280
            },
            "follow": "opener",
            "content": {
              "length": 300,
              "depth": 200
            }
          }
        },
        "expect": {
          "slideDistance": 22,
          "box": {
            "attachAt": 22,
            "near": 34
          }
        }
      },
      {
        "with": {
          "model": {
            "edges": {
              "top": {
                "reserved": 24,
                "windowsLine": 34,
                "bands": [
                  {
                    "owner": "top",
                    "kind": "none",
                    "face": "none",
                    "near": 0,
                    "far": 34,
                    "shown": true,
                    "reserves": true,
                    "rule": "bandFromBar"
                  }
                ]
              }
            },
            "barsById": {
              "top": {
                "reserveSpace": true,
                "zone": 24,
                "taken": 24,
                "reserves": true
              }
            },
            "workArea": {
              "y": 34,
              "height": 1396
            }
          }
        },
        "expect": {
          "slideDistance": 22,
          "box": {
            "attachAt": 22,
            "near": 34
          }
        }
      }
    ]
  },
  {
    "id": "PL-61",
    "why": "the held gap off a bar's edge is where windows start with the bar reserving, whether or not it does: with an inner accent line windows keep gapsOut past the bar, so the box rests at frameLine + gapsOut (44) in both steps",
    "call": "solve",
    "fixture": "nonReservingInnerAccentTopSolve",
    "steps": [
      {
        "with": {
          "request": {
            "id": "osd",
            "surface": "osd",
            "edgeName": "top",
            "anchor": {
              "at": 400
            },
            "detached": {
              "distance": 0
            },
            "content": {
              "length": 300,
              "depth": 60
            }
          }
        },
        "expect": {
          "box": {
            "attachAt": 32,
            "near": 44
          }
        }
      },
      {
        "with": {
          "model": {
            "edges": {
              "top": {
                "reserved": 34,
                "windowsLine": 44,
                "bands": [
                  {
                    "owner": "top",
                    "kind": "none",
                    "face": "none",
                    "near": 0,
                    "far": 34,
                    "shown": true,
                    "reserves": true,
                    "rule": "bandFromBar"
                  }
                ]
              }
            },
            "barsById": {
              "top": {
                "reserveSpace": true,
                "zone": 34,
                "taken": 34,
                "reserves": true
              }
            },
            "workArea": {
              "y": 44,
              "height": 1386
            }
          }
        },
        "expect": {
          "box": {
            "attachAt": 32,
            "near": 44
          }
        }
      }
    ]
  },
  {
    "id": "PL-39",
    "why": "a detached edge menu at distance 0.5 is centred across the free screen (between the top line 52 and the bottom one 1420, so 636 to 836)",
    "call": "solve",
    "fixture": "userBar4Solve",
    "with": {
      "request": {
        "surface": "edgeMenu",
        "edgeName": "top",
        "anchor": {
          "at": 400
        },
        "detached": {
          "distance": 0.5
        },
        "content": {
          "length": 300,
          "depth": 200
        }
      }
    },
    "expect": {
      "box": {
        "near": 636,
        "far": 836
      }
    }
  },
  {
    "id": "PL-41",
    "why": "an edge menu filling its edge stays centred on it: its box is the room along, capped by anchorWithinRoom",
    "call": "solve",
    "fixture": "userBar4Solve",
    "with": {
      "request": {
        "surface": "edgeMenu",
        "edgeName": "top",
        "anchor": {
          "kind": "centre",
          "at": 1280
        },
        "detached": {
          "distance": 0
        },
        "content": {
          "length": 5000,
          "depth": 200
        }
      }
    },
    "expect": {
      "rules": {
        "box": "anchorWithinRoom"
      },
      "room": {
        "along": 2520
      },
      "box": {
        "start": 20,
        "end": 2540
      }
    }
  },
  {
    "id": "PL-34",
    "why": "a detached dock slides in from off the screen, over the bars, as every detached edge surface does on every compositor: from its own edge, its window's edge on the screen edge, so it slides its attach line (-6) back",
    "call": "solve",
    "fixture": "userBar4Solve",
    "with": {
      "request": {
        "id": "dock:a",
        "surface": "dock",
        "edgeName": "bottom",
        "anchor": {
          "at": 400
        },
        "detached": {
          "distance": 0
        },
        "content": {
          "length": 300,
          "depth": 60
        }
      }
    },
    "expect": {
      "slideEdge": {
        "edgeName": "bottom"
      },
      "slideDistance": -6,
      "box": {
        "attachAt": -6
      }
    }
  },
  {
    "id": "PL-36",
    "why": "the slide starts at the screen edge, whatever the frame line: with the frame line at 40, a detached box slides its attach line back, 60 then 34",
    "call": "solve",
    "fixture": "userBar4Solve",
    "steps": [
      {
        "with": {
          "request": {
            "id": "m",
            "surface": "edgeMenu",
            "edgeName": "right",
            "anchor": {
              "at": 400
            },
            "detached": {
              "distance": 0
            },
            "content": {
              "length": 300,
              "depth": 60
            }
          },
          "model": {
            "edges": {
              "right": {
                "frame": 40,
                "reserved": 40,
                "frameLine": 40
              }
            }
          },
          "env": {
            "gapsOut": {
              "right": 46
            }
          }
        },
        "expect": {
          "slideDistance": 60,
          "box": {
            "attachAt": 60
          },
          "frameLine": 40
        }
      },
      {
        "with": {
          "env": {
            "gapsOut": {
              "right": 20
            }
          }
        },
        "expect": {
          "slideDistance": 34,
          "box": {
            "attachAt": 34
          },
          "frameLine": 40
        }
      }
    ]
  },
  {
    "id": "PL-40",
    "why": "a free menu never sits under a shown bar, even one reserving nothing: taller than the work area, its start stays at the bar's inner side (frame line 34) plus the gap (10), 44, not at the work area's 10",
    "call": "solve",
    "fixture": "nonReservingTopSolve",
    "with": {
      "request": {
        "id": "f",
        "surface": "freeMenu",
        "edgeName": "",
        "content": {
          "length": 300,
          "depth": 1430
        }
      }
    },
    "expect": {
      "box": {
        "y": {
          "$between": [
            44,
            44
          ]
        }
      }
    }
  },
  {
    "id": "PL-88",
    "why": "a free menu never sits under a shown bar, a solid one with the border on reserving nothing included: its frame line (8) is the bar's outer edge, so the start stays at the bar band's inner side (42) plus the gap (10), 52, not at 18",
    "call": "solve",
    "fixture": "nonReservingSolidTopBorderSolve",
    "with": {
      "request": {
        "id": "f",
        "surface": "freeMenu",
        "edgeName": "",
        "content": {
          "length": 300,
          "depth": 1430
        }
      }
    },
    "expect": {
      "box": {
        "y": {
          "$between": [
            52,
            52
          ]
        }
      }
    }
  },
  {
    "id": "PL-42",
    "why": "the mask of a hover-opened detached edge menu spans from the edge to the box (0 to 52, its near side)",
    "call": "solve",
    "fixture": "userBar4Solve",
    "with": {
      "request": {
        "id": "m",
        "surface": "edgeMenu",
        "edgeName": "top",
        "anchor": {
          "at": 400
        },
        "detached": {
          "distance": 0
        },
        "content": {
          "length": 300,
          "depth": 60
        }
      }
    },
    "expect": {
      "reach": {
        "x": 400,
        "y": 0,
        "width": 300,
        "height": 52,
        "rule": "reachCoversGap"
      }
    }
  },
  {
    "id": "PL-43",
    "why": "a free menu over a fullscreen window acts as an edge menu: its ends run off bare edges (free, bare) and the box stays its own, FreeMenuPlace's over the bare work area (centred at 620, not at 645 under the bar), never moved to an edge",
    "call": "solve",
    "fixture": "userBar4FullscreenSolve",
    "with": {
      "request": {
        "id": "f",
        "surface": "freeMenu",
        "edgeName": "",
        "content": {
          "length": 300,
          "depth": 200
        }
      }
    },
    "expect": {
      "rules": {
        "ends": "edgesBareOverFullscreen"
      },
      "ends": {
        "start": {
          "outcome": "free",
          "face": "bare"
        },
        "end": {
          "outcome": "free",
          "face": "bare"
        }
      },
      "box": {
        "x": 1130,
        "y": 620,
        "width": 300,
        "height": 200
      }
    }
  },
  {
    "id": "PL-32",
    "why": "the footprint is rects, as today: an attached box with both its attach fillets is the box and a fillet square at each end, three, not one bounding rect",
    "call": "solve",
    "fixture": "pillTopSolve",
    "with": {
      "request": {
        "edgeName": "top",
        "anchor": {
          "at": 1000
        }
      }
    },
    "expect": {
      "footprint": {
        "$count": 3
      }
    }
  },
  {
    "id": "PL-33",
    "why": "an L-shaped footprint is two rects, never their bounding rect: a box joined at its start is the box and the square of its join fillet",
    "call": "solve",
    "fixture": "hyprSolve",
    "with": {
      "request": {
        "anchor": {
          "at": 0
        }
      }
    },
    "expect": {
      "box": {
        "startJoined": true
      },
      "footprint": {
        "$count": 2
      }
    }
  },
  {
    "id": "PL-37",
    "why": "a surface's window ignores what is reserved where the compositor reports it (Hyprland) and keeps to Normal where it doesn't (niri), so it stays off other programs' bars; a dock is Normal while it reserves space of its own",
    "call": "solve",
    "fixture": "hyprSolve",
    "steps": [
      {
        "expect": {
          "window": {
            "exclusion": "ignore",
            "rule": "exclusionIgnoredWhereReported"
          }
        }
      },
      {
        "with": {
          "env": {
            "supports": {
              "reservedReport": false
            }
          }
        },
        "expect": {
          "window": {
            "exclusion": "normal",
            "rule": "exclusionNormalWithoutReport"
          }
        }
      },
      {
        "with": {
          "request": {
            "id": "dock:a",
            "surface": "dock",
            "edgeName": "top",
            "anchor": {
              "at": 400
            },
            "detached": {
              "distance": 0
            },
            "content": {
              "length": 300,
              "depth": 60
            }
          }
        },
        "expect": {
          "window": {
            "exclusion": "normal",
            "rule": "exclusionNormalWhileReserving"
          }
        }
      }
    ]
  },
  {
    "id": "PL-87",
    "why": "a bar popout's window lies over its bar on every compositor, as today: Ignore even where the compositor reports nothing (niri), where Normal exclusion is for surfaces inside the windows' area",
    "call": "solve",
    "fixture": "niriSolve",
    "with": {
      "request": {
        "id": "p",
        "surface": "barPopout",
        "edgeName": "top",
        "anchor": {
          "at": 400,
          "barId": "top"
        },
        "follow": "opener",
        "detached": null
      }
    },
    "expect": {
      "window": {
        "exclusion": "ignore",
        "rule": "exclusionIgnoredOverBars"
      }
    }
  },
  {
    "id": "PL-38",
    "why": "a footprint placed from a window origin that isn't known is flagged, never mixed in silently with a known one",
    "call": "solve",
    "fixture": "userBar4Solve",
    "with": {
      "request": {
        "id": "dock:a",
        "surface": "dock",
        "edgeName": "top",
        "anchor": {
          "at": 400
        },
        "detached": {
          "distance": 0
        },
        "content": {
          "length": 300,
          "depth": 60
        },
        "origin": {
          "x": 0,
          "y": 0,
          "known": false
        }
      }
    },
    "expect": {
      "problems": [
        {
          "code": "originEstimated",
          "key": "dock:a"
        }
      ]
    }
  },
  {
    "id": "PL-44",
    "why": "a toast is placed against the same work area as popouts: a right toast anchored at its end stops above the bottom dock's 60 px band (the frame line 14 and the gap 6 up from the screen's bottom, then the band: 80), not on it; a dock on another edge is kept clear of",
    "call": "solve",
    "fixture": "dockBottomLeftSolve",
    "with": {
      "request": {
        "id": "t",
        "surface": "toast",
        "edgeName": "right",
        "anchor": {
          "kind": "end",
          "position": 1
        },
        "detached": null,
        "content": {
          "length": 200,
          "depth": 300
        }
      }
    },
    "expect": {
      "slots": {
        "t": {
          "y": {
            "$between": [
              0,
              1160
            ]
          },
          "rule": "ownZoneExcluded"
        }
      }
    }
  },
  {
    "id": "PL-45",
    "why": "a toast stack is one request with a row per toast: each toast gets its slot and its footprint, stacked down the screen whatever a claim of theirs meets",
    "call": "solve",
    "fixture": "toast3Solve",
    "expect": {
      "footprints": {
        "$count": 3
      },
      "slots": {
        "t1": {
          "rule": "slotsIgnoreOutcomes"
        },
        "t2": {
          "rule": "slotsIgnoreOutcomes"
        },
        "t3": {
          "rule": "slotsIgnoreOutcomes"
        }
      }
    }
  },
  {
    "id": "PL-98",
    "why": "a toast stack on a side edge at its middle grows down, away from the nearer end, wherever its rows are asked: growth is the stack's, answered with the rule that decides it",
    "call": "solve",
    "fixture": "toast3Solve",
    "with": {
      "request": {
        "edgeName": "right",
        "anchor": {
          "position": 0.5
        },
        "content": {
          "rows": [
            {
              "id": "t1",
              "length": 80,
              "depth": 360
            },
            {
              "id": "t2",
              "length": 120,
              "depth": 360
            },
            {
              "id": "t3",
              "length": 80,
              "depth": 360
            }
          ]
        }
      }
    },
    "expect": {
      "growth": {
        "direction": "down",
        "rule": "stackGrowsAwayFromEdge"
      }
    }
  },
  {
    "id": "PL-97",
    "why": "a bar popout on a left bar whose content may grow past its open length grows down from where it opened: growth is answered in every cut, pinned at its open start (the anchor centred, within the frame's limits), with the rule that decides it",
    "call": "solve",
    "fixture": "pillTopLeftSolve",
    "with": {
      "request": {
        "id": "p",
        "surface": "barPopout",
        "edgeName": "left",
        "anchor": {
          "kind": "centre",
          "at": 553,
          "barId": "left"
        },
        "content": {
          "length": 194,
          "depth": 274
        },
        "rest": {
          "start": 456,
          "end": 650,
          "centre": 553
        },
        "follow": "opener",
        "growth": {
          "anchorStart": 513,
          "anchorLength": 80,
          "openLength": 194,
          "maxLength": 534
        }
      }
    },
    "expect": {
      "growth": {
        "direction": "down",
        "pinned": 456,
        "rule": "growthPinnedAtOpen"
      }
    }
  },
  {
    "id": "PL-99",
    "why": "a bar popout's window is the one it draws in: anchored on its bar's edge and both ends, every margin 0 (it spans the bar from the screen's edge), over the bars",
    "call": "solve",
    "fixture": "pillTopSolve",
    "with": {
      "request": {
        "id": "p",
        "surface": "barPopout",
        "edgeName": "top",
        "anchor": {
          "kind": "centre",
          "at": 203,
          "barId": "top"
        },
        "content": {
          "length": 274,
          "depth": 194
        },
        "rest": {
          "start": 66,
          "end": 340,
          "centre": 203
        },
        "follow": "opener"
      }
    },
    "expect": {
      "window": {
        "anchors": {
          "top": true,
          "bottom": false,
          "left": true,
          "right": true
        },
        "margins": {
          "top": 0,
          "right": 0,
          "bottom": 0,
          "left": 0
        },
        "exclusion": "ignore",
        "rule": "exclusionIgnoredOverBars"
      }
    }
  },
  {
    "id": "PL-89",
    "why": "an end meeting another edge's reserving dock band is free, a corner's room past the band: a bottom popout's start beside the left dock's 50 px band starts at the frame line 14 + the band 50 + the end room 52, drawn with its own corner, not joined at the band's inner line where nothing is drawn",
    "call": "solve",
    "fixture": "dockBottomLeftSolve",
    "with": {
      "request": {
        "edgeName": "bottom",
        "content": {
          "length": 300,
          "depth": 200
        }
      }
    },
    "expect": {
      "ends": {
        "start": {
          "outcome": "free",
          "rule": "ownZoneExcluded",
          "sink": null
        },
        "end": {
          "outcome": "join"
        }
      },
      "box": {
        "start": 116,
        "startJoined": false
      }
    }
  },
  {
    "id": "PL-90",
    "why": "a surface's own dock zone never frees its end: the left dock's own bottom-edge request still joins, its start at the frame line 14 less the stroke, 13, with no band cleared",
    "call": "solve",
    "fixture": "dockBottomLeftSolve",
    "with": {
      "request": {
        "id": "dock:b",
        "edgeName": "bottom",
        "content": {
          "length": 300,
          "depth": 200
        }
      }
    },
    "expect": {
      "ends": {
        "start": {
          "outcome": "join",
          "rule": "borderJoins"
        }
      },
      "box": {
        "start": 13,
        "startJoined": true
      }
    }
  },
  {
    "id": "PL-91",
    "why": "a join contact keeps where its cover runs to before whole pixels",
    "call": "drawn",
    "fixture": "userBar4Drawn",
    "with": {
      "state": {
        "surface": {
          "cover": {
            "end": 30.5
          }
        }
      }
    },
    "expect": {
      "contacts": [
        {
          "outcome": "wall"
        },
        {
          "edgeName": "bottom",
          "outcome": "join",
          "rule": "borderJoins",
          "end": 70,
          "coverTo": 70.5
        }
      ]
    }
  },
  {
    "id": "PL-92",
    "why": "a detached box its host doesn't slide (it fades in, or keeps the window it opened with) keeps its window's edge on its attach edge: no slide distance",
    "call": "solve",
    "fixture": "userBar4Solve",
    "with": {
      "request": {
        "id": "m",
        "surface": "edgeMenu",
        "edgeName": "right",
        "anchor": {
          "at": 400
        },
        "detached": {
          "distance": 0
        },
        "slides": false,
        "content": {
          "length": 300,
          "depth": 60
        }
      },
      "model": {
        "edges": {
          "right": {
            "frame": 40,
            "reserved": 40,
            "frameLine": 40
          }
        }
      },
      "env": {
        "gapsOut": {
          "right": 46
        }
      }
    },
    "expect": {
      "slideDistance": 0,
      "box": {
        "attachAt": 60
      }
    }
  },
  {
    "id": "PL-93",
    "why": "a dock's own zone never pushes its window: on its edge it keeps off what the others reserve there",
    "call": "solve",
    "fixture": "dockBottomLeftSolve",
    "with": {
      "request": {
        "id": "dock:a",
        "surface": "dock",
        "edgeName": "bottom",
        "anchor": {
          "at": 1100
        },
        "content": {
          "length": 300,
          "depth": 60
        }
      }
    },
    "expect": {
      "window": {
        "rule": "exclusionNormalWhileReserving",
        "margins": {
          "bottom": -1
        }
      },
      "box": {
        "attachAt": 13
      }
    }
  },
  {
    "id": "PL-94",
    "why": "a dock beside another that reserves on its edge sits on the same line: its box where the other's is, its window past that zone",
    "call": "solve",
    "fixture": "dockBottomLeftSolve",
    "with": {
      "request": {
        "id": "dock:c",
        "surface": "dock",
        "edgeName": "bottom",
        "anchor": {
          "at": 1100
        },
        "content": {
          "length": 300,
          "depth": 60
        }
      }
    },
    "expect": {
      "window": {
        "rule": "exclusionNormalWhileReserving",
        "margins": {
          "bottom": -61
        }
      },
      "box": {
        "attachAt": 13
      }
    }
  },
  {
    "id": "PL-95",
    "why": "a dock's window keeps off no other edge's dock: reserving windows are arranged one after another, so that dock may not have pushed it; its side margin is today's and the compositor places it",
    "call": "solve",
    "fixture": "dockBottomLeftSolve",
    "with": {
      "request": {
        "id": "dock:a",
        "surface": "dock",
        "edgeName": "bottom",
        "anchor": {
          "at": 1100
        },
        "content": {
          "length": 300,
          "depth": 60
        }
      }
    },
    "expect": {
      "window": {
        "margins": {
          "left": 0,
          "bottom": -1
        }
      }
    }
  },
  {
    "id": "PL-96",
    "why": "the same along a left dock: the bottom dock's zone stays off its bottom margin",
    "call": "solve",
    "fixture": "dockBottomLeftSolve",
    "with": {
      "request": {
        "id": "dock:b",
        "surface": "dock",
        "edgeName": "left",
        "anchor": {
          "at": 700
        },
        "content": {
          "length": 300,
          "depth": 50
        }
      }
    },
    "expect": {
      "window": {
        "margins": {
          "bottom": 0
        }
      }
    }
  },
  {
    "id": "PL-46",
    "why": "a submenu too wide for its preferred side takes the other when that has room (the right runs past the screen, the left fits)",
    "call": "solve",
    "fixture": "submenuRightSolve",
    "with": {
      "request": {
        "content": {
          "depth": 1130
        }
      }
    },
    "expect": {
      "side": "left",
      "rules": {
        "side": "sideByRoom"
      }
    }
  },
  {
    "id": "PL-55",
    "why": "a submenu's join on its parent's bar is drawn once it is out and its parent is: its own progress draws its pill reach, its parent's (above 0) lets its join be drawn",
    "call": "drawn",
    "fixture": "submenuRightDrawn",
    "expect": {
      "contacts": {
        "$count": 1
      }
    }
  },
  {
    "id": "PL-100",
    "why": "a submenu whose outer wall lies short of the next pill by more than the merge runs straight up into the stroke and squares the parent's pill stretch at the wall",
    "call": "solve",
    "fixture": "submenuRightSolve",
    "expect": {
      "join": {
        "fillet": false,
        "at": 1622,
        "stretch": {
          "endSquare": true
        }
      }
    }
  },
  {
    "id": "PL-101",
    "why": "a submenu of a submenu keeps going the way its parent opened (right) though its parent's box centre lies past 0.55 of the screen, which alone would send it left; it has no bar side to join",
    "call": "solve",
    "fixture": "nestedSubmenuSolve",
    "expect": {
      "side": "right",
      "rules": {
        "side": "sideByRoom"
      },
      "join": null
    }
  },
  {
    "id": "PL-102",
    "why": "a submenu of a submenu switches to the other side only when its box has no room on its parent's side (1000 deep runs past the screen on the right and fits on the left)",
    "call": "solve",
    "fixture": "nestedSubmenuSolve",
    "with": {
      "request": {
        "content": {
          "depth": 1000
        }
      }
    },
    "expect": {
      "side": "left",
      "rules": {
        "side": "sideByRoom"
      }
    }
  },
  {
    "id": "PL-103",
    "why": "a nested submenu meets no bar, so with its parent and itself both out (past 0) nothing of it is joined or stretched: only the missing bar side keeps its contacts and stretch empty, whatever it reads of its parent",
    "call": "drawn",
    "fixture": "nestedSubmenuDrawn",
    "expect": {
      "contacts": {
        "$count": 0
      },
      "stretch": {
        "$count": 0
      }
    }
  },
  {
    "id": "PL-47",
    "why": "a surface's first answer is kept as its `prev` when its claim opens",
    "call": "prevFor",
    "input": {
      "outcome": "open",
      "prev": null,
      "result": {
        "attach": {
          "barId": "top"
        }
      }
    },
    "expect": {
      "prev": {
        "attach": {
          "barId": "top"
        }
      },
      "rule": "prevSeededOnOpen"
    }
  },
  {
    "id": "PL-48",
    "why": "seeding `prev` changes no output: the same request given its own answer as `prev` answers it again",
    "call": "solve",
    "fixture": "userBar4Solve",
    "steps": [
      {
        "expect": {
          "box": {
            "start": 52,
            "end": 252
          },
          "attach": {
            "barId": ""
          },
          "ends": {
            "start": {
              "outcome": "wall",
              "line": 52,
              "fillet": 12,
              "sink": null,
              "sinkId": null,
              "face": "none",
              "rule": "wallFillet"
            },
            "end": {
              "outcome": "join",
              "line": null,
              "fillet": 26,
              "sink": "frame",
              "sinkId": null,
              "face": "border",
              "rule": "borderJoins"
            }
          }
        }
      },
      {
        "expect": {
          "box": {
            "start": 52,
            "end": 252
          },
          "attach": {
            "barId": ""
          },
          "ends": {
            "start": {
              "outcome": "wall",
              "line": 52,
              "fillet": 12,
              "sink": null,
              "sinkId": null,
              "face": "none",
              "rule": "wallFillet"
            },
            "end": {
              "outcome": "join",
              "line": null,
              "fillet": 26,
              "sink": "frame",
              "sinkId": null,
              "face": "border",
              "rule": "borderJoins"
            }
          }
        }
      }
    ]
  },
  {
    "id": "PL-49",
    "why": "a bar the surface followed that has left the scene is dropped: it is solved fresh, its attach rule saying so",
    "call": "solve",
    "fixture": "barGoneStickySolve",
    "expect": {
      "attach": {
        "barId": "",
        "rule": "stickyDropsGone"
      }
    }
  },
  {
    "id": "PL-50",
    "why": "a bar kept revealed by the surface counts as shown though the scene has it hidden, so the first answer never records it hidden",
    "call": "solve",
    "fixture": "autoHideSolidTopSolve",
    "with": {
      "request": {
        "barsKeptRevealed": [
          "top"
        ]
      }
    },
    "expect": {
      "ends": {
        "start": {
          "sink": "bar",
          "sinkId": "top",
          "face": "stroke"
        }
      },
      "rules": {
        "ends": "keptRevealedCountsAsRevealed"
      }
    }
  },
  {
    "id": "PL-51",
    "why": "a bar sliding out beside an open surface re-shapes its end to what it would be had it opened now (both cases follow the scene)",
    "call": "solve",
    "fixture": "autoHideSolidTopStickySolve",
    "expect": {
      "ends": {
        "start": {
          "outcome": "join",
          "line": null,
          "fillet": 12,
          "sink": "screen",
          "sinkId": null,
          "face": "bare",
          "rule": "endsFollowScene"
        }
      }
    }
  },
  {
    "id": "PL-52",
    "why": "a menu's strip opening beside an open surface re-shapes its end the same way",
    "call": "solve",
    "fixture": "stripTopStickySolve",
    "expect": {
      "ends": {
        "start": {
          "outcome": "join",
          "line": null,
          "fillet": 26,
          "sink": "frame",
          "sinkId": null,
          "face": "strip",
          "rule": "endsFollowScene"
        }
      }
    }
  },
  {
    "id": "PL-53",
    "why": "zones never follow claim outcomes: the box beside a dock keeps its place when it is given its own answer as `prev` (`zonesIgnoreOutcomes`)",
    "call": "solve",
    "fixture": "dockBottomLeftSolve",
    "steps": [
      {
        "expect": {
          "box": {
            "start": 52,
            "end": 252
          },
          "rules": {
            "box": "ownZoneExcluded"
          }
        }
      },
      {
        "expect": {
          "box": {
            "start": 52,
            "end": 252
          },
          "rules": {
            "box": "ownZoneExcluded"
          }
        }
      }
    ]
  },
  {
    "id": "PL-104",
    "why": "`prev` is kept while the claim yields",
    "call": "prevFor",
    "input": {
      "outcome": "yielded",
      "prev": {
        "attach": {
          "barId": "b1"
        }
      },
      "result": {
        "attach": {
          "barId": "top"
        }
      }
    },
    "expect": {
      "prev": {
        "attach": {
          "barId": "b1"
        }
      },
      "rule": "prevSeededOnOpen"
    }
  },
  {
    "id": "PL-105",
    "why": "`prev` is kept while the claim closes",
    "call": "prevFor",
    "input": {
      "outcome": "closing",
      "prev": {
        "attach": {
          "barId": "b1"
        }
      },
      "result": {
        "attach": {
          "barId": "top"
        }
      }
    },
    "expect": {
      "prev": {
        "attach": {
          "barId": "b1"
        }
      },
      "rule": "prevSeededOnOpen"
    }
  },
  {
    "id": "PL-106",
    "why": "`prev` clears once the surface leaves claims, so a reopen starts fresh",
    "call": "prevFor",
    "input": {
      "outcome": "released",
      "prev": {
        "attach": {
          "barId": "b1"
        }
      },
      "result": {
        "attach": {
          "barId": "top"
        }
      }
    },
    "expect": {
      "prev": null,
      "rule": "prevSeededOnOpen"
    }
  },
  {
    "id": "PL-54",
    "why": "the anchor glides with its pill, on the section's own glide, and a box placed at its anchor with it: the cover and the pill's stretch follow",
    "call": "drawn",
    "fixture": "pillTopMidDrawn",
    "with": {
      "motion": {
        "gliding": {
          "section:left": {
            "start": 1110,
            "length": 400
          }
        }
      }
    },
    "expect": {
      "anchorShift": {
        "value": 10,
        "anchor": 10,
        "rules": {
          "value": "anchorGlidesWithPill",
          "anchor": "anchorGlidesWithPill"
        }
      },
      "cover": {
        "start": 1183
      },
      "stretch": [
        {
          "start": 10,
          "end": 422
        }
      ]
    }
  },
  {
    "id": "PL-58",
    "why": "a surface opening mid-glide joins the pill where it is now, never at the rest target ahead of it",
    "call": "drawn",
    "fixture": "pillTopMidDrawn",
    "with": {
      "motion": {
        "progress": 0.2
      }
    },
    "steps": [
      {
        "expect": {
          "anchorShift": {
            "value": 0
          },
          "cover": {
            "start": 1173
          },
          "stretch": [
            {
              "start": 0,
              "end": 402
            }
          ]
        }
      },
      {
        "with": {
          "motion": {
            "gliding": {
              "section:left": {
                "start": 1070,
                "length": 400
              }
            }
          }
        },
        "expect": {
          "anchorShift": {
            "value": -30,
            "rules": {
              "value": "anchorGlidesWithPill"
            }
          },
          "cover": {
            "start": 1143
          },
          "stretch": [
            {
              "start": -30,
              "end": 372
            }
          ]
        }
      }
    ]
  },
  {
    "id": "PL-107",
    "why": "the anchor follows its pill within its section too, not only the section, and the pill's stretch grows from the pill as drawn",
    "call": "drawn",
    "fixture": "pillTopMidDrawn",
    "with": {
      "motion": {
        "gliding": {
          "section:left": {
            "start": 1100,
            "length": 400
          },
          "widget:p1w": {
            "start": 66,
            "length": 340
          }
        }
      }
    },
    "expect": {
      "anchorShift": {
        "value": 6,
        "anchor": 6,
        "rules": {
          "value": "anchorGlidesWithPill",
          "anchor": "anchorGlidesWithPill"
        }
      },
      "cover": {
        "start": 1179
      },
      "stretch": [
        {
          "start": 0,
          "end": 418
        }
      ]
    }
  },
  {
    "id": "PL-108",
    "why": "a surface opened mid-glide is placed where its widget rests, so `drawn` moves it by the glide left, but for the parts its box keeps",
    "call": "solve",
    "fixture": "pillTopSolve",
    "with": {
      "request": {
        "surface": "barPopout",
        "edgeName": "top",
        "anchor": {
          "kind": "start",
          "at": 83,
          "barId": "top",
          "gliding": {
            "section:left": {
              "start": 70,
              "length": 300
            }
          }
        },
        "rest": {
          "start": 83,
          "end": 383,
          "centre": 233
        },
        "content": {
          "length": 300,
          "depth": 200
        },
        "follow": "opener"
      }
    },
    "expect": {
      "attach": {
        "glide": {
          "restShift": 30,
          "rule": "anchorGlidesWithPill",
          "boxRestShift": {
            "value": 30,
            "start": 0,
            "end": 30,
            "rules": {
              "value": "anchorGlidesWithPill",
              "start": "boxKeepsEnds",
              "end": "anchorGlidesWithPill"
            }
          }
        }
      },
      "box": {
        "start": 13,
        "end": 413,
        "contentStart": 113,
        "startJoined": true
      }
    }
  },
  {
    "id": "PL-109",
    "why": "a box joined at a corner keeps that end at rest while its far end and its content glide with its widget",
    "call": "drawn",
    "fixture": "pillTopDrawn",
    "with": {
      "motion": {
        "gliding": {
          "section:left": {
            "start": 110,
            "length": 300
          }
        }
      }
    },
    "expect": {
      "anchorShift": {
        "value": 10,
        "start": 0,
        "end": 10,
        "anchor": 10,
        "rules": {
          "value": "anchorGlidesWithPill",
          "start": "boxKeepsEnds",
          "end": "anchorGlidesWithPill",
          "anchor": "anchorGlidesWithPill"
        }
      },
      "cover": {
        "start": 13,
        "end": 423
      },
      "stretch": [
        {
          "start": -100,
          "end": 362
        }
      ]
    }
  },
  {
    "id": "PL-110",
    "why": "the pill's stretch reaches the box's own ends where the box is drawn, the pill's own ends lying where the pill is drawn: no pill before its start under a widget's glide, no fillet off the pill",
    "call": "drawn",
    "fixture": "pillTopMidDrawn",
    "with": {
      "motion": {
        "gliding": {
          "section:left": {
            "start": 1100,
            "length": 400
          },
          "widget:p1w": {
            "start": 50,
            "length": 340
          }
        }
      }
    },
    "expect": {
      "anchorShift": {
        "value": -10,
        "anchor": -10,
        "rules": {
          "value": "anchorGlidesWithPill",
          "anchor": "anchorGlidesWithPill"
        }
      },
      "cover": {
        "start": 1163
      },
      "stretch": [
        {
          "start": -2,
          "end": 402
        }
      ]
    }
  }
];
