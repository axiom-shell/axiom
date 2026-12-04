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
// with Fixtures.chainWidgets() laid out at rest; the chainEdge cases are the
// same on three bars with Fixtures.chainEdgeWidgets() (spacers, a divider,
// an empty widget and a segmented one).
TestCase {
  id: root

  name: "BarMatrix"

  GoldenMatrix {
    id: golden

    testCase: root
  }

  // Every bar set of the fixture file
  readonly property var barSets: ["topSolid", "topSolidHidden", "topSlidingCenter", "twoTop", "leftPillsTopTransparent", "autoHidePinned", "twoScreens", "topIsland", "topIslandPills", "topTransparentBorder"]

  // The gap between sections, inside `solve`: the widget gap (4)
  // at each boundary (a joined boundary keeps the group spacing, also 4)
  readonly property var sectionGaps: ({
      "lc": 4,
      "cr": 4,
      "lr": 4
    })
  // The hang of a center with no dividers (inside `solve`)
  readonly property var noHang: ({
      "lead": 0,
      "trail": 0
    })

  // The section inputs shared by layoutSections and sectionRooms, as `solve`
  // derives them from the measures: preferredLength, minimumLength,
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

  // Fixtures.chainWidgets() laid out at rest, as `solve` computes it on
  // every chain bar (the insets from the default look: BarSizes.insets over
  // each widget's contentDepth): per section (left, center, right), the
  // measures, which are shown, preferredLength, minimumLength, fillCount,
  // the slot's length (the widgets all fit), the drawn flags, and the
  // center's centerParts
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

  // The four chain bars: the end margins of each, and
  // BarPills.groupSpans (the drawn groups along the bar, from the slots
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

  // Fixtures.chainEdgeWidgets() laid out at rest, as `solve` computes it on
  // each chainEdge bar (the insets from the default look: BarSizes.insets
  // over each widget's contentDepth): per section (left, center, right),
  // the measures, which are shown, preferredLength, minimumLength,
  // fillCount, the drawn flags, the run places and the insets' inputs; the
  // center's hang and centerParts; and per bar (by key) its end margins,
  // each section's slot (length, and the center's leadShare and trailShare
  // with a locked center) and its allocation's sizes at rest, with the
  // fill weights a locked center's spacers get
  readonly property var chainEdge: ({
      "measures": [[
          {
            "pref": 122,
            "min": 122,
            "priority": 5,
            "divides": false,
            "fill": false
          },
          {
            "pref": 0,
            "min": 0,
            "priority": 0,
            "divides": false,
            "fill": true
          },
          {
            "pref": 92,
            "min": 92,
            "priority": 4,
            "divides": false,
            "fill": false
          }
        ], [
          {
            "pref": 0,
            "min": 0,
            "priority": 0,
            "divides": false,
            "fill": true
          },
          {
            "pref": 164,
            "min": 164,
            "priority": 5,
            "divides": false,
            "fill": false
          },
          {
            "pref": 0,
            "min": 0,
            "priority": 0,
            "divides": false,
            "fill": true
          }
        ], [
          {
            "pref": 8,
            "min": 8,
            "priority": 5,
            "divides": true,
            "fill": false
          },
          {
            "pref": 0,
            "min": 0,
            "priority": 5,
            "divides": false,
            "fill": false
          },
          {
            "pref": 100,
            "min": 100,
            "priority": 5,
            "divides": false,
            "fill": false
          },
          {
            "pref": 60,
            "min": 60,
            "priority": 4,
            "divides": false,
            "fill": false
          }
        ]],
      "shown": [[true, true, true], [true, true, true], [true, false, true, true]],
      "preferredLength": [218, 164, 176],
      "minimumLength": [218, 164, 176],
      "fillCount": [1, 2, 0],
      "drawn": [[true, false, true], [false, true, false], [false, null, true, false]],
      "places": [[
          {
            "run": 0,
            "index": 0,
            "count": 2
          },
          null,
          {
            "run": 0,
            "index": 1,
            "count": 2
          }
        ], [null,
          {
            "run": 0,
            "index": 0,
            "count": 1
          },
          null], [null, null,
          {
            "run": 0,
            "index": 0,
            "count": 1
          },
          null]],
      "sections": [
        {
          "first": 0,
          "last": 2,
          "startJoined": false,
          "endJoined": false
        },
        {
          "first": 1,
          "last": 1,
          "startJoined": false,
          "endJoined": false
        },
        {
          "first": 0,
          "last": 3,
          "startJoined": false,
          "endJoined": false
        }
      ],
      "layoutHang": {
        "lead": 0,
        "trail": 0
      },
      "centerParts": {
        "lead": 0,
        "core": 164,
        "trail": 0,
        "leadFills": 1,
        "trailFills": 1
      },
      "bars": {
        "topSolid/top": {
          "margin": [8, 8],
          "length": [702, 1658, 176],
          "leadShare": 484,
          "trailShare": 1010,
          "sizes": [[122, 484, 92], [484, 164, 1010], [8, 0, 100, 60]],
          "weights": [484, 0, 1010]
        },
        "topSlidingCenter/top": {
          "margin": [8, 8],
          "length": [877.3333333333334, 1482.6666666666667, 176],
          "sizes": [[122, 659, 92], [659, 164, 659], [8, 0, 100, 60]],
          "weights": undefined
        },
        "twoTop/inner": {
          "margin": [1, 1],
          "length": [706, 1670, 176],
          "leadShare": 488,
          "trailShare": 1018,
          "sizes": [[122, 488, 92], [488, 164, 1018], [8, 0, 100, 60]],
          "weights": [488, 0, 1018]
        }
      }
    })

  // The three chainEdge bars: BarPills.groupSpans of each (the drawn
  // groups along the bar at rest: a spacer given room splits the left
  // section's, and the right section's divider facing the center hangs in
  // the gap, outside its group). Each bar's length is
  // Fixtures.chainLengths().
  readonly property var chainEdgeBars: [
    {
      "key": "topSolid/top",
      "set": "topSolid",
      "id": "top",
      "spans": [
        {
          "start": 8,
          "end": 130,
          "section": 0
        },
        {
          "start": 618,
          "end": 710,
          "section": 0
        },
        {
          "start": 1198,
          "end": 1362,
          "section": 1
        },
        {
          "start": 2388,
          "end": 2552,
          "section": 2
        }
      ]
    },
    {
      "key": "topSlidingCenter/top",
      "set": "topSlidingCenter",
      "id": "top",
      "spans": [
        {
          "start": 8,
          "end": 130,
          "section": 0
        },
        {
          "start": 793,
          "end": 885,
          "section": 0
        },
        {
          "start": 1549,
          "end": 1713,
          "section": 1
        },
        {
          "start": 2388,
          "end": 2552,
          "section": 2
        }
      ]
    },
    {
      "key": "twoTop/inner",
      "set": "twoTop",
      "id": "inner",
      "spans": [
        {
          "start": 1,
          "end": 123,
          "section": 0
        },
        {
          "start": 615,
          "end": 707,
          "section": 0
        },
        {
          "start": 1199,
          "end": 1363,
          "section": 1
        },
        {
          "start": 2397,
          "end": 2561,
          "section": 2
        }
      ]
    }
  ]

  // The island bars: BarContainer.islandStart and islandEnd, where windows
  // start past the frame and the gaps
  readonly property var islandBars: [
    {
      "set": "topIsland",
      "id": "top",
      "islandStart": 11,
      "islandEnd": 2551
    },
    {
      "set": "topIslandPills",
      "id": "top",
      "islandStart": 8,
      "islandEnd": 2552
    }
  ]

  // One placed bar of a bar set
  function barOf(setName, id) {
    return Fixtures.withEndsOf(Fixtures[setName]()).find(bar => bar.id === id);
  }

  function withEndsCases() {
    const out = {};
    root.barSets.forEach(name => Fixtures.withEndsOf(Fixtures[name]()).forEach(bar => out[`${name}/${bar.id}`] = Fixtures.withEndsValue(bar)));
    return out;
  }

  function layoutSectionsCases() {
    const out = {};
    // length: BarContainer.length of both bars (the screen's width, no end
    // reach); margin: the end margins (the screen margin, 8, each
    // end); lockCenter: the bar's
    for (const set of ["topSolid", "topSlidingCenter"])
      for (const c of root.sectionInputs)
        out[`${set}/top/${c.name}`] = JSON.stringify(BarSections.layoutSections({
          "pref": c.pref,
          "min": c.min,
          "length": 2560,
          "margin": [8, 8],
          "gap": root.sectionGaps,
          "lockCenter": root.barOf(set, "top").lockCenter,
          "centerHang": root.noHang,
          "fills": c.fills,
          "centerParts": c.centerParts
        }));
    // chain: Fixtures.chainWidgets() on each chain bar; the lengths, the margins and the sections' values as the host has them at rest
    for (const c of root.chainBars)
      out[`${c.key}/chain`] = JSON.stringify(BarSections.layoutSections({
        "pref": root.chain.preferredLength,
        "min": root.chain.minimumLength,
        "length": Fixtures.chainLengths()[c.key],
        "margin": c.margin,
        "gap": root.sectionGaps,
        "lockCenter": root.barOf(c.set, c.id).lockCenter,
        "centerHang": root.noHang,
        "fills": root.chain.fillCount,
        "centerParts": root.chain.centerParts
      }));
    // chainEdge: Fixtures.chainEdgeWidgets() on each chainEdge bar; the margins as chain's, centerHang: the center's hang
    for (const c of root.chainEdgeBars)
      out[`${c.key}/chainEdge`] = JSON.stringify(BarSections.layoutSections({
        "pref": root.chainEdge.preferredLength,
        "min": root.chainEdge.minimumLength,
        "length": Fixtures.chainLengths()[c.key],
        "margin": root.chainEdge.bars[c.key].margin,
        "gap": root.sectionGaps,
        "lockCenter": root.barOf(c.set, c.id).lockCenter,
        "centerHang": root.chainEdge.layoutHang,
        "fills": root.chainEdge.fillCount,
        "centerParts": root.chainEdge.centerParts
      }));
    return out;
  }

  function sectionRoomsCases() {
    const out = {};
    // as layoutSections: the same lengths, margins and sections
    for (const set of ["topSolid", "topSlidingCenter"])
      for (const c of root.sectionInputs)
        out[`${set}/top/${c.name}`] = JSON.stringify(BarSections.sectionRooms({
          "pref": c.pref,
          "length": 2560,
          "margin": [8, 8],
          "gap": root.sectionGaps,
          "lockCenter": root.barOf(set, "top").lockCenter,
          "centerHang": root.noHang,
          "centerParts": c.centerParts
        }));
    for (const c of root.chainBars)
      out[`${c.key}/chain`] = JSON.stringify(BarSections.sectionRooms({
        "pref": root.chain.preferredLength,
        "length": Fixtures.chainLengths()[c.key],
        "margin": c.margin,
        "gap": root.sectionGaps,
        "lockCenter": root.barOf(c.set, c.id).lockCenter,
        "centerHang": root.noHang,
        "centerParts": root.chain.centerParts
      }));
    // chainEdge: as layoutSections'
    for (const c of root.chainEdgeBars)
      out[`${c.key}/chainEdge`] = JSON.stringify(BarSections.sectionRooms({
        "pref": root.chainEdge.preferredLength,
        "length": Fixtures.chainLengths()[c.key],
        "margin": root.chainEdge.bars[c.key].margin,
        "gap": root.sectionGaps,
        "lockCenter": root.barOf(c.set, c.id).lockCenter,
        "centerHang": root.chainEdge.layoutHang,
        "centerParts": root.chainEdge.centerParts
      }));
    return out;
  }

  function overflowHiddenCases() {
    const out = {};
    // The measures of each section: { pref, min, priority, divides,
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
        out[`${set}/top/${name}`] = JSON.stringify(BarSections.overflowHidden({
          "measures": cases[name],
          "length": 2560,
          "margin": [8, 8],
          "gap": root.sectionGaps,
          "spacing": root.barOf(set, "top").groupSpacing,
          "lockCenter": root.barOf(set, "top").lockCenter
        }));
    // chain: the measures of Fixtures.chainWidgets() on each chain bar
    for (const c of root.chainBars)
      out[`${c.key}/chain`] = JSON.stringify(BarSections.overflowHidden({
        "measures": root.chain.measures,
        "length": Fixtures.chainLengths()[c.key],
        "margin": c.margin,
        "gap": root.sectionGaps,
        "spacing": root.barOf(c.set, c.id).groupSpacing,
        "lockCenter": root.barOf(c.set, c.id).lockCenter
      }));
    // chainEdge: the measures of Fixtures.chainEdgeWidgets() on each chainEdge bar
    for (const c of root.chainEdgeBars)
      out[`${c.key}/chainEdge`] = JSON.stringify(BarSections.overflowHidden({
        "measures": root.chainEdge.measures,
        "length": Fixtures.chainLengths()[c.key],
        "margin": root.chainEdge.bars[c.key].margin,
        "gap": root.sectionGaps,
        "spacing": root.barOf(c.set, c.id).groupSpacing,
        "lockCenter": root.barOf(c.set, c.id).lockCenter
      }));
    return out;
  }

  function allocateCases() {
    const out = {};
    // One section's measures, which are shown and its maximum length (the slot's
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
      out[`topSolid/top/${name}`] = JSON.stringify(BarSizes.allocate({
        "measures": cases[name].measures,
        "shown": cases[name].shown,
        "maxLength": cases[name].maxLength,
        "spacing": spacing,
        "weights": cases[name].weights
      }));
    // chain: each non-empty section of Fixtures.chainWidgets() on each chain bar, its fill weights unset
    for (const c of root.chainBars)
      ["left", "center", "right"].forEach((section, s) => out[`${c.key}/chain-${section}`] = JSON.stringify(BarSizes.allocate({
          "measures": root.chain.measures[s],
          "shown": root.chain.shown[s],
          "maxLength": root.chain.length[s],
          "spacing": root.barOf(c.set, c.id).groupSpacing,
          "weights": undefined
        })));
    // chainEdge: each section of Fixtures.chainEdgeWidgets() on each chainEdge bar, in its slot; the weights: a locked center's (centerFillWeights), unset otherwise and on the sides
    for (const c of root.chainEdgeBars)
      ["left", "center", "right"].forEach((section, s) => out[`${c.key}/chainEdge-${section}`] = JSON.stringify(BarSizes.allocate({
          "measures": root.chainEdge.measures[s],
          "shown": root.chainEdge.shown[s],
          "maxLength": root.chainEdge.bars[c.key].length[s],
          "spacing": root.barOf(c.set, c.id).groupSpacing,
          "weights": s === 1 ? root.chainEdge.bars[c.key].weights : undefined
        })));
    return out;
  }

  function mergeGroupsCases() {
    const out = {};
    // Spans along the bar, { start, end, section } as BarPills.groupSpans;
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
    // chain: BarPills.groupSpans on each chain bar
    for (const c of root.chainBars)
      out[`${c.key}/chain`] = JSON.stringify(BarPills.mergeGroups(c.spans, root.barOf(c.set, c.id).mergeGap));
    // chainEdge: BarPills.groupSpans on each chainEdge bar
    for (const c of root.chainEdgeBars)
      out[`${c.key}/chainEdge`] = JSON.stringify(BarPills.mergeGroups(c.spans, root.barOf(c.set, c.id).mergeGap));
    return out;
  }

  function pillRectsCases() {
    const out = {};
    // Per bar: length: BarContainer.length; reach: drawnInputs.joinReach
    // (the larger of the overlap and an unheld end's margin less the pill
    // gap, plus a half pixel); apart: 2 * Appearance.connectorGap
    // (Fixtures.env().connectorGap, the fixture's surface radius, 12,
    // doubled, twice); gap and joinable: the bar's pillGap and ends' joinable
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
        out[`${b.set}/${b.id}/${name}`] = JSON.stringify(BarPills.pillRects({
          "groups": cases[name],
          "gap": bar.pillGap,
          "apart": 2 * Fixtures.env().connectorGap,
          "reach": b.reach,
          "length": b.length,
          "joinable": [bar.ends.start.joinable, bar.ends.end.joinable]
        }));
    }
    // chain: BarPills.mergeGroups of twoTop/inner at rest (its pill bar's one call)
    const inner = root.barOf("twoTop", "inner");
    out["twoTop/inner/chain"] = JSON.stringify(BarPills.pillRects({
      "groups": [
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
      ],
      "gap": inner.pillGap,
      "apart": 2 * Fixtures.env().connectorGap,
      "reach": 1.5,
      "length": Fixtures.chainLengths()["twoTop/inner"],
      "joinable": [inner.ends.start.joinable, inner.ends.end.joinable]
    }));
    // chainEdge: BarPills.mergeGroups of twoTop/inner at rest (a spacer given room splits the left section's group)
    out["twoTop/inner/chainEdge"] = JSON.stringify(BarPills.pillRects({
      "groups": [
        {
          "start": 1,
          "end": 123,
          "members": [0]
        },
        {
          "start": 615,
          "end": 707,
          "members": [1]
        },
        {
          "start": 1199,
          "end": 1363,
          "members": [2]
        },
        {
          "start": 2397,
          "end": 2561,
          "members": [3]
        }
      ],
      "gap": inner.pillGap,
      "apart": 2 * Fixtures.env().connectorGap,
      "reach": 1.5,
      "length": Fixtures.chainLengths()["twoTop/inner"],
      "joinable": [inner.ends.start.joinable, inner.ends.end.joinable]
    }));
    return out;
  }

  function islandRectsCases() {
    const out = {};
    // Per bar: limitStart and limitEnd (root.islandBars); gap and whole: the
    // bar's islandGap and not islandPills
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
    for (const b of root.islandBars) {
      const bar = root.barOf(b.set, b.id);
      for (const name in cases)
        out[`${b.set}/${b.id}/${name}`] = JSON.stringify(BarPills.islandRects({
          "groups": cases[name],
          "gap": bar.islandGap,
          "limitStart": b.islandStart,
          "limitEnd": b.islandEnd,
          "whole": !bar.islandPills
        }));
    }
    // chain: BarPills.mergeGroups of topIsland/top at rest
    const island = root.barOf("topIsland", "top");
    out["topIsland/top/chain"] = JSON.stringify(BarPills.islandRects({
      "groups": [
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
      ],
      "gap": island.islandGap,
      "limitStart": root.islandBars[0].islandStart,
      "limitEnd": root.islandBars[0].islandEnd,
      "whole": !island.islandPills
    }));
    return out;
  }

  function endReachesCases() {
    const out = {};
    // Per bar: length: BarContainer.length; merge: the bar's mergeGap; stub:
    // Appearance.connectorGap (Fixtures.env().connectorGap, the fixture's
    // surface radius, 12, doubled); the rects, a pill bar's groupRects; the requests, what a surface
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
        out[`${b.set}/${b.id}/${name}`] = JSON.stringify(BarPills.endReaches({
          "rects": cases[name][0],
          "requests": cases[name][1],
          "length": b.length,
          "merge": root.barOf(b.set, b.id).mergeGap,
          "stub": Fixtures.env().connectorGap
        }));
    }
    // chainEdge: BarContainer.groupRects of twoTop/inner at rest, no request (its pill bar's one call)
    out["twoTop/inner/chainEdge"] = JSON.stringify(BarPills.endReaches({
      "rects": [
        {
          "start": 0,
          "length": 128,
          "startJoined": true,
          "endJoined": false
        },
        {
          "start": 610,
          "length": 102,
          "startJoined": false,
          "endJoined": false
        },
        {
          "start": 1194,
          "length": 174,
          "startJoined": false,
          "endJoined": false
        },
        {
          "start": 2392,
          "length": 170,
          "startJoined": false,
          "endJoined": true
        }
      ],
      "requests": [],
      "length": Fixtures.chainLengths()["twoTop/inner"],
      "merge": root.barOf("twoTop", "inner").mergeGap,
      "stub": Fixtures.env().connectorGap
    }));
    return out;
  }

  function runsCases() {
    const out = {};
    // The drawn flags: a flag per widget, true with a background, false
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
    // chain: each non-empty section's drawn flags of Fixtures.chainWidgets() on each chain bar
    for (const c of root.chainBars)
      ["left", "center", "right"].forEach((section, s) => out[`${c.key}/chain-${section}`] = JSON.stringify(BarSizes.runs(root.chain.drawn[s])));
    // chainEdge: each section's drawn flags of Fixtures.chainEdgeWidgets() on each chainEdge bar (a spacer given room is shown without a background)
    for (const c of root.chainEdgeBars)
      ["left", "center", "right"].forEach((section, s) => out[`${c.key}/chainEdge-${section}`] = JSON.stringify(BarSizes.runs(root.chainEdge.drawn[s])));
    return out;
  }

  function tabBoundsCases() {
    const out = {};
    // Per bar: length: BarContainer.length; islands: BarContainer.stretchedRects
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
    // chain: BarContainer.stretchedRects at rest (the one island along an island bar: the islandRects rect)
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

  function edgeHangCases() {
    const out = {};
    // chainEdge: each section's `sections[s].hang` of `solve` on each chainEdge bar: the sizes
    // as allocated, the section's dividers (Separators, not spacers), the
    // bar's groupSpacing
    for (const c of root.chainEdgeBars)
      ["left", "center", "right"].forEach((section, s) => out[`${c.key}/chainEdge-${section}`] = JSON.stringify(BarSizes.edgeHang(root.chainEdge.bars[c.key].sizes[s], root.chainEdge.measures[s].map(m => m.divides && !m.fill), root.barOf(c.set, c.id).groupSpacing)));
    return out;
  }

  function centerPartsCases() {
    const out = {};
    // chainEdge: the center's centerParts on each chainEdge bar, laid out at its preferred sizes
    for (const c of root.chainEdgeBars)
      out[`${c.key}/chainEdge-center`] = JSON.stringify(BarSizes.centerParts(root.chainEdge.measures[1], root.chainEdge.shown[1], root.barOf(c.set, c.id).groupSpacing, "pref"));
    return out;
  }

  function centerFillWeightsCases() {
    const out = {};
    // chainEdge: the center's weights where the center is locked, from the
    // slot's leadShare and trailShare
    for (const c of root.chainEdgeBars)
      if (root.barOf(c.set, c.id).lockCenter)
        out[`${c.key}/chainEdge-center`] = JSON.stringify(BarSizes.centerFillWeights(root.chainEdge.measures[1], root.chainEdge.bars[c.key].leadShare, root.chainEdge.bars[c.key].trailShare));
    return out;
  }

  function marksCases() {
    const out = {};
    // chainEdge: each section's marks on each chainEdge bar: the sizes as
    // allocated, the widgets' dividers (divides) and spacers (fill), no end
    // joined
    for (const c of root.chainEdgeBars)
      ["left", "center", "right"].forEach((section, s) => out[`${c.key}/chainEdge-${section}`] = JSON.stringify(BarRuns.marks(root.chainEdge.bars[c.key].sizes[s], root.chainEdge.measures[s].map(m => m.divides), root.chainEdge.measures[s].map(m => m.fill), false)));
    return out;
  }

  function insetsCases() {
    const out = {};
    // chainEdge: each widget of Fixtures.chainEdgeWidgets() on each
    // chainEdge bar: runLook, the default look's BarRuns.runLookOf (rounded,
    // separate, opaque, 26 across); place and section: WidgetGroup's
    // _insetPlaces and _section
    const runLook = Fixtures.runLook("rounded", "separate", true, 26);
    const widgets = Fixtures.chainEdgeWidgets();
    for (const c of root.chainEdgeBars)
      ["left", "center", "right"].forEach((section, s) => out[`${c.key}/chainEdge-${section}`] = JSON.stringify(widgets[section].map((w, i) => BarSizes.insets({
            "runLook": runLook,
            "place": root.chainEdge.places[s][i],
            "host": {
              "background": w.hasBackground,
              "segments": w.segments,
              "fills": w.fills,
              "contentDepth": w.contentDepth
            },
            "index": i,
            "section": root.chainEdge.sections[s]
          }))));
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
      "tabLimits": root.tabLimitsCases(),
      "edgeHang": root.edgeHangCases(),
      "centerParts": root.centerPartsCases(),
      "centerFillWeights": root.centerFillWeightsCases(),
      "marks": root.marksCases(),
      "insets": root.insetsCases(),
      "solve": root.solveCases()
    };
  }

  // the seven requests `solve` is run on: each chain bar with the chain widgets, each chainEdge bar with the edge widgets, with its golden key word
  function solveRequests() {
    return root.chainBars.map(c => [c, "chain", Fixtures.chainWidgets()]).concat(root.chainEdgeBars.map(c => [c, "chainEdge", Fixtures.chainEdgeWidgets()]));
  }

  function solveCases() {
    const out = {};
    // every output of BarEngine.solve on the seven requests, the bar record in drawnInputs by id
    for (const [c, which, widgets] of root.solveRequests())
      out[`${c.key}/${which}`] = Fixtures.solveValue(BarEngine.solve(Fixtures.solveInput(Fixtures[c.set](), c.key, widgets)));
    return out;
  }

  function test_groups_cover_every_set() {
    const all = root.groups();
    compare(Object.keys(all).join(","), "withEnds,layoutSections,sectionRooms,overflowHidden,allocate,mergeGroups,pillRects,islandRects,endReaches,runs,tabBounds,tabLimits,edgeHang,centerParts,centerFillWeights,marks,insets,solve");
    for (const group in all)
      verify(Object.keys(all[group]).length > 0, `${group} has cases`);
    compare(root.barSets.join(","), "topSolid,topSolidHidden,topSlidingCenter,twoTop,leftPillsTopTransparent,autoHidePinned,twoScreens,topIsland,topIslandPills,topTransparentBorder");
    for (const name of root.barSets)
      for (const bar of Fixtures[name]().bars)
        verify(`${name}/${bar.id}` in all.withEnds, `withEnds has ${name}/${bar.id}`);
    const lengths = Fixtures.chainLengths();
    compare(Object.keys(lengths).sort().join(","), root.chainBars.concat(root.chainEdgeBars).map(c => c.key).filter((key, i, keys) => keys.indexOf(key) === i).sort().join(","));
    const widgets = Fixtures.chainWidgets();
    for (const section in widgets)
      for (const widget of widgets[section]) {
        verify(widget.hasContent === true, `${section} widget has content`);
        verify(widget.segments === false, `${section} widget has no segments`);
        verify(typeof widget.contentDepth === "number", `${section} widget declares contentDepth`);
      }
    const sections = ["left", "center", "right"];
    for (const c of root.chainBars) {
      for (const group of ["layoutSections", "sectionRooms", "overflowHidden", "mergeGroups", "solve"])
        verify(`${c.key}/chain` in all[group], `${group} has ${c.key}/chain`);
      for (const group of ["allocate", "runs"])
        for (const section of sections)
          verify(`${c.key}/chain-${section}` in all[group], `${group} has ${c.key}/chain-${section}`);
    }
    const edgeWidgets = Fixtures.chainEdgeWidgets();
    const edgeAll = [].concat(edgeWidgets.left, edgeWidgets.center, edgeWidgets.right);
    verify(edgeAll.some(w => w.fills), "chainEdge has a spacer");
    verify(edgeAll.some(w => w.divides), "chainEdge has a divider");
    verify(edgeAll.some(w => !w.hasContent && !w.fills), "chainEdge has an empty widget");
    verify(edgeAll.some(w => w.segments), "chainEdge has a segmented widget");
    for (const c of root.chainEdgeBars) {
      for (const group of ["layoutSections", "sectionRooms", "overflowHidden", "mergeGroups", "solve"])
        verify(`${c.key}/chainEdge` in all[group], `${group} has ${c.key}/chainEdge`);
      for (const group of ["allocate", "runs", "edgeHang", "insets", "marks"])
        for (const section of sections)
          verify(`${c.key}/chainEdge-${section}` in all[group], `${group} has ${c.key}/chainEdge-${section}`);
    }
    const chained = group => Object.keys(all[group]).filter(key => key.endsWith("/chain")).join(",");
    compare(chained("pillRects"), "twoTop/inner/chain");
    compare(chained("islandRects"), "topIsland/top/chain");
    compare(chained("tabBounds"), "topIsland/top/chain,topTransparentBorder/top/chain");
    const chainedEdge = group => Object.keys(all[group]).filter(key => key.endsWith("/chainEdge")).join(",");
    compare(chainedEdge("pillRects"), "twoTop/inner/chainEdge");
    compare(chainedEdge("endReaches"), "twoTop/inner/chainEdge");
  }

  // `solve`'s outputs equal the functions' on the seven requests (the chain and chainEdge bars): its sections' fills and widget ids are the request's measures by index; its insets are the insets group's on a chainEdge bar and on a chain bar half the room the chain's measures hold over the bare ones at each end, its places the chainEdge's host places, and no section joins; its group spans the chain cases' (BarPills.groupSpans) and its groups the mergeGroups group's, its pills (screen px, from the bar's start) the pillRects group's on the pill bar and the islandRects group's, `island` true, on the island bar, and its tabs the tabBounds group's on the bars with the tab look (none elsewhere), its end margins, hidden widgets, sections' offsets and lengths and rooms are the host's (the chain cases' margins, overflowHidden, layoutSections and sectionRooms groups); where islands may reach is the host's on the island bar, and each section's wanted length its preferred length (none is hidden on the seven); its sizes, offsets and visible flags are the allocate group's, its hang the edgeHang group's (none on a chain bar), its runs the runs group's and, on a chainEdge bar, its marks the marks group's and, on the short row, a hidden widget (the right section's) is crowded out and each section's mainPos is its slot's offset (every slot used whole); and, on the spare row, a section using less than its slot (a fractional width floored) moves its mainPos by its align
  function test_solve_matches_the_functions() {
    const requests = root.solveRequests();
    compare(requests.length, 7);
    const insets = root.insetsCases();
    const groups = {
      "allocate": root.allocateCases(),
      "edgeHang": root.edgeHangCases(),
      "runs": root.runsCases(),
      "marks": root.marksCases()
    };
    const merged = root.mergeGroupsCases();
    const pillCases = root.pillRectsCases();
    const islandCases = root.islandRectsCases();
    const tabCases = root.tabBoundsCases();
    const laid = {
      "hidden": root.overflowHiddenCases(),
      "slots": root.layoutSectionsCases(),
      "rooms": root.sectionRoomsCases()
    };
    for (const [c, which, widgets] of requests) {
      const out = BarEngine.solve(Fixtures.solveInput(Fixtures[c.set](), c.key, widgets));
      compare(out.problems, [], c.key);
      compare(out.endMargins, which === "chain" ? c.margin : root.chainEdge.bars[c.key].margin, `${c.key} endMargins`);
      compare(JSON.stringify(out.sections.map(section => section.hidden)), laid.hidden[`${c.key}/${which}`], `${c.key} hidden`);
      compare(JSON.stringify(out.sections.map(section => ({
            "offset": section.offset,
            "length": section.length
          }))), JSON.stringify(JSON.parse(laid.slots[`${c.key}/${which}`]).map(slot => ({
            "offset": slot.offset,
            "length": slot.length
          }))), `${c.key} slots`);
      compare(JSON.stringify(out.sections.map(section => section.room)), laid.rooms[`${c.key}/${which}`], `${c.key} rooms`);
      const island = root.islandBars.find(b => `${b.set}/${b.id}` === c.key);
      if (island !== undefined)
        compare([out.islandStart, out.islandEnd], [island.islandStart, island.islandEnd], `${c.key} island limits`);
      compare(out.groupSpans.map(span => ({
            "start": span.start,
            "end": span.end,
            "section": span.section
          })), c.spans, `${c.key} groupSpans`);
      compare(JSON.stringify(out.groups), merged[`${c.key}/${which}`], `${c.key} groups`);
      const bar = `${c.key}/${which}`;
      compare(JSON.stringify(out.pills.map(pill => ({
            "start": pill.start,
            "length": pill.end - pill.start
          }))), JSON.stringify(JSON.parse(pillCases[bar] ?? islandCases[bar] ?? "[]").map(rect => ({
            "start": rect.start,
            "length": rect.length
          }))), `${c.key} pills`);
      compare(out.pills.map(pill => pill.island), out.pills.map(() => island !== undefined), `${c.key} islands`);
      compare(JSON.stringify(out.tabs), tabCases[bar] ?? "[]", `${c.key} tabs`);
      // Each pill is named for the first widget of its first group, as the
      // request lists them: the left's spacer given room splits its group
      // (chainEdge); the host's pill join reach there is 1.5 (pillRectsCases)
      if (c.key === "twoTop/inner") {
        compare(out.pills.map(pill => pill.id), which === "chain" ? ["left:0", "center:0", "right:0"] : ["left:0", "left:2", "center:1", "right:0"], `${c.key} pill ids`);
        compare(out.drawnInputs.joinReach, 1.5, `${c.key} joinReach`);
      }
      compare(out.sections.map(section => section.wantedLength), (which === "chain" ? root.chain : root.chainEdge).preferredLength, `${c.key} wantedLength`);
      ["left", "center", "right"].forEach((section, s) => {
        const named = `${c.key}/${which}-${section}`;
        const allocated = JSON.parse(groups.allocate[named]);
        compare(out.sections[s].sizes, allocated.sizes, `${c.key} ${section} sizes`);
        compare(out.sections[s].offsets, allocated.offsets, `${c.key} ${section} offsets`);
        compare(out.sections[s].visible, allocated.visible, `${c.key} ${section} visible`);
        compare(JSON.stringify(out.sections[s].hang), which === "chain" ? JSON.stringify({
          "lead": 0,
          "trail": 0
        }) : groups.edgeHang[named], `${c.key} ${section} hang`);
        compare(JSON.stringify(out.sections[s].runs), groups.runs[named], `${c.key} ${section} runs`);
        if (which === "chainEdge")
          compare(JSON.stringify(out.sections[s].marks), groups.marks[named], `${c.key} ${section} marks`);
        compare(out.sections[s].fills, widgets[section].map(widget => widget.fills), `${c.key} ${section} fills`);
        compare(out.sections[s].widgetIds, widgets[section].map((widget, index) => `${section}:${index}`), `${c.key} ${section} widgetIds`);
        compare(out.sections[s].joins, {
          "start": false,
          "end": false,
          "startChain": false,
          "endChain": false
        }, `${c.key} ${section} joins`);
        if (!root.chainEdgeBars.includes(c)) {
          const half = (widget, i) => (root.chain.measures[s][i].pref - widget.preferred) / 2;
          compare(out.sections[s].insets, widgets[section].map((widget, i) => ({
                "lead": half(widget, i),
                "trail": half(widget, i)
              })), `${c.key} ${section} insets`);
        } else {
          compare(JSON.stringify(out.sections[s].insets), insets[`${c.key}/chainEdge-${section}`], `${c.key} ${section} insets`);
          compare(out.sections[s].places.map(place => place === null ? null : [place.run, place.index, place.count]), root.chainEdge.places[s].map(place => place === null ? null : [place.run, place.index, place.count]), `${c.key} ${section} places`);
        }
      });
    }
    // The short row: a bar too short for its right section's widgets, 490
    // long (the largest multiple of 10 at which overflowHidden hides one on
    // the chain request, found with the host's measures): a widget is hidden
    // (and so crowded out), and each section starts at its slot's offset
    // plus its spare room by its align (0, 1/2, 1); the literals pin
    // `mainPos`. Every slot is used whole, so the align term is 0 here
    const short = Fixtures.solveInput(Fixtures.topSolid(), "topSolid/top", Fixtures.chainWidgets());
    short.request.length = 490;
    const sections = BarEngine.solve(short).sections;
    verify(sections[2].hidden.length > 0, "short: a right widget is hidden");
    compare(sections.map(section => section.crowdedOut), sections.map(section => section.hidden), "short crowdedOut");
    compare(sections.map(section => section.mainPos), [8, 163, 422], "short mainPos");
    // The spare row: the right section's two widgets a fractional width
    // (60.6, 90.6 px, as a fixed or elastic widget's can be); allocate floors
    // each size, so the section uses 1.2 px less than its slot and its
    // mainPos moves by that term past its slot's offset; the literals pin
    // `mainPos` (BarSections.layoutSections, BarSizes.allocate and lengthOf)
    const spareWidgets = Fixtures.chainWidgets();
    Object.assign(spareWidgets.right[0], {
      "preferred": 60.6,
      "minimum": 60.6
    });
    Object.assign(spareWidgets.right[1], {
      "preferred": 90.6,
      "minimum": 90.6
    });
    const spare = BarEngine.solve(Fixtures.solveInput(Fixtures.topSolid(), "topSolid/top", spareWidgets)).sections;
    verify(spare[2].length - spare[2].usedLength >= 1, "spare: the right section leaves room");
    verify(spare[2].mainPos !== Math.round(spare[2].offset), "spare: the align term moves the right section");
    compare(spare.map(section => section.mainPos), [8, 1198, 2396], "spare mainPos");
  }

  function test_matrix() {
    golden.check(root.groups(), Matrix.expected);
  }
}
