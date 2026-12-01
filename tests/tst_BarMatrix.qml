import QtQuick
import QtTest
import qs.components.methods.bar
import "bar/Fixtures.js" as Fixtures
import "bar/BarMatrix.js" as Matrix

// Characterization of today's bar layout, one group per function the bar
// calls: the placement and ends of every bar of the bar sets (withEnds), the
// sections, overflow, widget allocation, groups, pills, islands, end reaches,
// runs and tabs. Recorded (bar/BarMatrix.js) so the code under it can change
// with the data held identical: only the adapters below change, to reach the
// same results through a new API. The data is recorded by
// scripts/dev/fixtures.py golden BarMatrix and never edited by hand. Each
// group records one function's output: over literal inputs (a value the host
// computes, a margin, a gap, a reach, the bar's length, is that bar's host
// value, found by reading the host's binding over the bar, and says which),
// over a field of the bar set, or over a bar built through the real enrich
// and withEnds (Fixtures). The chain cases are the host's calls on one bar
// with Fixtures.chainWidgets() laid out at rest.
TestCase {
  id: root

  name: "BarMatrix"

  GoldenMatrix {
    id: golden

    testCase: root
  }

  // Every bar set of the fixture file
  readonly property var barSets: ["topSolid", "topSolidHidden", "topSlidingCenter", "twoTop", "leftPillsTopTransparent", "autoHidePinned", "twoScreens", "topIsland", "topIslandPills", "topTransparentBorder"]

  // The gap between sections: BarContainer._sectionGaps, the widget gap (4)
  // at each boundary (a joined boundary keeps the group spacing, also 4)
  readonly property var sectionGaps: ({
      "lc": 4,
      "cr": 4,
      "lr": 4
    })
  // BarContainer.centerGroup.layoutHang of a center with no dividers
  readonly property var noHang: ({
      "lead": 0,
      "trail": 0
    })

  // The section inputs shared by layoutSections and sectionRooms, as the
  // host gets them from WidgetGroup: preferredLength, minimumLength,
  // fillCount, and the center's centerParts (BarSizes.centerParts)
  readonly property var sectionInputs: [
    {
      "name": "fits",
      "pref": [342, 164, 156],
      "min": [222, 164, 156],
      "fills": [0, 0, 0],
      "centerParts": {
        "lead": 0,
        "core": 164,
        "trail": 0,
        "leadFills": 0,
        "trailFills": 0
      }
    },
    {
      "name": "overflowing",
      "pref": [1500, 800, 1500],
      "min": [900, 500, 900],
      "fills": [0, 0, 0],
      "centerParts": {
        "lead": 0,
        "core": 800,
        "trail": 0,
        "leadFills": 0,
        "trailFills": 0
      }
    },
    {
      "name": "overflowingPastMinimum",
      "pref": [2000, 800, 2000],
      "min": [1600, 700, 1600],
      "fills": [0, 0, 0],
      "centerParts": {
        "lead": 0,
        "core": 800,
        "trail": 0,
        "leadFills": 0,
        "trailFills": 0
      }
    },
    {
      "name": "longStart",
      "pref": [1900, 164, 156],
      "min": [1200, 164, 156],
      "fills": [0, 0, 0],
      "centerParts": {
        "lead": 0,
        "core": 164,
        "trail": 0,
        "leadFills": 0,
        "trailFills": 0
      }
    },
    {
      "name": "spacerInStart",
      "pref": [342, 164, 156],
      "min": [222, 164, 156],
      "fills": [1, 0, 0],
      "centerParts": {
        "lead": 0,
        "core": 164,
        "trail": 0,
        "leadFills": 0,
        "trailFills": 0
      }
    },
    {
      "name": "centerWithParts",
      "pref": [342, 284, 156],
      "min": [222, 284, 156],
      "fills": [0, 1, 0],
      "centerParts": {
        "lead": 0,
        "core": 120,
        "trail": 164,
        "leadFills": 0,
        "trailFills": 1
      }
    },
    {
      "name": "emptyCenter",
      "pref": [342, 0, 156],
      "min": [222, 0, 156],
      "fills": [0, 0, 0],
      "centerParts": {
        "lead": 0,
        "core": 0,
        "trail": 0,
        "leadFills": 0,
        "trailFills": 0
      }
    }
  ]

  // Fixtures.chainWidgets() laid out at rest, as the host computes it on
  // every chain bar (the insets from the default look: BarSizes.insets over
  // each widget's contentAcross; the rest from BarContainer and WidgetGroup):
  // per section (left, center, right), WidgetGroup.measures, _shown,
  // preferredLength, minimumLength, fillCount, the slot's length
  // (BarContainer.slots, the widgets all fit), _drawn, and the center's
  // centerParts
  readonly property var chain: ({
      "measures": [[
          {
            "pref": 122,
            "min": 122,
            "priority": 5,
            "divides": false,
            "fill": false
          },
          {
            "pref": 216,
            "min": 96,
            "priority": 3,
            "divides": false,
            "fill": false
          }
        ], [
          {
            "pref": 164,
            "min": 164,
            "priority": 5,
            "divides": false,
            "fill": false
          }
        ], [
          {
            "pref": 60,
            "min": 60,
            "priority": 4,
            "divides": false,
            "fill": false
          },
          {
            "pref": 92,
            "min": 92,
            "priority": 4,
            "divides": false,
            "fill": false
          }
        ]],
      "shown": [[true, true], [true], [true, true]],
      "preferredLength": [342, 164, 156],
      "minimumLength": [222, 164, 156],
      "fillCount": [0, 0, 0],
      "length": [342, 164, 156],
      "drawn": [[true, true], [true], [false, true]],
      "centerParts": {
        "lead": 0,
        "core": 164,
        "trail": 0,
        "leadFills": 0,
        "trailFills": 0
      }
    })

  // The four chain bars: BarContainer.endMargins of each, and
  // BarContainer.groupSpans (the drawn groups along the bar, from the slots
  // and the allocation at rest). Each bar's length is Fixtures.chainLengths().
  readonly property var chainBars: [
    {
      "key": "topSolid/top",
      "set": "topSolid",
      "id": "top",
      "margin": [8, 8],
      "spans": [
        {
          "start": 8,
          "end": 350,
          "section": 0
        },
        {
          "start": 1198,
          "end": 1362,
          "section": 1
        },
        {
          "start": 2396,
          "end": 2552,
          "section": 2
        }
      ]
    },
    {
      "key": "twoTop/inner",
      "set": "twoTop",
      "id": "inner",
      "margin": [1, 1],
      "spans": [
        {
          "start": 1,
          "end": 343,
          "section": 0
        },
        {
          "start": 1199,
          "end": 1363,
          "section": 1
        },
        {
          "start": 2405,
          "end": 2561,
          "section": 2
        }
      ]
    },
    {
      "key": "topIsland/top",
      "set": "topIsland",
      "id": "top",
      "margin": [16, 16],
      "spans": [
        {
          "start": 16,
          "end": 358,
          "section": 0
        },
        {
          "start": 1199,
          "end": 1363,
          "section": 1
        },
        {
          "start": 2390,
          "end": 2546,
          "section": 2
        }
      ]
    },
    {
      "key": "topTransparentBorder/top",
      "set": "topTransparentBorder",
      "id": "top",
      "margin": [11, 11],
      "spans": [
        {
          "start": 11,
          "end": 353,
          "section": 0
        },
        {
          "start": 1199,
          "end": 1363,
          "section": 1
        },
        {
          "start": 2395,
          "end": 2551,
          "section": 2
        }
      ]
    }
  ]

  // The one BarEnds.withEnds call: the placed bars of a bar set, as the host
  // gets them
  function withEndsOf(setName) {
    const input = Fixtures.withEndsInput(Fixtures[setName]());
    return BarEnds.withEnds(input.bars, input.opts);
  }

  // One placed bar of a bar set
  function barOf(setName, id) {
    return root.withEndsOf(setName).find(bar => bar.id === id);
  }

  function withEndsCases() {
    const out = {};
    root.barSets.forEach(name => root.withEndsOf(name).forEach(bar => out[`${name}/${bar.id}`] = Fixtures.withEndsValue(bar)));
    return out;
  }

  function layoutSectionsCases() {
    const out = {};
    // length: BarContainer.length of both bars (the screen's width, no end
    // reach); margin: BarContainer.endMargins (the screen margin, 8, each
    // end); lockCenter: the bar's
    for (const set of ["topSolid", "topSlidingCenter"])
      for (const c of root.sectionInputs)
        out[`${set}/top/${c.name}`] = JSON.stringify(BarSections.layoutSections(c.pref, c.min, 2560, [8, 8], root.sectionGaps, root.barOf(set, "top").lockCenter, root.noHang, c.fills, c.centerParts));
    // chain: Fixtures.chainWidgets() on each chain bar; the lengths, the margins and the sections' values as the host has them at rest
    for (const c of root.chainBars)
      out[`${c.key}/chain`] = JSON.stringify(BarSections.layoutSections(root.chain.preferredLength, root.chain.minimumLength, Fixtures.chainLengths()[c.key], c.margin, root.sectionGaps, root.barOf(c.set, c.id).lockCenter, root.noHang, root.chain.fillCount, root.chain.centerParts));
    return out;
  }

  function sectionRoomsCases() {
    const out = {};
    // as layoutSections: the same lengths, margins and sections
    for (const set of ["topSolid", "topSlidingCenter"])
      for (const c of root.sectionInputs)
        out[`${set}/top/${c.name}`] = JSON.stringify(BarSections.sectionRooms(c.pref, 2560, [8, 8], root.sectionGaps, root.barOf(set, "top").lockCenter, root.noHang, c.centerParts));
    for (const c of root.chainBars)
      out[`${c.key}/chain`] = JSON.stringify(BarSections.sectionRooms(root.chain.preferredLength, Fixtures.chainLengths()[c.key], c.margin, root.sectionGaps, root.barOf(c.set, c.id).lockCenter, root.noHang, root.chain.centerParts));
    return out;
  }

  function overflowHiddenCases() {
    const out = {};
    // WidgetGroup.measures of each section: { pref, min, priority, divides,
    // fill } per widget (the insets already in); the length and margin as
    // layoutSections', spacing: the bar's groupSpacing
    const measure = (pref, min, priority) => ({
          "pref": pref,
          "min": min,
          "priority": priority,
          "divides": false,
          "fill": false
        });
    const cases = {
      "fits": [[measure(122, 122, 5), measure(216, 96, 3)], [measure(164, 164, 5)], [measure(60, 60, 4), measure(92, 92, 4)]],
      "oneDrop": [[measure(900, 900, 5), measure(800, 800, 3)], [measure(300, 300, 5)], [measure(900, 900, 5)]],
      "tie": [[measure(900, 900, 4), measure(800, 800, 4)], [measure(300, 300, 5)], [measure(900, 900, 5)]],
      "dropOnOneHalf": [[measure(700, 700, 5), measure(700, 700, 2)], [measure(300, 300, 5)], [measure(100, 100, 5)]]
    };
    for (const set of ["topSolid", "topSlidingCenter"])
      for (const name in cases)
        out[`${set}/top/${name}`] = JSON.stringify(BarSections.overflowHidden(cases[name], 2560, [8, 8], root.sectionGaps, root.barOf(set, "top").groupSpacing, root.barOf(set, "top").lockCenter));
    // chain: the measures of Fixtures.chainWidgets() on each chain bar
    for (const c of root.chainBars)
      out[`${c.key}/chain`] = JSON.stringify(BarSections.overflowHidden(root.chain.measures, Fixtures.chainLengths()[c.key], c.margin, root.sectionGaps, root.barOf(c.set, c.id).groupSpacing, root.barOf(c.set, c.id).lockCenter));
    return out;
  }

  function allocateCases() {
    const out = {};
    // One section's WidgetGroup.measures, _shown and maxLength (the slot's
    // length), with the fill weights a center's spacers get (unset
    // otherwise); spacing: the bar's groupSpacing
    const measure = (pref, min, priority, fill) => ({
          "pref": pref,
          "min": min,
          "priority": priority,
          "divides": false,
          "fill": fill
        });
    const cases = {
      "room": {
        "measures": [measure(100, 100, 5, false), measure(150, 60, 3, false)],
        "shown": [true, true],
        "maxLength": 400,
        "weights": undefined
      },
      "squeezedElastic": {
        "measures": [measure(100, 100, 5, false), measure(150, 60, 3, false)],
        "shown": [true, true],
        "maxLength": 200,
        "weights": undefined
      },
      "dropsLowestPriority": {
        "measures": [measure(100, 100, 5, false), measure(150, 150, 3, false)],
        "shown": [true, true],
        "maxLength": 160,
        "weights": undefined
      },
      "spacerShare": {
        "measures": [measure(100, 100, 5, false), measure(0, 0, 0, true), measure(100, 100, 5, false)],
        "shown": [true, true, true],
        "maxLength": 400,
        "weights": undefined
      },
      "weights": {
        "measures": [measure(80, 80, 5, false), measure(0, 0, 0, true), measure(80, 80, 5, false), measure(0, 0, 0, true), measure(80, 80, 5, false)],
        "shown": [true, true, true, true, true],
        "maxLength": 500,
        "weights": [0, 3, 0, 1, 0]
      }
    };
    const spacing = root.barOf("topSolid", "top").groupSpacing;
    for (const name in cases)
      out[`topSolid/top/${name}`] = JSON.stringify(BarSizes.allocate(cases[name].measures, cases[name].shown, cases[name].maxLength, spacing, cases[name].weights));
    // chain: each non-empty section of Fixtures.chainWidgets() on each chain bar, its fill weights unset
    for (const c of root.chainBars)
      ["left", "center", "right"].forEach((section, s) => out[`${c.key}/chain-${section}`] = JSON.stringify(BarSizes.allocate(root.chain.measures[s], root.chain.shown[s], root.chain.length[s], root.barOf(c.set, c.id).groupSpacing, undefined)));
    return out;
  }

  function mergeGroupsCases() {
    const out = {};
    // Spans along the bar, { start, end, section } as BarContainer.groupSpans;
    // the join gap: the bar's
    const spans = pairs => pairs.map(p => ({
            "start": p[0],
            "end": p[1],
            "section": p[2]
          }));
    const cases = {
      "apart": spans([[20, 300, 0], [700, 900, 1]]),
      "withinMergeGap": spans([[20, 300, 0], [303, 400, 1]]),
      "atMergeGap": spans([[20, 300, 0], [304, 400, 1]]),
      "unsorted": spans([[700, 900, 2], [20, 300, 0], [303, 400, 1]])
    };
    for (const [set, id] of [["twoTop", "inner"], ["topIsland", "top"]])
      for (const name in cases)
        out[`${set}/${id}/${name}`] = JSON.stringify(BarPills.mergeGroups(cases[name], root.barOf(set, id).mergeGap));
    // chain: BarContainer.groupSpans on each chain bar
    for (const c of root.chainBars)
      out[`${c.key}/chain`] = JSON.stringify(BarPills.mergeGroups(c.spans, root.barOf(c.set, c.id).mergeGap));
    return out;
  }

  function pillRectsCases() {
    const out = {};
    // Per bar: length: BarContainer.length; reach: BarContainer._pillJoinReach
    // (the larger of the overlap and an unheld end's margin less the pill
    // gap, plus a half pixel); apart: 2 * Appearance.connectorGap (the
    // fixture's surface radius, 12, doubled, twice); gap and joinable: the
    // bar's pillGap and ends' joinable
    const bars = [
      {
        "set": "twoTop",
        "id": "inner",
        "length": 2562,
        "reach": 1.5,
        "nearEnd": 2560
      },
      {
        "set": "leftPillsTopTransparent",
        "id": "left",
        "length": 1440,
        "reach": 3.5,
        "nearEnd": 1438
      }
    ];
    for (const b of bars) {
      const bar = root.barOf(b.set, b.id);
      const cases = {
        "groupsApart": [
          {
            "start": 100,
            "end": 400
          },
          {
            "start": 900,
            "end": 1200
          }
        ],
        "closerThanApart": [
          {
            "start": 100,
            "end": 400
          },
          {
            "start": 430,
            "end": 700
          }
        ],
        "endsWithinReach": [
          {
            "start": 2,
            "end": 300
          },
          {
            "start": 900,
            "end": b.nearEnd
          }
        ]
      };
      for (const name in cases)
        out[`${b.set}/${b.id}/${name}`] = JSON.stringify(BarPills.pillRects(cases[name], bar.pillGap, 48, b.reach, b.length, [bar.ends.start.joinable, bar.ends.end.joinable]));
    }
    // chain: BarContainer.mergedGroups of twoTop/inner at rest (its pill bar's one call)
    const inner = root.barOf("twoTop", "inner");
    out["twoTop/inner/chain"] = JSON.stringify(BarPills.pillRects([
      {
        "start": 1,
        "end": 343,
        "members": [0]
      },
      {
        "start": 1199,
        "end": 1363,
        "members": [1]
      },
      {
        "start": 2405,
        "end": 2561,
        "members": [2]
      }
    ], inner.pillGap, 48, 1.5, Fixtures.chainLengths()["twoTop/inner"], [inner.ends.start.joinable, inner.ends.end.joinable]));
    return out;
  }

  function islandRectsCases() {
    const out = {};
    // Per bar: limitStart and limitEnd: BarContainer.islandStart and
    // islandEnd (where windows start, past the frame and the gaps); gap and
    // whole: the bar's islandGap and not islandPills
    const bars = [
      {
        "set": "topIsland",
        "id": "top",
        "from": 11,
        "end": 2551
      },
      {
        "set": "topIslandPills",
        "id": "top",
        "from": 8,
        "end": 2552
      }
    ];
    const cases = {
      "groups": [
        {
          "start": 20,
          "end": 300
        },
        {
          "start": 1200,
          "end": 1400
        }
      ],
      "overlap": [
        {
          "start": 20,
          "end": 300
        },
        {
          "start": 303,
          "end": 500
        }
      ],
      "pastLimits": [
        {
          "start": 2,
          "end": 100
        },
        {
          "start": 2540,
          "end": 2558
        }
      ]
    };
    for (const b of bars) {
      const bar = root.barOf(b.set, b.id);
      for (const name in cases)
        out[`${b.set}/${b.id}/${name}`] = JSON.stringify(BarPills.islandRects(cases[name], bar.islandGap, b.from, b.end, !bar.islandPills));
    }
    // chain: BarContainer.mergedGroups of topIsland/top at rest
    const island = root.barOf("topIsland", "top");
    out["topIsland/top/chain"] = JSON.stringify(BarPills.islandRects([
      {
        "start": 16,
        "end": 358,
        "members": [0]
      },
      {
        "start": 1199,
        "end": 1363,
        "members": [1]
      },
      {
        "start": 2390,
        "end": 2546,
        "members": [2]
      }
    ], island.islandGap, 11, 2551, !island.islandPills));
    return out;
  }

  function endReachesCases() {
    const out = {};
    // Per bar: length: BarContainer.length; merge: the bar's mergeGap; stub:
    // Appearance.connectorGap (the fixture's surface radius, 12, doubled);
    // the rects, a pill bar's groupPills; the requests, what a surface
    // joining from the perpendicular edge asks ({ atStart, to, straight,
    // square })
    const bars = [
      {
        "set": "twoTop",
        "id": "inner",
        "length": 2562,
        "far": 2400
      },
      {
        "set": "leftPillsTopTransparent",
        "id": "left",
        "length": 1440,
        "far": 1300
      }
    ];
    for (const b of bars) {
      const apart = [
        {
          "start": 200,
          "length": 300,
          "startJoined": false,
          "endJoined": false
        },
        {
          "start": 900,
          "length": 200,
          "startJoined": false,
          "endJoined": false
        }
      ];
      const joined = [
        {
          "start": 0,
          "length": 348,
          "startJoined": true,
          "endJoined": false
        },
        {
          "start": 900,
          "length": 200,
          "startJoined": false,
          "endJoined": true
        }
      ];
      const cases = {
        "noRequest": [apart, []],
        "joinedStart": [joined, [
            {
              "atStart": true,
              "to": 120,
              "straight": false
            }
          ]],
        "joinedEndStretched": [joined, [
            {
              "atStart": false,
              "to": b.far,
              "straight": false
            }
          ]],
        "stubBothEnds": [apart, [
            {
              "atStart": true,
              "to": 60,
              "straight": false
            },
            {
              "atStart": false,
              "to": b.far,
              "straight": false
            }
          ]],
        "straightSquare": [apart, [
            {
              "atStart": true,
              "to": 700,
              "straight": true,
              "square": true
            }
          ]],
        "reachingNowhere": [apart, [
            {
              "atStart": true,
              "to": 0,
              "straight": false
            }
          ]]
      };
      for (const name in cases)
        out[`${b.set}/${b.id}/${name}`] = JSON.stringify(BarPills.endReaches(cases[name][0], cases[name][1], b.length, root.barOf(b.set, b.id).mergeGap, 24));
    }
    return out;
  }

  function runsCases() {
    const out = {};
    // WidgetGroup._drawn: a flag per widget, true with a background, false
    // shown without one, null showing nothing
    const cases = {
      "allBackgrounds": [true, true, true],
      "splitByFalse": [true, false, true],
      "passedOverNull": [true, null, true],
      "leadingNull": [null, true, true],
      "noWidgets": []
    };
    for (const name in cases)
      out[`topSolid/top/${name}`] = JSON.stringify(BarSizes.runs(cases[name]));
    // chain: each non-empty section's _drawn of Fixtures.chainWidgets() on each chain bar
    for (const c of root.chainBars)
      ["left", "center", "right"].forEach((section, s) => out[`${c.key}/chain-${section}`] = JSON.stringify(BarSizes.runs(root.chain.drawn[s])));
    return out;
  }

  function tabBoundsCases() {
    const out = {};
    // Per bar: length: BarContainer.length; islands: BarContainer.pillShapes
    // of an island bar (its islands along it, [] elsewhere); opts: the bar
    // set's border, the border width and the surfaces' radius
    const island = (start, length) => ({
          "start": start,
          "length": length,
          "startJoined": false,
          "endJoined": false,
          "startSquare": false,
          "endSquare": false
        });
    const bars = [
      {
        "set": "topIsland",
        "id": "top",
        "length": 2562,
        "cases": {
          "islands": [island(11, 600), island(900, 1200)],
          "oneIsland": [island(11, 2540)]
        }
      },
      {
        "set": "topTransparentBorder",
        "id": "top",
        "length": 2562,
        "cases": {
          "borderCorners": []
        }
      },
      {
        "set": "topSolid",
        "id": "top",
        "length": 2560,
        "cases": {
          "noTabs": []
        }
      }
    ];
    for (const b of bars) {
      const env = Fixtures.env(Fixtures[b.set]().env);
      for (const name in b.cases)
        out[`${b.set}/${b.id}/${name}`] = JSON.stringify(BarEnds.tabBounds(root.barOf(b.set, b.id), b.length, b.cases[name], {
          "border": env.screenBorder,
          "borderWidth": env.borderWidth,
          "radius": env.radius
        }));
    }
    // chain: BarContainer.pillShapes at rest (the one island along an island bar: the islandRects rect)
    const env = Fixtures.env(Fixtures.topIsland().env);
    out["topIsland/top/chain"] = JSON.stringify(BarEnds.tabBounds(root.barOf("topIsland", "top"), Fixtures.chainLengths()["topIsland/top"], [island(11, 2540)], {
      "border": env.screenBorder,
      "borderWidth": env.borderWidth,
      "radius": env.radius
    }));
    const envTransparent = Fixtures.env(Fixtures.topTransparentBorder().env);
    out["topTransparentBorder/top/chain"] = JSON.stringify(BarEnds.tabBounds(root.barOf("topTransparentBorder", "top"), Fixtures.chainLengths()["topTransparentBorder/top"], [], {
      "border": envTransparent.screenBorder,
      "borderWidth": envTransparent.borderWidth,
      "radius": envTransparent.radius
    }));
    return out;
  }

  function tabLimitsCases() {
    const out = {};
    // bounds: BarContainer.tabBounds of topTransparentBorder/top in the left
    // section's coordinates (WidgetGroup.tabBounds: the section is drawn at
    // 11, so the bound's start 1 and end 2561 are -10 and 2550)
    const bounds = [
      {
        "start": -10,
        "end": 2550,
        "startCornerRadius": 11,
        "endCornerRadius": 11
      }
    ];
    const cases = {
      "inside": [20, 200],
      "touchingStart": [-10, 200],
      "pastStart": [-15, 200],
      "withinRadiusOfStart": [0, 200],
      "touchingEnd": [2000, 2550],
      "pastEnd": [2000, 2560],
      "outsideBounds": [3000, 3100]
    };
    for (const name in cases)
      out[`topTransparentBorder/top/${name}`] = JSON.stringify(BarTabs.tabLimits(cases[name][0], cases[name][1], bounds));
    return out;
  }

  function groups() {
    return {
      "withEnds": root.withEndsCases(),
      "layoutSections": root.layoutSectionsCases(),
      "sectionRooms": root.sectionRoomsCases(),
      "overflowHidden": root.overflowHiddenCases(),
      "allocate": root.allocateCases(),
      "mergeGroups": root.mergeGroupsCases(),
      "pillRects": root.pillRectsCases(),
      "islandRects": root.islandRectsCases(),
      "endReaches": root.endReachesCases(),
      "runs": root.runsCases(),
      "tabBounds": root.tabBoundsCases(),
      "tabLimits": root.tabLimitsCases()
    };
  }

  function test_groups_cover_every_set() {
    const all = root.groups();
    compare(Object.keys(all).join(","), "withEnds,layoutSections,sectionRooms,overflowHidden,allocate,mergeGroups,pillRects,islandRects,endReaches,runs,tabBounds,tabLimits");
    for (const group in all)
      verify(Object.keys(all[group]).length > 0, `${group} has cases`);
    compare(root.barSets.join(","), "topSolid,topSolidHidden,topSlidingCenter,twoTop,leftPillsTopTransparent,autoHidePinned,twoScreens,topIsland,topIslandPills,topTransparentBorder");
    for (const name of root.barSets)
      for (const bar of Fixtures[name]().bars)
        verify(`${name}/${bar.id}` in all.withEnds, `withEnds has ${name}/${bar.id}`);
    const lengths = Fixtures.chainLengths();
    compare(Object.keys(lengths).join(","), root.chainBars.map(c => c.key).join(","));
    const widgets = Fixtures.chainWidgets();
    for (const section in widgets)
      for (const widget of widgets[section]) {
        verify(widget.hasContent === true, `${section} widget has content`);
        verify(widget.segments === false, `${section} widget has no segments`);
        verify(typeof widget.contentAcross === "number", `${section} widget declares contentAcross`);
      }
    const sections = ["left", "center", "right"];
    for (const c of root.chainBars) {
      for (const group of ["layoutSections", "sectionRooms", "overflowHidden", "mergeGroups"])
        verify(`${c.key}/chain` in all[group], `${group} has ${c.key}/chain`);
      for (const group of ["allocate", "runs"])
        for (const section of sections)
          verify(`${c.key}/chain-${section}` in all[group], `${group} has ${c.key}/chain-${section}`);
    }
    const chained = group => Object.keys(all[group]).filter(key => key.endsWith("/chain")).join(",");
    compare(chained("pillRects"), "twoTop/inner/chain");
    compare(chained("islandRects"), "topIsland/top/chain");
    compare(chained("tabBounds"), "topIsland/top/chain,topTransparentBorder/top/chain");
  }

  function test_matrix() {
    golden.check(root.groups(), Matrix.expected);
  }
}
