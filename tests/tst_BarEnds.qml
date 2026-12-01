import QtQuick
import QtTest
import qs.components.methods.bar

TestCase {
  name: "BarEnds"

  readonly property var withBorder: ({
      "border": true,
      "borderWidth": 2,
      "margin": 8,
      "gapsOut": {
        "top": 10,
        "bottom": 10,
        "left": 10,
        "right": 10
      },
      "islandGaps": {
        "top": 10,
        "bottom": 10,
        "left": 10,
        "right": 10
      }
    })
  readonly property var borderless: Object.assign({}, withBorder, {
    "border": false
  })

  // An enriched bar, as far as BarEnds reads it: built by hand, not through
  // Fixtures.bar, since the per-case extent and trim are BarEnds' own inputs
  // and deriving them through enrich would couple every row to its arithmetic
  function bar(location, background, extra) {
    const vertical = location === "left" || location === "right";
    const solid = background === "solid";
    const record = Object.assign({
      "id": location + ":" + background,
      "enabled": true,
      "monitor": "DP-1",
      "extent": 30,
      "reserveSpace": true,
      "kind": background,
      "solid": solid,
      "island": background === "floating" || background === "floatingPills",
      "insideBorder": !solid,
      "floatingGap": 0,
      "floatingGapAuto": true,
      "trim": background === "transparent" ? 10 : 0,
      "vertical": vertical,
      // A landscape screen: the side bars lie along its shorter edges
      "shortEdge": vertical,
      "top": location === "top",
      "bottom": location === "bottom",
      "left": location === "left",
      "right": location === "right",
      "edgeName": location
    }, extra ?? {});
    return Object.assign(record, {
      "layerNamespace": BarEnrich.layerNamespaceOf(record)
    });
  }

  function ends(bars, opts) {
    return BarEnds.withEnds(bars, opts).map(b => b.ends);
  }

  function test_alone_meets_the_frame() {
    const [e] = ends([bar("right", "pills")], withBorder);
    compare(e.start.kind, "border");
    compare(e.end.kind, "border");
    verify(e.end.joinable && !e.end.straight && !e.end.held);
    compare(e.end.reach, 2);
    const [bare] = ends([bar("right", "pills", {
        "insideBorder": false
      })], borderless);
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
    const [side, bottom] = ends([bar("right", "floatingPills"), bar("bottom", "floatingPills")], withBorder);
    compare(bottom.end.kind, "bar", "the bottom bar, the longer, yields at its end");
    verify(bottom.end.held && !bottom.end.joinable);
    compare(bottom.end.reach, 0);
    compare(bottom.start.kind, "border", "its other end is untouched");
    compare(side.end.kind, "border", "the side bar keeps the corner");
    // On a portrait screen the top and bottom bars are the shorter
    const [pSide, pBottom] = ends([bar("right", "floatingPills", {
        "shortEdge": false
      }), bar("bottom", "floatingPills", {
        "shortEdge": true
      })], withBorder);
    compare(pSide.end.kind, "bar", "the side bar yields on portrait");
    compare(pBottom.end.kind, "border");
  }

  function test_kinds_in_order() {
    // transparent < floating < pills < solid, whatever the edges
    const kinds = ["transparent", "floating", "pills", "solid"];
    for (let i = 0; i < kinds.length; i++) {
      for (let j = 0; j < kinds.length; j++) {
        if (i === j)
          continue;
        const lower = bar("right", kinds[i]), higher = bar("bottom", kinds[j]);
        compare(BarEnds.yieldsTo(lower, higher), i < j, kinds[i] + " vs " + kinds[j]);
      }
    }
    verify(BarEnds.yieldsTo(bar("right", "transparent"), bar("bottom", "floatingPills")), "floating pills are floating");
  }

  function test_pill_bars_merge_at_their_corner() {
    for (const opts of [withBorder, borderless]) {
      const [side, bottom] = ends([bar("right", "pills"), bar("bottom", "pills")], opts);
      compare(bottom.end.kind, "pillBar", "the bottom bar joins the side bar's pills");
      verify(bottom.end.joinable && !bottom.end.held && !bottom.end.straight);
      compare(bottom.end.reach, 2, "onto their far stroke");
      compare(side.end.kind, opts.border ? "border" : "bare", "the side bar keeps the corner");
    }
    const [held] = ends([bar("right", "floatingPills"), bar("bottom", "pills")], withBorder);
    compare(held.end.kind, "bar", "a floating side bar stays held");
  }

  function test_transparent_always_yields() {
    // Screenshot: pills on the right, transparent along the bottom
    const [side, bottom] = ends([bar("right", "pills"), bar("bottom", "transparent")], withBorder);
    compare(side.end.kind, "border");
    compare(bottom.end.kind, "bar");
    verify(bottom.end.held);
    // Its window ends at the pill bar's reserved line, which is its edge
    compare(bottom.end.over, 0);
    compare(bottom.end.gap, 10);
    // Borderless: pills on the left, transparent along the top
    const [left, top] = ends([bar("left", "pills", {
        "insideBorder": false
      }), bar("top", "transparent", {
        "insideBorder": false
      })], borderless);
    compare(left.start.kind, "bare");
    compare(top.start.kind, "bar");
  }

  function test_held_gap_past_a_transparent_bar() {
    // A transparent bar reserves gaps_out short of its edge: the window
    // runs on that far into it, and windows start right at its edge
    const [, bottom] = ends([bar("left", "transparent"), bar("bottom", "transparent")], withBorder);
    compare(bottom.start.over, 10);
    compare(bottom.start.gap, 0);
    // A floating bar's own float gap past a bar it yields to
    const [island] = ends([bar("left", "floating", {
        "floatingGap": 6,
        "floatingGapAuto": false
      }), bar("bottom", "pills")], withBorder);
    compare(island.end.kind, "bar");
    compare(island.end.over, 0);
    compare(island.end.gap, 6);
    // A transparent bar makes way for a floating one, which keeps the
    // corner: held clear of its islands, as far as windows start past it
    const [owner, under] = ends([bar("left", "floating"), bar("bottom", "transparent")], withBorder);
    compare(owner.end.kind, "border");
    compare(under.start.kind, "bar");
    compare(under.start.over, 0);
    compare(under.start.gap, 10);
  }

  function test_automatic_float_gap_without_a_backend() {
    // No backend: gaps_out is 0, a floating bar's Automatic gap the margin
    const opts = Object.assign({}, withBorder, {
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
    const [island] = ends([bar("left", "floating"), bar("bottom", "pills")], opts);
    compare(island.end.gap, 8, "a floating bar keeps the margin");
    const [pills] = ends([bar("left", "transparent"), bar("bottom", "pills")], opts);
    compare(pills.end.gap, 0, "any other bar keeps gaps_out");
  }

  function test_solid_owns_its_corners() {
    const [side, bottom] = ends([bar("right", "solid", {
        "insideBorder": false
      }), bar("bottom", "pills")], withBorder);
    compare(side.end.kind, "border");
    // Inside the border, the bottom bar meets the border's stroke, which
    // lies on the solid bar
    compare(bottom.end.kind, "border");
    verify(bottom.end.joinable && !bottom.end.held);
    compare(bottom.end.reach, 2);
  }

  function test_borderless_joins_a_solid_bars_stroke() {
    // Pills on the left meeting a solid bottom bar curve into its stroke
    const [side] = ends([bar("left", "pills", {
        "insideBorder": false
      }), bar("bottom", "solid", {
        "insideBorder": false
      })], borderless);
    compare(side.end.kind, "solidBar");
    verify(side.end.joinable && !side.end.straight);
    compare(side.end.reach, 2);
    compare(side.start.kind, "bare");
    verify(side.start.straight);
  }

  function test_nothing_yields_to_a_bar_reserving_nothing() {
    const [side] = ends([bar("right", "transparent"), bar("bottom", "pills", {
        "reserveSpace": false
      })], withBorder);
    compare(side.end.kind, "border");
  }

  function test_other_screens_and_disabled_bars_ignored() {
    const [side] = ends([bar("right", "transparent"), bar("bottom", "pills", {
        "monitor": "HDMI-A-1"
      }), bar("top", "pills", {
        "enabled": false
      })], withBorder);
    compare(side.start.kind, "border");
    compare(side.end.kind, "border");
  }

  // -- Bars stacked on one edge --

  function placed(bars, opts) {
    return BarEnds.withEnds(bars, opts);
  }
  function edge(bars, name, opts) {
    return BarEnds.edgeOf(BarEnds.stacksOn(placed(bars, opts), "DP-1")[name], opts);
  }

  function test_a_lone_bar_places_as_before() {
    // Pill bar on the border: it reaches back over the whole frame to the
    // screen edge, reserving its extent less that, its pills hanging off
    // the border's stroke (stripCover in from its outer edge)
    let [b] = placed([bar("top", "pills")], withBorder);
    compare(b.zone, 30);
    compare(b.taken, 22);
    compare(b.outer, 0);
    compare(b.frame, 30);
    compare(b.outerReach, 8);
    compare(b.stripCover, 6);
    verify(b.innermost && b.facesWindows && !b.offBorder);
    let e = edge([bar("top", "pills")], "top", withBorder);
    compare(e.reserved, 30);
    compare(e.frame, 30);
    compare(e.corner, 8);
    compare(e.insideTaken, 22);
    verify(!e.strip);
    // A transparent bar keeps its trim facing the windows
    [b] = placed([bar("top", "transparent")], withBorder);
    compare(b.trim, 10);
    compare(b.zone, 20);
    compare(edge([bar("top", "transparent")], "top", withBorder).reserved, 26);
    // A solid bar under the border's strip, which lies over its inner part
    [b] = placed([bar("top", "solid", {
        "insideBorder": false
      })], withBorder);
    compare(b.zone, 24);
    compare(b.outer, 0);
    compare(b.frame, 32);
    verify(!b.offBorder);
    e = edge([bar("top", "solid", {
        "insideBorder": false
      })], "top", withBorder);
    compare(e.reserved, 32);
    compare(e.frame, 32);
    compare(e.corner, 32);
    compare(e.solidZone, 24);
    verify(e.strip);
    // A solid bar reserving nothing is laid inside the border: the frame
    // line stays the border's
    e = edge([bar("top", "solid", {
        "insideBorder": false,
        "reserveSpace": false
      })], "top", withBorder);
    compare(e.reserved, 8);
    compare(e.frame, 8);
    compare(e.corner, 8);
    verify(!e.strip);
    // Borderless
    [b] = placed([bar("top", "pills", {
        "insideBorder": false
      })], borderless);
    compare(b.zone, 30);
    compare(b.outer, 0);
    compare(b.frame, 30);
    compare(edge([bar("top", "pills", {
        "insideBorder": false
      })], "top", borderless).reserved, 30);
    compare(edge([], "top", withBorder).frame, 8, "no bar: the border");
    compare(edge([], "top", borderless).frame, 0);
  }

  // A bar out of place (hidden, or sliding) is absent from its edge:
  // inner and frame are of what lies outside it
  function test_away_bars_are_absent_from_the_edge() {
    const bars = [bar("top", "floating"), bar("top", "transparent")];
    const outer = edge([bars[0]], "top", withBorder);
    const both = edge(bars, "top", withBorder);
    compare(both.inner.id, "top:transparent");
    const innerAway = edge(bars, "top", Object.assign({}, withBorder, {
      "away": ["top:transparent"]
    }));
    compare(innerAway.inner.id, "top:floating", "the bar outside it");
    compare(innerAway.frame, outer.frame, "its frame");
    compare(innerAway.reserved, both.reserved, "reserving as before");
    compare(innerAway.facing.id, both.facing.id);
    const allAway = ["top:floating", "top:transparent"];
    const border = edge(bars, "top", Object.assign({}, withBorder, {
      "away": allAway
    }));
    compare(border.inner, null);
    compare(border.frame, 8, "the border's margin");
    compare(edge(bars, "top", Object.assign({}, borderless, {
      "away": allAway
    })).frame, 0, "no border");
    compare(both.frame, edge(bars, "top", Object.assign({}, withBorder, {
      "away": []
    })).frame, "none away");
    compare(edge(bars, "top", Object.assign({}, withBorder, {
      "away": []
    })).inner.id, BarEnds.edgesOn(bars, "DP-1").top.id, "none away: the innermost bar");
    compare(edge(bars, "top", Object.assign({}, withBorder, {
      "away": ["left:solid"]
    })).inner.id, "top:transparent", "another edge's bars match nothing");
  }

  // Switching a bar between solid and pills moves nothing: the same
  // reserve (windows start at the same line), its widgets the same
  // distance from the screen edge, border on or off
  function test_pills_lie_as_solid() {
    // The defaults: borderWidth 1, margin 8, padding 4, thickness 26
    const thin = Object.assign({}, withBorder, {
      "borderWidth": 1
    });
    [thin, Object.assign({}, thin, {
        "border": false
      })].forEach(opts => {
      const solidGeo = BarEnds.crossGeometry("solid", 26, 4, opts);
      const pillGeo = BarEnds.crossGeometry("pills", 26, 4, opts);
      const [solid] = BarEnds.withEnds([bar("top", "solid", {
          "insideBorder": false,
          "extent": solidGeo.extent
        })], opts);
      const [pills] = BarEnds.withEnds([bar("top", "pills", {
          "insideBorder": opts.border,
          "extent": pillGeo.extent
        })], opts);
      const name = opts.border ? "border on" : "border off";
      compare(BarEnds.edgeOf([solid], opts).reserved, 35, name);
      compare(BarEnds.edgeOf([pills], opts).reserved, 35, name);
      compare(solid.outer + solidGeo.crossStart, 4, name);
      compare(pills.outer + pillGeo.crossStart, 4, name);
      compare(solid.frame, pills.frame, name);
      compare(pillGeo.pillDepth, pillGeo.extent, name + ": the pills reach the bar's inner edge");
    });
    // A thin bar is still as deep as the border's strip
    compare(BarEnds.crossGeometry("solid", 0, 0, thin).extent, 7);
    compare(BarEnds.crossGeometry("pills", 0, 0, thin).extent, 8);
  }

  // ...and along it: its first and last widgets sit where windows start,
  // the screen margin from the side edge (with the border off, at least
  // the padding), or past the bars there it makes way for
  function test_end_widgets_line_up_with_windows() {
    const thin = Object.assign({}, withBorder, {
      "borderWidth": 1
    });
    const off = Object.assign({}, thin, {
      "border": false
    });
    // Where the end widgets lie from the screen's left edge
    const at = (b, opts) => b.ends.start.from - b.ends.start.reach + BarEnds.endInset(b, b.ends.start, opts);
    const make = (location, kind, opts, padding) => bar(location, kind, {
        "insideBorder": kind !== "solid" && opts.border,
        "edgePadding": padding ?? 4,
        "extent": BarEnds.crossGeometry(kind, 26, padding ?? 4, opts).extent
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
    const uneven = Object.assign({}, withBorder, {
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
      const left = BarEnds.edgeOf(placed.filter(b => b.left), opts).reserved + opts.gapsOut.left;
      const right = BarEnds.edgeOf(placed.filter(b => b.right), opts).reserved + opts.gapsOut.right;
      return [left, right];
    };
    // Where the line lies by the bar's ends: its window's start (past its
    // reach) and the inset
    const lineAt = (b, opts) => [b.ends.start.from - b.ends.start.reach + BarEnds.windowInset(b, b.ends.start, true, opts), b.ends.end.from - b.ends.end.reach + BarEnds.windowInset(b, b.ends.end, false, opts)];
    const side = (location, kind, opts) => bar(location, kind, {
        "insideBorder": kind !== "solid" && opts.border,
        "extent": BarEnds.crossGeometry(kind, 26, 4, opts).extent
      });
    [uneven, off].forEach(opts => {
      const name = opts.border ? "border on" : "border off";
      ["floating", "floatingPills", "transparent"].forEach(kind => {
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
    const [gapped] = BarEnds.withEnds([bar("top", "floating", {
        "floatingGap": 30,
        "floatingGapAuto": false
      })], uneven);
    compare(BarEnds.windowInset(gapped, gapped.ends.start, true, uneven), 1 + 20);
  }

  function test_stack_order_is_the_arrangement() {
    const bars = [bar("top", "floatingPills"), bar("top", "transparent", {
        "id": "t1"
      }), bar("top", "floating"), bar("top", "pills"), bar("top", "solid", {
        "insideBorder": false
      }), bar("top", "transparent", {
        "id": "t2"
      }), bar("top", "pills", {
        "id": "loose",
        "reserveSpace": false
      }), bar("left", "pills")];
    const stack = BarEnds.stacksOn(bars, "DP-1").top.map(b => b.id);
    compare(stack, ["top:solid", "top:pills", "top:floating", "top:floatingPills", "t1", "t2", "loose"]);
    compare(BarEnds.edgesOn(bars, "DP-1").top.id, "loose", "the innermost");
    compare(BarEnds.edgesOn(bars, "DP-1").left.id, "left:pills");
    compare(BarEnds.edgesOn(bars, "DP-1").bottom, null);
  }

  function test_stacked_bars_lie_one_inside_the_other() {
    // Pills outside a transparent bar: the transparent bar's window lands
    // where the pill bar's reserving ends, reaching back onto its far
    // stroke as onto the border's; the pill bar, with a bar reserving
    // inside it, keeps no trim
    const [p, t] = placed([bar("top", "pills"), bar("top", "transparent")], withBorder);
    verify(!p.innermost && !p.facesWindows && !p.offBorder);
    compare(p.zone, 30);
    compare(p.frame, 30);
    verify(t.innermost && t.facesWindows && t.offBorder);
    compare(t.trim, 10);
    compare(t.zone, 20);
    compare(t.outer, 28);
    compare(t.frame, 58);
    compare(t.outerReach, 2);
    compare(t.stripCover, 0);
    const e = edge([bar("top", "pills"), bar("top", "transparent")], "top", withBorder);
    compare(e.reserved, 8 + 22 + 18);
    compare(e.frame, 58);
    compare(e.inner.id, "top:transparent");
    compare(e.insideTaken, 22 + 18);
    // A pill bar inside a solid bar isn't on the border's frame: it
    // reaches back onto the stroke alone (the strip's, on the solid bar)
    const [, stacked] = placed([bar("top", "solid", {
        "insideBorder": false
      }), bar("top", "pills")], withBorder);
    compare(stacked.outerReach, 2);
    compare(stacked.stripCover, 0);
    compare(stacked.outer, 24 + 8 - 2);
    // Two transparent bars: only the inner one trims
    const [outer, inner] = placed([bar("top", "transparent", {
        "id": "a"
      }), bar("top", "transparent", {
        "id": "b"
      })], withBorder);
    compare(outer.trim, 0);
    compare(outer.zone, 30);
    compare(inner.trim, 10);
    compare(inner.outer, 8 + 28 - 2);
    // A bar reserving nothing inside: the last reserving one still trims
    const [kept] = placed([bar("top", "transparent"), bar("top", "pills", {
        "reserveSpace": false
      })], withBorder);
    compare(kept.trim, 10);
    verify(kept.facesWindows && !kept.innermost);
    // Borderless: end to end, nothing reached onto
    const [bp, bt] = placed([bar("top", "pills", {
        "insideBorder": false
      }), bar("top", "transparent", {
        "insideBorder": false
      })], borderless);
    compare(bp.frame, 30);
    compare(bt.outer, 30);
    verify(!bt.offBorder);
  }

  function test_floating_bars_stack_inside_full_ones() {
    // A floating bar is arranged last of the reserving kinds: always
    // inside a full bar on its edge, whatever the config order
    const bars = [bar("top", "floatingPills"), bar("top", "floating"), bar("top", "pills")];
    const stack = BarEnds.stacksOn(bars, "DP-1").top.map(b => b.id);
    compare(stack, ["top:pills", "top:floating", "top:floatingPills"]);
    const [fp, f, p] = placed(bars, withBorder);
    compare(p.outer, 0);
    compare(f.outer, 8 + 22 - 2);
    compare(fp.outer, 8 + 22 + 28 - 2);
    verify(f.offBorder && fp.offBorder);
  }

  function test_a_transparent_bar_lies_inside_floating_ones() {
    // Transparent bars are laid last: inside a floating bar on its edge,
    // whatever the config order. The floating bar reserves its whole
    // extent, the transparent bar facing the windows trims its gaps_out
    const [t, p, f] = placed([bar("top", "transparent"), bar("top", "pills"), bar("top", "floatingPills", {
        "floatingGap": 6
      })], withBorder);
    compare(BarEnds.stacksOn([t, p, f], "DP-1").top.map(b => b.id), ["top:pills", "top:floatingPills", "top:transparent"]);
    verify(!f.facesWindows && t.facesWindows);
    compare(f.trim, 0);
    compare(f.zone, 30);
    compare(t.trim, 10);
    compare(t.zone, 20);
    compare(t.outer, 8 + 22 + 28 - 2);
    // A transparent bar inside: nothing trimmed but by the innermost
    const [outer, inner] = placed([bar("top", "transparent", {
        "id": "a"
      }), bar("top", "transparent", {
        "id": "b"
      })], withBorder);
    compare(outer.trim, 0);
    compare(inner.trim, 10);
  }

  function test_the_facing_bar_reserves_last() {
    // A bar reserving nothing is innermost, but the reserved space ends
    // at the reserving bar outside it
    const bars = [bar("top", "solid"), bar("top", "transparent", {
        "reserveSpace": false
      })];
    const e = edge(bars, "top", withBorder);
    compare(e.inner.kind, "transparent");
    compare(e.facing.kind, "solid");
    compare(edge([bar("top", "transparent", {
        "reserveSpace": false
      })], "top", withBorder).facing.kind, "transparent", "alone, it still decides");
  }

  function test_a_pinned_bar_zones_but_keeps_its_slot() {
    // An auto-hiding pill bar (reserving nothing as configured) inside a
    // solid one, beside a top-right pill bar: pinned, it reserves its
    // extent, but lies, stacks and yields as unpinned
    const solid = bar("top", "solid", {
      "insideBorder": false
    });
    const auto = extra => bar("top", "pills", Object.assign({
        "id": "auto",
        "reserveSpace": false
      }, extra));
    const side = bar("right", "pills");
    const [, hidden] = placed([solid, auto({})], withBorder);
    const [, pinned] = placed([solid, auto({
        "pinned": true
      })], withBorder);
    compare(hidden.zone, 0);
    compare(hidden.taken, 0);
    compare(pinned.zone, 30);
    compare(pinned.taken, 28);
    compare(pinned.outer, hidden.outer, "the same slot");
    compare(pinned.stackIndex, hidden.stackIndex);
    compare(pinned.outerReach, hidden.outerReach);
    compare(pinned.frame, hidden.frame);
    // The edge's reserved space ends past it, pinned only
    compare(edge([solid, auto({})], "top", withBorder).reserved, 24 + 8);
    compare(edge([solid, auto({
        "pinned": true
      })], "top", withBorder).reserved, 24 + 8 + 28);
    // The solid bar faces the windows only while nothing reserving lies
    // inside it
    const [outerHidden] = placed([solid, auto({})], withBorder);
    const [outerPinned] = placed([solid, auto({
        "pinned": true
      })], withBorder);
    verify(outerHidden.facesWindows && !outerPinned.facesWindows);
    // Corners go by the configured reserve: the side bar never yields to it
    const sideEnds = withEnds => withEnds.find(b => b.id === "right:pills").ends.start.barId;
    compare(sideEnds(BarEnds.withEnds([auto({}), side], withBorder)), "");
    compare(sideEnds(BarEnds.withEnds([auto({
        "pinned": true
      }), side], withBorder)), "");
    // Alone on the border it lies on the frame, as a reserving pill bar
    const [lone] = placed([auto({
        "pinned": true
      })], withBorder);
    compare(lone.outerReach, 8);
    compare(lone.zone, 30);
    compare(lone.taken, 22);
  }

  function test_popouts_grow_out_of_the_connected_run() {
    const stack = [bar("top", "solid", {
        "insideBorder": false
      }), bar("top", "pills"), bar("top", "transparent"), bar("top", "floatingPills")];
    const ids = placed(stack, withBorder).map(b => b.attachId);
    compare(ids, ["top:pills", "top:pills", "top:transparent", "top:floatingPills"]);
    // Solid bars connect to each other and on to the pills
    compare(placed([bar("top", "solid", {
        "id": "s1",
        "insideBorder": false
      }), bar("top", "solid", {
        "id": "s2",
        "insideBorder": false
      }), bar("top", "pills")], withBorder).map(b => b.attachId), ["top:pills", "top:pills", "top:pills"]);
    // A pill bar inside another pill bar strokes no outer side: no run
    compare(placed([bar("top", "pills", {
        "id": "p1"
      }), bar("top", "pills", {
        "id": "p2"
      })], withBorder).map(b => b.attachId), ["p1", "p2"]);
    // A pill bar reserving nothing is laid over, never joined
    compare(placed([bar("top", "solid", {
        "insideBorder": false
      }), bar("top", "pills", {
        "reserveSpace": false
      })], withBorder).map(b => b.attachId), ["top:solid", "top:pills"]);
    // Borderless: the pills hang off the solid bar's own stroke
    compare(placed([bar("top", "solid", {
        "insideBorder": false
      }), bar("top", "pills", {
        "insideBorder": false
      })], borderless).map(b => b.attachId), ["top:pills", "top:pills"]);
    // A bar alone is its own
    compare(placed([bar("top", "pills")], withBorder)[0].attachId, "top:pills");
  }

  function test_outer_popouts_cover_inner_bars() {
    const stack = placed([bar("top", "solid", {
        "insideBorder": false
      }), bar("top", "pills"), bar("top", "floatingPills"), bar("top", "transparent")], withBorder);
    const [s, p, f, t] = stack;
    const size = {
      "width": 1000,
      "height": 500
    };
    const claim = (barId, rects, extra) => Object.assign({
        "kind": "bar",
        "screen": "DP-1",
        "edge": "top",
        "barId": barId,
        "footprint": rects
      }, extra ?? {});
    // The solid bar's popout, grown out of the pill bar, reaching down past
    // the transparent bar: the two bars inside the pill bar give way under it
    const deep = [claim(s.id, [Qt.rect(100, 0, 200, 300)])];
    compare(BarEnds.coveredSpans(t, stack, deep, "DP-1", 0, size), [
      {
        "start": 100,
        "end": 300
      }
    ]);
    compare(BarEnds.coveredSpans(f, stack, deep, "DP-1", 0, size).length, 1);
    // ...never the bar it grows out of (its pill stretches), nor its own
    compare(BarEnds.coveredSpans(p, stack, deep, "DP-1", 0, size), []);
    compare(BarEnds.coveredSpans(s, stack, deep, "DP-1", 0, size), []);
    // A popout not reaching a bar's band leaves it
    compare(BarEnds.coveredSpans(t, stack, [claim(s.id, [Qt.rect(100, 0, 200, f.frame - 4)])], "DP-1", 0, size), []);
    // Other screens, edges and kinds, and a bar's own or inner popouts
    compare(BarEnds.coveredSpans(f, stack, [claim(s.id, [Qt.rect(0, 0, 50, 300)], {
        "screen": "HDMI-A-1"
      }), claim(s.id, [Qt.rect(0, 0, 50, 300)], {
        "kind": "menu"
      }), claim(t.id, [Qt.rect(0, 0, 50, 300)]), claim(f.id, [Qt.rect(0, 0, 50, 300)])], "DP-1", 0, size), []);
    // A bottom edge measures across from the screen's bottom
    const low = placed([bar("bottom", "pills"), bar("bottom", "floating")], withBorder);
    compare(BarEnds.coveredSpans(low[1], low, [claim(low[0].id, [Qt.rect(400, 500 - 200, 100, 200)], {
        "edge": "bottom"
      })], "DP-1", 0, size), [
      {
        "start": 400,
        "end": 500
      }
    ]);
  }

  function test_stacked_solid_bars() {
    // The border's strip lies over the inner solid bar alone: the outer
    // one reserves its whole extent, and has no stroke at its inner edge
    const bars = [bar("top", "solid", {
        "id": "s1",
        "insideBorder": false
      }), bar("top", "solid", {
        "id": "s2",
        "insideBorder": false
      })];
    const [s1, s2] = placed(bars, withBorder);
    compare(s1.zone, 30);
    compare(s1.frame, 30);
    verify(s1.offBorder);
    compare(s2.zone, 24);
    compare(s2.outer, 30);
    compare(s2.frame, 62);
    verify(!s2.offBorder);
    const e = edge(bars, "top", withBorder);
    compare(e.reserved, 62);
    compare(e.corner, 62);
    compare(e.solidZone, 54);
    // Borderless, each draws its own stroke
    const [b1, b2] = placed(bars, borderless);
    compare(b1.zone, 30);
    compare(b2.frame, 60);
    verify(!b1.offBorder && !b2.offBorder);
    // A pill bar inside a solid one lies on the border's stroke as ever
    const [s, p] = placed([bar("top", "solid", {
        "insideBorder": false
      }), bar("top", "pills")], withBorder);
    compare(s.zone, 24);
    compare(p.outer, 24 + 8 - 2);
    compare(p.frame, 60);
    verify(!p.offBorder);
    compare(edge([bar("top", "solid", {
        "insideBorder": false
      }), bar("top", "pills")], "top", withBorder).corner, 32);
  }

  function test_an_end_meets_the_bars_it_makes_way_for() {
    // A top pill bar (on the longer edge) makes way for the pill bar on
    // the left (the shorter), not the transparent bar inside that: it
    // merges into the pill bar's end, its window ending past it alone
    const bars = [bar("top", "pills"), bar("left", "pills", {
        "id": "l1"
      }), bar("left", "transparent", {
        "id": "l2"
      })];
    const [top, l1, l2] = placed(bars, withBorder);
    compare(top.ends.start.kind, "pillBar");
    compare(top.ends.start.barId, "l1");
    compare(top.ends.start.from, 8 + 22);
    compare(top.ends.end.kind, "border");
    compare(top.ends.end.barId, "");
    compare(top.ends.end.from, 8);
    // The transparent bar makes way for the top bar, held clear of it
    compare(l2.ends.start.kind, "bar");
    compare(l2.ends.start.barId, "top:pills");
    compare(l2.ends.start.from, 8 + 22);
    // A bar making way for the whole stack meets its innermost
    const [side, s1, s2] = placed([bar("left", "transparent"), bar("top", "pills", {
        "id": "a"
      }), bar("top", "pills", {
        "id": "b"
      })], withBorder);
    compare(side.ends.start.barId, "b");
    // (the outer one on the border, taking the frame's room back)
    compare(side.ends.start.from, 8 + 22 + 28);
    // Past solid bars: the border's stroke on the inner one, the window
    // starting past them all
    const [ls] = placed([bar("left", "pills"), bar("top", "solid", {
        "id": "s1",
        "insideBorder": false
      }), bar("top", "solid", {
        "id": "s2",
        "insideBorder": false
      })], withBorder);
    compare(ls.ends.start.kind, "border");
    compare(ls.ends.start.from, 30 + 24 + 8);
    // A solid bar meets the solid bars it makes way for, before the border
    const [st] = placed([bar("top", "solid", {
        "insideBorder": false
      }), bar("left", "solid", {
        "insideBorder": false
      })], withBorder);
    compare(st.ends.start.from, 24);
    // ...and with the border off, a solid bar meeting a solid bar meets a
    // bare edge, not its stroke: solid bars lie side by side at the edge
    const [sb] = placed([bar("top", "solid", {
        "insideBorder": false
      }), bar("left", "solid", {
        "insideBorder": false
      })], borderless);
    compare(sb.ends.start.kind, "bare");
    verify(sb.ends.start.joinable && sb.ends.start.straight);
    compare(sb.ends.start.barId, "left:solid");
    // ...and with the border off, a pill bar joins the inner one's stroke
    const [lb] = placed([bar("left", "pills", {
        "insideBorder": false
      }), bar("top", "solid", {
        "id": "s1",
        "insideBorder": false
      }), bar("top", "solid", {
        "id": "s2",
        "insideBorder": false
      })], borderless);
    compare(lb.ends.start.kind, "solidBar");
    compare(lb.ends.start.barId, "s2");
    compare(lb.ends.start.from, 60);
  }

  function test_layer_ranks() {
    // Floating bars map before floating pills (one layer rule), then in
    // config order; each edge, rule and screen apart
    const bars = [bar("top", "floatingPills"), bar("top", "floating", {
        "id": "f1"
      }), bar("bottom", "floating", {
        "id": "f2"
      }), bar("top", "pills"), bar("top", "floating", {
        "id": "other",
        "monitor": "HDMI-A-1"
      }), bar("left", "floating", {
        "id": "short"
      }), bar("top", "floating", {
        "id": "off",
        "enabled": false
      })];
    compare(placed(bars, withBorder).map(b => b.layerRank), [1, 0, 0, 0, 0, 0, 0]);
  }

  // A bar turning auto-hiding (a window rule hides it: reserveSpace false)
  // remaps no bar window: the layer ranks stay
  function test_layer_ranks_ignore_reserve_space() {
    const set = reserve => [bar("top", "floatingPills"), bar("top", "floating", {
          "id": "f1",
          "reserveSpace": reserve
        }), bar("top", "pills", {
          "reserveSpace": reserve
        })];
    compare(placed(set(false), withBorder).map(b => b.layerRank), placed(set(true), withBorder).map(b => b.layerRank));
  }

  // Tabs reach the outer edge of what the widgets sit on, inside any
  // stroke there
  function test_tab_edge() {
    compare(BarEnds.tabEdge({
      "kind": "solid",
      "insideBorder": false
    }, 2), 0);
    // A pill bar on the border reaches back over the frame
    compare(BarEnds.tabEdge({
      "kind": "pills",
      "insideBorder": true,
      "stripCover": 6
    }, 2), 0);
    // ...one stacked inside another bar lies on its stroke
    compare(BarEnds.tabEdge({
      "kind": "pills",
      "insideBorder": true,
      "stripCover": 0
    }, 2), 2);
    compare(BarEnds.tabEdge({
      "kind": "transparent",
      "insideBorder": true
    }, 2), 2);
    compare(BarEnds.tabEdge({
      "kind": "transparent",
      "insideBorder": false
    }, 2), 0);
    compare(BarEnds.tabEdge({
      "kind": "floating",
      "island": true,
      "insideBorder": true,
      "islandStart": 12
    }, 2), 14);
  }

  // The accent line sits inside whatever stroke is at its edge: per bar
  // kind, along the outer edge and the inner one (a 3 px line, 2 px
  // strokes)
  function test_accent_inset() {
    const inset = (bar, side) => BarEnds.accentInset(Object.assign({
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
        "extent": 30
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
      "islandStart": 12
    };
    compare([inset(floating, "outer"), inset(floating, "inner")], [14, 25], "floating: inside its island's stroke at both");
    compare(inset(solid, null), 28, "no line: no width");
  }

  function test_tab_bounds() {
    const opts = {
      "border": true,
      "borderWidth": 2,
      "radius": 12
    };
    // Inside each island's stroke, its curve inside it
    compare(BarEnds.tabBounds({
      "kind": "floatingPills",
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
        "startRadius": 10,
        "endRadius": 10
      }
    ]);
    // A transparent bar's frame: the border's corner where an end meets it
    compare(BarEnds.tabBounds({
      "kind": "transparent",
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
        "startRadius": 10,
        "endRadius": 0
      }
    ]);
    // No border, or a frame bar: nothing takes their corners
    compare(BarEnds.tabBounds({
      "kind": "transparent"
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
    compare(at("transparent"), 5);
    // Within the corner's curve, which takes the tab's corner instead
    compare(at("transparent", {
      "vertical": true
    }), Infinity);
    compare(at("floating"), Infinity);
  }
}
