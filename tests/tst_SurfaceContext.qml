import QtQuick
import QtTest
import qs.components.methods
import qs.components.methods.placement
import qs.components.methods.chrome
import "flat/SurfaceContext.js" as Rows

TestCase {
  id: test
  name: "SurfaceContext"

  // overBars' contract rows (tests/flat/SurfaceContext.js)
  EngineRows {
    id: rows
    testCase: test
    facade: SurfaceContext
    rows: Rows.rows
  }

  function test_rows_data() {
    return rows.data();
  }

  function test_rows(data) {
    rows.run(data);
  }

  // An enriched bar, as far as SurfaceContext reads it
  function bar(background) {
    return {
      "kind": background,
      "solid": background === "solid",
      "pills": background === "pills",
      "island": background === "island" || background === "islandPills"
    };
  }

  readonly property var surface: ({
      "held": false,
      "detached": false,
      "ownIsland": false,
      "ownEndHeld": false,
      "stroke": 2
    })

  // Every perpendicular edge, border on and off: what an end meets, and
  // what that makes it for an attached surface. One row per intersection,
  // the same for bar popouts, edge popouts, docks and submenus alike.
  function test_end_kinds_data() {
    const rows = [];
    const expect = [[null, ["border", "bare"]], ["solid", ["border", "solidStroke"]], ["pills", ["pillBar", "pillBar"]], ["none", ["wall", "wall"]], ["island", ["wall", "wall"]], ["islandPills", ["wall", "wall"]]];
    for (const [background, kinds] of expect) {
      [true, false].forEach((border, i) => rows.push({
          "tag": `${background ?? "no bar"}, border ${border ? "on" : "off"}`,
          "bar": background ? bar(background) : null,
          "border": border,
          "kind": kinds[i]
        }));
    }
    return rows;
  }
  function test_end_kinds(data) {
    const e = SurfaceContext.endKind({
      "border": data.border,
      "bar": data.bar
    });
    compare(e.kind, data.kind);
    compare(e.joinable, data.kind !== "wall");
    const end = SurfaceContext.end(e, surface);
    compare(end.joins, data.kind !== "wall");
    compare(end.wall, data.kind === "wall");
    compare(end.straight, data.kind === "bare");
    compare(end.strokeInset, data.kind === "wall" || data.kind === "bare" ? 0 : 2);
    compare(end.sink, {
      "border": "border",
      "bare": null,
      "solidStroke": "solid",
      "pillBar": "pillBar",
      "wall": null
    }[data.kind]);
  }

  function test_menu_strip_is_a_wall() {
    compare(SurfaceContext.endKind({
      "border": true,
      "bar": null,
      "menuZone": 40
    }).kind, "wall");
  }

  // Held, detached or on an island, no end joins (each host once gated
  // this differently); only a held surface has no walls (it keeps its
  // gaps), nor an island at a bar its own end is held clear of
  function test_nothing_joins_data() {
    return [
      {
        "tag": "held",
        "s": {
          "held": true
        },
        "wall": false
      },
      {
        "tag": "detached",
        "s": {
          "detached": true
        },
        "wall": true
      },
      {
        "tag": "island",
        "s": {
          "ownIsland": true
        },
        "wall": true
      },
      {
        "tag": "island, end held",
        "s": {
          "ownIsland": true,
          "ownEndHeld": true
        },
        "wall": false
      }
    ];
  }
  function test_nothing_joins(data) {
    const s = Object.assign({}, surface, data.s);
    for (const background of [null, "solid", "pills"]) {
      const end = SurfaceContext.end(SurfaceContext.endKind({
        "border": true,
        "bar": background ? bar(background) : null
      }), s);
      verify(!end.joins, `${background} joins`);
      compare(end.strokeInset, 0);
      compare(end.sink, null);
    }
    const wall = SurfaceContext.end(SurfaceContext.endKind({
      "border": true,
      "bar": bar("none")
    }), s);
    compare(wall.wall, data.wall);
  }

  function test_margins() {
    // gap 48, stroke 2, radius 24
    compare(SurfaceContext.ownFilletMargin(false, 2, 24), 23);
    compare(SurfaceContext.ownFilletMargin(true, 2, 24), 0);
    compare(SurfaceContext.ownFilletMargin(false, 4, 1), 0);
    compare(SurfaceContext.endRoom(false, true, 2, 24), 47);
    compare(SurfaceContext.endRoom(false, false, 2, 24), 23);
    compare(SurfaceContext.endRoom(true, false, 2, 24), 0);
    compare(SurfaceContext.wallLine(30, 40, 10), 50);
    compare(SurfaceContext.wallLine(60, 40, 10), 60);
  }

  function test_detached_data() {
    return [
      {
        "tag": "held",
        "held": true,
        "bar": "solid",
        "mode": "plain",
        "detached": true
      },
      {
        "tag": "no bar",
        "held": false,
        "bar": null,
        "mode": "plain",
        "detached": false
      },
      {
        "tag": "solid",
        "held": false,
        "bar": "solid",
        "mode": "plain",
        "detached": false
      },
      {
        "tag": "none",
        "held": false,
        "bar": "none",
        "mode": "plain",
        "detached": true
      },
      {
        "tag": "pills",
        "held": false,
        "bar": "pills",
        "mode": "pill",
        "detached": false
      },
      {
        "tag": "pills, none showing",
        "held": false,
        "bar": "pills",
        "mode": "merged",
        "detached": false
      },
      {
        "tag": "island",
        "held": false,
        "bar": "island",
        "mode": "island",
        "detached": false
      },
      {
        "tag": "floating, between islands",
        "held": false,
        "bar": "island",
        "mode": "between",
        "detached": false
      },
      {
        "tag": "floating, no islands",
        "held": false,
        "bar": "island",
        "mode": "plain",
        "detached": true
      }
    ];
  }
  function test_detached(data) {
    compare(SurfaceContext.detached(data.held, data.bar ? bar(data.bar) : null, data.mode), data.detached);
  }

  // A surface's shadow is what it grows out of: joined shapes then land in
  // one group and cast one shadow round them
  function test_shadow_data() {
    return [
      {
        "tag": "border",
        "s": {
          "bar": null,
          "onBar": false
        },
        "look": "style"
      },
      {
        "tag": "bare edge",
        "s": {
          "bar": null,
          "onBar": false
        },
        "look": "style"
      },
      {
        "tag": "solid bar under the border",
        "s": {
          "bar": bar("solid"),
          "onBar": false
        },
        "look": "style"
      },
      {
        "tag": "pills, border on",
        "s": {
          "bar": bar("pills"),
          "onBar": true
        },
        "look": "bar"
      },
      {
        "tag": "pills, border off",
        "s": {
          "bar": bar("pills"),
          "onBar": true
        },
        "look": "bar"
      },
      {
        "tag": "island, border on",
        "s": {
          "bar": bar("island"),
          "onBar": true
        },
        "look": "bar"
      },
      {
        "tag": "detached",
        "s": {
          "bar": bar("none"),
          "onBar": false,
          "detached": true
        },
        "look": "style"
      }
    ];
  }
  function test_shadow(data) {
    const s = SurfaceContext.shadow(Object.assign({
      "detached": false
    }, data.s));
    compare(s, {
      "look": data.look
    });
  }

  // A free menu's box meets nothing: detached, no joins
  function test_free() {
    const f = SurfaceContext.free();
    verify(f.detached);
    verify(!f.straight);
    compare(f.backfill, 0);
    compare(f.place, {
      "startJoined": false,
      "endJoined": false,
      "startFlush": false,
      "endFlush": false
    });
  }

  function test_opening() {
    compare(SurfaceContext.opening(10.4, 50.6), {
      "start": 11,
      "end": 50
    });
    compare(SurfaceContext.opening(0, 10.5, 0, 24), {
      "start": 0,
      "end": 10,
      "endFillet": 10
    });
    // One at each end (a surface standing on the stroke), sharing the room
    compare(SurfaceContext.opening(0.5, 100, 22.5, 22.5), {
      "start": 1,
      "end": 100,
      "startFillet": 22.5,
      "endFillet": 22.5
    });
    compare(SurfaceContext.opening(0, 30, 24, 24), {
      "start": 0,
      "end": 30,
      "startFillet": 24,
      "endFillet": 6
    });
    compare(SurfaceContext.opening(5.5, 5.2).end, 6);
  }

  function test_opening_or_null() {
    compare(SurfaceContext.openingOrNull(5.5, 5.2), null);
    compare(SurfaceContext.openingOrNull(10, 10), null);
    compare(SurfaceContext.openingOrNull(0.5, 100, 22.5, 22.5), SurfaceContext.opening(0.5, 100, 22.5, 22.5));
  }

  // -- sides() / layout(): one surface on an edge, any host --

  // A 1000 px edge, border on (2 px stroke, radius 12, gap 24), the
  // perpendicular edges' inner sides 20 px in, windows starting there
  function side(kind, extra) {
    return Object.assign({
      "kind": SurfaceContext.endKind({
        "border": true,
        "bar": kind ? bar(kind) : null
      }),
      "frame": 20,
      "reserved": 20,
      "gapsOut": 10,
      "barHeld": false
    }, extra ?? {});
  }
  function params(extra) {
    return Object.assign({
      "edge": 0,
      "span": 1000,
      "border": true,
      "bareEdge": false,
      "gap": 24,
      "stroke": 2,
      "radius": 12,
      "held": false,
      "gaps": null,
      "bar": null,
      "barStart": 0,
      "barLength": 1000,
      "islandStart": 0,
      "islandEnd": 1000,
      "start": side(null),
      "end": side(null)
    }, extra ?? {});
  }

  function test_frame_border() {
    const f = SurfaceContext.sides(params());
    const room = SurfaceContext.endRoom(false, true, 2, 12);
    compare(f.startLimit, 20 + room);
    compare(f.endLimit, 1000 - 20 - room);
    // Joined ends sit on the strokes' outer edges
    compare(f.joinStart, 18);
    compare(f.joinEnd, 982);
    verify(f.startEnd.joins && f.endEnd.joins);
    compare(f.wallStart, undefined);
  }

  function test_frame_bare_edges_join_flush() {
    const bare = s => Object.assign(side(null), {
        "kind": SurfaceContext.endKind({
          "border": false,
          "bar": null
        })
      });
    const f = SurfaceContext.sides(params({
      "border": false,
      "start": bare(),
      "end": bare()
    }));
    compare(f.joinStart, 20);
    compare(f.joinEnd, 980);
    verify(f.startEnd.straight);
  }

  function test_frame_wall_where_windows_start() {
    // A transparent bar on the start side: a wall at its reserved line
    // plus gaps_out, never nearer than its frame line
    const f = SurfaceContext.sides(params({
      "start": side("none", {
        "frame": 40,
        "reserved": 34
      })
    }));
    verify(!f.startEnd.joins);
    // The box in line with the windows, its fillet past them
    const fm = SurfaceContext.ownFilletMargin(false, 2, 12);
    compare(f.startLimit, 44);
    compare(f.wallStart, 44 - fm);
    // Its window reaches back over the reserved space to hold that fillet
    compare(f.startEnd.strokeInset, Math.ceil(34 - (44 - fm)));
    compare(f.endEnd.strokeInset, 2);
  }

  function test_frame_wall_window_holds_the_fillet() {
    // Windows start just past a transparent bar: the fillet starts over
    // its reserved space, and the window reaches back to it
    const fm = SurfaceContext.ownFilletMargin(false, 2, 12);
    const f = SurfaceContext.sides(params({
      "start": side("none", {
        "frame": 60,
        "reserved": 60,
        "gapsOut": 6,
        "corner": 14
      })
    }));
    compare(f.startLimit, 66);
    compare(f.wallStart, 66 - fm);
    compare(f.startEnd.strokeInset, 60 - (66 - fm));
  }

  // The user's top bar: reserved 46 and gaps_out 6, so windows start at 52,
  // under a frame whose rounded inner corner (corner 14) reaches 14 + radius
  function wallInput(extra) {
    return Object.assign({
      "windows": 52,
      "corner": 14,
      "border": true,
      "ownBare": false,
      "stroke": 1,
      "radius": 26
    }, extra);
  }

  function test_wall_fillet_data() {
    return [
      {
        "tag": "PL-01 wallFillet radius 26 shrinks to the room",
        "input": wallInput(),
        "want": {
          "line": 52,
          "fillet": 12,
          "rule": "wallFillet"
        }
      },
      {
        "tag": "PL-02 radius 6 fits whole",
        "input": wallInput({
          "radius": 6
        }),
        "want": {
          "line": 52,
          "fillet": 6,
          "rule": "wallFillet"
        }
      },
      {
        "tag": "PL-03 radius past the room shrinks to it",
        "input": wallInput({
          "radius": 30
        }),
        "want": {
          "line": 52,
          "fillet": 8,
          "rule": "wallFillet"
        }
      },
      {
        "tag": "PL-03 room between margin and radius shrinks",
        "input": wallInput({
          "windows": 37,
          "stroke": 2,
          "radius": 12
        }),
        "want": {
          "line": 37,
          "fillet": 11,
          "rule": "wallFillet"
        }
      },
      {
        "tag": "PL-04 radius 50 keeps the floor",
        "input": wallInput({
          "radius": 50
        }),
        "want": {
          "line": 52,
          "fillet": 2,
          "rule": "wallFilletFloorWins"
        }
      },
      {
        "tag": "PL-04 corner squeeze keeps the floor",
        "input": wallInput({
          "windows": 41
        }),
        "want": {
          "line": 41,
          "fillet": 2,
          "rule": "wallFilletFloorWins"
        }
      },
      {
        "tag": "PL-05 radius 0 has no fillet",
        "input": wallInput({
          "radius": 0
        }),
        "want": {
          "line": 52,
          "fillet": 0,
          "rule": "wallFillet"
        }
      },
      {
        "tag": "own edge bare runs straight",
        "input": wallInput({
          "ownBare": true
        }),
        "want": {
          "line": 52,
          "fillet": 0,
          "rule": "wallFillet"
        }
      }
    ];
  }

  function test_wall_fillet(data) {
    compare(SurfaceContext.wallFillet(data.input), data.want);
  }

  // A wall on the user's numbers (stroke 1, windows at 52, corner 14), at
  // either end: the end stands on the windows line, its fillet shrunk
  function test_frame_wall_data() {
    const user = {
      "frame": 40,
      "reserved": 46,
      "gapsOut": 6,
      "corner": 14
    };
    return [
      {
        "tag": "radius 26 start",
        "side": "start",
        "radius": 26,
        "wall": user,
        "want": {
          "line": 52,
          "fillet": 12,
          "rule": "wallFillet",
          "wall": 40,
          "strokeInset": 6
        }
      },
      {
        "tag": "radius 26 end",
        "side": "end",
        "radius": 26,
        "wall": user,
        "want": {
          "line": 52,
          "fillet": 12,
          "rule": "wallFillet",
          "wall": 40,
          "strokeInset": 6
        }
      },
      {
        "tag": "radius 50 floor",
        "side": "start",
        "radius": 50,
        "wall": user,
        "want": {
          "line": 52,
          "fillet": 2,
          "rule": "wallFilletFloorWins",
          "wall": 50,
          "strokeInset": 0
        }
      },
      {
        "tag": "radius 0",
        "side": "start",
        "radius": 0,
        "wall": user,
        "want": {
          "line": 52,
          "fillet": 0,
          "rule": "wallFillet",
          "wall": 52,
          "strokeInset": 0
        }
      },
      {
        "tag": "corner squeeze",
        "side": "start",
        "radius": 26,
        "wall": Object.assign({}, user, {
          "reserved": 35
        }),
        "want": {
          "line": 41,
          "fillet": 2,
          "rule": "wallFilletFloorWins",
          "wall": 39,
          "strokeInset": 0
        }
      },
      {
        "tag": "wall own edge bare stands on the windows line",
        "side": "start",
        "radius": 26,
        "over": {
          "bareEdge": true
        },
        "wall": user,
        "want": {
          "line": 52,
          "fillet": 0,
          "rule": "wallFillet",
          "wall": 52,
          "strokeInset": 0,
          "layout": [52, 0]
        }
      },
      {
        "tag": "wall border off shrinks the fillet",
        "side": "start",
        "radius": 26,
        "over": {
          "border": false
        },
        "wall": {
          "frame": 0,
          "reserved": 0,
          "gapsOut": 6
        },
        "want": {
          "line": 6,
          "fillet": 6,
          "rule": "wallFillet",
          "wall": 0,
          "strokeInset": 0,
          "layout": [6, 6]
        }
      }
    ];
  }

  function test_frame_wall(data) {
    const p = params(Object.assign({
      "stroke": 1,
      "radius": data.radius,
      [data.side]: side("none", data.wall)
    }, data.over ?? {}));
    const f = SurfaceContext.sides(p);
    const end = data.side === "start" ? f.startEnd : f.endEnd;
    const at = d => data.side === "start" ? d : 1000 - d;
    compare(end.kind, "wall");
    compare(end.line, data.want.line);
    compare(end.fillet, data.want.fillet);
    compare(end.rule, data.want.rule);
    compare(data.side === "start" ? f.startLimit : f.endLimit, at(data.want.line));
    compare(data.side === "start" ? f.wallStart : f.wallEnd, at(data.want.wall));
    compare(end.strokeInset, data.want.strokeInset);
    if (data.want.layout !== undefined) {
      const l = SurfaceContext.layout(f, Object.assign({}, p, {
        "centre": 150,
        "aligned": 0,
        "length": 300,
        "startJoined": false,
        "endJoined": false,
        "frameLine": 0,
        "reserved": 0
      }));
      compare([l.start, l.startMargin], data.want.layout);
    }
  }

  // The other end of a surface keeps its radius whole
  function test_frame_other_ends_keep_the_radius() {
    const f = SurfaceContext.sides(params({
      "stroke": 1,
      "radius": 26,
      "start": side("none", {
        "frame": 40,
        "reserved": 46,
        "gapsOut": 6,
        "corner": 14
      })
    }));
    compare(f.startEnd.fillet, 12);
    compare(f.endEnd.fillet, 26);
    compare(f.endEnd.rule, undefined);
    compare(f.endEnd.line, undefined);
  }

  function test_frame_detached_lines_up_with_the_windows() {
    // Past a transparent bar, a box of its own reaches as far as the
    // windows at either end (reserved plus gaps_out, no nearer than the
    // frame line), not the frame's corner room a fillet needs
    const transparent = Object.assign(bar("none"), {
      "depth": 30
    });
    const f = SurfaceContext.sides(params({
      "bar": transparent,
      "start": side(null, {
        "reserved": 0,
        "gapsOut": 0
      }),
      "end": side("none", {
        "frame": 40,
        "reserved": 34,
        "gapsOut": 10
      })
    }));
    verify(!f.startEnd.joins && !f.endEnd.joins);
    compare(f.startLimit, 20);
    compare(f.endLimit, 1000 - 44);
    compare(f.wallEnd, undefined);
    // No fillet to hold: its window reaches back no further
    compare(f.startEnd.strokeInset, 0);
    compare(f.endEnd.strokeInset, 0);
  }

  function test_frame_held_keeps_its_gaps() {
    const f = SurfaceContext.sides(params({
      "held": true,
      "gaps": {
        "start": 8,
        "end": 0
      },
      "end": side(null, {
        "reserved": 30
      })
    }));
    verify(!f.startEnd.joins && !f.endEnd.joins);
    compare(f.startLimit, 28);
    // No nearer than where windows start
    compare(f.endLimit, 970);
  }

  function test_frame_island_bar() {
    const floating = Object.assign(bar("island"), {
      "depth": 40,
      "pillDepth": 30
    });
    const f = SurfaceContext.sides(params({
      "bar": floating,
      "islandStart": 30,
      "islandEnd": 970,
      // Its end held clear of a bar there: its islands already keep to
      // the windows, so no wall
      "start": side("none", {
        "barHeld": true
      })
    }));
    verify(!f.startEnd.joins && !f.endEnd.joins);
    compare(f.wallStart, undefined);
    const fm = SurfaceContext.ownFilletMargin(false, 2, 12);
    compare(f.startLimit, 30 + fm);
    compare(f.endLimit, 970 - fm);
    compare(f.strokeFrom, 30);
  }

  function test_layout_attach_across() {
    const solid = Object.assign(bar("solid"), {
      "depth": 40,
      "innerStroke": true
    });
    const base = params();
    const f = SurfaceContext.sides(base);
    const at = extra => SurfaceContext.layout(f, Object.assign({}, base, {
        "centre": 500,
        "aligned": 450,
        "length": 100,
        "startJoined": false,
        "endJoined": false,
        "frameLine": 40,
        "reserved": 40
      }, extra));
    // On the stroke of what reserves the edge
    compare(at({}).attachAt, 38);
    compare(at({}).ownSink, "border");
    // ...its attach base, which a held box keeps (its edgeOffset is from
    // there); on a bare edge, the edge itself
    compare(at({}).attachBase, 38);
    compare(at({
      "held": true,
      "across": 30
    }).attachBase, 38);
    compare(at({
      "bareEdge": true,
      "reserved": 0
    }).attachBase, 0);
    // Following a solid bar (border off): its own inner stroke
    const onSolid = at({
      "bar": solid,
      "border": false
    });
    compare(onSolid.attachFromBar, 38);
    compare(onSolid.attachAt, 38);
    compare(onSolid.ownSink, "solid");
    // Held: a connector gap short of its gap past the frame line
    compare(at({
      "held": true,
      "across": 10
    }).attachAt, 38);
    verify(at({
      "held": true,
      "across": 10
    }).detached);
    // Past a transparent bar: detached, its box (half a connector gap past
    // its attach edge) in line with the windows, even where they start
    // nearer than that half gap past the bar
    const clear = Object.assign(bar("none"), {
      "depth": 40,
      "innerStroke": false
    });
    const past = at({
      "bar": clear,
      "detachedPush": 6 - 12
    });
    verify(past.detached);
    compare(past.attachFromBar, 34);
    compare(past.attachAt + 24 / 2, 46);
    // ...laid inside floating bars on its edge (transparent bars come
    // last): its own inner side is past them all, so its box opens past
    // them, in line with the windows there
    const inside = at({
      "bar": clear,
      "frameLine": 110,
      "reserved": 100,
      "detachedPush": 10 - 12
    });
    verify(inside.detached);
    compare(inside.barOuter, 70);
    compare(inside.attachAt + 24 / 2, 110 + 10);
    // A solid bar outside another, the border's strip on the inner one
    // (offBorder): its popout grows from its own inner edge, wherever it
    // lies in the stack (frameLine), and opens no stroke there
    const outerSolid = Object.assign(bar("solid"), {
      "depth": 40,
      "innerStroke": false,
      "offBorder": true
    });
    const stacked = at({
      "bar": outerSolid,
      "frameLine": 70
    });
    compare(stacked.barOuter, 30);
    compare(stacked.attachAt, 70);
    compare(stacked.ownSink, null);
    // ...and the border's strip opens under one it lies over
    compare(at({
      "bar": Object.assign({}, outerSolid, {
        "offBorder": false
      })
    }).ownSink, "border");
  }

  // Centred between a pill bar's pills (or a floating bar's islands) and
  // clear of them: grown from the bar's outer edge over the bar, its
  // content starting there, the border's stroke opened under it
  function test_layout_between_pills() {
    const base = params();
    const f = SurfaceContext.sides(base);
    const at = (kind, pills, extra) => SurfaceContext.layout(f, Object.assign({}, base, {
        "bar": Object.assign(bar(kind), {
          "depth": 40,
          "pillDepth": 30,
          "mergeGap": 12
        }),
        "pills": pills,
        "centre": 500,
        "aligned": 450,
        "length": 100,
        "startJoined": false,
        "endJoined": false,
        "frameLine": 40,
        "reserved": 40
      }, extra ?? {}));
    const apart = [
      {
        "start": 100,
        "length": 200
      },
      {
        "start": 700,
        "length": 200
      }
    ];
    for (const kind of ["pills", "islandPills"]) {
      const l = at(kind, apart);
      compare(l.mode, "between", kind);
      verify(!l.detached && !l.onPill && !l.merged, kind);
      compare([l.start, l.end, l.stretch], [450, 550, null], kind);
      compare([l.attachFromBar, l.attachClearance, l.attachAt], [0, 0, 0], kind);
      compare(l.ownSink, "border", kind);
      verify(!l.straight, kind);
      // With the border off, straight off the screen edge
      verify(at(kind, apart, {
        "border": false
      }).straight, kind);
    }
    // Grown out of a pill bar stacked inside another bar (offBorder): no
    // border stroke there to open
    compare(at("pills", apart, {
      "bar": Object.assign(bar("pills"), {
        "depth": 40,
        "pillDepth": 30,
        "mergeGap": 12,
        "offBorder": true
      })
    }).ownSink, null);
    // A pill bar on the border reaches back over the frame (stripCover):
    // a box between its pills still grows out of the border's stroke,
    // and one on a pill bar showing none clears the pills' depth past it
    const onFrame = Object.assign(bar("pills"), {
      "depth": 40,
      "pillDepth": 40,
      "mergeGap": 12,
      "stripCover": 7
    });
    const framed = at("pills", apart, {
      "bar": onFrame
    });
    compare(framed.mode, "between");
    compare([framed.attachFromBar, framed.attachAt], [7, 7]);
    const none = at("pills", [], {
      "bar": onFrame
    });
    verify(none.merged);
    compare([none.attachFromBar, none.attachClearance], [7, 40 - base.stroke - 7]);
    // Too near a pill for two fillets: out of the nearest, as before
    const near = at("pills", [
      {
        "start": 100,
        "length": 200
      },
      {
        "start": 560,
        "length": 200
      }
    ]);
    compare(near.mode, "pill");
    compare(near.pill.index, 1);
  }

  // The room a popout is fitted in reads no box length: the deepest attach
  // at the anchor, whichever way the length flips the box between pills
  function test_content_from_ignores_length() {
    const base = params();
    const f = SurfaceContext.sides(base);
    const pillBar = Object.assign(bar("pills"), {
      "depth": 40,
      "pillDepth": 30,
      "mergeGap": 12
    });
    const at = (barSpec, pills, extra) => Object.assign({}, base, {
        "bar": barSpec,
        "pills": pills,
        "centre": 500,
        "aligned": 450,
        "length": 100,
        "startJoined": false,
        "endJoined": false,
        "frameLine": 40,
        "reserved": 40
      }, extra ?? {});
    const apart = [
      {
        "start": 100,
        "length": 200
      },
      {
        "start": 700,
        "length": 200
      }
    ];
    // Between pills at length 100 (attach 0), on a pill at 500 (28)
    const short = SurfaceContext.layout(f, at(pillBar, apart));
    const long = SurfaceContext.layout(f, at(pillBar, apart, {
      "aligned": 250,
      "length": 500
    }));
    compare(short.mode, "between");
    compare(long.mode, "pill");
    compare(short.attachFromBar, 0);
    compare(long.attachFromBar, 28);
    const deepest = SurfaceContext.contentFrom(at(pillBar, apart));
    compare(deepest, 28);
    for (const l of [short, long])
      verify(deepest >= l.attachFromBar + l.attachClearance);
    // Where the length can't flip it, it is the layout's own: merged (a
    // pill bar with no pills), on a pill, and plain past a transparent bar
    const onFrame = Object.assign({}, pillBar, {
      "pillDepth": 40,
      "stripCover": 7
    });
    const merged = SurfaceContext.layout(f, at(onFrame, []));
    compare(SurfaceContext.contentFrom(at(onFrame, [])), merged.attachFromBar + merged.attachClearance);
    compare(SurfaceContext.contentFrom(at(onFrame, [])), 7 + (40 - base.stroke - 7));
    for (const kind of ["pills", "islandPills"]) {
      const barSpec = Object.assign(bar(kind), {
        "depth": 40,
        "pillDepth": 30,
        "mergeGap": 12
      });
      compare(SurfaceContext.contentFrom(at(barSpec, [
        {
          "start": 400,
          "length": 200
        }
      ])), kind === "pills" ? 28 : 38, kind);
    }
    const clear = Object.assign(bar("none"), {
      "depth": 40,
      "innerStroke": false
    });
    const past = at(clear, [], {
      "detachedPush": 6 - 12
    });
    compare(SurfaceContext.contentFrom(past), SurfaceContext.layout(f, past).attachFromBar);
    compare(SurfaceContext.contentFrom(past), 34);
  }

  // On a pill (or island): grown from its far stroke, a row of fill behind
  // its attach edge over the pill's stroke, no stroke of its own to open,
  // its shadow the bar's
  function test_layout_on_pill() {
    const base = params();
    const f = SurfaceContext.sides(base);
    for (const kind of ["pills", "islandPills"]) {
      const pillBar = Object.assign(bar(kind), {
        "depth": 40,
        "pillDepth": 30,
        "mergeGap": 12
      });
      const l = SurfaceContext.layout(f, Object.assign({}, base, {
        "bar": pillBar,
        "ownBar": pillBar,
        "pills": [
          {
            "start": 400,
            "length": 200
          }
        ],
        "centre": 500,
        "aligned": 450,
        "length": 100,
        "startJoined": false,
        "endJoined": false,
        "frameLine": 40,
        "reserved": 40
      }));
      verify(l.onPill && !l.detached && !l.merged, kind);
      compare(l.backfill, 1, kind);
      // The pill's foot: its depth (an island's, the bar's) less its stroke
      compare(l.attachFromBar, kind === "pills" ? 28 : 38, kind);
      compare(l.ownSink, null, kind);
      compare(l.shadow.look, "bar", kind);
    }
  }

  // A pill bar showing no pills: grown from its outer edge, its content
  // clearing the pills' depth, the border's stroke opened under it
  function test_layout_merged() {
    const base = params();
    const f = SurfaceContext.sides(base);
    const at = extra => SurfaceContext.layout(f, Object.assign({}, base, {
        "bar": Object.assign(bar("pills"), {
          "depth": 40,
          "pillDepth": 30,
          "mergeGap": 12
        }),
        "pills": [],
        "centre": 500,
        "aligned": 450,
        "length": 100,
        "startJoined": false,
        "endJoined": false,
        "frameLine": 40,
        "reserved": 40
      }, extra));
    const l = at({});
    verify(l.merged && !l.onPill && !l.detached);
    compare(l.backfill, 0);
    compare([l.attachFromBar, l.attachClearance], [0, 28]);
    compare(l.ownSink, "border");
    verify(!l.straight);
    // With the border off: straight off the screen edge, no stroke to open
    const off = at({
      "border": false
    });
    verify(off.straight);
    compare(off.ownSink, null);
  }

  // No stroke of its own to open on a bare edge, nor past a bar that isn't
  // solid
  function test_layout_own_sink_none() {
    const base = params();
    const f = SurfaceContext.sides(base);
    const at = extra => SurfaceContext.layout(f, Object.assign({}, base, {
        "centre": 500,
        "aligned": 450,
        "length": 100,
        "startJoined": false,
        "endJoined": false,
        "frameLine": 0,
        "reserved": 0
      }, extra));
    const bare = at({
      "border": false,
      "bareEdge": true
    });
    compare(bare.mode, "plain");
    compare(bare.ownSink, null);
    verify(bare.straight);
    compare(at({
      "bar": Object.assign(bar("none"), {
        "depth": 40
      }),
      "frameLine": 40,
      "reserved": 40
    }).ownSink, null);
  }

  // The plain fill joined between the screen edge and the attach edge,
  // which a host takes off its padding there: the border's margin, or a
  // floating or pill bar's empty depth it grows over; none on anything
  // with content of its own, nor for a box of its own
  function test_layout_attach_fill() {
    const base = params();
    const f = SurfaceContext.sides(base);
    const at = extra => SurfaceContext.layout(f, Object.assign({}, base, {
        "centre": 500,
        "aligned": 450,
        "length": 100,
        "startJoined": false,
        "endJoined": false,
        "frameLine": 14,
        "reserved": 14
      }, extra));
    compare(at({}).attachFill, 12, "on the border: its margin up to the stroke");
    compare(at({
      "border": false,
      "bareEdge": true,
      "frameLine": 0,
      "reserved": 0
    }).attachFill, 0, "a bare edge: nothing");
    compare(at({
      "menuZone": 60,
      "frameLine": 74,
      "reserved": 74
    }).attachFill, 0, "on an integrated menu");
    compare(at({
      "ownBar": bar("solid"),
      "frameLine": 54,
      "reserved": 54
    }).attachFill, 0, "on a solid bar");
    compare(at({
      "held": true,
      "across": 10
    }).attachFill, 0, "held");
    const pills = kind => Object.assign(bar(kind), {
        "depth": 40,
        "pillDepth": 30,
        "mergeGap": 12
      });
    const floating = {
      "frameLine": 54,
      "reserved": 54
    };
    const between = at(Object.assign({
      "bar": pills("islandPills"),
      "ownBar": pills("islandPills"),
      "pills": [
        {
          "start": 100,
          "length": 200
        },
        {
          "start": 700,
          "length": 200
        }
      ]
    }, floating));
    compare(between.mode, "between");
    compare(between.attachFill, between.attachAt, "between pills: up to the bar's outer edge");
    verify(between.attachFill > 0);
    const merged = at(Object.assign({
      "bar": pills("pills"),
      "ownBar": pills("pills"),
      "pills": []
    }, floating));
    verify(merged.merged);
    compare(merged.attachFill, merged.attachAt, "a pill bar showing no pills: the same");
    const onPill = at(Object.assign({
      "bar": pills("pills"),
      "ownBar": pills("pills"),
      "pills": [
        {
          "start": 400,
          "length": 200
        }
      ]
    }, floating));
    verify(onPill.onPill);
    compare(onPill.attachFill, 0, "on a pill");
    const clear = Object.assign(bar("none"), {
      "depth": 40,
      "innerStroke": false
    });
    compare(at(Object.assign({
      "bar": clear,
      "ownBar": clear
    }, floating)).attachFill, 0, "detached past a transparent bar");
  }

  // A detached box slides in from off the screen, over the bars: its window
  // edge is the screen edge, attachAt back from where it attaches
  function test_layout_slides_from_edge() {
    const base = params();
    const f = SurfaceContext.sides(base);
    const at = extra => SurfaceContext.layout(f, Object.assign({}, base, {
        "centre": 500,
        "aligned": 450,
        "length": 100,
        "startJoined": false,
        "endJoined": false,
        "frameLine": 40,
        "reserved": 40,
        "bar": Object.assign(bar("none"), {
          "depth": 40
        })
      }, extra));
    verify(at({}).slidesFromEdge);
    // From the screen edge to its attach edge
    const plain = at({});
    compare(SurfaceContext.slideFrom(plain), plain.attachAt);
    const inside = at({
      "bar": Object.assign(bar("none"), {
        "depth": 40,
        "insideBorder": true
      })
    });
    compare(SurfaceContext.slideFrom(inside), inside.attachAt);
    // A transparent bar's box moved in to line up with the windows: its
    // attach edge lies on the screen-edge side of the frame line, and the
    // box still slides in from off the screen
    const pushed = at({
      "detachedPush": -base.gap / 2
    });
    compare(SurfaceContext.slideFrom(pushed), pushed.attachAt);
    // A box not detached doesn't slide back at all
    compare(SurfaceContext.slideFrom({
      "detached": false,
      "attachAt": 40,
      "frameLine": 40
    }), 0);
    // Held off its edge (a detached OSD or edge menu), under a solid bar,
    // a pill bar or the border alike: a connector gap short of its box
    const held = at({
      "held": true,
      "bar": null,
      "across": 10
    });
    verify(held.slidesFromEdge);
    compare(SurfaceContext.slideFrom(held), held.attachAt);
    compare(SurfaceContext.slideFrom(held), 40 + 10 - base.gap / 2);
    const close = at({
      "held": true,
      "bar": null,
      "across": 20
    });
    verify(close.slidesFromEdge);
    compare(SurfaceContext.slideFrom(close), close.attachAt);
    compare(SurfaceContext.slideFrom(close), 40 + 20 - base.gap / 2);
    // Past a floating bar showing no islands
    const plainIsland = Object.assign(bar("island"), {
      "depth": 40,
      "island": true
    });
    verify(at({
      "bar": plainIsland,
      "ownBar": plainIsland
    }).slidesFromEdge, "a floating bar showing no islands");
    // Not a box of its own: it grows out of what's there
    const solid = Object.assign(bar("solid"), {
      "depth": 40,
      "innerStroke": true
    });
    verify(!at({
      "bar": solid
    }).slidesFromEdge);
    compare(SurfaceContext.slideFrom(at({
      "bar": solid
    })), 0);
    // Over a fullscreen window: from the screen edge, as everywhere
    const bare = at({
      "held": true,
      "bare": true,
      "bar": null,
      "frameLine": 0,
      "reserved": 0,
      "across": 30
    });
    verify(bare.slidesFromEdge);
    compare(SurfaceContext.slideFrom(bare), 30 - base.gap / 2);
    // A held box on a bare edge: nothing in the way
    const open = at({
      "held": true,
      "bar": null,
      "frameLine": 0,
      "reserved": 0,
      "across": 10
    });
    verify(open.slidesFromEdge);
  }

  // A submenu joined at its parent's bar side, opening toward the end
  // (radius 14, so a fillet and its corner take 28): the parent's island
  // runs 400..600 as its box stretches it, its neighbour 700..900
  function test_submenu_join_data() {
    const pills = [
      {
        "start": 100,
        "length": 200
      },
      {
        "start": 420,
        "length": 160
      },
      {
        "start": 700,
        "length": 200
      }
    ];
    const own = {
      "index": 1,
      "start": 400,
      "end": 600
    };
    const base = {
      "pills": pills,
      "own": own,
      "radius": 14,
      "stroke": 2,
      "merge": 16,
      "stretchFrom": 0,
      "stretchTo": 1000
    };
    const row = (tag, extra, fillet, end, endSquare) => ({
          "tag": tag,
          "p": Object.assign({}, base, extra),
          "fillet": fillet,
          "end": end,
          "endSquare": endSquare
        });
    return [
      // Short of the neighbour by more than the merge: straight, squared
      row("straight to the wall", {
        "wall": 650
      }, false, 650, true),
      // The wall lands on the neighbour: the fillet and its corner curve
      // into it, the island carried on to merge with it (the 90° corner)
      row("lands on the neighbour", {
        "wall": 750
      }, true, 778, false),
      // Within the merge of the neighbour: it'd merge, so fillet too
      row("within merge of the neighbour", {
        "wall": 690
      }, true, 718, false),
      // Further than the merge, but within the fillet, its corner and the
      // merge: carried on, as a pill bar's joined end is
      // (EdgeAttach.pillJoinFilleted)
      row("within the fillet and merge of the neighbour", {
        "wall": 670
      }, true, 698, false),
      // ...and just past that: straight
      row("past the fillet and merge of the neighbour", {
        "wall": 655
      }, false, 655, true),
      // Near the neighbour's far end: carried on past it for the fillet
      row("past most of the neighbour", {
        "wall": 890
      }, true, 918, false),
      // Its own island already carries on past the wall a little: carried
      // on past the fillet, never a bare T
      row("own island past the wall", {
        "wall": 590
      }, true, 618, false),
      // ...and well past it: the same, inside what it already covers
      row("own island well past the wall", {
        "wall": 500
      }, true, 600, false),
      // No room to grow past the wall: straight at the limit
      row("fillet past the limit", {
        "wall": 750,
        "stretchTo": 760
      }, false, 750, true),
      // Toward the start: mirrored, the first island its neighbour (its
      // start: test_submenu_join_before_reaches); its end stays put
      row("before: straight", {
        "wall": 350,
        "before": true
      }, false, 600, false), row("before: lands on the neighbour", {
        "wall": 250,
        "before": true
      }, true, 600, false)];
  }

  function test_submenu_join(data) {
    const j = SurfaceContext.submenuJoin(data.p);
    compare(j.fillet, data.fillet);
    compare(j.stretch.end, data.end);
    compare(j.stretch.endSquare, data.endSquare);
    compare(j.stretch.index, 1);
  }

  function test_submenu_join_before_reaches() {
    const pills = [
      {
        "start": 100,
        "length": 200
      },
      {
        "start": 420,
        "length": 160
      }
    ];
    const p = {
      "pills": pills,
      "own": {
        "index": 1,
        "start": 400,
        "end": 600
      },
      "radius": 14,
      "stroke": 2,
      "merge": 16,
      "stretchFrom": 0,
      "stretchTo": 1000,
      "before": true
    };
    const straight = SurfaceContext.submenuJoin(Object.assign({}, p, {
      "wall": 350
    }));
    compare(straight.stretch.start, 350);
    verify(straight.stretch.startSquare);
    const landed = SurfaceContext.submenuJoin(Object.assign({}, p, {
      "wall": 250
    }));
    compare(landed.stretch.start, 222);
    verify(!landed.stretch.startSquare);
  }

  function test_submenu_join_off_a_pill() {
    // On the border's or a solid bar's stroke: a fillet where the stroke
    // runs on past it, nothing stretched
    const p = {
      "own": null,
      "radius": 14,
      "stroke": 2,
      "strokeFrom": 0,
      "strokeTo": 1000
    };
    const fits = SurfaceContext.submenuJoin(Object.assign({}, p, {
      "wall": 900
    }));
    verify(fits.fillet);
    compare(fits.stretch, null);
    verify(!SurfaceContext.submenuJoin(Object.assign({}, p, {
      "wall": 990
    })).fillet);
    verify(SurfaceContext.submenuJoin(Object.assign({}, p, {
      "wall": 40,
      "before": true
    })).fillet);
  }

  // A submenu along its parent's side (100..500 at rest; radius 14, so a
  // fillet and the parent's corner take `need`), on a screen 0..1000
  function test_submenu_place() {
    const need = SurfaceOutline.filletMargin(2, 14) + 14;
    const at = extra => SurfaceContext.submenuPlace(Object.assign({
        "attach": {
          "start": 100,
          "length": 400
        },
        "wanted": 200,
        "length": 100,
        "screenFrom": 0,
        "screenTo": 1000,
        "gap": 24,
        "stroke": 2,
        "radius": 14
      }, extra));
    // Level with its item
    compare(at({}).start, 200);
    compare(at({}).end, 300);
    // Near a cornered end, it keeps its fillet clear of the parent's corner
    const cornered = at({
      "wanted": 380
    });
    compare(cornered.end, 500 - need);
    verify(!cornered.endFlush);
    // Just short of a free end, nudged up to it, running flush (further
    // short, nudged back for its fillet, whichever is nearer)
    const free = at({
      "wanted": 395,
      "freeBottom": true
    });
    compare(free.end, 500);
    verify(free.endFlush);
    compare(free.grow, 0);
    const back = at({
      "wanted": 380,
      "freeBottom": true
    });
    compare(back.end, 500 - need);
    verify(!back.endFlush);
    // Joined at the bar side, it reaches the stroke there
    const joined = at({
      "wanted": 110,
      "joinTop": true,
      "joinLine": 60
    });
    verify(joined.startJoined);
    compare(joined.start, 60);
    // Kept on the screen
    compare(at({
      "attach": {
        "start": 800,
        "length": 400
      },
      "wanted": 950
    }).start, 900);
    // Longer than the side, growing up it hangs past the side's top
    const up = at({
      "attach": {
        "start": 600,
        "length": 100
      },
      "wanted": 600,
      "length": 300,
      "growsUp": true
    });
    compare(up.end, 700 - need);
    verify(up.start < 600);
    // With radius 0, at a free end it runs flush, its wall continuing the
    // parent's edge there (not cut short by its backfill)
    const sharp = at({
      "wanted": 100,
      "freeTop": true,
      "radius": 0
    });
    compare(sharp.start, 100);
    verify(sharp.startFlush);
  }

  // The user's bar, end to end: the frame's per-end fillets reach the
  // layout and the outline (the spec as AttachedSurface._baseSpec builds
  // it; a pure test can't import hosts)
  function test_user_bar_end_to_end() {
    const p = params({
      "span": 1440,
      "stroke": 1,
      "radius": 26,
      "start": side("none", {
        "frame": 40,
        "reserved": 46,
        "gapsOut": 6,
        "corner": 14
      })
    });
    const f = SurfaceContext.sides(p);
    const l = SurfaceContext.layout(f, Object.assign({}, p, {
      "centre": 150,
      "aligned": 0,
      "length": 300,
      "startJoined": false,
      "endJoined": false,
      "frameLine": 0,
      "reserved": 0
    }));
    compare(l.start, 52);
    compare(l.startMargin, 12);
    compare(l.surfaceStart, 40);
    const m = SurfaceOutline.metrics({
      "edge": p.edge,
      "boxAlong": 300,
      "boxDepth": 100,
      "strokeWidth": 1,
      "filletRadius": 26,
      "attachFilletRadius": 26,
      "startAttachFilletRadius": f.startEnd.fillet,
      "endAttachFilletRadius": f.endEnd.fillet,
      "startCornerRadius": 25.5,
      "endCornerRadius": 25.5,
      "connectorGap": 52,
      "startJoined": false,
      "endJoined": false,
      "startFlush": false,
      "endFlush": false,
      "detached": false,
      "detachedOffset": 0,
      "backfill": 0,
      "straight": false
    });
    compare(m.startMargin, 12);
    compare(m.endMargin, 26);
    compare(m.endMargin, SurfaceOutline.filletMargin(1, 26));
  }
}
