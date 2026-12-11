import QtQuick
import QtTest
import qs.components.methods.bar
import qs.components.methods.placement
import "bar/Fixtures.js" as BarFixtures
import "placement/Fixtures.js" as Fixtures
import "placement/Rows.js" as Rows

// The placement engine's contract (PlacementEngine): the rows of tests/placement/Rows.js.
TestCase {
  id: root
  name: "PlacementEngine"
  when: windowShown

  EngineRows {
    id: rows
    testCase: root
    facade: PlacementEngine
    fixtures: Fixtures
    rows: Rows.rows
  }

  function test_rows_data() {
    return rows.data();
  }

  function test_rows(data) {
    rows.run(data);
  }

  // A request without content has no box: each path of the box is null, each of the scene's is answered, a toast's slot and slide edge too; a free menu answers no edge path
  function test_solve_without_content() {
    const input = Fixtures.userBar4Solve();
    input.request = Object.assign({}, input.request, {
      "content": null
    });
    const result = PlacementEngine.solve(input);
    compare(result.box, null);
    compare(result.rules.box, null);
    compare(result.attach.mode, null);
    compare(result.room.rule, "roomIgnoresContent");
    verify(result.room.along > 0 && result.room.across > 0, "room along and across");
    compare(result.frameLine, input.model.edges.left.frameLine);
    compare(result.screen.name, input.env.screen.name);
    compare(result.slideEdge, {
      "edgeName": "left"
    });
    compare(result.rules.ends, null);
    compare(result.rules.slide, result.attach.rule);
    compare(result.slideDistance, null);
    compare(result.outline, null);
    compare(result.reach, null);
    compare(result.window, null);
    compare(result.footprint, null);
    compare(result.slots, null);
    const toast = PlacementEngine.solve(Object.assign({}, input, {
      "request": Object.assign({}, input.request, {
        "surface": "toast"
      })
    }));
    for (const path of ["slideEdge", "slots", "box", "slideDistance", "footprint", "window"])
      compare(toast[path], null, "toast " + path);
    const free = PlacementEngine.solve(Object.assign({}, input, {
      "request": Object.assign({}, input.request, {
        "surface": "freeMenu",
        "edgeName": ""
      })
    }));
    for (const path of ["box", "frameLine", "slideEdge", "slideDistance", "outline", "reach", "window", "footprint", "slots"])
      compare(free[path], null, path);
    compare(free.ends.start.outcome, "free");
    compare(free.ends.start.face, null);
    compare(free.attach.detached, true);
    compare(free.rules.slide, "detachedOnce");
  }

  // A free menu's room is its free area, whatever its content: the same without content, under the work area's rule, and no box or slide edge
  function test_free_menu_room_without_content() {
    const input = Fixtures.userBar4Solve();
    const solveFree = content => PlacementEngine.solve(Object.assign({}, input, {
        "request": Object.assign({}, input.request, {
          "surface": "freeMenu",
          "edgeName": "",
          "content": content
        })
      }));
    const empty = solveFree(null);
    compare(empty.room, solveFree({
      "length": 300,
      "depth": 200
    }).room);
    compare(empty.room.rule, "workAreaInsideWindowsLines");
    compare(empty.box, null);
    compare(empty.slideEdge, null);
  }

  // A free menu's request reaches FreeMenuPlace: its opener's edge is its slide edge, its spot, cursor and point put the box there; `frame` is answered for an edge popout and null for a free menu
  function test_free_menu_request() {
    const input = Fixtures.userBar4Solve();
    const solveFree = extra => PlacementEngine.solve(Object.assign({}, input, {
        "request": Object.assign({}, input.request, {
          "surface": "freeMenu",
          "edgeName": "",
          "content": {
            "length": 300,
            "depth": 200
          }
        }, extra)
      }));
    const centred = solveFree({});
    compare(centred.frame, null);
    verify(PlacementEngine.solve(input).frame !== null, "an edge popout's frame");
    const opened = solveFree({
      "opener": {
        "x": 600,
        "y": 0,
        "width": 40,
        "height": 30,
        "edgeName": "bottom"
      }
    });
    compare(opened.slideEdge.edgeName, "bottom");
    compare(opened.box.x, 470);
    const spot = solveFree({
      "spot": {
        "x": 600,
        "y": 400
      }
    });
    compare(spot.box.x, 600);
    compare(spot.box.y, 400);
    const cursor = solveFree({
      "anchor": {
        "kind": "cursor"
      },
      "cursor": {
        "x": 700,
        "y": 500
      }
    });
    compare(cursor.box.x, 550);
    compare(cursor.box.y, 400);
    const point = solveFree({
      "anchor": {
        "kind": "point",
        "x": 100,
        "y": 100
      }
    });
    verify(point.box.x + point.box.width > centred.box.x + centred.box.width, "a point at the far corner moves the box");
  }

  // A footprint is placed from the layer's own origin where it is known (its window's origin plus where the surface lies in it), else where the model puts the window, flagged
  function test_known_origin_places_the_footprint() {
    const input = Fixtures.userBar4Solve();
    const solveAt = origin => PlacementEngine.solve(Object.assign({}, input, {
        "request": {
          "id": "dock:a",
          "surface": "dock",
          "edgeName": "top",
          "anchor": {
            "kind": "start",
            "at": 400,
            "barId": ""
          },
          "detached": {
            "distance": 0
          },
          "content": {
            "length": 300,
            "depth": 60
          },
          "origin": Object.assign({
            "x": 1000,
            "y": 500
          }, origin)
        }
      }));
    const known = solveAt({
      "known": true
    });
    compare(known.problems, []);
    compare(known.footprint, [
      {
        "x": 1386,
        "y": 552,
        "width": 300,
        "height": 60
      }
    ]);
    const guessed = solveAt({
      "known": false
    });
    compare(guessed.footprint, [
      {
        "x": 400,
        "y": 52,
        "width": 300,
        "height": 60
      }
    ]);
    compare(guessed.problems[0].code, "originEstimated");
  }

  // A pill bar's join fillet holds only at an end the box reaches: short of
  // the join, the end keeps the radius in the box, its footprint and its
  // outline; reaching it, the join's fillet
  function test_pill_join_fillet_only_where_the_box_joins() {
    const input = Fixtures.pillTopSolve();
    const solveAt = at => PlacementEngine.solve(Object.assign({}, input, {
        "request": Object.assign({}, input.request, {
          "edgeName": "right",
          "anchor": {
            "kind": "start",
            "at": at,
            "barId": ""
          },
          "content": {
            "length": 300,
            "depth": 200
          }
        })
      }));
    const short = solveAt(583);
    compare(short.box.startJoined, false);
    compare(short.box.startMargin, 26);
    compare(short.ends.start.fillet, 26);
    compare(short.ends.start.rules.fillet, "pillJoinFilleted");
    compare(short.outline.ends.start.fillet, 26);
    compare(short.footprint, [
      {
        "x": 2347,
        "y": 583,
        "width": 200,
        "height": 300
      },
      {
        "x": 2520.5,
        "y": 557,
        "width": 26.5,
        "height": 26
      },
      {
        "x": 2520.5,
        "y": 883,
        "width": 26.5,
        "height": 26
      }
    ]);
    const joined = solveAt(0);
    compare(joined.box.startJoined, true);
    compare(joined.ends.start.fillet, 0);
    compare(joined.ends.start.rules.fillet, "pillJoinFilleted");
  }

  // A detached box's gap across is pushed in by `distance` of the room less
  // `detached.depth` when it is given, else `content.depth`: growing the
  // content doesn't move a box the host holds at one depth
  function test_detached_depth_places_the_box() {
    const input = Fixtures.userBar4Solve();
    const nearOf = (depth, detached) => PlacementEngine.solve(Object.assign({}, input, {
        "request": Object.assign({}, input.request, {
          "content": {
            "length": 200,
            "depth": depth
          },
          "detached": detached
        })
      })).box.near;
    const held = nearOf(100, {
      "distance": 0.5,
      "depth": 100
    });
    compare(nearOf(300, {
      "distance": 0.5,
      "depth": 100
    }), held);
    verify(nearOf(300, {
      "distance": 0.5
    }) !== held, "without detached.depth the content's decides");
  }

  // `request.rest` decides which ends the box joins, not its content's span
  function test_rest_span_decides_joins() {
    const joinsAt = (input, edgeName, at, rest) => {
      const box = PlacementEngine.solve(Object.assign({}, input, {
        "request": Object.assign({}, input.request, {
          "edgeName": edgeName,
          "anchor": {
            "kind": "start",
            "at": at,
            "barId": ""
          },
          "content": {
            "length": 300,
            "depth": 200
          },
          "rest": rest
        })
      })).box;
      return [box.startJoined, box.endJoined];
    };
    const left = Fixtures.userBar4Solve();
    const endLimit = 1374;
    compare(joinsAt(left, "left", 600, undefined), [false, false]);
    compare(joinsAt(left, "left", 600, {
      "start": 600,
      "end": endLimit - 1,
      "centre": 750
    }), [false, true]);
    compare(joinsAt(left, "left", endLimit - 300, undefined), [false, true]);
    compare(joinsAt(left, "left", endLimit - 300, {
      "start": 100,
      "end": 400,
      "centre": 250
    }), [false, false]);
    const pills = Fixtures.pillTopSolve();
    compare(joinsAt(pills, "right", 583, undefined), [false, false]);
    compare(joinsAt(pills, "right", 583, {
      "start": 0,
      "end": 300,
      "centre": 733
    }), [true, false]);
  }

  // `request.rest.centre` is the point its pill is picked at
  function test_rest_centre_picks_the_pill() {
    const input = Fixtures.pillTopSolve();
    const solveWith = rest => PlacementEngine.solve(Object.assign({}, input, {
        "request": Object.assign({}, input.request, {
          "surface": "barPopout",
          "edgeName": "top",
          "follow": "opener",
          "anchor": {
            "kind": "centre",
            "at": 600,
            "barId": "top"
          },
          "content": {
            "length": 100,
            "depth": 100
          },
          "rest": rest
        })
      }));
    const off = solveWith(undefined);
    compare(off.attach.pillId, "");
    compare(off.box.mode, "between");
    const on = solveWith({
      "start": 550,
      "end": 650,
      "centre": 250
    });
    compare(on.attach.pillId, "p1");
    compare(on.box.mode, "pill");
  }

  // An endless probe (start -Infinity, end NaN) joins both ends where they may
  function test_rest_endless_joins_both_ends() {
    const input = Fixtures.userBar4Solve();
    const box = PlacementEngine.solve(Object.assign({}, input, {
      "request": Object.assign({}, input.request, {
        "anchor": {
          "kind": "start",
          "at": 600,
          "barId": ""
        },
        "content": {
          "length": 300,
          "depth": 200
        },
        "rest": {
          "start": -Infinity,
          "end": NaN,
          "centre": 750
        }
      })
    })).box;
    compare(box.startJoined, false, "the wall at the start doesn't join");
    compare(box.endJoined, true);
  }

  // Content of any length (a host's probe) takes the room at the ends its
  // rest joins: short of the end, up to its limit, not its join
  function test_endless_content_takes_the_room_at_its_rest_joins() {
    const input = Fixtures.userBar4Solve();
    const boxWith = rest => PlacementEngine.solve(Object.assign({}, input, {
        "request": Object.assign({}, input.request, {
          "anchor": {
            "kind": "start",
            "at": 600,
            "barId": ""
          },
          "content": {
            "length": Infinity,
            "depth": 200
          },
          "rest": rest
        })
      }));
    const short = boxWith({
      "start": 600,
      "end": 900,
      "centre": 750
    });
    compare(short.box.end - short.box.start - short.box.grow, short.frame.endLimit - short.frame.startLimit);
    const open = boxWith(undefined);
    compare(open.box.end - open.box.start - open.box.grow, open.frame.joinEnd - open.frame.startLimit);
  }

  // A following surface's pill-bar end is decided at the box's far wall: the
  // curve only where a pill carries the join past it, and a squared join adds
  // no join square to the footprint
  function test_following_pill_join_decided_at_the_wall_data() {
    return [
      {
        "tag": "start",
        "fixture": "pillTopLeftSolve",
        "side": "start",
        "at": 0
      },
      {
        "tag": "end",
        "fixture": "pillTopRightSolve",
        "side": "end",
        "at": -1
      }
    ];
  }
  function test_following_pill_join_decided_at_the_wall(data) {
    const input = JSON.parse(JSON.stringify(Fixtures[data.fixture]()));
    const solveNow = () => PlacementEngine.solve(Object.assign({}, input, {
        "request": Object.assign({}, input.request, {
          "surface": "barPopout",
          "edgeName": "top",
          "follow": "opener",
          "anchor": {
            "kind": data.side,
            "at": data.at < 0 ? input.env.screen.width : data.at,
            "barId": "top"
          },
          "content": {
            "length": 300,
            "depth": 200
          }
        })
      }));
    const bare = solveNow();
    compare(bare.box[data.side + "Joined"], true);
    compare(bare.ends[data.side].fillet, 0);
    compare(bare.footprint.filter(r => r.y >= bare.box.far - 1).length, 0);
    const left = input.model.barsById.left;
    left.restPills = [
      {
        "id": "l0",
        "start": left.restSpan.start,
        "end": left.restSpan.start + 300,
        "island": false
      }
    ];
    const carried = solveNow();
    compare(carried.ends[data.side].fillet, 26);
    compare(carried.footprint.filter(r => r.y >= carried.box.far - 1).length, 1);
  }

  // The box keeps to the room at its anchor: where its content doesn't reach an end that may join, that end stays at its limit and the box is no longer than up to it, though the room (content-free) runs to the join; where its content reaches the join, the box joins there
  function test_box_keeps_to_the_room_at_its_anchor() {
    const input = Fixtures.userBar4Solve();
    const solveWith = length => PlacementEngine.solve(Object.assign({}, input, {
        "request": Object.assign({}, input.request, {
          "edgeName": "left",
          "anchor": {
            "kind": "centre",
            "at": 400,
            "barId": ""
          },
          "content": {
            "length": length,
            "depth": 200
          }
        })
      }));
    const short = solveWith(1350);
    compare(short.room.along, 1375);
    compare(short.box.endJoined, false);
    compare([short.box.start, short.box.end], [52, 1374]);
    compare(short.rules.box, "anchorWithinRoom");
    const long = solveWith(2000);
    compare(long.box.endJoined, true);
    compare([long.box.start, long.box.end], [52, 1427]);
    compare(long.rules.box, "anchorWithinRoom");
  }

  // A detached toast's window reaches the screen edge on its slide side,
  // past what other programs reserve there, and its slot slides that far;
  // attached, its window keeps to the slot area and it doesn't slide
  function test_detached_toast_window_on_the_screen_edge() {
    const input = Fixtures.dockBottomLeftSolve();
    const solveAt = detached => PlacementEngine.solve(Object.assign({}, input, {
        "request": Object.assign({}, input.request, {
          "id": "t",
          "surface": "toast",
          "edgeName": "right",
          "anchor": {
            "kind": "end"
          },
          "detached": detached,
          "content": {
            "length": 200,
            "depth": 300
          }
        })
      }));
    const detached = solveAt({
      "distance": 0
    });
    compare(detached.slideEdge, {
      "edgeName": "right"
    });
    compare(detached.window.margins.right, -14);
    compare(detached.slideDistance, 20);
    compare(detached.slots.t.x, 2240);
    const attached = solveAt(null);
    compare(attached.window.margins.right, 0);
    compare(attached.slideDistance, 0);
  }

  // A detached box its host doesn't slide in (request.slides false) keeps its window's edge on its attach edge: no slide distance, its window margin that much further in, the box resting in the same place
  function test_window_on_the_attach_edge_when_it_doesnt_slide() {
    const input = Fixtures.userBar4Solve();
    const solveWith = extra => PlacementEngine.solve(Object.assign({}, input, {
        "model": Object.assign({}, input.model, {
          "edges": Object.assign({}, input.model.edges, {
            "right": Object.assign({}, input.model.edges.right, {
              "frame": 40,
              "reserved": 40,
              "frameLine": 40
            })
          })
        }),
        "env": Object.assign({}, input.env, {
          "gapsOut": Object.assign({}, input.env.gapsOut, {
            "right": 46
          })
        }),
        "request": Object.assign({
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
        }, extra)
      }));
    const slid = solveWith({});
    const still = solveWith({
      "slides": false
    });
    verify(slid.slideDistance > 0);
    compare(still.slideDistance, 0);
    fuzzyCompare(still.window.margins.right - slid.window.margins.right, slid.slideDistance, 1);
    compare(still.footprint, slid.footprint);
  }

  // A known origin gives the layer's own size: a deeper window on the bottom edge (two layers sharing their bottom edge) places the same footprint
  function test_known_origin_of_a_deeper_window() {
    const input = Fixtures.userBar4Solve();
    const width = input.env.screen.width;
    const solveAt = (y, height) => PlacementEngine.solve(Object.assign({}, input, {
        "request": {
          "id": "m",
          "surface": "edgeMenu",
          "edgeName": "bottom",
          "anchor": {
            "at": 400
          },
          "content": {
            "length": 300,
            "depth": 60
          },
          "origin": {
            "x": 0,
            "y": y,
            "width": width,
            "height": height,
            "known": true
          }
        }
      }));
    const first = solveAt(1000, 200);
    const second = solveAt(990, 210);
    compare(first.footprint, second.footprint);
  }

  // Over a fullscreen window the scene is the bare one: the model over an empty screen with the island gaps (not the windows' gaps), off fullscreen, answers the same but the bare rule; an edge surface there is held at distance 0 unless it asks for a hold of its own
  function test_bare_scene_replaces_the_bars() {
    const request = {
      "surface": "freeMenu",
      "edgeName": "",
      "content": {
        "length": 300,
        "depth": 200
      }
    };
    const withBars = Fixtures.userBar4FullscreenSolve();
    withBars.env = Object.assign({}, withBars.env, {
      "gapsOut": {
        "top": 31,
        "right": 31,
        "bottom": 31,
        "left": 31
      }
    });
    const without = Fixtures.userBar4FullscreenSolve();
    without.env = Object.assign({}, withBars.env, {
      "border": false,
      "gapsOut": withBars.env.islandGaps
    });
    without.model = PlacementEngine.model({
      "state": {
        "bars": [],
        "zones": [],
        "reported": {},
        "revealedById": {},
        "fullscreen": false,
        "overlayOpen": false
      },
      "env": without.env
    });
    for (const surface of ["freeMenu", "edgeMenu"]) {
      const asked = Object.assign({}, request, {
        "surface": surface,
        "edgeName": surface === "freeMenu" ? "" : "top",
        "anchor": {
          "kind": "start",
          "at": 400
        },
        "detached": {
          "distance": 0
        }
      });
      const bars = PlacementEngine.solve(Object.assign({}, withBars, {
        "request": Object.assign({}, withBars.request, asked)
      }));
      const empty = PlacementEngine.solve(Object.assign({}, without, {
        "request": Object.assign({}, without.request, asked)
      }));
      compare(Object.assign({}, bars, {
        "rules": null,
        "ends": null,
        "window": null
      }), Object.assign({}, empty, {
        "rules": null,
        "ends": null,
        "window": null
      }), surface);
      if (surface === "edgeMenu") {
        compare(bars.ends, empty.ends, surface);
        const heldAsked = Object.assign({}, asked);
        delete heldAsked.detached;
        const held = PlacementEngine.solve(Object.assign({}, withBars, {
          "request": Object.assign({}, withBars.request, heldAsked)
        }));
        compare(held, bars, surface + " held by default");
        compare(held.attach.detached, true, surface);
      }
      compare(bars.rules.ends, "edgesBareOverFullscreen", surface);
      compare(empty.rules.ends, null, surface);
    }
  }
}
