import QtQuick
import QtTest
import qs.components.methods
import qs.components.methods.bar
import qs.components.methods.chrome
import qs.components.methods.layer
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
    for (const path of ["slideEdge", "slots", "footprints", "box", "slideDistance", "footprint", "window"])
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
        "x": 1,
        "y": 1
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

  // An attached box's claim is its rest cut, which reads only its rest: its
  // joins from the rest box's own span (not the probe the drawn box sends
  // while its content has not loaded) and its place from the layer's offset to
  // the drawn window the cut carries (not the drawn window's margins, which
  // follow the drawn cut's joins). So the claim with the content not loaded is
  // the claim with the rows loaded, and both are the rest cut's modelled place
  // moved by the compositor's offset
  function test_attached_claim_reads_only_its_rest() {
    const input = Fixtures.pillTopLeftSolve();
    const edges = input.model.edges, screen = input.env.screen;
    const taken = side => edges[side].reserved + edges[side].menuZone + edges[side].foreign;
    const centre = 0.2 * screen.height;
    const padding = 17, restLength = 600 + padding * 2, depth = 300;
    const delta = {
      "x": 0,
      "y": 3
    };
    const spanOf = (length, probe) => {
      const start = probe ? centre - padding : Math.round(centre - length / 2);
      return {
        "start": start,
        "end": start + (probe ? padding * 2 : length),
        "centre": centre
      };
    };
    // the cut for a box `length` along with `rest` its joins' span, `origin` the layer
    const cutOf = (length, rest, origin) => Object.assign({}, input.request, {
        "id": "claim",
        "edgeName": "left",
        "anchor": {
          "kind": "centre",
          "at": Math.round(centre - length / 2) + length / 2,
          "barId": ""
        },
        "content": {
          "length": length,
          "depth": depth
        },
        "rest": rest,
        "origin": origin
      });
    const solveOf = request => PlacementEngine.solve(Object.assign({}, input, {
        "request": request
      }));
    const drawnOf = (length, rest) => solveOf(cutOf(length, rest, undefined));
    // the layer a window is, as the compositor arranges it: its anchors, margins and size in the screen less what each side keeps off
    const layerOf = window => {
      const keeps = side => window.exclusion === "normal" ? taken(side) : 0;
      return LayerArrange.place({
        "anchors": window.anchors,
        "margins": window.margins,
        "width": window.anchors.left && window.anchors.right ? 0 : window.size.width,
        "height": window.anchors.top && window.anchors.bottom ? 0 : window.size.height
      }, {
        "x": keeps("left"),
        "y": keeps("top"),
        "width": screen.width - keeps("left") - keeps("right"),
        "height": screen.height - keeps("top") - keeps("bottom")
      });
    };
    const loaded = drawnOf(restLength, spanOf(restLength, false));
    const unloaded = drawnOf(padding * 2 + 100, spanOf(padding * 2, true));
    verify(loaded.box.startJoined && !unloaded.box.startJoined, "the loaded box joins the top bar's pill, the unloaded does not");
    verify(loaded.window.margins.left !== unloaded.window.margins.left, "the drawn windows' margins follow their joins");
    // the rest cut over the layer of `drawn`, a compositor 3 px off the model
    const claimOf = (drawn, rest, withWindow) => {
      const layer = layerOf(drawn.window);
      return solveOf(cutOf(restLength, rest, Object.assign({
        "x": layer.x + delta.x,
        "y": layer.y + delta.y,
        "width": layer.width,
        "height": layer.height,
        "known": true
      }, withWindow ? {
        "window": drawn.window
      } : null))).footprint;
    };
    const rest = spanOf(restLength, false);
    const modelled = solveOf(cutOf(restLength, rest, undefined)).footprint;
    const expected = PopoutGeometry.offset(modelled, delta);
    compare(JSON.stringify(claimOf(unloaded, rest, true)), JSON.stringify(expected), "content not loaded");
    compare(JSON.stringify(claimOf(loaded, rest, true)), JSON.stringify(expected), "rows loaded");
    // the routes that read the drawn box differ, so a claim that took one would fail above
    verify(JSON.stringify(claimOf(unloaded, spanOf(padding * 2, true), true)) !== JSON.stringify(expected), "the probe's joins");
    verify(JSON.stringify(claimOf(unloaded, rest, false)) !== JSON.stringify(claimOf(loaded, rest, false)), "the drawn window's margins");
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
            "kind": "end",
            "position": 1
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

  // A toast stack on `fixture`'s scene as one set request (the host's: rows newest first, each toast's extent down the screen, the empty stack's `empty` and `next` rows while no toast stays, 10 apart detached, the slide edge asked once the stack shows): `rows` is `[id, extent]` pairs
  function toastSetSolve(c, rows, spacing, slideEdge) {
    const input = Fixtures[c.fixture + "Solve"]();
    const vertical = c.edge === "left" || c.edge === "right";
    input.request = Object.assign({}, Fixtures.toast3Solve().request, {
      "edgeName": c.edge,
      "anchor": {
        "kind": "start",
        "at": 0,
        "barId": "",
        "position": c.position
      },
      "content": {
        "rows": rows.map(([id, extent]) => ({
              "id": id,
              "length": vertical ? extent : 360,
              "depth": vertical ? 360 : extent
            }))
      },
      "detached": c.detached ? {
        "distance": 0
      } : null,
      "gap": c.gap,
      "spacing": spacing,
      "slideEdge": slideEdge
    });
    return input;
  }

  // Numbers to a millionth, so a share of a room (position 0.3) compares by the digits that matter
  function roundedOf(value) {
    return JSON.parse(JSON.stringify(value), (key, v) => typeof v === "number" ? Math.round(v * 1e6) / 1e6 : v);
  }

  function test_toast_slots_are_the_stack_data() {
    return [
      // recorded at a5299734 (ScreenEdgeManager, EdgePopout's dockZone, ToastStack, ToastItem, ToastMotion, LayerArrange, fed the logged scene of userBar4)
      // userBar4 · top edge · position 0 · detached
      {
        "tag": "userBar4 · top edge · position 0 · detached",
        "fixture": "userBar4",
        "edge": "top",
        "position": 0,
        "detached": true,
        "gap": null,
        "literal": JSON.parse('{"slideEdge":"left","emptyBox":{"x":20,"y":52,"width":360,"height":80},"emptyClaimFootprint":[{"x":20,"y":52,"width":360,"height":0}],"claimFootprint":[{"x":20,"y":52,"width":360,"height":480}],"members":{"t1":{"screenRect":{"x":20,"y":52,"width":360,"height":120},"hidden":{"x":-380,"y":0},"leave":{"tuck":false,"shift":{"x":-380,"y":0}}},"t2":{"screenRect":{"x":20,"y":182,"width":360,"height":80},"hidden":{"x":-380,"y":0},"leave":{"tuck":false,"shift":{"x":-380,"y":0}}},"t3":{"screenRect":{"x":20,"y":272,"width":360,"height":260},"hidden":{"x":-380,"y":0},"leave":{"tuck":false,"shift":{"x":-380,"y":0}}}}}')
      },
      // recorded at a5299734 (ScreenEdgeManager, EdgePopout's dockZone, ToastStack, ToastItem, ToastMotion, LayerArrange, fed the logged scene of userBar4)
      // userBar4 · top edge · position 0 · attached
      {
        "tag": "userBar4 · top edge · position 0 · attached",
        "fixture": "userBar4",
        "edge": "top",
        "position": 0,
        "detached": false,
        "gap": null,
        "literal": JSON.parse('{"slideEdge":"top","emptyBox":{"x":20,"y":52,"width":360,"height":80},"members":{"t1":{"screenRect":{"x":20,"y":52,"width":360,"height":120},"hidden":{"x":0,"y":-120},"leave":{"tuck":false,"shift":{"x":0,"y":-120}}},"t2":{"screenRect":{"x":20,"y":172,"width":360,"height":80},"hidden":{"x":0,"y":-80},"leave":{"tuck":true,"shift":{"x":0,"y":-40}}},"t3":{"screenRect":{"x":20,"y":252,"width":360,"height":260},"hidden":{"x":0,"y":-260},"leave":{"tuck":true,"shift":{"x":0,"y":-130}}}}}')
      },
      // recorded at a5299734 (ScreenEdgeManager, EdgePopout's dockZone, ToastStack, ToastItem, ToastMotion, LayerArrange, fed the logged scene of userBar4)
      // userBar4 · top edge · position 0.3 · detached
      {
        "tag": "userBar4 · top edge · position 0.3 · detached",
        "fixture": "userBar4",
        "edge": "top",
        "position": 0.3,
        "detached": true,
        "gap": null,
        "literal": JSON.parse('{"slideEdge":"top","emptyBox":{"x":668,"y":52,"width":360,"height":80},"emptyClaimFootprint":[{"x":668,"y":52,"width":360,"height":0}],"claimFootprint":[{"x":668,"y":52,"width":360,"height":480}],"members":{"t1":{"screenRect":{"x":668,"y":52,"width":360,"height":120},"hidden":{"x":0,"y":-172},"leave":{"tuck":false,"shift":{"x":0,"y":-172}}},"t2":{"screenRect":{"x":668,"y":182,"width":360,"height":80},"hidden":{"x":0,"y":-262},"leave":{"tuck":true,"shift":{"x":0,"y":-40}}},"t3":{"screenRect":{"x":668,"y":272,"width":360,"height":260},"hidden":{"x":0,"y":-532},"leave":{"tuck":true,"shift":{"x":0,"y":-130}}}}}')
      },
      // recorded at a5299734 (ScreenEdgeManager, EdgePopout's dockZone, ToastStack, ToastItem, ToastMotion, LayerArrange, fed the logged scene of userBar4)
      // userBar4 · top edge · position 0.3 · attached
      {
        "tag": "userBar4 · top edge · position 0.3 · attached",
        "fixture": "userBar4",
        "edge": "top",
        "position": 0.3,
        "detached": false,
        "gap": null,
        "literal": JSON.parse('{"slideEdge":"top","emptyBox":{"x":668,"y":52,"width":360,"height":80},"members":{"t1":{"screenRect":{"x":668,"y":52,"width":360,"height":120},"hidden":{"x":0,"y":-120},"leave":{"tuck":false,"shift":{"x":0,"y":-120}}},"t2":{"screenRect":{"x":668,"y":172,"width":360,"height":80},"hidden":{"x":0,"y":-80},"leave":{"tuck":true,"shift":{"x":0,"y":-40}}},"t3":{"screenRect":{"x":668,"y":252,"width":360,"height":260},"hidden":{"x":0,"y":-260},"leave":{"tuck":true,"shift":{"x":0,"y":-130}}}}}')
      },
      // recorded at a5299734 (ScreenEdgeManager, EdgePopout's dockZone, ToastStack, ToastItem, ToastMotion, LayerArrange, fed the logged scene of userBar4)
      // userBar4 · top edge · position 0.7 · detached
      {
        "tag": "userBar4 · top edge · position 0.7 · detached",
        "fixture": "userBar4",
        "edge": "top",
        "position": 0.7,
        "detached": true,
        "gap": null,
        "literal": JSON.parse('{"slideEdge":"top","emptyBox":{"x":1532,"y":52,"width":360,"height":80},"emptyClaimFootprint":[{"x":1532,"y":52,"width":360,"height":0}],"claimFootprint":[{"x":1532,"y":52,"width":360,"height":480}],"members":{"t1":{"screenRect":{"x":1532,"y":52,"width":360,"height":120},"hidden":{"x":0,"y":-172},"leave":{"tuck":false,"shift":{"x":0,"y":-172}}},"t2":{"screenRect":{"x":1532,"y":182,"width":360,"height":80},"hidden":{"x":0,"y":-262},"leave":{"tuck":true,"shift":{"x":0,"y":-40}}},"t3":{"screenRect":{"x":1532,"y":272,"width":360,"height":260},"hidden":{"x":0,"y":-532},"leave":{"tuck":true,"shift":{"x":0,"y":-130}}}}}')
      },
      // recorded at a5299734 (ScreenEdgeManager, EdgePopout's dockZone, ToastStack, ToastItem, ToastMotion, LayerArrange, fed the logged scene of userBar4)
      // userBar4 · top edge · position 0.7 · attached
      {
        "tag": "userBar4 · top edge · position 0.7 · attached",
        "fixture": "userBar4",
        "edge": "top",
        "position": 0.7,
        "detached": false,
        "gap": null,
        "literal": JSON.parse('{"slideEdge":"top","emptyBox":{"x":1532,"y":52,"width":360,"height":80},"members":{"t1":{"screenRect":{"x":1532,"y":52,"width":360,"height":120},"hidden":{"x":0,"y":-120},"leave":{"tuck":false,"shift":{"x":0,"y":-120}}},"t2":{"screenRect":{"x":1532,"y":172,"width":360,"height":80},"hidden":{"x":0,"y":-80},"leave":{"tuck":true,"shift":{"x":0,"y":-40}}},"t3":{"screenRect":{"x":1532,"y":252,"width":360,"height":260},"hidden":{"x":0,"y":-260},"leave":{"tuck":true,"shift":{"x":0,"y":-130}}}}}')
      },
      // recorded at a5299734 (ScreenEdgeManager, EdgePopout's dockZone, ToastStack, ToastItem, ToastMotion, LayerArrange, fed the logged scene of userBar4)
      // userBar4 · top edge · position 1 · detached
      {
        "tag": "userBar4 · top edge · position 1 · detached",
        "fixture": "userBar4",
        "edge": "top",
        "position": 1,
        "detached": true,
        "gap": null,
        "literal": JSON.parse('{"slideEdge":"right","emptyBox":{"x":2180,"y":52,"width":360,"height":80},"emptyClaimFootprint":[{"x":2180,"y":52,"width":360,"height":0}],"claimFootprint":[{"x":2180,"y":52,"width":360,"height":480}],"members":{"t1":{"screenRect":{"x":2180,"y":52,"width":360,"height":120},"hidden":{"x":380,"y":0},"leave":{"tuck":false,"shift":{"x":380,"y":0}}},"t2":{"screenRect":{"x":2180,"y":182,"width":360,"height":80},"hidden":{"x":380,"y":0},"leave":{"tuck":false,"shift":{"x":380,"y":0}}},"t3":{"screenRect":{"x":2180,"y":272,"width":360,"height":260},"hidden":{"x":380,"y":0},"leave":{"tuck":false,"shift":{"x":380,"y":0}}}}}')
      },
      // recorded at a5299734 (ScreenEdgeManager, EdgePopout's dockZone, ToastStack, ToastItem, ToastMotion, LayerArrange, fed the logged scene of userBar4)
      // userBar4 · top edge · position 1 · attached
      {
        "tag": "userBar4 · top edge · position 1 · attached",
        "fixture": "userBar4",
        "edge": "top",
        "position": 1,
        "detached": false,
        "gap": null,
        "literal": JSON.parse('{"slideEdge":"top","emptyBox":{"x":2180,"y":52,"width":360,"height":80},"members":{"t1":{"screenRect":{"x":2180,"y":52,"width":360,"height":120},"hidden":{"x":0,"y":-120},"leave":{"tuck":false,"shift":{"x":0,"y":-120}}},"t2":{"screenRect":{"x":2180,"y":172,"width":360,"height":80},"hidden":{"x":0,"y":-80},"leave":{"tuck":true,"shift":{"x":0,"y":-40}}},"t3":{"screenRect":{"x":2180,"y":252,"width":360,"height":260},"hidden":{"x":0,"y":-260},"leave":{"tuck":true,"shift":{"x":0,"y":-130}}}}}')
      },
      // recorded at a5299734 (ScreenEdgeManager, EdgePopout's dockZone, ToastStack, ToastItem, ToastMotion, LayerArrange, fed the logged scene of userBar4)
      // userBar4 · right edge · position 0 · detached
      {
        "tag": "userBar4 · right edge · position 0 · detached",
        "fixture": "userBar4",
        "edge": "right",
        "position": 0,
        "detached": true,
        "gap": null,
        "literal": JSON.parse('{"slideEdge":"right","emptyBox":{"x":2180,"y":52,"width":360,"height":80},"emptyClaimFootprint":[{"x":2180,"y":52,"width":360,"height":0}],"claimFootprint":[{"x":2180,"y":52,"width":360,"height":480}],"members":{"t1":{"screenRect":{"x":2180,"y":52,"width":360,"height":120},"hidden":{"x":380,"y":0},"leave":{"tuck":false,"shift":{"x":380,"y":0}}},"t2":{"screenRect":{"x":2180,"y":182,"width":360,"height":80},"hidden":{"x":380,"y":0},"leave":{"tuck":false,"shift":{"x":380,"y":0}}},"t3":{"screenRect":{"x":2180,"y":272,"width":360,"height":260},"hidden":{"x":380,"y":0},"leave":{"tuck":false,"shift":{"x":380,"y":0}}}}}')
      },
      // recorded at a5299734 (ScreenEdgeManager, EdgePopout's dockZone, ToastStack, ToastItem, ToastMotion, LayerArrange, fed the logged scene of userBar4)
      // userBar4 · right edge · position 0 · attached
      {
        "tag": "userBar4 · right edge · position 0 · attached",
        "fixture": "userBar4",
        "edge": "right",
        "position": 0,
        "detached": false,
        "gap": null,
        "literal": JSON.parse('{"slideEdge":"right","emptyBox":{"x":2186,"y":52,"width":360,"height":80},"members":{"t1":{"screenRect":{"x":2186,"y":52,"width":360,"height":120},"hidden":{"x":360,"y":0},"leave":{"tuck":false,"shift":{"x":360,"y":0}}},"t2":{"screenRect":{"x":2186,"y":172,"width":360,"height":80},"hidden":{"x":360,"y":0},"leave":{"tuck":false,"shift":{"x":360,"y":0}}},"t3":{"screenRect":{"x":2186,"y":252,"width":360,"height":260},"hidden":{"x":360,"y":0},"leave":{"tuck":false,"shift":{"x":360,"y":0}}}}}')
      },
      // recorded at a5299734 (ScreenEdgeManager, EdgePopout's dockZone, ToastStack, ToastItem, ToastMotion, LayerArrange, fed the logged scene of userBar4)
      // userBar4 · right edge · position 0.3 · detached
      {
        "tag": "userBar4 · right edge · position 0.3 · detached",
        "fixture": "userBar4",
        "edge": "right",
        "position": 0.3,
        "detached": true,
        "gap": null,
        "literal": JSON.parse('{"slideEdge":"right","emptyBox":{"x":2180,"y":462.4,"width":360,"height":80},"emptyClaimFootprint":[{"x":2180,"y":462.4,"width":360,"height":0}],"claimFootprint":[{"x":2180,"y":426.4,"width":360,"height":480}],"members":{"t1":{"screenRect":{"x":2180,"y":426.4,"width":360,"height":120},"hidden":{"x":380,"y":0},"leave":{"tuck":false,"shift":{"x":380,"y":0}}},"t2":{"screenRect":{"x":2180,"y":556.4,"width":360,"height":80},"hidden":{"x":380,"y":0},"leave":{"tuck":false,"shift":{"x":380,"y":0}}},"t3":{"screenRect":{"x":2180,"y":646.4,"width":360,"height":260},"hidden":{"x":380,"y":0},"leave":{"tuck":false,"shift":{"x":380,"y":0}}}}}')
      },
      // recorded at a5299734 (ScreenEdgeManager, EdgePopout's dockZone, ToastStack, ToastItem, ToastMotion, LayerArrange, fed the logged scene of userBar4)
      // userBar4 · right edge · position 0.3 · attached
      {
        "tag": "userBar4 · right edge · position 0.3 · attached",
        "fixture": "userBar4",
        "edge": "right",
        "position": 0.3,
        "detached": false,
        "gap": null,
        "literal": JSON.parse('{"slideEdge":"right","emptyBox":{"x":2186,"y":462.4,"width":360,"height":80},"members":{"t1":{"screenRect":{"x":2186,"y":426.4,"width":360,"height":120},"hidden":{"x":360,"y":0},"leave":{"tuck":false,"shift":{"x":360,"y":0}}},"t2":{"screenRect":{"x":2186,"y":546.4,"width":360,"height":80},"hidden":{"x":360,"y":0},"leave":{"tuck":false,"shift":{"x":360,"y":0}}},"t3":{"screenRect":{"x":2186,"y":626.4,"width":360,"height":260},"hidden":{"x":360,"y":0},"leave":{"tuck":false,"shift":{"x":360,"y":0}}}}}')
      },
      // recorded at a5299734 (ScreenEdgeManager, EdgePopout's dockZone, ToastStack, ToastItem, ToastMotion, LayerArrange, fed the logged scene of userBar4)
      // userBar4 · right edge · position 0.7 · detached
      {
        "tag": "userBar4 · right edge · position 0.7 · detached",
        "fixture": "userBar4",
        "edge": "right",
        "position": 0.7,
        "detached": true,
        "gap": null,
        "literal": JSON.parse('{"slideEdge":"right","emptyBox":{"x":2180,"y":929.5999999999999,"width":360,"height":80},"emptyClaimFootprint":[{"x":2180,"y":1009.5999999999999,"width":360,"height":0}],"claimFootprint":[{"x":2180,"y":565.5999999999999,"width":360,"height":480}],"members":{"t1":{"screenRect":{"x":2180,"y":925.5999999999999,"width":360,"height":120},"hidden":{"x":380,"y":0},"leave":{"tuck":false,"shift":{"x":380,"y":0}}},"t2":{"screenRect":{"x":2180,"y":835.5999999999999,"width":360,"height":80},"hidden":{"x":380,"y":0},"leave":{"tuck":false,"shift":{"x":380,"y":0}}},"t3":{"screenRect":{"x":2180,"y":565.5999999999999,"width":360,"height":260},"hidden":{"x":380,"y":0},"leave":{"tuck":false,"shift":{"x":380,"y":0}}}}}')
      },
      // recorded at a5299734 (ScreenEdgeManager, EdgePopout's dockZone, ToastStack, ToastItem, ToastMotion, LayerArrange, fed the logged scene of userBar4)
      // userBar4 · right edge · position 0.7 · attached
      {
        "tag": "userBar4 · right edge · position 0.7 · attached",
        "fixture": "userBar4",
        "edge": "right",
        "position": 0.7,
        "detached": false,
        "gap": null,
        "literal": JSON.parse('{"slideEdge":"right","emptyBox":{"x":2186,"y":929.5999999999999,"width":360,"height":80},"members":{"t1":{"screenRect":{"x":2186,"y":925.5999999999999,"width":360,"height":120},"hidden":{"x":360,"y":0},"leave":{"tuck":false,"shift":{"x":360,"y":0}}},"t2":{"screenRect":{"x":2186,"y":845.5999999999999,"width":360,"height":80},"hidden":{"x":360,"y":0},"leave":{"tuck":false,"shift":{"x":360,"y":0}}},"t3":{"screenRect":{"x":2186,"y":585.5999999999999,"width":360,"height":260},"hidden":{"x":360,"y":0},"leave":{"tuck":false,"shift":{"x":360,"y":0}}}}}')
      },
      // recorded at a5299734 (ScreenEdgeManager, EdgePopout's dockZone, ToastStack, ToastItem, ToastMotion, LayerArrange, fed the logged scene of userBar4)
      // userBar4 · right edge · position 1 · detached
      {
        "tag": "userBar4 · right edge · position 1 · detached",
        "fixture": "userBar4",
        "edge": "right",
        "position": 1,
        "detached": true,
        "gap": null,
        "literal": JSON.parse('{"slideEdge":"right","emptyBox":{"x":2180,"y":1340,"width":360,"height":80},"emptyClaimFootprint":[{"x":2180,"y":1420,"width":360,"height":0}],"claimFootprint":[{"x":2180,"y":940,"width":360,"height":480}],"members":{"t1":{"screenRect":{"x":2180,"y":1300,"width":360,"height":120},"hidden":{"x":380,"y":0},"leave":{"tuck":false,"shift":{"x":380,"y":0}}},"t2":{"screenRect":{"x":2180,"y":1210,"width":360,"height":80},"hidden":{"x":380,"y":0},"leave":{"tuck":false,"shift":{"x":380,"y":0}}},"t3":{"screenRect":{"x":2180,"y":940,"width":360,"height":260},"hidden":{"x":380,"y":0},"leave":{"tuck":false,"shift":{"x":380,"y":0}}}}}')
      },
      // recorded at a5299734 (ScreenEdgeManager, EdgePopout's dockZone, ToastStack, ToastItem, ToastMotion, LayerArrange, fed the logged scene of userBar4)
      // userBar4 · right edge · position 1 · attached
      {
        "tag": "userBar4 · right edge · position 1 · attached",
        "fixture": "userBar4",
        "edge": "right",
        "position": 1,
        "detached": false,
        "gap": null,
        "literal": JSON.parse('{"slideEdge":"right","emptyBox":{"x":2186,"y":1340,"width":360,"height":80},"members":{"t1":{"screenRect":{"x":2186,"y":1300,"width":360,"height":120},"hidden":{"x":360,"y":0},"leave":{"tuck":false,"shift":{"x":360,"y":0}}},"t2":{"screenRect":{"x":2186,"y":1220,"width":360,"height":80},"hidden":{"x":360,"y":0},"leave":{"tuck":false,"shift":{"x":360,"y":0}}},"t3":{"screenRect":{"x":2186,"y":960,"width":360,"height":260},"hidden":{"x":360,"y":0},"leave":{"tuck":false,"shift":{"x":360,"y":0}}}}}')
      },
      // recorded at a5299734 (ScreenEdgeManager, EdgePopout's dockZone, ToastStack, ToastItem, ToastMotion, LayerArrange, fed the logged scene of userBar4)
      // userBar4 · right edge · position 0.3 · detached · set gap 12
      {
        "tag": "userBar4 · right edge · position 0.3 · detached · set gap 12",
        "fixture": "userBar4",
        "edge": "right",
        "position": 0.3,
        "detached": true,
        "gap": 12,
        "literal": JSON.parse('{"slideEdge":"right","emptyBox":{"x":2174,"y":469,"width":360,"height":80},"emptyClaimFootprint":[{"x":2174,"y":469,"width":360,"height":0}],"claimFootprint":[{"x":2174,"y":433,"width":360,"height":480}],"members":{"t1":{"screenRect":{"x":2174,"y":433,"width":360,"height":120},"hidden":{"x":386,"y":0},"leave":{"tuck":false,"shift":{"x":386,"y":0}}},"t2":{"screenRect":{"x":2174,"y":563,"width":360,"height":80},"hidden":{"x":386,"y":0},"leave":{"tuck":false,"shift":{"x":386,"y":0}}},"t3":{"screenRect":{"x":2174,"y":653,"width":360,"height":260},"hidden":{"x":386,"y":0},"leave":{"tuck":false,"shift":{"x":386,"y":0}}}}}')
      }
    ];
  }

  // A toast stack's places are the host's at the base: its slide edge and the box a toast to come would take (the stack empty, `empty` then `next`), the claim of the stack held off its edge (empty and with three toasts), and each toast's slot, hidden shift and leave (rows of 120, 80 and 260, the slide edge held as picked), at positions along the edge, on the top and the right edge, detached and attached, and with a set gap. The literals are in screen px.
  function test_toast_slots_are_the_stack(c) {
    toastStackIs(c);
  }

  function toastStackIs(c) {
    const pick = PlacementEngine.solve(toastSetSolve(c, [["empty", 0], ["next", 80]], 0, null));
    compare(pick.slideEdge.edgeName, c.literal.slideEdge, "slide edge");
    compare(roundedOf(Fixtures.rectOf(pick.box)), roundedOf(c.literal.emptyBox), "the box of a toast to come");
    if (c.detached)
      compare(roundedOf(PlacementEngine.solve(toastSetSolve(c, [["empty", 0]], 0, null)).footprint), roundedOf(c.literal.emptyClaimFootprint), "the empty stack's claim");
    const set = PlacementEngine.solve(toastSetSolve(c, [["t1", 120], ["t2", 80], ["t3", 260]], 10, pick.slideEdge));
    for (const key of Object.keys(c.literal.members)) {
      const want = c.literal.members[key];
      compare(roundedOf(Fixtures.rectOf(set.slots[key])), roundedOf(want.screenRect), key + " slot");
      compare(roundedOf(set.footprints[key]), roundedOf([want.screenRect]), key + " footprint");
      compare(roundedOf(set.slots[key].hidden), roundedOf(want.hidden), key + " hidden");
      compare(roundedOf(set.slots[key].leave), roundedOf(want.leave), key + " leave");
    }
    compare(Object.keys(set.slots).length, 3);
    if (c.detached)
      compare(roundedOf(set.footprint), roundedOf(c.literal.claimFootprint), "the stack's claim");
  }

  // A toast stack beside a dock: only a dock on the stack's own edge is reached past, so on the bottom edge the left dock's band (50 px) keeps the stack's start clear (x 70 + the share of the room) and the bottom stack rests at its edge's inset (detached 14 + 6, attached 14). The numbers are worked by hand from the fixture's insets.
  function test_toast_slots_beside_a_dock_data() {
    return [
      // at a5299734 (before the dock rule): {"slideEdge":"bottom","emptyBox":{"x":703,"y":1280,"width":360,"height":80},"emptyClaimFootprint":[{"x":703,"y":1360,"width":360,"height":0}],"claimFootprint":[{"x":703,"y":880,"width":360,"height":480}],"members":{"t1":{"screenRect":{"x":703,"y":1240,"width":360,"height":120},"hiddenDistance":200,"hidden":{"x":0,"y":200},"leave":{"tuck":false,"shift":{"x":0,"y":200}}},"t2":{"screenRect":{"x":703,"y":1150,"width":360,"height":80},"hiddenDistance":290,"hidden":{"x":0,"y":290},"leave":{"tuck":true,"shift":{"x":0,"y":40}}},"t3":{"screenRect":{"x":703,"y":880,"width":360,"height":260},"hiddenDistance":560,"hidden":{"x":0,"y":560},"leave":{"tuck":true,"shift":{"x":0,"y":130}}}}}
      {
        "tag": "dockBottomLeft · bottom edge · position 0.3 · detached",
        "fixture": "dockBottomLeft",
        "edge": "bottom",
        "position": 0.3,
        "detached": true,
        "gap": null,
        "literal": JSON.parse('{"slideEdge":"bottom","emptyBox":{"x":703,"y":1340,"width":360,"height":80},"emptyClaimFootprint":[{"x":703,"y":1420,"width":360,"height":0}],"claimFootprint":[{"x":703,"y":940,"width":360,"height":480}],"members":{"t1":{"screenRect":{"x":703,"y":1300,"width":360,"height":120},"hidden":{"x":0,"y":140},"leave":{"tuck":false,"shift":{"x":0,"y":140}}},"t2":{"screenRect":{"x":703,"y":1210,"width":360,"height":80},"hidden":{"x":0,"y":230},"leave":{"tuck":true,"shift":{"x":0,"y":40}}},"t3":{"screenRect":{"x":703,"y":940,"width":360,"height":260},"hidden":{"x":0,"y":500},"leave":{"tuck":true,"shift":{"x":0,"y":130}}}}}')
      },
      // at a5299734 (before the dock rule): {"slideEdge":"bottom","emptyBox":{"x":668,"y":1346,"width":360,"height":80},"emptyClaimNote":"attached: the EdgePopout box's own (not the stack's)","members":{"t1":{"screenRect":{"x":668,"y":1306,"width":360,"height":120},"hiddenDistance":120,"hidden":{"x":0,"y":120},"leave":{"tuck":false,"shift":{"x":0,"y":120}}},"t2":{"screenRect":{"x":668,"y":1226,"width":360,"height":80},"hiddenDistance":80,"hidden":{"x":0,"y":80},"leave":{"tuck":true,"shift":{"x":0,"y":40}}},"t3":{"screenRect":{"x":668,"y":966,"width":360,"height":260},"hiddenDistance":260,"hidden":{"x":0,"y":260},"leave":{"tuck":true,"shift":{"x":0,"y":130}}}}}
      {
        "tag": "dockBottomLeft · bottom edge · position 0.3 · attached",
        "fixture": "dockBottomLeft",
        "edge": "bottom",
        "position": 0.3,
        "detached": false,
        "gap": null,
        "literal": JSON.parse('{"slideEdge":"bottom","emptyBox":{"x":703,"y":1346,"width":360,"height":80},"members":{"t1":{"screenRect":{"x":703,"y":1306,"width":360,"height":120},"hidden":{"x":0,"y":120},"leave":{"tuck":false,"shift":{"x":0,"y":120}}},"t2":{"screenRect":{"x":703,"y":1226,"width":360,"height":80},"hidden":{"x":0,"y":80},"leave":{"tuck":true,"shift":{"x":0,"y":40}}},"t3":{"screenRect":{"x":703,"y":966,"width":360,"height":260},"hidden":{"x":0,"y":260},"leave":{"tuck":true,"shift":{"x":0,"y":130}}}}}')
      }
    ];
  }

  function test_toast_slots_beside_a_dock(c) {
    toastStackIs(c);
  }

  function test_bar_popout_footprint_in_its_window_data() {
    return [
      // recorded at a5299734 (BarPopouts' members, EdgePlacement's request and answer, EdgeSurface over AttachedSurface's footprint, EdgeAttach's growth, fed the logged scene of pillTop)
      // pillTop top bar, pill p1, content 240 x 160
      {
        "tag": "pillTop top bar, pill p1, content 240 x 160",
        "fixture": "pillTop",
        "request": JSON.parse('{"id":"barPopout:top","surface":"barPopout","screenName":"DP-1","edgeName":"top","anchor":{"kind":"centre","at":203,"barId":"top"},"content":{"length":274,"depth":194},"rest":{"start":66,"end":340,"centre":203},"follow":"opener","detached":null,"slides":true,"origin":{"x":0,"y":0,"width":0,"height":0,"known":true},"growth":{"anchorStart":163,"anchorLength":80,"openLength":0,"maxLength":0}}'),
        "literal": JSON.parse('{"claimFootprint":[{"x":13,"y":38,"width":327,"height":194},{"x":340,"y":38,"width":26,"height":26.5},{"x":13,"y":231.5,"width":26.5,"height":26.5},{"x":13,"y":37,"width":353,"height":1}],"anchors":{"top":true,"bottom":false,"left":true,"right":true},"growth":{"direction":"down","pinned":null},"alongStart":13}')
      },
      // recorded at a5299734 (BarPopouts' members, EdgePlacement's request and answer, EdgeSurface over AttachedSurface's footprint, EdgeAttach's growth, fed the logged scene of pillTopLeft)
      // pillTopLeft left bar, pill l1, content 240 x 160
      {
        "tag": "pillTopLeft left bar, pill l1, content 240 x 160",
        "fixture": "pillTopLeft",
        "request": JSON.parse('{"id":"barPopout:left","surface":"barPopout","screenName":"DP-1","edgeName":"left","anchor":{"kind":"centre","at":553,"barId":"left"},"content":{"length":194,"depth":274},"rest":{"start":456,"end":650,"centre":553},"follow":"opener","detached":null,"slides":true,"origin":{"x":0,"y":0,"width":0,"height":0,"known":true},"growth":{"anchorStart":513,"anchorLength":80,"openLength":0,"maxLength":0}}'),
        "literal": JSON.parse('{"claimFootprint":[{"x":38,"y":456,"width":274,"height":194},{"x":38,"y":430,"width":26.5,"height":26},{"x":38,"y":650,"width":26.5,"height":26},{"x":37,"y":430,"width":1,"height":246}],"anchors":{"top":true,"bottom":true,"left":true,"right":false},"growth":{"direction":"down","pinned":540},"alongStart":13}')
      },
      // recorded at a5299734 (BarPopouts' members, EdgePlacement's request and answer, EdgeSurface over AttachedSurface's footprint, EdgeAttach's growth, fed the logged scene of pillTopLeft)
      // pillTopLeft left bar, pill l1, content 240 x 160 growing to 500 (open: the length latched)
      {
        "tag": "pillTopLeft left bar, pill l1, content 240 x 160 growing to 500 (open: the length latched)",
        "fixture": "pillTopLeft",
        "request": JSON.parse('{"id":"barPopout:left","surface":"barPopout","screenName":"DP-1","edgeName":"left","anchor":{"kind":"centre","at":553,"barId":"left"},"content":{"length":194,"depth":274},"rest":{"start":456,"end":650,"centre":553},"follow":"opener","detached":null,"slides":true,"origin":{"x":0,"y":0,"width":0,"height":0,"known":true},"growth":{"anchorStart":513,"anchorLength":80,"openLength":194,"maxLength":534}}'),
        "literal": JSON.parse('{"claimFootprint":[{"x":38,"y":456,"width":274,"height":194},{"x":38,"y":430,"width":26.5,"height":26},{"x":38,"y":650,"width":26.5,"height":26},{"x":37,"y":430,"width":1,"height":246}],"anchors":{"top":true,"bottom":true,"left":true,"right":false},"growth":{"direction":"down","pinned":443},"alongStart":13}')
      },
      // recorded at a5299734 (BarPopouts' members, EdgePlacement's request and answer, EdgeSurface over AttachedSurface's footprint, EdgeAttach's growth, fed the logged scene of pillTopLeft)
      // pillTopLeft left bar, anchor off the pill at 1100 (between pills), content 240 x 160 growing to 500 (open: the length latched)
      {
        "tag": "pillTopLeft left bar, anchor off the pill at 1100 (between pills), content 240 x 160 growing to 500 (open: the length latched)",
        "fixture": "pillTopLeft",
        "request": JSON.parse('{"id":"barPopout:left","surface":"barPopout","screenName":"DP-1","edgeName":"left","anchor":{"kind":"centre","at":1153,"barId":"left"},"content":{"length":194,"depth":274},"rest":{"start":1056,"end":1250,"centre":1153},"follow":"opener","detached":null,"slides":true,"origin":{"x":0,"y":0,"width":0,"height":0,"known":true},"growth":{"anchorStart":1113,"anchorLength":80,"openLength":194,"maxLength":534}}'),
        "literal": JSON.parse('{"claimFootprint":[{"x":13,"y":1056,"width":274,"height":194},{"x":13,"y":1030,"width":26.5,"height":26},{"x":13,"y":1250,"width":26.5,"height":26}],"anchors":{"top":true,"bottom":true,"left":true,"right":false},"growth":{"direction":"up","pinned":1237},"alongStart":13}')
      }
    ];
  }

  // A bar popout's claim is its footprint at rest, solved in the window it draws in: the box's rects on the screen (its pill's fillets, the backfill row) at the bar's own layer (the layer's rect `known` at the screen's origin), the window anchored on its edge and both ends as the host's own, the growth it keeps as it opened. The literals are in screen px but the growth's (host px, `alongStart` less)
  function test_bar_popout_footprint_in_its_window(c) {
    const input = Fixtures[c.fixture + "Solve"]();
    input.request = c.request;
    const result = PlacementEngine.solve(input);
    compare(roundedOf(result.footprint), roundedOf(c.literal.claimFootprint), "the claim");
    compare(result.window.anchors, c.literal.anchors, "the window's anchors");
    compare(result.growth.direction, c.literal.growth.direction, "growth");
    if (c.literal.growth.pinned === null)
      verify(isNaN(result.growth.pinned), "growth pinned is NaN");
    else
      compare(result.growth.pinned - c.literal.alongStart, c.literal.growth.pinned, "growth pinned");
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

  // A submenu's request over `input` (its parent's answer, as the adapter's `asParent` builds it): its box starts `offset` px below the parent's top
  function submenuOf(input, parent, offset, extra) {
    return Object.assign({}, input, {
      "request": Object.assign({
        "id": "s/submenu",
        "surface": "submenu",
        "screenName": input.request.screenName,
        "edgeName": "",
        "anchor": {
          "kind": "start",
          "at": parent.box.y + offset,
          "barId": ""
        },
        "content": {
          "length": 120,
          "depth": 150
        },
        "parent": {
          "box": parent.box,
          "edgeName": parent.slideEdge.edgeName,
          "ends": parent.ends,
          "attach": parent.attach,
          "side": null
        }
      }, extra)
    });
  }

  // A submenu's claim is the rects its surface covers (SurfaceRects.footprintOf, at rest): joined at a top parent's bar side, beside a right-edge parent, and switching in place to a sibling's (its claim is already where it comes to rest).
  // The `side` and `footprint` literals were recorded at c6b6b106 (the submenu side, place and join code and AttachedSurface's footprint as SubPopout fed them): the host's path run in the parent's window px, its window origin added back to give screen px
  function test_submenu_footprint_is_the_outline() {
    const top = Fixtures.submenuRightSolve();
    const edge = Fixtures.userBar4Solve();
    edge.request = Object.assign({}, edge.request, {
      "edgeName": "right",
      "anchor": {
        "kind": "start",
        "at": 300,
        "barId": ""
      }
    });
    const side = root.submenuOf(edge, PlacementEngine.solve(edge), 40, {});
    const cases = {
      "joined at a bar side": {
        "input": top,
        "side": "right",
        "footprint": [
          {
            "x": 1472,
            "y": 38,
            "width": 150,
            "height": 200
          },
          {
            "x": 1471,
            "y": 38,
            "width": 1,
            "height": 200
          }
        ]
      },
      "beside a right edge": {
        "input": side,
        "side": "left",
        "footprint": [
          {
            "x": 2098,
            "y": 300,
            "width": 150,
            "height": 200
          },
          {
            "x": 2248,
            "y": 300,
            "width": 1,
            "height": 200
          }
        ]
      },
      "switching in place": {
        "input": Object.assign({}, top, {
          "request": Object.assign({}, top.request, {
            "anchor": {
              "kind": "start",
              "at": top.request.anchor.at + 90,
              "barId": ""
            }
          })
        }),
        "side": "right",
        "footprint": [
          {
            "x": 1472,
            "y": 118,
            "width": 150,
            "height": 120
          },
          {
            "x": 1472,
            "y": 92,
            "width": 26.5,
            "height": 26
          },
          {
            "x": 1471,
            "y": 92,
            "width": 1,
            "height": 146
          }
        ]
      }
    };
    for (const tag of Object.keys(cases)) {
      const result = PlacementEngine.solve(cases[tag].input);
      compare(result.side, cases[tag].side, tag);
      compare(result.footprint, cases[tag].footprint, tag);
    }
  }

  // The submenu's place is today's, for a parent on a pill, one longer than the side (it stretches the parent's: bottom 100), a merged parent on a pill bar (off the pill: no own extent, the border's stroke) and a left edge's parent.
  // The literals were recorded at c6b6b106 (the submenu side, place and join code and AttachedSurface's footprint as SubPopout and EdgePlacement fed them): the host's path run in the parent's window px, the window's origin added back to its y numbers (its join numbers were fed in screen px along the edge)
  function test_submenu_place_is_today() {
    const input = Fixtures.submenuRightSolve();
    const merged = JSON.parse(JSON.stringify(input));
    merged.request.parent.box.onPill = false;
    merged.request.parent.box.pill = null;
    merged.request.parent.box.stretch = null;
    const longer = JSON.parse(JSON.stringify(input));
    longer.request.content.length = 300;
    const edge = Fixtures.userBar4Solve();
    const left = root.submenuOf(edge, PlacementEngine.solve(edge), 40, {});
    const cases = {
      "longer than the side": {
        "input": longer,
        "start": 38,
        "end": 338,
        "startFlush": false,
        "endFlush": true,
        "fillet": false,
        "at": 1622,
        "top": 0,
        "bottom": 100
      },
      "on a pill": {
        "input": input,
        "start": 38,
        "end": 238,
        "startFlush": false,
        "endFlush": true,
        "fillet": false,
        "at": 1622,
        "top": 0,
        "bottom": 0
      },
      "merged, off the pill": {
        "input": merged,
        "start": 38,
        "end": 238,
        "startFlush": false,
        "endFlush": true,
        "fillet": true,
        "at": null,
        "top": 0,
        "bottom": 0
      },
      "a left edge's parent": {
        "input": left,
        "start": 52,
        "end": 252,
        "startFlush": true,
        "endFlush": true,
        "fillet": null,
        "at": null,
        "top": 0,
        "bottom": 0
      }
    };
    for (const tag of Object.keys(cases)) {
      const want = cases[tag];
      const result = PlacementEngine.solve(want.input);
      compare(result.box.start, want.start, tag);
      compare(result.box.end, want.end, tag);
      compare(result.box.startFlush, want.startFlush, tag);
      compare(result.box.endFlush, want.endFlush, tag);
      compare(result.join?.fillet ?? null, want.fillet, tag);
      compare(result.join?.at ?? null, want.at, tag);
      compare(result.parentStretch.top, want.top, tag);
      compare(result.parentStretch.bottom, want.bottom, tag);
    }
    // Off the pill the join has no own extent or pill of its own
    const off = PlacementEngine.solve(merged);
    compare(off.join.stretch, null);
    compare(off.join.pill, null);
    compare(off.join.own, null);
  }

  // Beside another program's bar (reported 70, ours 40: 30 px of theirs) a top edge's parent sits that much further down, and the submenu's claim, joined at its top, with it: it moves by exactly what the parent's box did, its numbers screen px from the parent's rect, no shift counted twice
  function test_submenu_footprint_beside_other_programs() {
    const solveAt = reported => {
      const fixture = Fixtures.hypr();
      fixture.reported.top = reported;
      const input = Fixtures.modelInput(fixture);
      const asked = {
        "request": {
          "id": "s",
          "surface": "edgePopout",
          "screenName": fixture.screenName,
          "edgeName": "top",
          "anchor": {
            "kind": "start",
            "at": 100,
            "barId": ""
          },
          "content": {
            "length": 200,
            "depth": 300
          },
          "follow": "edge",
          "detached": null
        },
        "model": PlacementEngine.model(input),
        "prev": null,
        "env": input.env,
        "tuning": PlacementEngine.tuning
      };
      const parent = PlacementEngine.solve(asked);
      return {
        "parent": parent,
        "result": PlacementEngine.solve(root.submenuOf(asked, parent, 0, {}))
      };
    };
    const near = solveAt(40);
    const beside = solveAt(70);
    compare(near.result.problems, []);
    compare(beside.result.problems, []);
    const moved = beside.parent.box.y - near.parent.box.y;
    compare(moved, 30);
    compare(beside.result.footprint.length, near.result.footprint.length);
    for (let i = 0; i < near.result.footprint.length; i++) {
      compare(beside.result.footprint[i].x, near.result.footprint[i].x, "rect " + i);
      compare(beside.result.footprint[i].y - near.result.footprint[i].y, moved, "rect " + i);
    }
  }

  // A free menu's submenu: its parent is read on the edge the menu slides from, detached, so nothing joins and the ends are the side's: a submenu longer than the side of a menu sliding from the bottom hangs up past its top, and beside one sliding from the right it hangs toward the screen's middle
  function test_submenu_of_a_free_menu() {
    const input = Fixtures.userBar4Solve();
    const parentOf = opener => PlacementEngine.solve(Object.assign({}, input, {
        "request": Object.assign({}, input.request, {
          "surface": "freeMenu",
          "edgeName": "",
          "opener": opener,
          "content": {
            "length": 300,
            "depth": 100
          }
        })
      }));
    for (const opener of [
      {
        "x": 600,
        "y": 0,
        "width": 40,
        "height": 30,
        "edgeName": "bottom"
      },
      {
        "x": 0,
        "y": 900,
        "width": 30,
        "height": 40,
        "edgeName": "right"
      }
    ]) {
      const parent = parentOf(opener);
      const tall = {
        "length": 400,
        "depth": 150
      };
      const result = PlacementEngine.solve(root.submenuOf(input, parent, 0, {
        "content": tall
      }));
      const tag = opener.edgeName;
      compare(parent.slideEdge.edgeName, opener.edgeName, tag);
      compare(result.join, null, tag);
      verify(result.ends.start.outcome !== "join" && result.ends.end.outcome !== "join", tag);
      verify(result.box.end - result.box.start >= tall.length, tag);
      // Longer than the side, it hangs past its top where `growsUp`: a bottom slide's always, a right one's on the screen's lower half
      const hangs = result.box.start < parent.box.y;
      verify(hangs, tag + ": box " + JSON.stringify(result.box) + " parent " + JSON.stringify(parent.box));
    }
  }

  // A submenu's pill reach as drawn (SurfaceDrawn.pillStretchOf over `result.join`): the parent's pill carried out toward its wall, empty only without a join stretch, the own extent where the submenu hasn't started out (progress 0), no gate on the parent's progress
  function test_submenu_reach_as_drawn() {
    const drawn = Fixtures.submenuRightDrawn();
    const result = drawn.result;
    const own = result.join.own;
    const pill = result.join.pill;
    const parentBox = Fixtures.submenuRightSolve().request.parent.box;
    const stretched = parentBox.stretch ?? parentBox.pill;
    compare(pill.id, parentBox.pill.id);
    compare(own, {
      "start": stretched.start,
      "end": stretched.end ?? stretched.start + stretched.length
    });
    const travel = result.box.far - result.box.attachAt;
    const at = motion => PlacementEngine.drawn(Object.assign({}, drawn, {
        "motion": Object.assign({
          "gliding": {}
        }, motion)
      }));
    const out = at({
      "progress": 0,
      "parent": {
        "progress": 1
      }
    });
    compare(out.contacts, []);
    compare(out.stretch.length, 1);
    compare(out.stretch[0].end, Math.round(own.end - pill.start));
    verify(out.stretch[0].endSquare);
    const half = at({
      "progress": 0.5,
      "parent": {
        "progress": 1
      }
    });
    compare(half.stretch[0].end, Math.round(Math.max(own.end, result.join.at - 0.5 * travel) - pill.start));
    const full = at({
      "progress": 1,
      "parent": {
        "progress": 1
      }
    });
    const parentOut = at({
      "progress": 1,
      "parent": {
        "progress": 0
      }
    });
    compare(parentOut.contacts, []);
    compare(parentOut.stretch, full.stretch);
    compare(full.stretch[0].end, Math.round(result.join.at - pill.start));
    // Beside a parent end that runs flush, a filleted join lies past the own extent even a travel back from its rest: at progress 0 the stretch still ends at the own extent
    const flush = {
      "result": {
        "side": "right",
        "attach": {
          "barId": "top"
        },
        "box": {
          "attachAt": 200,
          "far": 250
        },
        "ends": result.ends,
        "join": {
          "fillet": true,
          "at": 302,
          "stretch": {
            "index": 0,
            "start": 100,
            "end": 302,
            "startSquare": false,
            "endSquare": false,
            "startJoined": false,
            "endJoined": false
          },
          "pill": {
            "id": "p1",
            "start": 100,
            "length": 100
          },
          "own": {
            "start": 100,
            "end": 200
          }
        }
      },
      "state": drawn.state
    };
    const flushAt = progress => PlacementEngine.drawn(Object.assign({}, flush, {
        "motion": {
          "progress": progress,
          "parent": {
            "progress": 1
          },
          "gliding": {}
        }
      })).stretch[0].end;
    compare(flushAt(0), 100);
    compare(flushAt(0.5), 177);
    compare(flushAt(1), 202);
    // The join's one contact is on the parent's bar: the edge the child's `drawn` state names is the one it grows from, and its sink the parent's bar
    const joined = at({
      "progress": 1,
      "parent": {
        "progress": 1
      }
    });
    compare(joined.contacts.length, 1);
    compare(joined.contacts[0].edgeName, "top");
    compare(joined.contacts[0].outcome, "join");
    compare(joined.contacts[0].sinkId, "top");
    compare(result.ends.start.sinkId, "top");
    compare(result.ends.end.sinkId, null);
  }

  // A submenu joins its parent's bar at the parent's attach line, not at the near side of the parent's rect: a bar popout on a pill bar at radius 30 (connector gap 60) with 20 deep content starts its rect `lead` past that line, and the submenu's joined start is the line itself
  function test_submenu_joins_at_the_attach_line() {
    const fixture = Fixtures.pillTop();
    fixture.over.env = Object.assign({}, fixture.over.env, {
      "radius": 30
    });
    const model = Fixtures.modelInput(fixture);
    const asked = {
      "request": {
        "id": "s",
        "surface": "barPopout",
        "screenName": fixture.screenName,
        "edgeName": "top",
        "anchor": {
          "kind": "start",
          "at": 200,
          "barId": "top"
        },
        "content": {
          "length": 300,
          "depth": 20
        },
        "follow": "opener",
        "detached": null
      },
      "model": PlacementEngine.model(model),
      "prev": null,
      "env": model.env,
      "tuning": PlacementEngine.tuning
    };
    const parent = PlacementEngine.solve(asked);
    verify(parent.box.y - parent.box.attachAt > 0, "the parent's rect lies past its attach line: " + JSON.stringify(parent.box));
    const result = PlacementEngine.solve(root.submenuOf(asked, parent, 0, {}));
    verify(result.box.startJoined);
    compare(result.box.start, parent.box.attachAt);
  }

  // Opened from an item below the parent's bar side, the box doesn't reach it: nothing joins (no join, no stretch drawn), though the end still reads the bar side
  function test_submenu_below_the_bar_side() {
    const input = Fixtures.submenuRightSolve();
    const parent = input.request.parent.box;
    const asked = Object.assign({}, input, {
      "request": Object.assign({}, input.request, {
        "anchor": {
          "kind": "start",
          "at": parent.y + 100,
          "barId": ""
        }
      })
    });
    const result = PlacementEngine.solve(asked);
    verify(!result.box.startJoined, "the box is clear of the bar side");
    compare(result.join, null);
    compare(result.parentStretch.joined, false);
    compare(result.ends.start.outcome, "join");
    const drawn = PlacementEngine.drawn({
      "result": result,
      "motion": {
        "progress": 1,
        "parent": {
          "progress": 1
        },
        "gliding": {}
      },
      "state": Fixtures.submenuRightDrawn().state
    });
    compare(drawn.stretch, []);
  }

  // `room` is the room beside the parent on the preferred side, the same whatever the content: PL-46's content runs past it and the box opens on the other side, the room stays the right one's
  function test_submenu_room_beside_the_preferred_side() {
    const input = Fixtures.submenuRightSolve();
    const deep = Object.assign({}, input, {
      "request": Object.assign({}, input.request, {
        "content": {
          "length": 120,
          "depth": 1130
        }
      })
    });
    const result = PlacementEngine.solve(deep);
    const bare = PlacementEngine.solve(Object.assign({}, deep, {
      "request": Object.assign({}, deep.request, {
        "content": null
      })
    }));
    compare(result.side, "left");
    compare(result.room, bare.room);
    const edges = input.model.edges;
    const parent = input.request.parent.box;
    compare(result.room.across, input.env.screen.width - edges.right.reserved - edges.right.menuZone - parent.x - parent.width);
  }

  // A nested submenu's fixture: its parent's submenu opens right, joined at its start, its box centre past 0.55 of the x span; its right has room for 200 deep and not for 1000, its left for 1000; its child, 120 long beside the parent's top, starts at 118, flush with the parent's end, read as a side-edge parent: the parent is joined at its start only, so the child's start is not free and its end is; 90 where neither is (the unknown-edge branch)
  function test_nested_submenu_fixture() {
    const input = Fixtures.nestedSubmenuSolve();
    const parent = input.request.parent;
    const edges = input.model.edges;
    const start = edges.left.reserved + edges.left.menuZone;
    const end = input.env.screen.width - edges.right.reserved - edges.right.menuZone;
    compare(parent.side, "right");
    verify(parent.box.startJoined);
    verify(!parent.box.endJoined);
    verify(parent.box.x + parent.box.width / 2 > start + 0.55 * (end - start));
    verify(parent.box.x + parent.box.width + 200 <= end);
    verify(parent.box.x + parent.box.width + 1000 > end);
    verify(parent.box.x - 1000 >= start);
    compare(PlacementEngine.solve(input).box.start, 118);
  }

  // A submenu's parent that is a submenu is read as a side-edge parent: on a chain whose first submenu opens right with its box centre below 0.55 of the x span (both preferences agree), the whole answer is the one for the same request under a parent on the left edge
  function test_submenu_parent_is_a_side_edge_parent() {
    const input = Fixtures.nestedSubmenuSolve();
    const parent = input.request.parent;
    const shifted = Object.assign({}, parent.box, {
      "x": parent.box.x - 300
    });
    const asSubmenu = Object.assign({}, input, {
      "request": Object.assign({}, input.request, {
        "parent": Object.assign({}, parent, {
          "box": shifted
        })
      })
    });
    const asSideEdge = Object.assign({}, input, {
      "request": Object.assign({}, input.request, {
        "parent": Object.assign({}, parent, {
          "box": shifted,
          "edgeName": "left",
          "side": null
        })
      })
    });
    const answer = PlacementEngine.solve(asSubmenu);
    compare(answer.side, "right");
    compare(answer, PlacementEngine.solve(asSideEdge));
  }

  // Each level continues its parent's side: a third level opens right where it fits, left once its content is too deep there
  function test_submenu_levels_continue() {
    const input = Fixtures.nestedSubmenuSolve();
    const second = PlacementEngine.solve(input);
    const third = depth => Object.assign({}, input, {
        "request": Object.assign({}, input.request, {
          "content": {
            "length": 120,
            "depth": depth
          },
          "parent": {
            "box": second.box,
            "edgeName": "",
            "ends": second.ends,
            "attach": second.attach,
            "side": second.side
          }
        })
      });
    compare(second.side, "right");
    compare(PlacementEngine.solve(third(200)).side, "right");
    compare(PlacementEngine.solve(third(1000)).side, "left");
  }

  // A box mid-pill carries the ends it needs itself beside the union with its pill: filleted at both, each its fillet's reach past the box
  function test_stretch_carries_the_boxs_own_ends() {
    const stretch = PlacementEngine.solve(Fixtures.pillTopMidSolve()).box.stretch;
    compare([stretch.start, stretch.end], [1113, 1525]);
    compare([stretch.startNeeded, stretch.endNeeded], [1121, 1525]);
  }

  // A box kept whole (pushed back from a limit or cut to its room) keeps its place while its pill glides under it: its cover stays, and the pill drawn 10 px on grows back 2 px to the kept box's reach 1121, 8 inside the rest pill's start 1113
  function test_kept_box_keeps_its_place_under_a_gliding_pill() {
    const drawn = Fixtures.pillTopMidDrawn();
    const kept = "boxKeepsEnds";
    drawn.result.attach.glide.boxRestShift = {
      "value": 0,
      "start": 0,
      "end": 0,
      "rules": {
        "value": kept,
        "start": kept,
        "end": kept
      }
    };
    const rest = PlacementEngine.drawn(drawn);
    const gliding = PlacementEngine.drawn(Object.assign({}, drawn, {
      "motion": {
        "progress": 1,
        "gliding": {
          "section:left": {
            "start": 1110,
            "length": 400
          }
        }
      }
    }));
    compare(gliding.anchorShift.value, 0);
    compare(gliding.anchorShift.start, 0);
    compare(gliding.anchorShift.end, 0);
    compare(gliding.anchorShift.anchor, 10);
    compare(gliding.cover, rest.cover);
    compare([gliding.stretch[0].start, gliding.stretch[0].end], [8, 412]);
    compare([rest.stretch[0].start, rest.stretch[0].end], [0, 412]);
  }
}
