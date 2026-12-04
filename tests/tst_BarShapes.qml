import QtQuick
import QtTest
import qs.components.methods.bar

// Caps, segments, hit tests, outline specs and box rects, the dividers
// between a section's widgets, where a bar's accent line starts (BarShapes)
TestCase {
  name: "BarShapes"

  function test_separate_widgets_have_both_ends() {
    const s = BarShapes.segment({
      "shape": {
        "name": "arrow",
        "ends": "shaped"
      },
      "grouping": "separate",
      "opaque": true,
      "index": 1,
      "count": 3,
      "thickness": 30,
      "content": 20
    });
    compare([s.startCap, s.endCap, s.back, s.lead, s.trail], ["arrowIn", "arrowOut", 0, 15, 10]);
    const r = BarShapes.segment({
      "shape": {
        "name": "rounded",
        "ends": "shaped"
      },
      "grouping": "separate",
      "opaque": true,
      "index": 0,
      "count": 1,
      "thickness": 30,
      "content": 20
    });
    compare([r.startCap, r.endCap, r.lead, r.trail], ["round", "round", 0, 0]);
  }

  function test_merged_runs_cap_only_their_ends() {
    const first = BarShapes.segment({
      "shape": {
        "name": "slant",
        "ends": "shaped"
      },
      "grouping": "merged",
      "opaque": true,
      "index": 0,
      "count": 3,
      "thickness": 30,
      "content": 20
    });
    const middle = BarShapes.segment({
      "shape": {
        "name": "slant",
        "ends": "shaped"
      },
      "grouping": "merged",
      "opaque": true,
      "index": 1,
      "count": 3,
      "thickness": 30,
      "content": 20
    });
    const last = BarShapes.segment({
      "shape": {
        "name": "slant",
        "ends": "shaped"
      },
      "grouping": "merged",
      "opaque": true,
      "index": 2,
      "count": 3,
      "thickness": 30,
      "content": 20
    });
    compare([first.startCap, first.lead, first.trail], ["slant", 9, 0]);
    compare([middle.startCap, middle.endCap, middle.lead, middle.trail, middle.back], ["flat", "flat", 0, 0, 0]);
    compare([last.endCap, last.trail], ["slant", 9]);
  }

  function test_levels_keep_their_own_caps() {
    const middle = BarShapes.segment({
      "shape": {
        "name": "capsule",
        "ends": "shaped"
      },
      "grouping": "merged",
      "opaque": true,
      "index": 1,
      "count": 3,
      "thickness": 30,
      "content": 20
    });
    compare([middle.levelStartCap, middle.levelEndCap], ["capsule", "capsule"]);
    const first = BarShapes.segment({
      "shape": {
        "name": "rounded",
        "ends": "shaped"
      },
      "grouping": "merged",
      "opaque": true,
      "index": 0,
      "count": 2,
      "thickness": 30,
      "content": 20
    });
    compare([first.levelStartCap, first.levelEndCap], ["round", "round"]);
    const lone = BarShapes.segment({
      "shape": {
        "name": "arrow",
        "ends": "shaped"
      },
      "grouping": "separate",
      "opaque": true,
      "index": 0,
      "count": 1,
      "thickness": 30,
      "content": 20
    });
    compare([lone.levelStartCap, lone.levelEndCap], ["arrowIn", "arrowOut"]);
    const segment = BarShapes.segment({
      "shape": {
        "name": "arrow",
        "ends": "shaped"
      },
      "grouping": "powerline",
      "opaque": false,
      "index": 1,
      "count": 3,
      "thickness": 30,
      "content": 20
    });
    compare([segment.levelStartCap, segment.levelEndCap], ["arrowIn", "arrowOut"]);
  }

  function test_powerline_segments_overlap() {
    const first = BarShapes.segment({
      "shape": {
        "name": "arrow",
        "ends": "shaped"
      },
      "grouping": "powerline",
      "opaque": true,
      "index": 0,
      "count": 2,
      "thickness": 30,
      "content": 20
    });
    const second = BarShapes.segment({
      "shape": {
        "name": "arrow",
        "ends": "shaped"
      },
      "grouping": "powerline",
      "opaque": true,
      "index": 1,
      "count": 2,
      "thickness": 30,
      "content": 20
    });
    compare([first.startCap, first.endCap, first.back, first.lead], ["arrowIn", "arrowOut", 0, 15]);
    // Opaque: square, beneath the arrow before it
    compare([second.startCap, second.back, second.lead], ["flat", 15, 0]);
    compare(second.endCap, "arrowOut");
    // See-through: fitted against it instead
    compare(BarShapes.segment({
      "shape": {
        "name": "arrow",
        "ends": "shaped"
      },
      "grouping": "powerline",
      "opaque": false,
      "index": 1,
      "count": 2,
      "thickness": 30,
      "content": 20
    }).startCap, "arrowIn");
    compare(BarShapes.segment({
      "shape": {
        "name": "rounded",
        "ends": "shaped"
      },
      "grouping": "powerline",
      "opaque": false,
      "index": 1,
      "count": 2,
      "thickness": 30,
      "content": 20
    }).startCap, "roundIn");
    compare(BarShapes.segment({
      "shape": {
        "name": "slant",
        "ends": "shaped"
      },
      "grouping": "powerline",
      "opaque": false,
      "index": 1,
      "count": 2,
      "thickness": 30,
      "content": 20
    }).startCap, "slant");
  }

  // Content sits centred on what shows of a segment: from half a join
  // before its box (the cap before reaching in) to half a join before its
  // end (its own cap tapering)
  function test_powerline_content_is_centred_on_what_shows() {
    const join = 15;
    const at = index => BarShapes.segment({
        "shape": {
          "name": "arrow",
          "ends": "shaped"
        },
        "grouping": "powerline",
        "opaque": true,
        "index": index,
        "count": 3,
        "thickness": 30,
        "content": 20
      });
    const first = at(0), middle = at(1), last = at(2);
    compare([first.lead, first.trail], [15, join / 2]);
    compare([middle.lead, middle.trail], [0, join]);
    compare([last.lead, last.trail], [0, join / 2 + 10]);
  }

  // widgetEnds: a run's own ends notched and pointed (shaped), pointed at
  // both (an arrow's alone: a slant keeps its slant), or rounded
  function test_run_ends() {
    const caps = (shape, ends, grouping) => {
      const first = BarShapes.segment({
        "shape": {
          "name": shape,
          "ends": ends
        },
        "grouping": grouping,
        "opaque": true,
        "index": 0,
        "count": 2,
        "thickness": 30,
        "content": 20
      });
      const last = BarShapes.segment({
        "shape": {
          "name": shape,
          "ends": ends
        },
        "grouping": grouping,
        "opaque": true,
        "index": 1,
        "count": 2,
        "thickness": 30,
        "content": 20
      });
      return [first.startCap, last.endCap, first.lead];
    };
    ["separate", "merged", "powerline"].forEach(grouping => {
      compare(caps("arrow", "shaped", grouping), ["arrowIn", "arrowOut", 15]);
      compare(caps("arrow", "pointed", grouping), ["arrowOut", "arrowOut", 10]);
      compare(caps("arrow", "rounded", grouping), ["round", "round", 0]);
      compare(caps("slant", "pointed", grouping), ["slant", "slant", 9]);
      compare(caps("slant", "rounded", grouping), ["round", "round", 0]);
      compare(caps("capsule", "rounded", grouping), ["capsule", "capsule", 4]);
    });
    // Rounded ends keep a powerline's joins, and its content centred
    const last = BarShapes.segment({
      "shape": {
        "name": "arrow",
        "ends": "rounded"
      },
      "grouping": "powerline",
      "opaque": true,
      "index": 1,
      "count": 2,
      "thickness": 30,
      "content": 20
    });
    compare([last.back, last.trail], [15, 7.5]);
  }

  function test_powerline_seams() {
    const opaque = BarShapes.segment({
      "shape": {
        "name": "rounded",
        "ends": "shaped"
      },
      "grouping": "powerline",
      "opaque": true,
      "index": 1,
      "count": 3,
      "thickness": 30,
      "content": 20
    });
    const clear = BarShapes.segment({
      "shape": {
        "name": "rounded",
        "ends": "shaped"
      },
      "grouping": "powerline",
      "opaque": false,
      "index": 1,
      "count": 3,
      "thickness": 30,
      "content": 20
    });
    compare([opaque.startSeam, opaque.endSeam], [false, false]);
    compare([clear.startSeam, clear.endSeam], [true, true]);
    const alone = BarShapes.segment({
      "shape": {
        "name": "rounded",
        "ends": "shaped"
      },
      "grouping": "separate",
      "opaque": false,
      "index": 0,
      "count": 1,
      "thickness": 30,
      "content": 20
    });
    compare([alone.startSeam, alone.endSeam], [false, false]);
  }

  function test_shown_start_follows_the_cap_before() {
    compare(BarShapes.segment({
      "shape": {
        "name": "slant",
        "ends": "shaped"
      },
      "grouping": "powerline",
      "opaque": true,
      "index": 1,
      "count": 2,
      "thickness": 30,
      "content": 20
    }).shownStart, "slant");
    compare(BarShapes.segment({
      "shape": {
        "name": "arrow",
        "ends": "shaped"
      },
      "grouping": "powerline",
      "opaque": true,
      "index": 1,
      "count": 2,
      "thickness": 30,
      "content": 20
    }).shownStart, "arrowIn");
    compare(BarShapes.segment({
      "shape": {
        "name": "slant",
        "ends": "shaped"
      },
      "grouping": "merged",
      "opaque": true,
      "index": 1,
      "count": 3,
      "thickness": 30,
      "content": 20
    }).shownStart, "flat");
    compare(BarShapes.segment({
      "shape": {
        "name": "slant",
        "ends": "shaped"
      },
      "grouping": "separate",
      "opaque": true,
      "index": 0,
      "count": 1,
      "thickness": 30,
      "content": 20
    }).shownStart, "slant");
  }

  function test_contains_follows_the_caps() {
    // A parallelogram 100 by 30, its sides 10 deep: the top runs 10 to 100,
    // the bottom 0 to 90
    verify(!BarShapes.contains({
      "along": 2,
      "acrossAt": 1,
      "length": 100,
      "depth": 30,
      "startCap": "slant",
      "endCap": "slant"
    }));
    verify(BarShapes.contains({
      "along": 2,
      "acrossAt": 29,
      "length": 100,
      "depth": 30,
      "startCap": "slant",
      "endCap": "slant"
    }));
    verify(BarShapes.contains({
      "along": 98,
      "acrossAt": 1,
      "length": 100,
      "depth": 30,
      "startCap": "slant",
      "endCap": "slant"
    }));
    verify(!BarShapes.contains({
      "along": 98,
      "acrossAt": 29,
      "length": 100,
      "depth": 30,
      "startCap": "slant",
      "endCap": "slant"
    }));
    // An arrow's point and notch
    verify(BarShapes.contains({
      "along": 1,
      "acrossAt": 15,
      "length": 100,
      "depth": 30,
      "startCap": "arrowOut",
      "endCap": "arrowOut"
    }));
    verify(!BarShapes.contains({
      "along": 1,
      "acrossAt": 1,
      "length": 100,
      "depth": 30,
      "startCap": "arrowOut",
      "endCap": "arrowOut"
    }));
    verify(!BarShapes.contains({
      "along": 1,
      "acrossAt": 15,
      "length": 100,
      "depth": 30,
      "startCap": "arrowIn",
      "endCap": "arrowOut"
    }));
    verify(BarShapes.contains({
      "along": 1,
      "acrossAt": 1,
      "length": 100,
      "depth": 30,
      "startCap": "arrowIn",
      "endCap": "arrowOut"
    }));
    verify(BarShapes.contains({
      "along": 50,
      "acrossAt": 15,
      "length": 100,
      "depth": 30,
      "startCap": "flat",
      "endCap": "flat"
    }));
    verify(!BarShapes.contains({
      "along": 50,
      "acrossAt": 31,
      "length": 100,
      "depth": 30,
      "startCap": "flat",
      "endCap": "flat"
    }));
    // Round caps, 100 by 30 (a half circle of radius 15): capsule and
    // roundOut cut the corners (15 in at the top and bottom edge, 0 at the
    // middle), roundIn bites the middle (15 in) and keeps the corners
    for (const cap of ["capsule", "roundOut"]) {
      verify(!BarShapes.contains({
        "along": 5,
        "acrossAt": 0,
        "length": 100,
        "depth": 30,
        "startCap": cap,
        "endCap": cap
      }));
      verify(BarShapes.contains({
        "along": 20,
        "acrossAt": 0,
        "length": 100,
        "depth": 30,
        "startCap": cap,
        "endCap": cap
      }));
      verify(BarShapes.contains({
        "along": 1,
        "acrossAt": 15,
        "length": 100,
        "depth": 30,
        "startCap": cap,
        "endCap": cap
      }));
      verify(!BarShapes.contains({
        "along": 95,
        "acrossAt": 0,
        "length": 100,
        "depth": 30,
        "startCap": cap,
        "endCap": cap
      }));
      verify(BarShapes.contains({
        "along": 99,
        "acrossAt": 15,
        "length": 100,
        "depth": 30,
        "startCap": cap,
        "endCap": cap
      }));
    }
    verify(BarShapes.contains({
      "along": 1,
      "acrossAt": 0,
      "length": 100,
      "depth": 30,
      "startCap": "roundIn",
      "endCap": "roundIn"
    }));
    verify(!BarShapes.contains({
      "along": 10,
      "acrossAt": 15,
      "length": 100,
      "depth": 30,
      "startCap": "roundIn",
      "endCap": "roundIn"
    }));
    verify(BarShapes.contains({
      "along": 20,
      "acrossAt": 15,
      "length": 100,
      "depth": 30,
      "startCap": "roundIn",
      "endCap": "roundIn"
    }));
    verify(BarShapes.contains({
      "along": 99,
      "acrossAt": 0,
      "length": 100,
      "depth": 30,
      "startCap": "roundIn",
      "endCap": "roundIn"
    }));
    verify(!BarShapes.contains({
      "along": 90,
      "acrossAt": 15,
      "length": 100,
      "depth": 30,
      "startCap": "roundIn",
      "endCap": "roundIn"
    }));
  }

  function test_divider_cap_matches_the_shape_or_is_chosen() {
    compare(BarShapes.dividerCap("slant", "match"), "slant");
    compare(BarShapes.dividerCap("arrow", "match"), "arrowOut");
    compare(BarShapes.dividerCap("rounded", "match"), "flat");
    compare(BarShapes.dividerCap("capsule", "match"), "flat");
    compare(BarShapes.dividerCap("capsule", "slant"), "slant");
    compare(BarShapes.dividerCap("slant", "straight"), "flat");
    compare(BarShapes.dividerCap("rounded", "arrow"), "arrowOut");
    compare(BarShapes.dividerCap("rounded", "curve"), "curve");
  }

  function test_split_room_holds_the_divider_or_the_badge() {
    // Joined: the padding either side and the divider's depth
    compare(BarShapes.splitRoom({
      "icon": "joined",
      "cap": "flat",
      "thickness": 30,
      "padding": 10,
      "spacing": 6,
      "badgePad": 4
    }), 20);
    compare(BarShapes.splitRoom({
      "icon": "joined",
      "cap": "slant",
      "thickness": 30,
      "padding": 10,
      "spacing": 6,
      "badgePad": 4
    }), 30);
    compare(BarShapes.splitRoom({
      "icon": "joined",
      "cap": "arrowOut",
      "thickness": 30,
      "padding": 10,
      "spacing": 6,
      "badgePad": 4
    }), 35);
    // A badge: its reach round the icon, then the usual spacing
    compare(BarShapes.splitRoom({
      "icon": "badge",
      "cap": "slant",
      "thickness": 30,
      "padding": 10,
      "spacing": 6,
      "badgePad": 4
    }), 10);
  }

  function test_split_part() {
    // Along a horizontal bar: the gap's middle after the head, the part
    // the head's length, the size across round the middle
    const flat = BarShapes.splitPart({
      "vertical": false,
      "start": 8,
      "head": 20,
      "room": 10,
      "middle": 15,
      "size": 12
    });
    compare(flat.at, 33);
    compare([flat.part.x, flat.part.y, flat.part.width, flat.part.height], [8, 9, 20, 12]);
    // Down a vertical one: the same, turned
    const tall = BarShapes.splitPart({
      "vertical": true,
      "start": 8,
      "head": 20,
      "room": 10,
      "middle": 15,
      "size": 12
    });
    compare(tall.at, 33);
    compare([tall.part.x, tall.part.y, tall.part.width, tall.part.height], [9, 8, 12, 20]);
  }

  function test_following_cap() {
    compare(BarShapes.followingCap("arrowOut"), "arrowIn");
    compare(BarShapes.followingCap("slant"), "slant");
    compare(BarShapes.followingCap("curve"), "curve");
    compare(BarShapes.followingCap("flat"), "flat");
  }

  function test_icon_text_split() {
    // hasIcon, hasText, leadRoom, leadAfterIcon, splitRoom
    const row = (a, b, c, d, e) => BarShapes.iconTextSplit({
        "hasIcon": a,
        "hasText": b,
        "leadRoom": c,
        "leadAfterIcon": d,
        "splitRoom": e
      });
    // An icon and a label
    verify(row(true, true, 0, false, 10));
    // A ring before the icon, and a label
    verify(row(true, true, 20, false, 10));
    // Ticker or stacked after the icon, no text: the label part
    verify(row(true, false, 20, true, 10));
    verify(row(true, false, 30, true, 4));
    // Icon only, text only
    verify(!row(true, false, 0, false, 10));
    verify(!row(false, true, 0, false, 10));
    // An after-icon graphic and no icon
    verify(!row(false, false, 20, true, 10));
    // A graphic before the icon and nothing to set apart from it
    verify(!row(true, false, 20, false, 10));
    // No room for a split
    verify(!row(true, true, 0, false, -1));
    verify(!row(true, false, 20, true, -1));
  }

  function test_tab_caps_keep_no_room() {
    const lone = BarShapes.segment({
      "shape": {
        "name": "tab",
        "ends": "shaped"
      },
      "grouping": "separate",
      "opaque": true,
      "index": 0,
      "count": 1,
      "thickness": 30,
      "content": 20
    });
    compare([lone.startCap, lone.endCap, lone.lead, lone.trail, lone.back], ["tab", "tab", 0, 0, 0]);
    const middle = BarShapes.segment({
      "shape": {
        "name": "tab",
        "ends": "shaped"
      },
      "grouping": "merged",
      "opaque": true,
      "index": 1,
      "count": 3,
      "thickness": 30,
      "content": 20
    });
    compare([middle.startCap, middle.endCap, middle.levelStartCap], ["flat", "flat", "tab"]);
  }

  function test_tab_hits_reach_its_outer_edge() {
    verify(BarShapes.contains({
      "along": 1,
      "acrossAt": 1,
      "length": 100,
      "depth": 30,
      "startCap": "tab",
      "endCap": "tab"
    }));
    verify(BarShapes.contains({
      "along": 99,
      "acrossAt": 29,
      "length": 100,
      "depth": 30,
      "startCap": "tab",
      "endCap": "tab"
    }));
  }

  // An outline spec: what it leaves out is 0, false or null
  function test_outline_spec_fills_its_defaults() {
    compare(BarShapes.outline({
      "length": 80,
      "depth": 26,
      "startCap": "slant"
    }), {
      "length": 80,
      "depth": 26,
      "radius": 0,
      "startCap": "slant",
      "endCap": "flat",
      "vertical": false,
      "startSeam": false,
      "endSeam": false,
      "tab": null,
      "startOpen": false,
      "endOpen": false
    });
    const t = BarTabs.tab({
      "radius": 6,
      "thickness": 26,
      "fillet": 0,
      "outerStart": true,
      "limits": [null, null]
    });
    const o = BarShapes.outline({
      "length": 80,
      "depth": 26,
      "radius": 6,
      "startCap": "tab",
      "endCap": "tab",
      "vertical": true,
      "startSeam": true,
      "endSeam": true,
      "tab": t,
      "startOpen": true,
      "endOpen": true
    });
    compare([o.radius, o.vertical, o.startSeam, o.endSeam, o.startOpen, o.endOpen], [6, true, true, true, true, true]);
    compare(o.tab, t);
  }

  // A box past its item: back along the bar, out across to a tab's edge,
  // and on past its end
  function test_box_rect() {
    const host = {
      "x": 10,
      "y": 2,
      "width": 40,
      "height": 26
    };
    compare(BarShapes.boxRect({
      "rect": host,
      "back": 0,
      "reachNear": 0,
      "reachFar": 0,
      "vertical": false
    }), host, "nothing past it");
    compare(BarShapes.boxRect({
      "rect": host,
      "back": 5,
      "reachNear": 0,
      "reachFar": 0,
      "vertical": false
    }), {
      "x": 5,
      "y": 2,
      "width": 45,
      "height": 26
    }, "back under the one before");
    compare(BarShapes.boxRect({
      "rect": host,
      "back": 5,
      "reachNear": 4,
      "reachFar": 0,
      "vertical": false
    }), {
      "x": 5,
      "y": -2,
      "width": 45,
      "height": 30
    }, "a tab from a top bar: out before its near side");
    compare(BarShapes.boxRect({
      "rect": host,
      "back": 0,
      "reachNear": 0,
      "reachFar": 4,
      "vertical": false,
      "onward": 7
    }), {
      "x": 10,
      "y": 2,
      "width": 47,
      "height": 30
    }, "a tab from a bottom bar, on past its end");
    compare(BarShapes.boxRect({
      "rect": {
        "x": 2,
        "y": 10,
        "width": 26,
        "height": 40
      },
      "back": 5,
      "reachNear": 4,
      "reachFar": 0,
      "vertical": true,
      "onward": 7
    }), {
      "x": -2,
      "y": 5,
      "width": 30,
      "height": 52
    }, "vertical: along runs down");
  }

  // An outline's band: one line, a double's three, an Ends only mark's
  // end line
  function test_stroke_band() {
    compare(BarShapes.strokeBand(null), 0);
    compare(BarShapes.strokeBand({
      "width": 2,
      "stroke": "solid"
    }), 2);
    compare(BarShapes.strokeBand({
      "width": 2,
      "stroke": "double"
    }), 6);
    compare(BarShapes.strokeBand({
      "width": 3,
      "stroke": "ends"
    }), 3);
  }

  // The band a widget's box room keeps clear of: its outline's, 0 where
  // no box is drawn or it has no outline
  function test_box_band() {
    const shape = (outline, capped) => ({
          "name": "capsule",
          "outline": outline,
          "capped": capped ?? true
        });
    compare(BarShapes.boxBand(shape({
      "width": 2,
      "stroke": "solid"
    })), 2, "a 2 px solid outline");
    compare(BarShapes.boxBand(shape({
      "width": 1,
      "stroke": "double"
    })), 3, "a double's three lines");
    compare(BarShapes.boxBand(shape(null)), 0, "no outline");
    compare(BarShapes.boxBand({
      "name": "tab",
      "outline": {
        "width": 2,
        "stroke": "solid"
      },
      "capped": true
    }), 2, "a tab: its lines are centred across, so clearing its inner stroke takes the band on both sides");
    compare(BarShapes.boxBand(shape({
      "width": 2,
      "stroke": "solid"
    }, false)), 0, "no box drawn (an unboxed style)");
    compare(BarShapes.boxBand(null), 0, "no shape");
  }

  // A run's ends keep their content (here 20 px across, centred: a
  // Workspaces app icon) clear of the cap's curve where it reaches into
  // the content's rows and of the stroke inset round it, in whole pixels;
  // a run's middle keeps none
  function test_run_ends_keep_clear_of_the_curve_and_the_stroke() {
    const room = (name, outline, radius, grouping, index, count) => {
      const s = BarShapes.segment({
        "shape": {
          "name": name,
          "ends": "shaped",
          "radius": radius,
          "outline": outline
        },
        "grouping": grouping ?? "separate",
        "opaque": false,
        "index": index ?? 0,
        "count": count ?? 1,
        "thickness": 30,
        "content": 20
      });
      return [s.lead, s.trail];
    };
    const solid = {
      "width": 2,
      "stroke": "solid"
    };
    const double = {
      "width": 2,
      "stroke": "double"
    };
    // Rounded, radius 8 at 30: the content's edge 5 in, 3 past the
    // corner's centre: 8 - sqrt(8² - 3²) = 0.58
    compare(room("rounded", null, 8), [1, 1]);
    // A 2 px stroke: its inner edge 6 round the same centre
    compare(room("rounded", solid, 8), [3, 3]);
    compare(room("rounded", {
      "width": 2,
      "stroke": "ends"
    }, 8), [3, 3], "ends only: the end's line");
    // A radius the content's rows don't reach: just the stroke
    compare(room("rounded", solid, 4), [2, 2]);
    compare(room("rounded", null, 4), [0, 0]);
    // Capsule: 15 - sqrt(13² - 10²) = 6.69 with the stroke
    compare(room("capsule", null, 8), [4, 4]);
    compare(room("capsule", solid, 8), [7, 7]);
    // Double: three widths, past the content's edge row: the corner's
    // centre, as far as a curve reaches
    compare(room("rounded", double, 8), [8, 8]);
    compare(room("rounded", double, 0), [6, 6]);
    // Slant: its side at the content's edge (5/6 of its depth), the
    // stroke square to it (2 * sqrt(30² + 10²) / 30)
    compare(room("slant", null, 8), [9, 9]);
    compare(room("slant", solid, 8), [11, 11]);
    // Arrow: the notch's middle, the point's sides at the content's edges
    compare(room("arrow", null, 8), [15, 10]);
    compare(room("arrow", solid, 8), [18, 13]);
    // Tab: its inner corners, as a rounded end's
    compare(room("tab", solid, 8), [3, 3]);
    // A merged run: its ends only
    compare(room("rounded", solid, 8, "merged", 0, 3), [3, 0]);
    compare(room("rounded", solid, 8, "merged", 1, 3), [0, 0]);
    compare(room("rounded", solid, 8, "merged", 2, 3), [0, 3]);
    // A powerline's joins keep their own room (half a join), not the stroke's
    compare(room("rounded", solid, 8, "powerline", 1, 3), [0, 15]);
  }

  // The room follows the content's own height: a glyph icon (14 px on a
  // 30 px bar) sits nearer a round end's corner than a 20 px app icon,
  // and the whole thickness, left out, keeps the most
  function test_run_ends_keep_room_for_the_content_height() {
    const room = (name, outline, radius, content) => {
      const s = BarShapes.segment({
        "shape": {
          "name": name,
          "ends": "shaped",
          "radius": radius,
          "outline": outline
        },
        "grouping": "separate",
        "opaque": false,
        "index": 0,
        "count": 1,
        "thickness": 30,
        "content": content
      });
      return [s.lead, s.trail];
    };
    const double = {
      "width": 2,
      "stroke": "double"
    };
    // Double at radius 10: its inner line 4 round the corner's centre,
    // the content's edge 2 past it: 10 - sqrt(4² - 2²) = 6.54
    compare(room("rounded", double, 10, 14), [7, 7]);
    compare(room("rounded", double, 10, 20), [10, 10], "past the inner line: the corner's centre");
    // Content inside the straight sides keeps the stroke's band alone
    compare(room("rounded", double, 8, 14), [6, 6]);
    // Capsule: 15 - sqrt(15² - 7²) = 1.73
    compare(room("capsule", null, 8, 14), [2, 2]);
    compare(room("capsule", null, 8), [15, 15], "the whole thickness: the curve's depth");
    // Slant and arrow: their sides at the content's edges
    compare(room("slant", null, 8, 14), [8, 8]);
    compare(room("arrow", null, 8, 14), [15, 7]);
  }

  // No box drawn at its ends (an unboxed style, a separate badge): its
  // content keeps no room there
  function test_uncapped_ends_keep_no_room() {
    const s = BarShapes.segment({
      "shape": {
        "name": "slant",
        "ends": "shaped",
        "radius": 8,
        "outline": null,
        "capped": false
      },
      "grouping": "separate",
      "opaque": false,
      "index": 0,
      "count": 1,
      "thickness": 30,
      "content": 20
    });
    compare([s.startCap, s.lead, s.trail], ["slant", 0, 0]);
  }

  function test_divider_gap() {
    compare(BarShapes.dividerDepth("line", 20), 10);
    compare(BarShapes.dividerDepth("chevron", 20), 12);
    // The divider's room along the bar, the margin either side
    compare(BarShapes.dividerGap("line", 2, 20, 2), 6);
    compare(BarShapes.dividerGap("dot", 2, 20, 3), 10);
    compare(BarShapes.dividerGap("slash", 2, 20, 0), 6);
    compare(BarShapes.dividerGap("chevron", 2, 20, 1), 6);
    compare(BarShapes.dividerGap("none", 2, 20, 2), 4);
  }

  // The accent line sits inside whatever stroke is at its edge: per bar
  // kind, along the outer edge and the inner one (a 3 px line, 2 px
  // strokes)
  function test_accent_inset() {
    const inset = (bar, side) => BarShapes.accentInset(Object.assign({
        "look": {
          "accentLine": side ? {
            "side": side,
            "width": 3
          } : null
        },
        "pills": false,
        "island": false,
        "solid": false,
        "insideBorder": false,
        "stripCover": 0,
        "overlap": 0,
        "depth": 30
      }, bar), 2);
    const solid = {
      "solid": true
    };
    compare([inset(solid, "outer"), inset(solid, "inner")], [0, 25], "solid: the screen edge; inside its own inner stroke");
    compare(inset(Object.assign({}, solid, {
      "insideBorder": true
    }), "outer"), 2, "solid inside the border: inside its stroke");
    const transparent = {
      "insideBorder": true
    };
    compare([inset(transparent, "outer"), inset(transparent, "inner")], [2, 27], "transparent inside the border: its stroke; its extent, no stroke");
    compare(inset({}, "outer"), 0, "transparent, border off: the screen edge");
    const pills = {
      "pills": true,
      "insideBorder": true,
      "stripCover": 6,
      "overlap": 2,
      "pillDepth": 40
    };
    compare([inset(pills, "outer"), inset(pills, "inner")], [8, 35], "pills: past the frame they reach back over and its stroke; inside their far stroke");
    const floating = {
      "island": true,
      "insideBorder": true,
      "islandNear": 12
    };
    compare([inset(floating, "outer"), inset(floating, "inner")], [14, 25], "floating: inside its island's stroke at both");
    compare(inset(solid, null), 28, "no line: no width");
  }
}
