.pragma library
// BarEngine's contract rows (tests/EngineRows.qml): what the bar model
// answers for each bar set and each extra, one row per decision. Colours and
// "present" checks are test functions of tests/tst_BarEngine.qml.

var rows = [
  {
    "id": "BAR-01",
    "why": "two bars stacked on one edge touch: the outer bar's band ends where the inner one's begins",
    "call": "model",
    "fixture": "twoTop",
    "expect": {
      "bars": [
        {
          "id": "outer",
          "zone": 27,
          "band": {
            "near": 0,
            "far": 34
          },
          "ends": {
            "start": {
              "kind": "border",
              "rule": "frameEnd"
            }
          }
        },
        {
          "id": "inner",
          "zone": 35,
          "band": {
            "near": 34,
            "far": 69
          }
        }
      ]
    }
  },
  {
    "id": "BAR-02",
    "why": "a lone solid bar inside the border is placed, named and says why it reserves",
    "call": "model",
    "fixture": "topSolid",
    "expect": {
      "bars": [
        {
          "depth": 34,
          "zone": 27,
          "kind": "solid",
          "edgeName": "top",
          "layerNamespace": "axiom-bar-long",
          "reserves": true,
          "rules": {
            "reserves": "reservesAsConfigured"
          },
          "ends": {
            "start": {
              "kind": "border",
              "rule": "frameEnd"
            }
          }
        }
      ]
    }
  },
  {
    "id": "BAR-19",
    "why": "the editor's draft of the same bar runs to the same record",
    "call": "model",
    "fixture": "topSolidDraft",
    "expect": {
      "bars": [
        {
          "depth": 34,
          "zone": 27,
          "kind": "solid",
          "edgeName": "top",
          "layerNamespace": "axiom-bar-long",
          "reserves": true,
          "rules": {
            "reserves": "reservesAsConfigured"
          },
          "ends": {
            "start": {
              "kind": "border",
              "rule": "frameEnd"
            }
          }
        }
      ]
    }
  },
  {
    "id": "BAR-03",
    "why": "a preview stands alone: bare ends that join nothing, and no place in a stack",
    "call": "model",
    "fixture": "lonePreview",
    "expect": {
      "bars": [
        {
          "ends": {
            "start": {
              "kind": "bare",
              "joinable": false,
              "reach": 0,
              "rule": "previewStandsAlone",
              "barId": {
                "$absent": true
              },
              "from": {
                "$absent": true
              },
              "held": {
                "$absent": true
              },
              "straight": {
                "$absent": true
              },
              "over": {
                "$absent": true
              },
              "gap": {
                "$absent": true
              }
            },
            "end": {
              "kind": "bare",
              "joinable": false,
              "reach": 0,
              "rule": "previewStandsAlone",
              "barId": {
                "$absent": true
              },
              "from": {
                "$absent": true
              },
              "held": {
                "$absent": true
              },
              "straight": {
                "$absent": true
              },
              "over": {
                "$absent": true
              },
              "gap": {
                "$absent": true
              }
            }
          },
          "outerReach": 0,
          "stripCover": 0,
          "rules": {
            "outerReach": "previewStandsAlone",
            "stripCover": "previewStandsAlone"
          },
          "zone": {
            "$absent": true
          },
          "band": {
            "$absent": true
          },
          "layerRank": {
            "$absent": true
          },
          "attachId": {
            "$absent": true
          }
        }
      ]
    }
  },
  {
    "id": "BAR-04",
    "why": "a bar a window rule hides auto-hides and reserves nothing",
    "call": "model",
    "fixture": "topSolidHidden",
    "expect": {
      "bars": [
        {
          "autoHide": "always",
          "hiddenByRule": true,
          "reserves": false,
          "zone": 0,
          "rules": {
            "reserves": "hiddenByRuleAutoHides"
          }
        }
      ]
    }
  },
  {
    "id": "BAR-05",
    "why": "an auto-hiding bar pinned shown reserves its space",
    "call": "model",
    "fixture": "autoHidePinned",
    "expect": {
      "bars": [
        {
          "reserves": true,
          "pinned": true,
          "zone": 35,
          "rules": {
            "reserves": "pinnedReserves"
          }
        }
      ]
    }
  },
  {
    "id": "BAR-38",
    "why": "an auto-hiding bar nobody pinned reserves nothing",
    "call": "model",
    "fixture": "autoHideUnpinned",
    "expect": {
      "bars": [
        {
          "reserves": false,
          "zone": 0,
          "rules": {
            "reserves": "autoHidingReservesNothing"
          }
        }
      ]
    }
  },
  {
    "id": "BAR-07",
    "why": "with the border off, a bar that makes way for a solid bar ends on its inner stroke",
    "call": "model",
    "fixture": "leftSolidTopTransparent",
    "expect": {
      "bars": [
        {
          "id": "left"
        },
        {
          "id": "top",
          "ends": {
            "start": {
              "kind": "solid",
              "joinable": true,
              "held": false,
              "reach": 1,
              "rule": "solidStrokeEnd"
            }
          }
        }
      ]
    }
  },
  {
    "id": "BAR-08",
    "why": "a pill bar that makes way for a pill bar ends on its far stroke",
    "call": "model",
    "fixture": "leftPillsTopPills",
    "expect": {
      "bars": [
        {
          "id": "left"
        },
        {
          "id": "top",
          "ends": {
            "start": {
              "kind": "pillBar",
              "joinable": true,
              "held": false,
              "reach": 1,
              "rule": "pillBarMeetsPillBar"
            }
          }
        }
      ]
    }
  },
  {
    "id": "BAR-09",
    "why": "a bar with no stroke to join is held clear of the bar it makes way for",
    "call": "model",
    "fixture": "leftPillsTopTransparent",
    "expect": {
      "bars": [
        {
          "id": "left"
        },
        {
          "id": "top",
          "ends": {
            "start": {
              "kind": "bar",
              "held": true,
              "joinable": false,
              "over": 0,
              "gap": 10,
              "rule": "heldEnd"
            }
          }
        }
      ]
    }
  },
  {
    "id": "BAR-10",
    "why": "with no compositor backend an Automatic island gap keeps the screen margin",
    "call": "model",
    "fixture": "topIslandNoBackend",
    "expect": {
      "bars": [
        {
          "floatingGap": 8
        }
      ]
    }
  },
  {
    "id": "BAR-11",
    "why": "a run holds the bars of its own screen only",
    "call": "model",
    "fixture": "twoScreens",
    "expect": {
      "bars": [
        {
          "id": "all@DP-1",
          "screenName": "DP-1"
        }
      ]
    }
  },
  {
    "id": "BAR-12",
    "why": "a missing color resolver is a problem the run reports, not a throw",
    "call": "model",
    "fixture": "topSolidNoResolve",
    "expect": {
      "problems": [
        {
          "code": "missingResolve",
          "key": "resolve"
        }
      ]
    }
  },
  {
    "id": "BAR-13",
    "why": "bars of two kinds on one edge keep their map rank, their attach bar and their window namespaces",
    "call": "model",
    "fixture": "twoTop",
    "expect": {
      "bars": [
        {
          "layerRank": 0,
          "attachId": "inner",
          "layerNamespace": "axiom-bar-long"
        },
        {
          "layerRank": 0,
          "attachId": "inner",
          "layerNamespace": "axiom-bar-pill-long"
        }
      ]
    }
  },
  {
    "id": "BAR-15",
    "why": "a bar names its kind and its depth, and the depth is not called extent",
    "call": "model",
    "fixture": "topIslandBottomIslandPillsLeftTransparent",
    "expect": {
      "bars": [
        {
          "id": "top",
          "kind": "island",
          "depth": 46,
          "extent": {
            "$absent": true
          }
        },
        {
          "id": "bottom",
          "kind": "islandPills",
          "depth": 46,
          "extent": {
            "$absent": true
          }
        },
        {
          "id": "left",
          "kind": "none",
          "depth": 34,
          "extent": {
            "$absent": true
          }
        }
      ]
    }
  },
  {
    "id": "BAR-16",
    "why": "a bar names its screen screenName, and the config's monitor key is not carried",
    "call": "model",
    "fixture": "topIsland",
    "expect": {
      "bars": [
        {
          "id": "top",
          "screenName": "DP-1",
          "monitor": {
            "$absent": true
          }
        }
      ]
    }
  },
  {
    "id": "BAR-17",
    "why": "a bar names its edge as a string, and the edge's number is not carried",
    "call": "model",
    "fixture": "leftPillsTopTransparent",
    "expect": {
      "bars": [
        {
          "edgeName": "left",
          "location": {
            "$absent": true
          }
        },
        {
          "edgeName": "top",
          "location": {
            "$absent": true
          }
        }
      ]
    }
  },
  {
    "id": "BAR-18",
    "why": "a bar's text scales with its thickness and its text scale",
    "call": "fontSizeOf",
    "input": {
      "baseFontSize": 14,
      "thickness": 40,
      "textScale": 120
    },
    "expect": {
      "size": 26,
      "rule": "fontScalesWithThickness"
    }
  },
  {
    "id": "BAR-27",
    "why": "a request that names no bar of the model is a problem and gets no sections",
    "call": "solve",
    "fixture": "topSolidUnknownBar",
    "expect": {
      "sections": {
        "$count": 0
      },
      "pills": {
        "$count": 0
      },
      "drawnInputs": null,
      "problems": [
        {
          "code": "unknownBar",
          "key": "missing"
        }
      ],
      "rules": {
        "groups": null
      }
    }
  },
  {
    "id": "BAR-21",
    "why": "a bar too crowded for its widgets hides the lowest priority one, and says which rule picked it",
    "call": "solve",
    "fixture": "topSolidCrowded",
    "expect": {
      "sections": [
        {
          "hidden": [1],
          "rules": {
            "hidden": "lowestPriorityDrops"
          }
        },
        {
          "hidden": []
        },
        {
          "hidden": []
        }
      ]
    }
  },
  {
    "id": "BAR-22",
    "why": "a locked center lies dead center whatever the start section holds, and says so",
    "call": "solve",
    "fixture": "topSolidLongStart",
    "expect": {
      "sections": [
        {
          "offset": 8,
          "length": 1186
        },
        {
          "offset": 1198,
          "rules": {
            "offset": "centerLocked"
          }
        },
        {
          "hidden": []
        }
      ]
    }
  },
  {
    "id": "BAR-23",
    "why": "groups closer than the bar's merge gap are one group, and the result says which rule joined them",
    "call": "solve",
    "fixture": "twoTopCloseGroups",
    "expect": {
      "groupSpans": [
        {
          "start": 1,
          "end": 1195,
          "section": 0
        },
        {
          "start": 1199,
          "end": 1363,
          "section": 1
        }
      ],
      "groups": [
        {
          "start": 1,
          "end": 1363,
          "members": [0, 1]
        }
      ],
      "pills": {
        "$count": 1
      },
      "rules": {
        "groups": "groupsMergeWithin"
      }
    }
  },
  {
    "id": "BAR-24",
    "why": "the same request on a left bar gives the same numbers along the bar",
    "call": "solve",
    "fixture": "topSolidLeftBar",
    "expect": {
      "sections": [
        {
          "offset": 8,
          "length": 342,
          "sizes": [
            122,
            216
          ],
          "offsets": [
            0,
            126
          ],
          "usedLength": 342,
          "mainPos": 8
        },
        {
          "offset": 1198,
          "length": 164,
          "sizes": [
            164
          ],
          "offsets": [
            0
          ],
          "usedLength": 164,
          "mainPos": 1198
        },
        {
          "offset": 2396,
          "length": 156,
          "sizes": [
            60,
            92
          ],
          "offsets": [
            0,
            64
          ],
          "usedLength": 156,
          "mainPos": 2396
        }
      ]
    }
  },
  {
    "id": "BAR-25",
    "why": "a pill bar's pills are the solve stage's pill entries in screen px along the edge, each id the first widget of its first group, the same when the bar starts elsewhere, and each has its shape across the edge",
    "call": "solve",
    "fixture": "twoTopChain",
    "steps": [
      {
        "expect": {
          "pills": [
            {
              "id": "left:0",
              "start": 0,
              "end": 348,
              "island": false
            },
            {
              "id": "center:0",
              "start": 1194,
              "end": 1368,
              "island": false
            },
            {
              "id": "right:0",
              "start": 2400,
              "end": 2562,
              "island": false
            }
          ],
          "shapes": [
            {
              "pillId": "left:0",
              "start": 0,
              "end": 348,
              "near": 34,
              "far": 69,
              "radii": {
                "start": 11.5,
                "end": 11.5
              }
            },
            {
              "pillId": "center:0"
            },
            {
              "pillId": "right:0"
            }
          ]
        }
      },
      {
        "with": {
          "request": {
            "start": 100
          }
        },
        "expect": {
          "pills": [
            {
              "id": "left:0",
              "start": 100,
              "end": 448
            },
            {
              "id": "center:0",
              "start": 1294,
              "end": 1468
            },
            {
              "id": "right:0",
              "start": 2500,
              "end": 2662
            }
          ]
        }
      }
    ]
  },
  {
    "id": "BAR-26",
    "why": "a floating bar's island is a pill flagged `island`, and has its shape: where it lies along the edge and across it, in screen px, with the surfaces' corner radius",
    "call": "solve",
    "fixture": "topIslandChain",
    "expect": {
      "pills": [
        {
          "id": "left:0",
          "start": 11,
          "end": 2551,
          "island": true
        }
      ],
      "shapes": [
        {
          "pillId": "left:0",
          "start": 11,
          "end": 2551,
          "near": 18,
          "far": 54,
          "radii": {
            "start": 12,
            "end": 12
          }
        }
      ]
    }
  },
  {
    "id": "BAR-41",
    "why": "two measures at one index of a section keep the later one and say so",
    "call": "solve",
    "fixture": "topSolidDuplicateIndex",
    "expect": {
      "sections": [
        {
          "widgetIds": [
            "left:0:later",
            "left:1"
          ]
        },
        {
          "widgetIds": [
            "center:0"
          ]
        },
        {
          "widgetIds": [
            "right:0",
            "right:1"
          ]
        }
      ],
      "problems": [
        {
          "code": "duplicateIndex",
          "key": "top/left:0"
        }
      ]
    }
  },
  {
    "id": "BAR-42",
    "why": "an index of a section with no measure is a hole: it fills nothing and has no widget id",
    "call": "solve",
    "fixture": "topSolidHole",
    "expect": {
      "sections": [
        {
          "widgetIds": [
            "left:0",
            "left:1"
          ]
        },
        {
          "widgetIds": [
            "center:0"
          ]
        },
        {
          "fills": [
            false,
            false,
            false,
            false
          ],
          "widgetIds": [
            "right:0",
            "",
            "",
            "right:1"
          ]
        }
      ],
      "problems": {
        "$count": 0
      }
    }
  },
  {
    "id": "BAR-37",
    "why": "a run place and the run it draws come from what the widgets have, never a size: the segmented widget grown by the cap room its place gives has the same places and runs",
    "call": "solve",
    "fixture": "topSolidSegmented",
    "steps": [
      {
        "expect": {
          "sections": [
            {
              "places": [
                {
                  "rule": "runPlacesIgnoreSizes",
                  "run": 0,
                  "index": 0,
                  "count": 2
                },
                {
                  "rule": "runPlacesIgnoreSizes",
                  "run": 0,
                  "index": 1,
                  "count": 2
                }
              ],
              "joins": {
                "start": false,
                "end": true,
                "startChain": false,
                "endChain": true
              },
              "runs": [
                {
                  "start": 0,
                  "count": 2,
                  "members": [
                    0,
                    1
                  ]
                }
              ]
            },
            {
              "places": [],
              "runs": []
            },
            {
              "places": [
                {
                  "rule": "runPlacesIgnoreSizes",
                  "run": 0,
                  "index": 0,
                  "count": 1
                },
                null
              ],
              "joins": {
                "start": true,
                "end": false,
                "startChain": true,
                "endChain": false
              },
              "runs": [
                {
                  "start": 0,
                  "count": 1,
                  "members": [
                    0
                  ]
                }
              ]
            }
          ]
        }
      },
      {
        "with": {
          "request": {
            "measures": [
              {
                "screenName": "DP-1",
                "barId": "top",
                "widgetId": "left:0",
                "section": "left",
                "index": 0,
                "preferred": 120,
                "minimum": 120,
                "priority": 5,
                "divides": false,
                "fills": false,
                "hasContent": true,
                "hasBackground": true,
                "segments": false,
                "contentDepth": 14
              },
              {
                "screenName": "DP-1",
                "barId": "top",
                "widgetId": "left:1",
                "section": "left",
                "index": 1,
                "preferred": 106,
                "minimum": 106,
                "priority": 5,
                "divides": false,
                "fills": false,
                "hasContent": true,
                "hasBackground": true,
                "segments": true,
                "contentDepth": 26
              },
              {
                "screenName": "DP-1",
                "barId": "top",
                "widgetId": "right:0",
                "section": "right",
                "index": 0,
                "preferred": 90,
                "minimum": 90,
                "priority": 4,
                "divides": false,
                "fills": false,
                "hasContent": true,
                "hasBackground": true,
                "segments": false,
                "contentDepth": 14
              },
              {
                "screenName": "DP-1",
                "barId": "top",
                "widgetId": "right:1",
                "section": "right",
                "index": 1,
                "preferred": 0,
                "minimum": 0,
                "priority": 0,
                "divides": false,
                "fills": true,
                "hasContent": false,
                "hasBackground": false,
                "segments": false,
                "contentDepth": 26
              }
            ]
          }
        },
        "expect": {
          "sections": [
            {
              "places": [
                {
                  "rule": "runPlacesIgnoreSizes",
                  "run": 0,
                  "index": 0,
                  "count": 2
                },
                {
                  "rule": "runPlacesIgnoreSizes",
                  "run": 0,
                  "index": 1,
                  "count": 2
                }
              ],
              "runs": [
                {
                  "start": 0,
                  "count": 2,
                  "members": [
                    0,
                    1
                  ]
                }
              ]
            },
            {
              "places": [],
              "runs": []
            },
            {
              "places": [
                {
                  "rule": "runPlacesIgnoreSizes",
                  "run": 0,
                  "index": 0,
                  "count": 1
                },
                null
              ],
              "runs": [
                {
                  "start": 0,
                  "count": 1,
                  "members": [
                    0
                  ]
                }
              ]
            }
          ]
        }
      }
    ]
  },
  {
    "id": "BAR-29",
    "why": "a widget in a joined section is as long as its bare size plus the room solve decided for it, and the same measures again give the same answer",
    "call": "solve",
    "fixture": "topSolidSegmented",
    "steps": [
      {
        "expect": {
          "sections": [
            {
              "joins": {
                "start": false,
                "end": true
              },
              "insets": [
                {
                  "lead": 1,
                  "trail": 1
                },
                {
                  "lead": 0,
                  "trail": 0
                }
              ],
              "sizes": [
                122,
                100
              ],
              "offsets": [
                0,
                126
              ],
              "usedLength": 226,
              "marks": [
                {
                  "shown": true,
                  "joined": false
                },
                {
                  "shown": true,
                  "joined": true
                }
              ]
            },
            {
              "sizes": [],
              "usedLength": 0
            },
            {
              "joins": {
                "start": true,
                "end": false
              },
              "insets": [
                {
                  "lead": 1,
                  "trail": 1
                },
                {
                  "lead": 0,
                  "trail": 0
                }
              ],
              "sizes": [
                92,
                2222
              ],
              "offsets": [
                0,
                92
              ],
              "usedLength": 2314
            }
          ]
        }
      },
      {
        "expect": {
          "sections": [
            {
              "sizes": [
                122,
                100
              ],
              "usedLength": 226
            },
            {},
            {
              "sizes": [
                92,
                2222
              ],
              "usedLength": 2314
            }
          ]
        }
      }
    ]
  },
  {
    "id": "BAR-28",
    "why": "a crowded bar drops the lowest priority first and never a spacer",
    "call": "dropOrder",
    "input": {
      "sections": [
        [
          1,
          3,
          2,
          null
        ]
      ]
    },
    "expect": {
      "orders": [
        [
          1,
          3,
          2,
          0
        ]
      ],
      "rule": "lowestPriorityDrops"
    }
  },
  {
    "id": "BAR-36",
    "why": "a preview lays its one section out alone: from the bar's start, no bound on its length, joined to nothing, nothing kept clear and nothing drawn (no pills, shapes, tabs or what they are drawn from), and says so on every section",
    "call": "solve",
    "fixture": "lonePreviewChain",
    "expect": {
      "sections": [
        {
          "offset": 0,
          "length": Infinity,
          "mainPos": 0,
          "joins": {
            "start": false,
            "end": false,
            "startChain": false,
            "endChain": false
          },
          "hidden": [],
          "rules": {
            "offset": "previewSectionAlone"
          }
        },
        {
          "mainPos": 0,
          "rules": {
            "offset": "previewSectionAlone"
          }
        },
        {
          "mainPos": 0,
          "rules": {
            "offset": "previewSectionAlone"
          }
        }
      ],
      "pills": {
        "$count": 0
      },
      "shapes": {
        "$count": 0
      },
      "tabs": {
        "$count": 0
      },
      "drawnInputs": null,
      "endMargins": [0, 0],
      "islandStart": 0,
      "islandEnd": Infinity,
      "problems": {
        "$count": 0
      }
    }
  },
  {
    "id": "BAR-30",
    "why": "a bar's pills keep their rest groups while no section or widget glides",
    "call": "drawn",
    "fixture": "twoTopChainAtRest",
    "expect": {
      "rules": {
        "pills": "restPillsOnly"
      }
    }
  },
  {
    "id": "BAR-31",
    "why": "a bar's pills follow a section that glides: their groups come from where its widgets are drawn",
    "call": "drawn",
    "fixture": "twoTopChainGliding",
    "expect": {
      "rules": {
        "pills": "pillGlidesWithSection"
      }
    }
  },
  {
    "id": "BAR-33",
    "why": "what a popout of an outer bar covers gives way, found in the bar's own frame: its sections and accent line, not the centre section the screen's frame would pick",
    "call": "drawn",
    "fixture": "topSolidChainCovered",
    "expect": {
      "covered": [
        {
          "start": 100,
          "end": 300
        }
      ],
      "givingWay": {
        "sections": [0],
        "islands": [],
        "lines": [0]
      },
      "accentSpans": {
        "$count": 1
      },
      "rules": {
        "givingWay": "coveredGivesWay"
      }
    }
  },
  {
    "id": "BAR-39",
    "why": "an island's automatic gap keeps the screen margin when no backend answered the compositor's gaps",
    "call": "islandGapsOf",
    "input": {
      "gapsOut": {
        "top": 0,
        "right": 0,
        "bottom": 0,
        "left": 0
      },
      "gapsKnown": false,
      "screenMargin": 8
    },
    "expect": {
      "top": 8,
      "right": 8,
      "bottom": 8,
      "left": 8,
      "rule": "islandGapsFromMargin"
    }
  },
  {
    "id": "BAR-43",
    "why": "a filled look's traits and the rows that decide them (and a Workspaces cell's solid box's)",
    "call": "model",
    "fixture": "topSolid",
    "with": {
      "env": {
        "barStyle": {
          "widgetStyle": "filled"
        }
      }
    },
    "expect": {
      "bars": [
        {
          "look": {
            "traits": {
              "boxed": true,
              "hasBox": true,
              "hoverFills": false,
              "opaque": true,
              "cellOpaque": true,
              "boxedInRun": false,
              "groupCell": true,
              "iconPart": false,
              "runTints": false,
              "colored": true,
              "tints": false,
              "line": false,
              "stroke": false,
              "fallback": null,
              "box": {
                "fill": "color",
                "icon": "own",
                "indicator": null,
                "keepsIcon": false,
                "stroke": null,
                "text": "own"
              },
              "gradientPart": {
                "alpha": 1,
                "part": "fill"
              },
              "autoContrast": {
                "minContrast": 1.3,
                "onRun": false
              },
              "rules": {
                "boxed": "boxedStylesSitOnBoxes",
                "hasBox": "boxesChainAndHang",
                "hoverFills": "noFillOnHover",
                "opaque": "filledSegmentsHideBeneath",
                "cellOpaque": "filledCellsHideBeneath",
                "boxedInRun": "runDrawsOneBox",
                "groupCell": "runCellsGiveUpTheirBox",
                "iconPart": "noIconPart",
                "runTints": "runsTakeNoTint",
                "colored": "stylesShowTheirColor",
                "tints": "boxesDoNotTint",
                "line": "noLine",
                "stroke": "noStroke",
                "fallback": "noFallback",
                "box": "filledBoxPaintsItsColor",
                "gradientPart": "gradientOnTheFill",
                "autoContrast": "filledAutoOnRunOrFill"
              }
            },
            "solidTraits": {
              "boxed": true,
              "hasBox": true,
              "hoverFills": false,
              "opaque": true,
              "cellOpaque": true,
              "boxedInRun": true,
              "groupCell": false,
              "iconPart": false,
              "runTints": false,
              "colored": true,
              "tints": false,
              "line": false,
              "stroke": false,
              "fallback": null,
              "box": {
                "fill": "color",
                "icon": "own",
                "indicator": "color",
                "keepsIcon": false,
                "stroke": "color",
                "text": "own"
              },
              "gradientPart": {
                "alpha": 1,
                "part": "fill"
              },
              "autoContrast": {
                "minContrast": 1.3,
                "onRun": false
              },
              "rules": {
                "boxed": "boxedStylesSitOnBoxes",
                "hasBox": "boxesChainAndHang",
                "hoverFills": "noFillOnHover",
                "opaque": "filledSegmentsHideBeneath",
                "cellOpaque": "filledCellsHideBeneath",
                "boxedInRun": "runKeepsEachBox",
                "groupCell": "runCellsKeepTheirBox",
                "iconPart": "noIconPart",
                "runTints": "runsTakeNoTint",
                "colored": "stylesShowTheirColor",
                "tints": "boxesDoNotTint",
                "line": "noLine",
                "stroke": "noStroke",
                "fallback": "noFallback",
                "box": "solidBoxPaintsEveryPart",
                "gradientPart": "gradientOnTheFill",
                "autoContrast": "solidAutoFillShows"
              }
            }
          }
        }
      ]
    }
  },
  {
    "id": "BAR-44",
    "why": "a tinted look's traits and the rows that decide them",
    "call": "model",
    "fixture": "topSolid",
    "with": {
      "env": {
        "barStyle": {
          "widgetStyle": "tinted"
        }
      }
    },
    "expect": {
      "bars": [
        {
          "look": {
            "traits": {
              "boxed": true,
              "hasBox": true,
              "hoverFills": true,
              "opaque": false,
              "cellOpaque": false,
              "boxedInRun": false,
              "groupCell": true,
              "iconPart": false,
              "runTints": false,
              "colored": true,
              "tints": true,
              "line": false,
              "stroke": false,
              "fallback": null,
              "box": {
                "fill": "tint",
                "icon": "color",
                "indicator": null,
                "keepsIcon": false,
                "stroke": null,
                "text": "color"
              },
              "gradientPart": {
                "alpha": 0.2,
                "part": "fill"
              },
              "autoContrast": {
                "minContrast": 3,
                "onRun": false
              },
              "rules": {
                "boxed": "boxedStylesSitOnBoxes",
                "hasBox": "boxesChainAndHang",
                "hoverFills": "unfilledBoxesFillOnHover",
                "opaque": "segmentsShowThrough",
                "cellOpaque": "cellsShowThrough",
                "boxedInRun": "runDrawsOneBox",
                "groupCell": "runCellsGiveUpTheirBox",
                "iconPart": "noIconPart",
                "runTints": "runsTakeNoTint",
                "colored": "stylesShowTheirColor",
                "tints": "tintedBoxesShowThrough",
                "line": "noLine",
                "stroke": "noStroke",
                "fallback": "noFallback",
                "box": "tintedBoxPaintsATint",
                "gradientPart": "gradientOnTheTint",
                "autoContrast": "autoTextReadsOnTheBar"
              }
            }
          }
        }
      ]
    }
  },
  {
    "id": "BAR-45",
    "why": "an outline look's traits and the rows that decide them",
    "call": "model",
    "fixture": "topSolid",
    "with": {
      "env": {
        "barStyle": {
          "widgetStyle": "outline"
        }
      }
    },
    "expect": {
      "bars": [
        {
          "look": {
            "traits": {
              "boxed": true,
              "hasBox": true,
              "hoverFills": true,
              "opaque": false,
              "cellOpaque": false,
              "boxedInRun": false,
              "groupCell": true,
              "iconPart": false,
              "runTints": false,
              "colored": true,
              "tints": false,
              "line": false,
              "stroke": true,
              "fallback": null,
              "box": {
                "fill": "unfilled",
                "icon": "color",
                "indicator": null,
                "keepsIcon": false,
                "stroke": "color",
                "text": "color"
              },
              "gradientPart": {
                "alpha": 1,
                "part": "stroke"
              },
              "autoContrast": {
                "minContrast": 3,
                "onRun": false
              },
              "rules": {
                "boxed": "boxedStylesSitOnBoxes",
                "hasBox": "boxesChainAndHang",
                "hoverFills": "unfilledBoxesFillOnHover",
                "opaque": "segmentsShowThrough",
                "cellOpaque": "cellsShowThrough",
                "boxedInRun": "runDrawsOneBox",
                "groupCell": "runCellsGiveUpTheirBox",
                "iconPart": "noIconPart",
                "runTints": "runsTakeNoTint",
                "colored": "stylesShowTheirColor",
                "tints": "boxesDoNotTint",
                "line": "noLine",
                "stroke": "outlineDrawsAStroke",
                "fallback": "noFallback",
                "box": "outlineBoxPaintsItsStroke",
                "gradientPart": "gradientOnTheStroke",
                "autoContrast": "autoTextReadsOnTheBar"
              }
            }
          }
        }
      ]
    }
  },
  {
    "id": "BAR-46",
    "why": "a split look's traits and the rows that decide them",
    "call": "model",
    "fixture": "topSolid",
    "with": {
      "env": {
        "barStyle": {
          "widgetStyle": "split"
        }
      }
    },
    "expect": {
      "bars": [
        {
          "look": {
            "traits": {
              "boxed": true,
              "hasBox": true,
              "hoverFills": false,
              "opaque": false,
              "cellOpaque": true,
              "boxedInRun": true,
              "groupCell": false,
              "iconPart": true,
              "runTints": true,
              "colored": true,
              "tints": false,
              "line": false,
              "stroke": false,
              "fallback": "filled",
              "box": null,
              "gradientPart": {
                "alpha": 1,
                "part": "iconFill"
              },
              "autoContrast": {
                "minContrast": 3,
                "onRun": false
              },
              "rules": {
                "boxed": "boxedStylesSitOnBoxes",
                "hasBox": "splitBadgeHasNoBox",
                "hoverFills": "noFillOnHover",
                "opaque": "splitHidesBeneathOnAColor",
                "cellOpaque": "filledCellsHideBeneath",
                "boxedInRun": "runKeepsEachBox",
                "groupCell": "runCellsKeepTheirBox",
                "iconPart": "splitDrawsAnIconPart",
                "runTints": "splitRunsTint",
                "colored": "stylesShowTheirColor",
                "tints": "boxesDoNotTint",
                "line": "noLine",
                "stroke": "noStroke",
                "fallback": "splitFallsBackToFilled",
                "box": "splitPaintsItsParts",
                "gradientPart": "gradientOnTheIconPart",
                "autoContrast": "splitAutoOnRunOrLabel"
              }
            }
          }
        }
      ]
    }
  },
  {
    "id": "BAR-47",
    "why": "an underline look's traits and the rows that decide them",
    "call": "model",
    "fixture": "topSolid",
    "with": {
      "env": {
        "barStyle": {
          "widgetStyle": "underline"
        }
      }
    },
    "expect": {
      "bars": [
        {
          "look": {
            "traits": {
              "boxed": false,
              "hasBox": false,
              "hoverFills": false,
              "opaque": false,
              "cellOpaque": false,
              "boxedInRun": false,
              "groupCell": false,
              "iconPart": false,
              "runTints": false,
              "colored": true,
              "tints": false,
              "line": true,
              "stroke": false,
              "fallback": null,
              "box": {
                "fill": null,
                "icon": "bar",
                "indicator": "color",
                "keepsIcon": false,
                "stroke": null,
                "text": "bar"
              },
              "gradientPart": {
                "alpha": 1,
                "part": "indicator"
              },
              "autoContrast": {
                "minContrast": 3,
                "onRun": false
              },
              "rules": {
                "boxed": "unboxedStylesDrawNoBox",
                "hasBox": "noBoxToChain",
                "hoverFills": "noFillOnHover",
                "opaque": "segmentsShowThrough",
                "cellOpaque": "cellsShowThrough",
                "boxedInRun": "runDrawsOneBox",
                "groupCell": "runCellsKeepTheirBox",
                "iconPart": "noIconPart",
                "runTints": "runsTakeNoTint",
                "colored": "stylesShowTheirColor",
                "tints": "boxesDoNotTint",
                "line": "underlineDrawsALine",
                "stroke": "noStroke",
                "fallback": "noFallback",
                "box": "underlinePaintsItsLine",
                "gradientPart": "gradientOnTheLine",
                "autoContrast": "autoTextReadsOnTheBar"
              }
            }
          }
        }
      ]
    }
  },
  {
    "id": "BAR-48",
    "why": "an accent text look's traits and the rows that decide them",
    "call": "model",
    "fixture": "topSolid",
    "with": {
      "env": {
        "barStyle": {
          "widgetStyle": "accentText"
        }
      }
    },
    "expect": {
      "bars": [
        {
          "look": {
            "traits": {
              "boxed": false,
              "hasBox": false,
              "hoverFills": false,
              "opaque": false,
              "cellOpaque": false,
              "boxedInRun": false,
              "groupCell": false,
              "iconPart": false,
              "runTints": false,
              "colored": true,
              "tints": false,
              "line": false,
              "stroke": false,
              "fallback": null,
              "box": {
                "fill": null,
                "icon": "color",
                "indicator": null,
                "keepsIcon": true,
                "stroke": null,
                "text": "bar"
              },
              "gradientPart": null,
              "autoContrast": {
                "minContrast": 3,
                "onRun": false
              },
              "rules": {
                "boxed": "unboxedStylesDrawNoBox",
                "hasBox": "noBoxToChain",
                "hoverFills": "noFillOnHover",
                "opaque": "segmentsShowThrough",
                "cellOpaque": "cellsShowThrough",
                "boxedInRun": "runDrawsOneBox",
                "groupCell": "runCellsKeepTheirBox",
                "iconPart": "noIconPart",
                "runTints": "runsTakeNoTint",
                "colored": "stylesShowTheirColor",
                "tints": "boxesDoNotTint",
                "line": "noLine",
                "stroke": "noStroke",
                "fallback": "noFallback",
                "box": "accentTextPaintsItsIcon",
                "gradientPart": "noGradientPart",
                "autoContrast": "autoTextReadsOnTheBar"
              }
            }
          }
        }
      ]
    }
  },
  {
    "id": "BAR-49",
    "why": "a plain look's traits and the rows that decide them",
    "call": "model",
    "fixture": "topSolid",
    "with": {
      "env": {
        "barStyle": {
          "widgetStyle": "plain"
        }
      }
    },
    "expect": {
      "bars": [
        {
          "look": {
            "traits": {
              "boxed": false,
              "hasBox": false,
              "hoverFills": false,
              "opaque": false,
              "cellOpaque": false,
              "boxedInRun": false,
              "groupCell": false,
              "iconPart": false,
              "runTints": false,
              "colored": false,
              "tints": false,
              "line": false,
              "stroke": false,
              "fallback": null,
              "box": {
                "fill": null,
                "icon": "bar",
                "indicator": null,
                "keepsIcon": false,
                "stroke": null,
                "text": "bar"
              },
              "gradientPart": null,
              "autoContrast": {
                "minContrast": 3,
                "onRun": false
              },
              "rules": {
                "boxed": "unboxedStylesDrawNoBox",
                "hasBox": "noBoxToChain",
                "hoverFills": "noFillOnHover",
                "opaque": "segmentsShowThrough",
                "cellOpaque": "cellsShowThrough",
                "boxedInRun": "runDrawsOneBox",
                "groupCell": "runCellsKeepTheirBox",
                "iconPart": "noIconPart",
                "runTints": "runsTakeNoTint",
                "colored": "plainShowsNoColor",
                "tints": "boxesDoNotTint",
                "line": "noLine",
                "stroke": "noStroke",
                "fallback": "noFallback",
                "box": "plainPaintsTheBarText",
                "gradientPart": "noGradientPart",
                "autoContrast": "autoTextReadsOnTheBar"
              }
            }
          }
        }
      ]
    }
  },
  {
    "id": "BAR-32",
    "why": "a pill's stretch is measured from that pill's rest start, on whole pixels, wherever the pill is drawn",
    "call": "drawn",
    "fixture": "twoTopChainAtRest",
    "with": {
      "state": {
        "requests": [
          {
            "stretch": {
              "barId": "inner",
              "pillId": "center:0",
              "start": -5.6,
              "end": 30.4
            },
            "openings": [],
            "endReaches": []
          }
        ]
      }
    },
    "expect": {
      "stretches": [
        {
          "index": 1,
          "start": 1188,
          "end": 1368,
          "rule": "stretchFromRestStart"
        }
      ],
      "stretchedRects": [
        {
          "start": 0,
          "end": 348
        },
        {
          "start": 1188,
          "end": 1368
        },
        {
          "start": 2400,
          "end": 2562
        }
      ]
    }
  },
  {
    "id": "BAR-34",
    "why": "every publisher's stretch is applied: two surfaces stretching two pills of one bar both show",
    "call": "drawn",
    "fixture": "twoTopChainAtRest",
    "with": {
      "state": {
        "requests": [
          {
            "stretch": {
              "barId": "inner",
              "pillId": "left:0",
              "start": 0,
              "end": 368
            },
            "openings": [],
            "endReaches": []
          },
          {
            "stretch": {
              "barId": "inner",
              "pillId": "right:0",
              "start": -10,
              "end": 162
            },
            "openings": [],
            "endReaches": []
          }
        ]
      }
    },
    "expect": {
      "stretches": [
        {
          "index": 0,
          "start": 0,
          "end": 368
        },
        {
          "index": 2,
          "start": 2390,
          "end": 2562
        }
      ],
      "rules": {
        "stretches": "publishersAllApply"
      }
    }
  },
  {
    "id": "BAR-40",
    "why": "a pill bar inside another pill bar closes its pills on their outer side, as an island bar's are",
    "call": "model",
    "fixture": "twoTopPills",
    "expect": {
      "bars": [
        {
          "id": "outer",
          "pillsClosed": false
        },
        {
          "id": "inner",
          "pillsClosed": true,
          "rules": {
            "pillsClosed": "innerPillsCloseOutside"
          }
        }
      ]
    }
  }
];
