import QtQuick
import QtTest
import qs.components.methods
import qs.components.methods.placement
import qs.components.methods.bar
import qs.components.methods.chrome
import "bar/Fixtures.js" as BarFixtures
import "placement/Fixtures.js" as Fixtures

TestCase {
  id: test
  name: "SurfaceContext"

  // An enriched bar, as far as SurfaceContext reads it
  function bar(background) {
    return {
      "kind": background,
      "solid": background === "solid",
      "pills": background === "pills",
      "island": background === "island" || background === "islandPills"
    };
  }

  function test_margins() {
    // gap 48, stroke 2, radius 24
    compare(SurfaceEnds.ownFilletMargin(false, 2, 24), 23);
    compare(SurfaceEnds.ownFilletMargin(true, 2, 24), 0);
    compare(SurfaceEnds.ownFilletMargin(false, 4, 1), 0);
    compare(SurfaceEnds.endRoom(false, true, 2, 24), 47);
    compare(SurfaceEnds.endRoom(false, false, 2, 24), 23);
    compare(SurfaceEnds.endRoom(true, false, 2, 24), 0);
    compare(SurfaceEnds.wallLine(30, 40, 10), 50);
    compare(SurfaceEnds.wallLine(60, 40, 10), 60);
  }

  // A floating bar showing no islands is a box of its own (EdgeAttach.place's
  // mode "plain" there), showing some it is not; `detachedOnce` says so
  function test_attach_island_detached_once_it_shows_no_islands_data() {
    return [
      {
        "tag": "no islands",
        "fixture": "floatingNoIslandsSolve",
        "detached": true,
        "rule": "detachedOnce"
      },
      {
        "tag": "an island",
        "fixture": "floatingIslandTopSolve",
        "detached": false,
        "rule": "followOneBar"
      }
    ];
  }
  function test_attach_island_detached_once_it_shows_no_islands(data) {
    const input = Fixtures[data.fixture]();
    const attach = SurfaceContext.surfaceAttachOf(Object.assign({}, input, {
      "request": Object.assign({}, input.request, {
        "surface": "barPopout",
        "edgeName": "top",
        "anchor": {
          "kind": "start",
          "at": 0,
          "barId": "top"
        },
        "follow": "opener"
      })
    }));
    compare(attach.detached, data.detached);
    compare(attach.rule, data.rule);
    compare(attach.barId, "top");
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

  // -- sides() / layout(): one surface on an edge, any host --

  // A 1000 px edge, border on (2 px stroke, radius 12, gap 24), the
  // perpendicular edges' inner sides 20 px in, windows starting there
  function side(extra) {
    return Object.assign({
      "frame": 20,
      "reserved": 20,
      "gapsOut": 10,
      "barHeld": false
    }, extra ?? {});
  }
  // What `solve` decided at both ends, each meeting `face` and doing
  // `outcome` ("join", "wall", "flush" or "free"), at the radius; `extra`
  // ({ start, end }, each an end from ends().start) replaces one
  function ends(face, outcome, extra) {
    const end = {
      "outcome": outcome,
      "line": null,
      "fillet": 12,
      "sink": null,
      "sinkId": null,
      "face": face,
      "rule": "",
      "rules": {
        "fillet": null,
        "own": ""
      }
    };
    return Object.assign({
      "start": end,
      "end": end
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
      "ends": ends("border", "join"),
      "detached": false,
      "bar": null,
      "barStart": 0,
      "barLength": 1000,
      "islandStart": 0,
      "islandEnd": 1000,
      "start": side(),
      "end": side()
    }, extra ?? {});
  }

  function test_frame_border() {
    const f = SurfaceContext.sides(params());
    const room = SurfaceEnds.endRoom(false, true, 2, 12);
    compare(f.startLimit, 20 + room);
    compare(f.endLimit, 1000 - 20 - room);
    // Joined ends sit on the strokes' outer edges
    compare(f.joinStart, 18);
    compare(f.joinEnd, 982);
    verify(f.startEnd.joins && f.endEnd.joins);
    compare(f.wallStart, undefined);
  }

  function test_frame_bare_edges_join_flush() {
    const f = SurfaceContext.sides(params({
      "border": false,
      "ends": ends("bare", "join")
    }));
    compare(f.joinStart, 20);
    compare(f.joinEnd, 980);
    verify(f.startEnd.straight);
  }

  // The other end of a surface keeps its radius whole
  function test_frame_other_ends_keep_the_radius() {
    const f = SurfaceContext.sides(params({
      "stroke": 1,
      "radius": 26,
      "ends": ends("border", "join", {
        "start": Object.assign(ends("none", "wall").start, {
          "line": 52,
          "fillet": 12,
          "rules": {
            "fillet": "wallFillet",
            "own": ""
          }
        }),
        "end": Object.assign(ends("border", "join").end, {
          "fillet": 26
        })
      }),
      "start": side({
        "frame": 40,
        "reserved": 46,
        "gapsOut": 6
      })
    }));
    compare(f.startEnd.fillet, 12);
    compare(f.startEnd.line, 52);
    compare(f.startEnd.rule, "wallFillet");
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
      "ends": ends("border", "free", {
        "end": ends("none", "free").end
      }),
      "detached": true,
      "start": side({
        "reserved": 0,
        "gapsOut": 0
      }),
      "end": side({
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
      "ends": ends("border", "free"),
      "detached": true,
      "end": side({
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
      "ends": ends("border", "flush", {
        "start": ends("none", "flush").start
      }),
      "start": side({
        "barHeld": true
      })
    }));
    verify(!f.startEnd.joins && !f.endEnd.joins);
    compare(f.wallStart, undefined);
    const fm = SurfaceEnds.ownFilletMargin(false, 2, 12);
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
    const at = extra => SurfaceBox.layout(f, Object.assign({}, base, {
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
      "detached": true,
      "across": 10
    }).attachAt, 38);
    verify(at({
      "held": true,
      "detached": true,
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
      "detached": true,
      "detachedGap": 6 - 12
    });
    verify(past.detached);
    compare(past.attachFromBar, 34);
    compare(past.attachAt + 24 / 2, 46);
    // ...laid inside floating bars on its edge (transparent bars come
    // last): its own inner side is past them all, so its box opens past
    // them, in line with the windows there
    const inside = at({
      "bar": clear,
      "detached": true,
      "frameLine": 110,
      "reserved": 100,
      "detachedGap": 10 - 12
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
    const at = (kind, pills, extra) => SurfaceBox.layout(f, Object.assign({}, base, {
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
    const short = SurfaceBox.layout(f, at(pillBar, apart));
    const long = SurfaceBox.layout(f, at(pillBar, apart, {
      "aligned": 250,
      "length": 500
    }));
    compare(short.mode, "between");
    compare(long.mode, "pill");
    compare(short.attachFromBar, 0);
    compare(long.attachFromBar, 28);
    const deepest = SurfaceBox.contentFrom(at(pillBar, apart));
    compare(deepest, 28);
    for (const l of [short, long])
      verify(deepest >= l.attachFromBar + l.attachClearance);
    // Where the length can't flip it, it is the layout's own: merged (a
    // pill bar with no pills), on a pill, and plain past a transparent bar
    const onFrame = Object.assign({}, pillBar, {
      "pillDepth": 40,
      "stripCover": 7
    });
    const merged = SurfaceBox.layout(f, at(onFrame, []));
    compare(SurfaceBox.contentFrom(at(onFrame, [])), merged.attachFromBar + merged.attachClearance);
    compare(SurfaceBox.contentFrom(at(onFrame, [])), 7 + (40 - base.stroke - 7));
    for (const kind of ["pills", "islandPills"]) {
      const barSpec = Object.assign(bar(kind), {
        "depth": 40,
        "pillDepth": 30,
        "mergeGap": 12
      });
      compare(SurfaceBox.contentFrom(at(barSpec, [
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
      "detachedGap": 6 - 12
    });
    compare(SurfaceBox.contentFrom(past), SurfaceBox.layout(f, past).attachFromBar);
    compare(SurfaceBox.contentFrom(past), 34);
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
      const l = SurfaceBox.layout(f, Object.assign({}, base, {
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
    const at = extra => SurfaceBox.layout(f, Object.assign({}, base, {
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
    const at = extra => SurfaceBox.layout(f, Object.assign({}, base, {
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
    const at = extra => SurfaceBox.layout(f, Object.assign({}, base, {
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
      "ownBar": clear,
      "detached": true
    }, floating)).attachFill, 0, "detached past a transparent bar");
  }

  // A detached box slides in from off the screen, over the bars: its window
  // edge is the screen edge, attachAt back from where it attaches
  function test_layout_slides_from_edge() {
    const base = params();
    const f = SurfaceContext.sides(base);
    const at = extra => SurfaceBox.layout(f, Object.assign({}, base, {
        "centre": 500,
        "aligned": 450,
        "length": 100,
        "startJoined": false,
        "endJoined": false,
        "frameLine": 40,
        "reserved": 40,
        "detached": true,
        "bar": Object.assign(bar("none"), {
          "depth": 40
        })
      }, extra));
    verify(at({}).slidesFromEdge);
    // From the screen edge to its attach edge
    const plain = at({});
    compare(SurfaceContext.slideDistanceOf(plain), plain.attachAt);
    const inside = at({
      "bar": Object.assign(bar("none"), {
        "depth": 40,
        "insideBorder": true
      })
    });
    compare(SurfaceContext.slideDistanceOf(inside), inside.attachAt);
    // A transparent bar's box moved in to line up with the windows: its
    // attach edge lies on the screen-edge side of the frame line, and the
    // box still slides in from off the screen
    const pushed = at({
      "detachedGap": -base.gap / 2
    });
    compare(SurfaceContext.slideDistanceOf(pushed), pushed.attachAt);
    // A box not detached doesn't slide back at all
    compare(SurfaceContext.slideDistanceOf({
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
    compare(SurfaceContext.slideDistanceOf(held), held.attachAt);
    compare(SurfaceContext.slideDistanceOf(held), 40 + 10 - base.gap / 2);
    const close = at({
      "held": true,
      "bar": null,
      "across": 20
    });
    verify(close.slidesFromEdge);
    compare(SurfaceContext.slideDistanceOf(close), close.attachAt);
    compare(SurfaceContext.slideDistanceOf(close), 40 + 20 - base.gap / 2);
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
      "bar": solid,
      "detached": false
    }).slidesFromEdge);
    compare(SurfaceContext.slideDistanceOf(at({
      "bar": solid,
      "detached": false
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
    compare(SurfaceContext.slideDistanceOf(bare), 30 - base.gap / 2);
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

  // The user's bar, end to end: the frame's per-end fillets reach the
  // layout and the outline (the spec as AttachedSurface._baseSpec builds
  // it; a pure test can't import hosts)
  function test_user_bar_end_to_end() {
    const p = params({
      "span": 1440,
      "stroke": 1,
      "radius": 26,
      "ends": ends("border", "join", {
        "start": Object.assign(ends("none", "wall").start, {
          "line": 52,
          "fillet": 12,
          "rules": {
            "fillet": "wallFillet",
            "own": ""
          }
        }),
        "end": Object.assign(ends("border", "join").end, {
          "fillet": 26
        })
      }),
      "start": side({
        "frame": 40,
        "reserved": 46,
        "gapsOut": 6
      })
    });
    const f = SurfaceContext.sides(p);
    const l = SurfaceBox.layout(f, Object.assign({}, p, {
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
    compare(m.endMargin, ChromeEngine.filletMargin({
      "strokeWidth": 1,
      "radius": 26
    }).margin);
  }

  // A popout whose anchor was taken with its section 30 px short of rest is placed 30 px on, on a pill and on an island alike
  function test_attach_glide_follows_a_pill_and_an_island_data() {
    return [
      {
        "tag": "pill",
        "input": Fixtures.pillTopSolve()
      },
      {
        "tag": "island",
        "input": Fixtures.floatingIslandTopSolve()
      }
    ];
  }

  function test_attach_glide_follows_a_pill_and_an_island(data) {
    const request = Fixtures.barPopoutOf(data.input, 113).request;
    request.anchor.gliding = {
      "section:left": {
        "start": 70,
        "length": 300
      }
    };
    const glide = SurfaceContext.attachGlideOf({
      "request": request,
      "model": data.input.model
    });
    compare(glide.restShift, 30);
    compare(glide.rule, "anchorGlidesWithPill");
    compare(glide.entries, [
      {
        "key": "section:left",
        "start": 100
      },
      {
        "key": "widget:p1",
        "start": 0
      }
    ]);
    compare(SurfaceContext.requestAtRestOf({
      "request": request,
      "glide": glide
    }).anchor.at, 143);
    const detached = SurfaceContext.attachGlideOf({
      "request": Object.assign({}, request, {
        "detached": {
          "distance": 0
        }
      }),
      "model": data.input.model
    });
    compare(detached, null);
  }

  // Each part of a placed box rests as its anchor does unless its box keeps it: a box mid-pill follows in every part; one joined at its start keeps that end; content pushed back from a limit, or a length cut to the room, keeps the whole box
  function test_box_glide_per_part() {
    const glide = {
      "entries": [],
      "restShift": 30,
      "rule": "anchorGlidesWithPill"
    };
    const follows = "anchorGlidesWithPill", keeps = "boxKeepsEnds";
    const mid = Fixtures.pillTopMidSolve();
    const midBox = PlacementEngine.solve(mid).box;
    compare(SurfaceContext.boxGlideOf({
      "glide": glide,
      "box": midBox,
      "request": mid.request,
      "length": 300
    }).boxRestShift, {
      "value": 30,
      "start": 30,
      "end": 30,
      "rules": {
        "value": follows,
        "start": follows,
        "end": follows
      }
    });
    const joined = Fixtures.barPopoutOf(Fixtures.pillTopSolve(), 113);
    const joinedRequest = joined.request;
    joinedRequest.anchor.gliding = {};
    const joinedBox = PlacementEngine.solve(joined).box;
    compare(joinedBox.startJoined, true);
    const start = SurfaceContext.boxGlideOf({
      "glide": glide,
      "box": joinedBox,
      "request": joinedRequest,
      "length": 300
    }).boxRestShift;
    compare([start.value, start.start, start.end], [30, 0, 30]);
    compare(start.rules, {
      "value": follows,
      "start": keeps,
      "end": follows
    });
    const whole = {
      "value": 0,
      "start": 0,
      "end": 0,
      "rules": {
        "value": keeps,
        "start": keeps,
        "end": keeps
      }
    };
    const pushed = Object.assign({}, midBox, {
      "contentStart": Math.round(SurfaceContext.alignedAt(mid.request, 300)) - 10
    });
    compare(SurfaceContext.boxGlideOf({
      "glide": glide,
      "box": pushed,
      "request": mid.request,
      "length": 300
    }).boxRestShift, whole);
    const menu = Fixtures.userBar4Solve();
    const request = Object.assign({}, menu.request, {
      "surface": "edgeMenu",
      "edgeName": "top",
      "anchor": {
        "kind": "centre",
        "at": 1280,
        "barId": ""
      },
      "detached": {
        "distance": 0
      },
      "content": {
        "length": 5000,
        "depth": 200
      }
    });
    const cut = PlacementEngine.solve(Object.assign({}, menu, {
      "request": request
    }));
    compare(cut.rules.box, "anchorWithinRoom");
    compare(SurfaceContext.boxGlideOf({
      "glide": glide,
      "box": cut.box,
      "request": request,
      "length": cut.room.along
    }).boxRestShift, whole);
    compare(SurfaceContext.boxGlideOf({
      "glide": null,
      "box": midBox,
      "request": mid.request,
      "length": 300
    }), null);
  }
}
