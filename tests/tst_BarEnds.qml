import QtQuick
import QtTest
import qs.components.methods.bar
import qs.components.methods.placement
import "bar/Fixtures.js" as Fixtures

TestCase {
  name: "BarEnds"

  function ends(bars, opts) {
    return BarEnds.withEnds(bars, opts).map(b => b.ends);
  }

  function test_alone_meets_the_frame() {
    const [e] = ends([Fixtures.handBar("right", "pills")], Fixtures.withBorder);
    compare(e.start.kind, "border");
    compare(e.end.kind, "border");
    verify(e.end.joinable && !e.end.straight && !e.end.held);
    compare(e.end.reach, 2);
    const [bare] = ends([Fixtures.handBar("right", "pills", {
        "insideBorder": false
      })], Fixtures.borderless);
    compare(bare.end.kind, "bare");
    verify(bare.end.straight);
    compare(bare.end.reach, 0);
  }

  function test_on_short_edge() {
    verify(BarEnds.onShortEdge(true, 2560, 1440), "a side bar on landscape");
    verify(!BarEnds.onShortEdge(false, 2560, 1440));
    verify(BarEnds.onShortEdge(false, 1440, 2560), "a top bar on portrait");
    verify(!BarEnds.onShortEdge(true, 1440, 2560));
    verify(BarEnds.onShortEdge(true, 1000, 1000), "a side bar on a square screen");
    verify(!BarEnds.onShortEdge(false, 1000, 1000));
  }

  function test_same_kind_short_edge_wins() {
    const [side, bottom] = ends([Fixtures.handBar("right", "islandPills"), Fixtures.handBar("bottom", "islandPills")], Fixtures.withBorder);
    compare(bottom.end.kind, "bar", "the bottom bar, the longer, yields at its end");
    verify(bottom.end.held && !bottom.end.joinable);
    compare(bottom.end.reach, 0);
    compare(bottom.start.kind, "border", "its other end is untouched");
    compare(side.end.kind, "border", "the side bar keeps the corner");
    // On a portrait screen the top and bottom bars are the shorter
    const [pSide, pBottom] = ends([Fixtures.handBar("right", "islandPills", {
        "shortEdge": false
      }), Fixtures.handBar("bottom", "islandPills", {
        "shortEdge": true
      })], Fixtures.withBorder);
    compare(pSide.end.kind, "bar", "the side bar yields on portrait");
    compare(pBottom.end.kind, "border");
  }

  function test_kinds_in_order() {
    // transparent < floating < pills < solid, whatever the edges
    const kinds = ["none", "island", "pills", "solid"];
    for (let i = 0; i < kinds.length; i++) {
      for (let j = 0; j < kinds.length; j++) {
        if (i === j)
          continue;
        const lower = Fixtures.handBar("right", kinds[i]), higher = Fixtures.handBar("bottom", kinds[j]);
        compare(BarEnds.yieldsTo(lower, higher), i < j, kinds[i] + " vs " + kinds[j]);
      }
    }
    verify(BarEnds.yieldsTo(Fixtures.handBar("right", "none"), Fixtures.handBar("bottom", "islandPills")), "floating pills are floating");
  }

  function test_pill_bars_merge_at_their_corner() {
    for (const opts of [Fixtures.withBorder, Fixtures.borderless]) {
      const [side, bottom] = ends([Fixtures.handBar("right", "pills"), Fixtures.handBar("bottom", "pills")], opts);
      compare(bottom.end.kind, "pillBar", "the bottom bar joins the side bar's pills");
      verify(bottom.end.joinable && !bottom.end.held && !bottom.end.straight);
      compare(bottom.end.reach, 2, "onto their far stroke");
      compare(side.end.kind, opts.border ? "border" : "bare", "the side bar keeps the corner");
    }
    const [held] = ends([Fixtures.handBar("right", "islandPills"), Fixtures.handBar("bottom", "pills")], Fixtures.withBorder);
    compare(held.end.kind, "bar", "a floating side bar stays held");
  }

  function test_transparent_always_yields() {
    // Screenshot: pills on the right, transparent along the bottom
    const [side, bottom] = ends([Fixtures.handBar("right", "pills"), Fixtures.handBar("bottom", "none")], Fixtures.withBorder);
    compare(side.end.kind, "border");
    compare(bottom.end.kind, "bar");
    verify(bottom.end.held);
    // Its window ends at the pill bar's reserved line, which is its edge
    compare(bottom.end.over, 0);
    compare(bottom.end.gap, 10);
    // Borderless: pills on the left, transparent along the top
    const [left, top] = ends([Fixtures.handBar("left", "pills", {
        "insideBorder": false
      }), Fixtures.handBar("top", "none", {
        "insideBorder": false
      })], Fixtures.borderless);
    compare(left.start.kind, "bare");
    compare(top.start.kind, "bar");
  }

  function test_held_gap_past_a_transparent_bar() {
    // A transparent bar reserves gaps_out short of its edge: the window
    // runs on that far into it, and windows start right at its edge
    const [, bottom] = ends([Fixtures.handBar("left", "none"), Fixtures.handBar("bottom", "none")], Fixtures.withBorder);
    compare(bottom.start.over, 10);
    compare(bottom.start.gap, 0);
    // A floating bar's own float gap past a bar it yields to
    const [island] = ends([Fixtures.handBar("left", "island", {
        "floatingGap": 6,
        "floatingGapAuto": false
      }), Fixtures.handBar("bottom", "pills")], Fixtures.withBorder);
    compare(island.end.kind, "bar");
    compare(island.end.over, 0);
    compare(island.end.gap, 6);
    // A transparent bar makes way for a floating one, which keeps the
    // corner: held clear of its islands, as far as windows start past it
    const [owner, under] = ends([Fixtures.handBar("left", "island"), Fixtures.handBar("bottom", "none")], Fixtures.withBorder);
    compare(owner.end.kind, "border");
    compare(under.start.kind, "bar");
    compare(under.start.over, 0);
    compare(under.start.gap, 10);
  }

  function test_automatic_float_gap_without_a_backend() {
    // No backend: gaps_out is 0, a floating bar's Automatic gap the margin
    const opts = Object.assign({}, Fixtures.withBorder, {
      "gapsOut": {
        "top": 0,
        "bottom": 0,
        "left": 0,
        "right": 0
      },
      "islandGaps": {
        "top": 8,
        "bottom": 8,
        "left": 8,
        "right": 8
      }
    });
    const [island] = ends([Fixtures.handBar("left", "island"), Fixtures.handBar("bottom", "pills")], opts);
    compare(island.end.gap, 8, "a floating bar keeps the margin");
    const [pills] = ends([Fixtures.handBar("left", "none"), Fixtures.handBar("bottom", "pills")], opts);
    compare(pills.end.gap, 0, "any other bar keeps gaps_out");
  }

  function test_solid_owns_its_corners() {
    const [side, bottom] = ends([Fixtures.handBar("right", "solid", {
        "insideBorder": false
      }), Fixtures.handBar("bottom", "pills")], Fixtures.withBorder);
    compare(side.end.kind, "border");
    // Inside the border, the bottom bar meets the border's stroke, which
    // lies on the solid bar
    compare(bottom.end.kind, "border");
    verify(bottom.end.joinable && !bottom.end.held);
    compare(bottom.end.reach, 2);
  }

  function test_borderless_joins_a_solid_bars_stroke() {
    // Pills on the left meeting a solid bottom bar curve into its stroke
    const [side] = ends([Fixtures.handBar("left", "pills", {
        "insideBorder": false
      }), Fixtures.handBar("bottom", "solid", {
        "insideBorder": false
      })], Fixtures.borderless);
    compare(side.end.kind, "solid");
    verify(side.end.joinable && !side.end.straight);
    compare(side.end.reach, 2);
    compare(side.start.kind, "bare");
    verify(side.start.straight);
  }

  function test_nothing_yields_to_a_bar_reserving_nothing() {
    const [side] = ends([Fixtures.handBar("right", "none"), Fixtures.handBar("bottom", "pills", {
        "reserveSpace": false
      })], Fixtures.withBorder);
    compare(side.end.kind, "border");
  }

  function test_other_screens_and_disabled_bars_ignored() {
    const [side] = ends([Fixtures.handBar("right", "none"), Fixtures.handBar("bottom", "pills", {
        "screenName": "HDMI-A-1"
      }), Fixtures.handBar("top", "pills", {
        "enabled": false
      })], Fixtures.withBorder);
    compare(side.start.kind, "border");
    compare(side.end.kind, "border");
  }

  // Switching a bar between solid and pills moves nothing: the same
  // reserve (windows start at the same line), its widgets the same
  // distance from the screen edge, border on or off
  function test_pills_lie_as_solid() {
    // The defaults: borderWidth 1, margin 8, padding 4, thickness 26
    const thin = Object.assign({}, Fixtures.withBorder, {
      "borderWidth": 1
    });
    [thin, Object.assign({}, thin, {
        "border": false
      })].forEach(opts => {
      const solidGeo = BarEnds.crossGeometry("solid", 26, 4, opts);
      const pillGeo = BarEnds.crossGeometry("pills", 26, 4, opts);
      const [solid] = BarEnds.withEnds([Fixtures.handBar("top", "solid", {
          "insideBorder": false,
          "depth": solidGeo.depth
        })], opts);
      const [pills] = BarEnds.withEnds([Fixtures.handBar("top", "pills", {
          "insideBorder": opts.border,
          "depth": pillGeo.depth
        })], opts);
      const name = opts.border ? "border on" : "border off";
      compare(EdgeBands.stackEdgeOf([solid], opts).reserved, 35, name);
      compare(EdgeBands.stackEdgeOf([pills], opts).reserved, 35, name);
      compare(solid.outer + solidGeo.crossStart, 4, name);
      compare(pills.outer + pillGeo.crossStart, 4, name);
      compare(solid.frame, pills.frame, name);
      compare(pillGeo.pillDepth, pillGeo.depth, name + ": the pills reach the bar's inner edge");
    });
    // A thin bar is still as deep as the border's strip
    compare(BarEnds.crossGeometry("solid", 0, 0, thin).depth, 7);
    compare(BarEnds.crossGeometry("pills", 0, 0, thin).depth, 8);
  }

  // ...and along it: its first and last widgets sit where windows start,
  // the screen margin from the side edge (with the border off, at least
  // the padding), or past the bars there it makes way for
  function test_end_widgets_line_up_with_windows() {
    const thin = Object.assign({}, Fixtures.withBorder, {
      "borderWidth": 1
    });
    const off = Object.assign({}, thin, {
      "border": false
    });
    // Where the end widgets lie from the screen's left edge
    const at = (b, opts) => b.ends.start.yieldLine - b.ends.start.reach + BarEnds.endInset(b, b.ends.start, opts);
    const make = (location, kind, opts, padding) => Fixtures.handBar(location, kind, {
        "insideBorder": kind !== "solid" && opts.border,
        "edgePadding": padding ?? 4,
        "depth": BarEnds.crossGeometry(kind, 26, padding ?? 4, opts).depth
      });
    [[thin, 8, 35], [off, 8, 43]].forEach(([opts, alone, past]) => {
      const name = opts.border ? "border on" : "border off";
      ["solid", "pills"].forEach(kind => {
        const [b] = BarEnds.withEnds([make("top", kind, opts)], opts);
        compare(at(b, opts), alone, `${kind} alone, ${name}`);
        // Meeting a side bar of its kind that takes the corner
        const [top] = BarEnds.withEnds([make("top", kind, opts), make("left", kind, opts)], opts);
        verify(!top.ends.start.held, name);
        compare(at(top, opts), past, `${kind} past a side bar, ${name}`);
      });
    });
    // With the border off, a padding past the margin keeps it
    ["solid", "pills"].forEach(kind => {
      const [b] = BarEnds.withEnds([make("top", kind, off, 12)], off);
      compare(at(b, off), 12, kind);
    });
    // The fillet's radius never counts: inside the border, a pill bar's
    // window starts on the side stroke, its widgets just past it
    const [pills] = BarEnds.withEnds([make("top", "pills", thin)], thin);
    compare(BarEnds.endInset(pills, pills.ends.start, thin), 1);
  }

  // A bar not part of the frame lines up with the windows along it: a
  // floating bar's islands end, and a transparent bar's end widgets sit,
  // where windows start (the frame, or the bars it makes way for, and
  // that side's gaps_out), border on or off, its own float gap aside
  function test_unframed_bars_line_up_with_windows() {
    const uneven = Object.assign({}, Fixtures.withBorder, {
      "borderWidth": 1,
      "gapsOut": {
        "top": 6,
        "bottom": 6,
        "left": 20,
        "right": 12
      }
    });
    uneven.islandGaps = uneven.gapsOut;
    const off = Object.assign({}, uneven, {
      "border": false
    });
    // Where windows start at each end of a top bar, from the screen's
    // left edge (its start) and right edge (its end)
    const windowsAt = (bars, opts) => {
      const placed = BarEnds.withEnds(bars, opts);
      const left = EdgeBands.stackEdgeOf(placed.filter(b => b.left), opts).reserved + opts.gapsOut.left;
      const right = EdgeBands.stackEdgeOf(placed.filter(b => b.right), opts).reserved + opts.gapsOut.right;
      return [left, right];
    };
    // Where the line lies by the bar's ends: its window's start (past its
    // reach) and the inset
    const lineAt = (b, opts) => [b.ends.start.yieldLine - b.ends.start.reach + BarEnds.windowInset(b, b.ends.start, true, opts), b.ends.end.yieldLine - b.ends.end.reach + BarEnds.windowInset(b, b.ends.end, false, opts)];
    const side = (location, kind, opts) => Fixtures.handBar(location, kind, {
        "insideBorder": kind !== "solid" && opts.border,
        "depth": BarEnds.crossGeometry(kind, 26, 4, opts).depth
      });
    [uneven, off].forEach(opts => {
      const name = opts.border ? "border on" : "border off";
      ["island", "islandPills", "none"].forEach(kind => {
        const top = side("top", kind, opts);
        // Alone: the frame and that side's gaps
        let bars = [top];
        compare(lineAt(BarEnds.withEnds(bars, opts)[0], opts), windowsAt(bars, opts), `${kind} alone, ${name}`);
        compare(lineAt(BarEnds.withEnds(bars, opts)[0], opts), opts.border ? [28, 20] : [20, 12], `${kind} alone, ${name}`);
        // Past a solid bar on each side it makes way for
        bars = [top, side("left", "solid", opts), side("right", "solid", opts)];
        const [placed] = BarEnds.withEnds(bars, opts);
        verify(!placed.ends.start.held && !placed.ends.end.held, name);
        compare(lineAt(placed, opts), windowsAt(bars, opts), `${kind} past side bars, ${name}`);
      });
    });
    // A hand-set float gap is across the bar only
    const [gapped] = BarEnds.withEnds([Fixtures.handBar("top", "island", {
        "floatingGap": 30,
        "floatingGapAuto": false
      })], uneven);
    compare(BarEnds.windowInset(gapped, gapped.ends.start, true, uneven), 1 + 20);
  }

  function test_an_end_meets_the_bars_it_makes_way_for() {
    // A top pill bar (on the longer edge) makes way for the pill bar on
    // the left (the shorter), not the transparent bar inside that: it
    // merges into the pill bar's end, its window ending past it alone
    const bars = [Fixtures.handBar("top", "pills"), Fixtures.handBar("left", "pills", {
        "id": "l1"
      }), Fixtures.handBar("left", "none", {
        "id": "l2"
      })];
    const [top, l1, l2] = BarEnds.withEnds(bars, Fixtures.withBorder);
    compare(top.ends.start.kind, "pillBar");
    compare(top.ends.start.barId, "l1");
    compare(top.ends.start.yieldLine, 8 + 22);
    compare(top.ends.end.kind, "border");
    compare(top.ends.end.barId, "");
    compare(top.ends.end.yieldLine, 8);
    // The transparent bar makes way for the top bar, held clear of it
    compare(l2.ends.start.kind, "bar");
    compare(l2.ends.start.barId, "top:pills");
    compare(l2.ends.start.yieldLine, 8 + 22);
    // A bar making way for the whole stack meets its innermost
    const [side, s1, s2] = BarEnds.withEnds([Fixtures.handBar("left", "none"), Fixtures.handBar("top", "pills", {
        "id": "a"
      }), Fixtures.handBar("top", "pills", {
        "id": "b"
      })], Fixtures.withBorder);
    compare(side.ends.start.barId, "b");
    // (the outer one on the border, taking the frame's room back)
    compare(side.ends.start.yieldLine, 8 + 22 + 28);
    // Past solid bars: the border's stroke on the inner one, the window
    // starting past them all
    const [ls] = BarEnds.withEnds([Fixtures.handBar("left", "pills"), Fixtures.handBar("top", "solid", {
        "id": "s1",
        "insideBorder": false
      }), Fixtures.handBar("top", "solid", {
        "id": "s2",
        "insideBorder": false
      })], Fixtures.withBorder);
    compare(ls.ends.start.kind, "border");
    compare(ls.ends.start.yieldLine, 30 + 24 + 8);
    // A solid bar meets the solid bars it makes way for, before the border
    const [st] = BarEnds.withEnds([Fixtures.handBar("top", "solid", {
        "insideBorder": false
      }), Fixtures.handBar("left", "solid", {
        "insideBorder": false
      })], Fixtures.withBorder);
    compare(st.ends.start.yieldLine, 24);
    // ...and with the border off, a solid bar meeting a solid bar meets a
    // bare edge, not its stroke: solid bars lie side by side at the edge
    const [sb] = BarEnds.withEnds([Fixtures.handBar("top", "solid", {
        "insideBorder": false
      }), Fixtures.handBar("left", "solid", {
        "insideBorder": false
      })], Fixtures.borderless);
    compare(sb.ends.start.kind, "bare");
    verify(sb.ends.start.joinable && sb.ends.start.straight);
    compare(sb.ends.start.barId, "left:solid");
    // ...and with the border off, a pill bar joins the inner one's stroke
    const [lb] = BarEnds.withEnds([Fixtures.handBar("left", "pills", {
        "insideBorder": false
      }), Fixtures.handBar("top", "solid", {
        "id": "s1",
        "insideBorder": false
      }), Fixtures.handBar("top", "solid", {
        "id": "s2",
        "insideBorder": false
      })], Fixtures.borderless);
    compare(lb.ends.start.kind, "solid");
    compare(lb.ends.start.barId, "s2");
    compare(lb.ends.start.yieldLine, 60);
  }

  function test_tab_bounds() {
    const opts = {
      "border": true,
      "borderWidth": 2,
      "radius": 12
    };
    // Inside each island's stroke, its curve inside it
    compare(BarEnds.tabBounds({
      "kind": "islandPills",
      "island": true
    }, 1000, [
      {
        "start": 20,
        "length": 100
      }
    ], opts), [
      {
        "start": 22,
        "end": 118,
        "startCornerRadius": 10,
        "endCornerRadius": 10
      }
    ]);
    // A transparent bar's frame: the border's corner where an end meets it
    compare(BarEnds.tabBounds({
      "kind": "none",
      "ends": {
        "start": {
          "kind": "border",
          "reach": 2
        },
        "end": {
          "kind": "bar",
          "reach": 0
        }
      }
    }, 1000, [], opts), [
      {
        "start": 2,
        "end": 1000,
        "startCornerRadius": 10,
        "endCornerRadius": 0
      }
    ]);
    // No border, or a frame bar: nothing takes their corners
    compare(BarEnds.tabBounds({
      "kind": "none"
    }, 1000, [], Object.assign({}, opts, {
      "border": false
    })), []);
    compare(BarEnds.tabBounds({
      "kind": "pills"
    }, 1000, [], opts), []);
  }

  // The room a flared tab's fillet has at a bar's ends
  function test_tab_end_room() {
    const opts = {
      "border": true,
      "borderWidth": 1,
      "margin": 8,
      "radius": 6,
      "islandGaps": {
        "left": 10,
        "right": 12,
        "top": 3,
        "bottom": 3
      }
    };
    const at = (kind, extra) => BarEnds.tabEndRoom(Object.assign({
        "kind": kind,
        "edgePadding": 4,
        "vertical": false
      }, extra ?? {}), opts);
    compare(at("pills"), 5);
    compare(at("solid"), 8);
    compare(BarEnds.tabEndRoom({
      "kind": "solid",
      "edgePadding": 12
    }, Object.assign({}, opts, {
      "border": false
    })), 12);
    // Past the frame's gaps, less the border's corner
    compare(at("none"), 5);
    // Within the corner's curve, which takes the tab's corner instead
    compare(at("none", {
      "vertical": true
    }), Infinity);
    compare(at("island"), Infinity);
  }
}
