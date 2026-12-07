import QtQuick
import QtTest
import qs.components.methods.bar
import "bar/Fixtures.js" as Fixtures

// BarPills' pure rules: groups of widgets as drawn, merged into pills, island
// rects, end reaches and stretches
TestCase {
  id: root

  name: "BarPills"

  // A stretch is put on the pill's rest start, found again by its id among
  // the drawn rects: null where the pill is gone or drawn over nothing. The
  // rest pill is 100..200, the bar starts at 10, so it lies at 90..190
  function test_stretch_from_rest_start() {
    const pills = [
      {
        "id": "p",
        "start": 100,
        "end": 200
      }
    ];
    const stretch = {
      "barId": "b",
      "pillId": "p",
      "start": -5.6,
      "end": 30.4
    };
    const drawn = [
      {
        "start": 0,
        "end": 20
      },
      {
        "start": 90,
        "end": 190
      }
    ];
    compare(BarPills.stretchFromRestStart({
      "rects": drawn,
      "pills": pills,
      "origin": 10,
      "stretch": Object.assign({}, stretch, {
        "pillId": "gone"
      })
    }), null);
    compare(BarPills.stretchFromRestStart({
      "rects": drawn,
      "pills": pills,
      "origin": 10,
      "stretch": stretch
    }), {
      "barId": "b",
      "pillId": "p",
      "index": 1,
      "start": 84,
      "end": 120,
      "rule": "stretchFromRestStart"
    });
    compare(BarPills.stretchFromRestStart({
      "rects": [drawn[0]],
      "pills": pills,
      "origin": 10,
      "stretch": stretch
    }), null);
  }

  // Every request's stretch applies: one without a stretch and one whose
  // pill is gone are left out, the found one stands alone
  function test_publishers_all_apply() {
    const found = {
      "barId": "b",
      "pillId": "p",
      "start": 0,
      "end": 40
    };
    const out = BarPills.publishersAllApply({
      "rects": [
        {
          "start": 90,
          "end": 190
        }
      ],
      "result": {
        "pills": [
          {
            "id": "p",
            "start": 100,
            "end": 200
          }
        ],
        "drawnInputs": {
          "start": 10
        }
      },
      "requests": [
        {
          "stretch": null
        },
        {
          "stretch": Object.assign({}, found, {
            "pillId": "gone"
          })
        },
        {
          "stretch": found
        }
      ]
    });
    compare(out.stretches, [
      {
        "barId": "b",
        "pillId": "p",
        "index": 0,
        "start": 90,
        "end": 130,
        "rule": "stretchFromRestStart"
      }
    ]);
    compare(out.rule, "publishersAllApply");
  }

  function test_join_groups() {
    compare(BarPills.mergeGroups([], 4), []);
    // Out of order; 100..150 and 154..200 are 4 apart (joined), 260 is
    // 60 past: its own
    compare(BarPills.mergeGroups([
      {
        "start": 260,
        "end": 300
      },
      {
        "start": 100,
        "end": 150
      },
      {
        "start": 154,
        "end": 200
      }
    ], 4), [
      {
        "start": 100,
        "end": 200,
        "members": [1, 2]
      },
      {
        "start": 260,
        "end": 300,
        "members": [0]
      }
    ]);
    // 5 apart is past a mergeGap of 4
    compare(BarPills.mergeGroups([
      {
        "start": 0,
        "end": 10
      },
      {
        "start": 15,
        "end": 20
      }
    ], 4).length, 2);
  }

  // Three sections as sectionsOf lays them out, as far as the spans read
  // them: the left's two widgets with a spacer given room between them, a
  // fill that takes none beside the center's one, and the right's divider
  // hanging into the gap
  function _sections() {
    const section = (mainPos, usedLength, widgetIds, sizes, offsets, fills, hang) => ({
          "mainPos": mainPos,
          "usedLength": usedLength,
          "widgetIds": widgetIds,
          "sizes": sizes,
          "offsets": offsets,
          "visible": sizes.map(size => size > 0),
          "fills": fills,
          "hang": hang
        });
    const none = {
      "lead": 0,
      "trail": 0
    };
    return [section(10, 200, ["a", "b", "c"], [50, 100, 50], [0, 50, 150], [false, true, false], none), section(300, 80, ["d", "e", "f"], [0, 80, 0], [0, 0, 80], [true, false, true], none), section(500, 60, ["g", "h"], [8, 52], [0, 8], [false, false], {
        "lead": 8,
        "trail": 0
      })];
  }

  function test_section_spans() {
    const sections = root._sections();
    compare(BarPills.sectionSpans({
      "sections": sections,
      "gliding": {}
    }), [
      {
        "start": 10,
        "end": 210
      },
      {
        "start": 300,
        "end": 380
      },
      {
        "start": 500,
        "end": 560
      }
    ]);
    // A gliding section is where it is drawn, the others at rest
    compare(BarPills.sectionSpans({
      "sections": sections,
      "gliding": {
        "section:center": {
          "start": 320,
          "length": 90
        }
      }
    })[1], {
      "start": 320,
      "end": 410
    });
  }

  function test_group_spans_at_rest() {
    // The left's spacer is given room: two groups; the right's divider
    // faces the center, so its group starts past it; each is named for its
    // first widget
    compare(BarPills.groupSpans({
      "sections": root._sections(),
      "gliding": {}
    }), [
      {
        "start": 10,
        "end": 60,
        "section": 0,
        "id": "a"
      },
      {
        "start": 160,
        "end": 210,
        "section": 0,
        "id": "c"
      },
      {
        "start": 300,
        "end": 380,
        "section": 1,
        "id": "e"
      },
      {
        "start": 508,
        "end": 560,
        "section": 2,
        "id": "g"
      }
    ]);
  }

  function test_group_spans_gliding() {
    // A gliding widget and section lie where they are drawn; a section
    // shorter than half a pixel and one with no shown widget have no group
    const sections = root._sections();
    const spans = BarPills.groupSpans({
      "sections": sections,
      "gliding": {
        "section:right": {
          "start": 540,
          "length": 60
        },
        "widget:c": {
          "start": 170,
          "length": 30
        }
      }
    });
    compare(spans.map(span => [span.start, span.end, span.section]), [[10, 60, 0], [180, 210, 0], [300, 380, 1], [548, 600, 2]]);
    const glided = BarPills.groupSpans({
      "sections": sections,
      "gliding": {
        "widget:a": {
          "start": 4,
          "length": 40
        },
        "section:left": {
          "start": 20,
          "length": 0.4
        }
      }
    });
    compare(glided.map(span => span.section), [1, 2]);
    sections[1].visible = [false, false, false];
    compare(BarPills.groupSpans({
      "sections": sections,
      "gliding": {}
    }).map(span => span.section), [0, 0, 2]);
  }

  function test_groups_merge_within_answers_the_groups_with_its_rule() {
    const out = BarPills.groupsMergeWithin({
      "spans": [
        {
          "start": 0,
          "end": 10,
          "section": 0
        },
        {
          "start": 14,
          "end": 20,
          "section": 1
        }
      ],
      "mergeGap": 4
    });
    compare(out.rule, "groupsMergeWithin");
    compare(out.groups, [
      {
        "start": 0,
        "end": 20,
        "members": [0, 1]
      }
    ]);
  }

  // The input restPills and shapesOf share, less `start`/`inputs`: the rest
  // groups of _sections() (groupSpans, mergeGroups within 4) and one rect per
  // group, each grown by 5 as pillRects grows them
  function _restInput() {
    const spans = BarPills.groupSpans({
      "sections": root._sections(),
      "gliding": {}
    });
    return {
      "spans": spans,
      "groups": BarPills.mergeGroups(spans, 4),
      "rects": [
        {
          "start": 5,
          "end": 65
        },
        {
          "start": 155,
          "end": 215
        },
        {
          "start": 295,
          "end": 385
        },
        {
          "start": 503,
          "end": 565
        }
      ]
    };
  }

  function test_rest_pills_are_screen_spans_named_for_their_first_widget() {
    const input = root._restInput();
    compare(BarPills.restPills(Object.assign({
      "start": 100,
      "island": false
    }, input)), [
      {
        "id": "a",
        "start": 105,
        "end": 165,
        "island": false
      },
      {
        "id": "c",
        "start": 255,
        "end": 315,
        "island": false
      },
      {
        "id": "e",
        "start": 395,
        "end": 485,
        "island": false
      },
      {
        "id": "g",
        "start": 603,
        "end": 665,
        "island": false
      }
    ]);
    // A pill holding two groups is named for the first
    compare(BarPills.restPills({
      "rects": [
        {
          "start": 0,
          "end": 400
        }
      ],
      "groups": [
        {
          "start": 10,
          "end": 380,
          "members": [0, 1]
        }
      ],
      "spans": input.spans,
      "start": 0,
      "island": false
    })[0].id, "a");
    // One with no group has no id
    compare(BarPills.restPills({
      "rects": [
        {
          "start": 700,
          "end": 720
        }
      ],
      "groups": input.groups,
      "spans": input.spans,
      "start": 0,
      "island": false
    })[0].id, "");
    // An island bar's islands are flagged
    compare(BarPills.restPills(Object.assign({
      "start": 100,
      "island": true
    }, input)).map(pill => pill.island), [true, true, true, true]);
  }

  function test_rest_shapes_reach_across_the_edge_by_kind() {
    const input = root._restInput();
    const barConfig = {
      "band": {
        "near": 7
      },
      "islandNear": 11,
      "depth": 47
    };
    const inputs = {
      "barConfig": barConfig,
      "start": 100,
      "island": false,
      "pillReach": 35,
      "radii": {
        "corner": 11.5
      },
      "tabOpts": {
        "radius": 12
      }
    };
    const pill = BarPills.shapesOf(Object.assign({
      "inputs": inputs
    }, input))[2];
    compare(pill, {
      "pillId": "e",
      "start": 395,
      "end": 485,
      "near": 7,
      "far": 42,
      "radii": {
        "start": 11.5,
        "end": 11.5
      }
    });
    compare(BarPills.shapesOf({
      "rects": [input.rects[0]],
      "groups": input.groups,
      "spans": input.spans,
      "inputs": Object.assign({}, inputs, {
        "island": true
      })
    }), [
      {
        "pillId": "a",
        "start": 105,
        "end": 165,
        "near": 18,
        "far": 54,
        "radii": {
          "start": 12,
          "end": 12
        }
      }
    ]);
  }

  function test_drawn_shapes_square_where_stretched() {
    const input = root._restInput();
    const rect = Object.assign({}, input.rects[0], {
      "startSquare": true,
      "endSquare": false
    });
    const inputs = {
      "barConfig": {
        "band": {
          "near": 7
        },
        "islandNear": 11,
        "depth": 47
      },
      "start": 100,
      "pills": true,
      "island": false,
      "pillReach": 35,
      "radii": {
        "corner": 11.5
      },
      "tabOpts": {
        "radius": 12
      }
    };
    const shape = (rects, extra) => BarPills.shapesOf({
        "rects": rects,
        "groups": input.groups,
        "spans": input.spans,
        "inputs": Object.assign({}, inputs, extra)
      });
    compare(shape([rect], {})[0].radii, {
      "start": 0,
      "end": 11.5
    });
    compare(shape([rect], {
      "pills": false,
      "island": true
    })[0].radii, {
      "start": 0,
      "end": 12
    });
  }

  function test_pill_rects_free_and_joined_ends() {
    const groups = [
      {
        "start": 5,
        "end": 100
      },
      {
        "start": 400,
        "end": 500
      },
      {
        "start": 900,
        "end": 995
      }
    ];
    // Grown by 5; the end ones reach within 1.5 of the ends and join them
    compare(BarPills.pillRects({
      "groups": groups,
      "gap": 5,
      "apart": 20,
      "reach": 1.5,
      "length": 1000,
      "joinable": [true, true]
    }).map(r => [r.start, r.end, r.startJoined, r.endJoined]), [[0, 105, true, false], [395, 505, false, false], [895, 1000, false, true]]);
    // An end held clear of another bar (not joinable): a free end there
    compare(BarPills.pillRects({
      "groups": groups,
      "gap": 5,
      "apart": 20,
      "reach": 1.5,
      "length": 1000,
      "joinable": [false, true]
    }).map(r => [r.start, r.end, r.startJoined, r.endJoined]), [[0, 105, false, false], [395, 505, false, false], [895, 1000, false, true]]);
    // Pills less than `apart` apart (no room for their fillets) are one
    const close = BarPills.pillRects({
      "groups": [
        {
          "start": 100,
          "end": 200
        },
        {
          "start": 215,
          "end": 300
        }
      ],
      "gap": 5,
      "apart": 10,
      "reach": 1.5,
      "length": 1000,
      "joinable": [true, true]
    });
    compare(close.map(r => [r.start, r.end]), [[95, 305]]);
    compare(BarPills.pillRects({
      "groups": [
        {
          "start": 100,
          "end": 200
        },
        {
          "start": 225,
          "end": 300
        }
      ],
      "gap": 5,
      "apart": 10,
      "reach": 1.5,
      "length": 1000,
      "joinable": [true, true]
    }).length, 2);
  }

  function test_island_rects_whole_bar() {
    compare(BarPills.islandRects({
      "groups": [],
      "gap": 6,
      "limitStart": 10,
      "limitEnd": 990,
      "whole": true
    }), [
      {
        "start": 10,
        "end": 990,
        "startJoined": false,
        "endJoined": false
      }
    ]);
  }

  function test_island_rects_grow_clamp_and_merge() {
    // Grown by 6 each side; kept inside 10..990; 8..50 and 60..75 then
    // overlap, so they're one island
    const rects = BarPills.islandRects({
      "groups": [
        {
          "start": 115,
          "end": 160
        },
        {
          "start": 8,
          "end": 50
        },
        {
          "start": 900,
          "end": 988
        },
        {
          "start": 60,
          "end": 75
        }
      ],
      "gap": 6,
      "limitStart": 10,
      "limitEnd": 990,
      "whole": false
    });
    compare(rects.map(r => [r.start, r.end]), [[10, 81], [109, 166], [894, 990]]);
    // 81 to 109 is 28 apart: they stay apart (joining is mergeGroups')
    verify(rects.every(r => !r.startJoined && !r.endJoined));
  }

  function test_stretch_islands_stretched_back_over_others_joins_the_edge() {
    const rects = [
      {
        "start": 10,
        "end": 110
      },
      {
        "start": 400,
        "end": 500
      },
      {
        "start": 800,
        "end": 900
      }
    ];
    // The middle pill stretched over both others to the bar's ends, joining
    // the edges there: one pill, joined at both ends
    const shapes = BarPills.stretchIslands(rects, [
      {
        "index": 1,
        "start": 0,
        "end": 1000,
        "startJoined": true,
        "endJoined": true
      }
    ], 10);
    compare(shapes.map(r => [r.start, r.end, r.startJoined, r.endJoined, r.startSquare, r.endSquare]), [[0, 1000, true, true, false, false]]);
  }

  function test_stretch_islands_grows_squares_and_merges() {
    const rects = BarPills.islandRects({
      "groups": [
        {
          "start": 100,
          "end": 200
        },
        {
          "start": 300,
          "end": 400
        }
      ],
      "gap": 0,
      "limitStart": 0,
      "limitEnd": 1000,
      "whole": false
    });
    compare(BarPills.stretchIslands(rects, [], 10).map(r => [r.start, r.end]), [[100, 200], [300, 400]]);
    // Stretched to 80..250: still 50 short of the next
    const apart = BarPills.stretchIslands(rects, [
      {
        "index": 0,
        "start": 80,
        "end": 250,
        "startSquare": true
      }
    ], 10);
    compare(apart.map(r => [r.start, r.end, r.startSquare, r.endSquare]), [[80, 250, true, false], [300, 400, false, false]]);
    // Stretched to 295: within 10 of the next, so they draw as one
    const joined = BarPills.stretchIslands(rects, [
      {
        "index": 0,
        "start": 100,
        "end": 295,
        "endSquare": true
      }
    ], 10);
    compare(joined.map(r => [r.start, r.end, r.startSquare, r.endSquare]), [[100, 400, false, false]]);
  }

  function test_stretch_of_combines_owners() {
    compare(BarPills.stretchOf([], 0), null);
    compare(BarPills.stretchOf([null], 0), null);
    // A popout flush into the start and a menu reaching past the end
    const both = BarPills.stretchOf([
      {
        "index": 0,
        "start": 90,
        "end": 200,
        "startSquare": true,
        "endSquare": false
      },
      {
        "index": 1,
        "start": 0,
        "end": 999
      },
      {
        "index": 0,
        "start": 120,
        "end": 260,
        "startSquare": false,
        "endSquare": true
      }
    ], 0);
    compare([both.start, both.end, both.startSquare, both.endSquare], [90, 260, true, true]);
  }

  function test_end_reaches_nothing_asked() {
    const rects = [
      {
        "start": 0,
        "end": 50,
        "startJoined": true,
        "endJoined": false
      }
    ];
    const r = BarPills.endReaches({
      "rects": rects,
      "requests": [],
      "length": 1000,
      "merge": 12,
      "stub": 20
    });
    compare(r.rects, rects);
    compare(r.stretches, []);
    verify(!r.startStraight && !r.endStraight);
  }

  function test_end_reaches_stretches_the_end_pill() {
    const rects = [
      {
        "start": 0,
        "end": 50,
        "startJoined": true,
        "endJoined": false
      },
      {
        "start": 900,
        "end": 1000,
        "startJoined": false,
        "endJoined": true
      }
    ];
    const r = BarPills.endReaches({
      "rects": rects,
      "requests": [
        {
          "atStart": true,
          "to": 80,
          "straight": true
        },
        {
          "atStart": false,
          "to": 950
        }
      ],
      "length": 1000,
      "merge": 12,
      "stub": 20
    });
    compare(r.rects.length, 2, "no stub where an end pill joins");
    compare(r.stretches[0].index, 0);
    compare(r.stretches[0].start, 0);
    compare(r.stretches[0].end, 80, "on to where it's asked");
    verify(r.stretches[0].startJoined);
    compare(r.stretches[1].index, 1);
    compare(r.stretches[1].start, 900, "already past it");
    compare(r.stretches[1].end, 1000);
    verify(r.stretches[1].endJoined);
    verify(r.startStraight && !r.endStraight);
  }

  function test_end_reaches_pulls_a_near_pill_back() {
    const rects = [
      {
        "start": 90,
        "end": 140,
        "startJoined": false,
        "endJoined": false
      }
    ];
    const r = BarPills.endReaches({
      "rects": rects,
      "requests": [
        {
          "atStart": true,
          "to": 80
        }
      ],
      "length": 1000,
      "merge": 12,
      "stub": 20
    });
    compare(r.rects.length, 1, "within merge of the reach: no stub");
    compare(r.stretches[0].start, 0);
    compare(r.stretches[0].end, 140, "keeping its own end");
    verify(r.stretches[0].startJoined);
  }

  function test_end_reaches_adds_stubs() {
    const rects = [
      {
        "start": 400,
        "end": 600,
        "startJoined": false,
        "endJoined": false
      }
    ];
    const r = BarPills.endReaches({
      "rects": rects,
      "requests": [
        {
          "atStart": true,
          "to": 80
        },
        {
          "atStart": false,
          "to": 900
        },
        {
          "atStart": false,
          "to": 850
        }
      ],
      "length": 1000,
      "merge": 12,
      "stub": 20
    });
    compare(r.rects.length, 3);
    compare(r.rects[0].start, 0);
    compare(r.rects[0].end, 20);
    verify(r.rects[0].startJoined);
    compare(r.rects[1].start, 400, "the pill between keeps its place");
    compare(r.rects[2].start, 980);
    verify(r.rects[2].endJoined);
    compare(r.stretches[0].end, 80);
    compare(r.stretches[1].index, 2);
    compare(r.stretches[1].start, 850, "as far as the furthest asks");
    compare(r.stretches[1].end, 1000);
    // Drawn: stretched, joined, and the pill between left alone
    const drawn = BarPills.stretchIslands(r.rects, r.stretches, 12);
    compare(drawn.length, 3);
    compare(drawn[0].end, 80);
    verify(drawn[0].startJoined);
    compare(drawn[2].start, 850);
    verify(drawn[2].endJoined);
  }

  function test_end_reaches_stub_grows_with_the_request() {
    // A request following a surface still sliding out reaches less than
    // a stub: the stub is no longer than it, growing from the corner
    const rects = [
      {
        "start": 400,
        "end": 600,
        "startJoined": false,
        "endJoined": false
      }
    ];
    const r = BarPills.endReaches({
      "rects": rects,
      "requests": [
        {
          "atStart": true,
          "to": 6
        },
        {
          "atStart": false,
          "to": 990
        }
      ],
      "length": 1000,
      "merge": 12,
      "stub": 20
    });
    compare(r.rects.length, 3);
    compare(r.rects[0].end, 6);
    compare(r.rects[2].start, 990);
    compare(r.rects[2].end, 1000);
    // Reaching nowhere past the end, it asks nothing
    const none = BarPills.endReaches({
      "rects": rects,
      "requests": [
        {
          "atStart": true,
          "to": 0
        },
        {
          "atStart": false,
          "to": 1000
        }
      ],
      "length": 1000,
      "merge": 12,
      "stub": 20
    });
    compare(none.rects.length, 1);
    compare(none.stretches.length, 0);
  }

  function test_shown_stretches() {
    const rects = [
      {
        "start": 0,
        "end": 100
      },
      {
        "start": 400,
        "end": 600
      }
    ];
    // Nothing past a pill's ends and nothing squared: nothing shown
    compare(BarPills.shownStretches(rects, [
      {
        "index": 1,
        "start": 420,
        "end": 580
      }
    ], 1000).length, 0);
    const shown = BarPills.shownStretches(rects, [
      {
        "index": 1,
        "start": 380,
        "end": 650,
        "endSquare": true
      },
      {
        "index": 0,
        "start": 0,
        "end": 140,
        "startJoined": true
      }
    ], 1000);
    compare(shown.length, 2);
    compare(shown[0].index, 0);
    verify(shown[0].startJoined, "joined once it reaches the end");
    compare(shown[1].start, 380);
    compare(shown[1].end, 650);
    verify(shown[1].endSquare);
    // Joining an end it hasn't reached yet: not joined
    verify(!BarPills.shownStretches(rects, [
      {
        "index": 1,
        "start": 380,
        "end": 980,
        "endJoined": true
      }
    ], 1000)[0].endJoined);
  }

  function test_end_reaches_on_a_bar_with_no_pills() {
    const r = BarPills.endReaches({
      "rects": [],
      "requests": [
        {
          "atStart": false,
          "to": 900
        }
      ],
      "length": 1000,
      "merge": 12,
      "stub": 20
    });
    compare(r.rects.length, 1);
    compare(r.stretches[0].index, 0);
    compare(r.stretches[0].start, 900);
  }

  function test_end_reaches_squares_where_asked() {
    const rects = [
      {
        "start": 900,
        "end": 1000,
        "startJoined": false,
        "endJoined": true
      }
    ];
    const r = BarPills.endReaches({
      "rects": rects,
      "requests": [
        {
          "atStart": false,
          "to": 700,
          "square": true
        }
      ],
      "length": 1000,
      "merge": 12,
      "stub": 20
    });
    verify(r.stretches[0].startSquare, "a wall runs straight into it");
    const past = BarPills.endReaches({
      "rects": rects,
      "requests": [
        {
          "atStart": false,
          "to": 950,
          "square": true
        }
      ],
      "length": 1000,
      "merge": 12,
      "stub": 20
    });
    verify(!past.stretches[0].startSquare, "not where the pill already reaches past it");
  }
}
