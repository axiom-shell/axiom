.pragma library
// PlacementEngine's contract rows (tests/EngineRows.qml): what `model` and each
// extra answers, one row per decision.

var rows = [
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
  }
];
