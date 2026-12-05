import QtQuick
import QtTest
import qs.components.methods.bar
import qs.components.methods.placement
import "bar/Fixtures.js" as Fixtures

// BarStacks' pure rules: where each bar on an edge lies in its stack, what it
// reserves, which bar its popouts grow out of and where outer popouts cover it.
TestCase {
  name: "BarStacks"

  function placed(bars, opts) {
    return BarEnds.withEnds(bars, opts);
  }
  function edge(bars, name, opts) {
    return EdgeBands.stackEdgeOf(BarStacks.stacksOn(placed(bars, opts), "DP-1")[name], opts);
  }

  function test_a_lone_bar_places_as_before() {
    // Pill bar on the border: it reaches back over the whole frame to the
    // screen edge, reserving its extent less that, its pills hanging off
    // the border's stroke (stripCover in from its outer edge)
    let [b] = placed([Fixtures.handBar("top", "pills")], Fixtures.withBorder);
    compare(b.zone, 30);
    compare(b.taken, 22);
    compare(b.outer, 0);
    compare(b.frame, 30);
    compare(b.outerReach, 8);
    compare(b.stripCover, 6);
    verify(b.innermost && b.facesWindows && !b.offBorder);
    let e = edge([Fixtures.handBar("top", "pills")], "top", Fixtures.withBorder);
    compare(e.reserved, 30);
    compare(e.frame, 30);
    compare(e.corner, 8);
    compare(e.insideTaken, 22);
    verify(!e.borderStrip);
    // A transparent bar keeps its trim facing the windows
    [b] = placed([Fixtures.handBar("top", "none")], Fixtures.withBorder);
    compare(b.trim, 10);
    compare(b.zone, 20);
    compare(edge([Fixtures.handBar("top", "none")], "top", Fixtures.withBorder).reserved, 26);
    // A solid bar under the border's strip, which lies over its inner part
    [b] = placed([Fixtures.handBar("top", "solid", {
        "insideBorder": false
      })], Fixtures.withBorder);
    compare(b.zone, 24);
    compare(b.outer, 0);
    compare(b.frame, 32);
    verify(!b.offBorder);
    e = edge([Fixtures.handBar("top", "solid", {
        "insideBorder": false
      })], "top", Fixtures.withBorder);
    compare(e.reserved, 32);
    compare(e.frame, 32);
    compare(e.corner, 32);
    compare(e.solidZone, 24);
    verify(e.borderStrip);
    // A solid bar reserving nothing is laid inside the border: the frame
    // line stays the border's
    e = edge([Fixtures.handBar("top", "solid", {
        "insideBorder": false,
        "reserveSpace": false
      })], "top", Fixtures.withBorder);
    compare(e.reserved, 8);
    compare(e.frame, 8);
    compare(e.corner, 8);
    verify(!e.borderStrip);
    // Borderless
    [b] = placed([Fixtures.handBar("top", "pills", {
        "insideBorder": false
      })], Fixtures.borderless);
    compare(b.zone, 30);
    compare(b.outer, 0);
    compare(b.frame, 30);
    compare(edge([Fixtures.handBar("top", "pills", {
        "insideBorder": false
      })], "top", Fixtures.borderless).reserved, 30);
    compare(edge([], "top", Fixtures.withBorder).frame, 8, "no bar: the border");
    compare(edge([], "top", Fixtures.borderless).frame, 0);
  }

  // A bar out of place (hidden, or sliding) is absent from its edge:
  // inner and frame are of what lies outside it
  function test_away_bars_are_absent_from_the_edge() {
    const bars = [Fixtures.handBar("top", "island"), Fixtures.handBar("top", "none")];
    const outer = edge([bars[0]], "top", Fixtures.withBorder);
    const both = edge(bars, "top", Fixtures.withBorder);
    compare(both.inner.id, "top:none");
    const innerAway = edge(bars, "top", Object.assign({}, Fixtures.withBorder, {
      "away": ["top:none"]
    }));
    compare(innerAway.inner.id, "top:island", "the bar outside it");
    compare(innerAway.frame, outer.frame, "its frame");
    compare(innerAway.reserved, both.reserved, "reserving as before");
    compare(innerAway.facing.id, both.facing.id);
    const allAway = ["top:island", "top:none"];
    const border = edge(bars, "top", Object.assign({}, Fixtures.withBorder, {
      "away": allAway
    }));
    compare(border.inner, null);
    compare(border.frame, 8, "the border's margin");
    compare(edge(bars, "top", Object.assign({}, Fixtures.borderless, {
      "away": allAway
    })).frame, 0, "no border");
    compare(both.frame, edge(bars, "top", Object.assign({}, Fixtures.withBorder, {
      "away": []
    })).frame, "none away");
    compare(edge(bars, "top", Object.assign({}, Fixtures.withBorder, {
      "away": []
    })).inner.id, BarStacks.innerBarsOn(bars, "DP-1").top.id, "none away: the innermost bar");
    compare(edge(bars, "top", Object.assign({}, Fixtures.withBorder, {
      "away": ["left:solid"]
    })).inner.id, "top:none", "another edge's bars match nothing");
  }

  function test_stack_order_is_the_arrangement() {
    const bars = [Fixtures.handBar("top", "islandPills"), Fixtures.handBar("top", "none", {
        "id": "t1"
      }), Fixtures.handBar("top", "island"), Fixtures.handBar("top", "pills"), Fixtures.handBar("top", "solid", {
        "insideBorder": false
      }), Fixtures.handBar("top", "none", {
        "id": "t2"
      }), Fixtures.handBar("top", "pills", {
        "id": "loose",
        "reserveSpace": false
      }), Fixtures.handBar("left", "pills")];
    const stack = BarStacks.stacksOn(bars, "DP-1").top.map(b => b.id);
    compare(stack, ["top:solid", "top:pills", "top:island", "top:islandPills", "t1", "t2", "loose"]);
    compare(BarStacks.innerBarsOn(bars, "DP-1").top.id, "loose", "the innermost");
    compare(BarStacks.innerBarsOn(bars, "DP-1").left.id, "left:pills");
    compare(BarStacks.innerBarsOn(bars, "DP-1").bottom, null);
  }

  function test_stacked_bars_lie_one_inside_the_other() {
    // Pills outside a transparent bar: the transparent bar's window lands
    // where the pill bar's reserving ends, reaching back onto its far
    // stroke as onto the border's; the pill bar, with a bar reserving
    // inside it, keeps no trim
    const [p, t] = placed([Fixtures.handBar("top", "pills"), Fixtures.handBar("top", "none")], Fixtures.withBorder);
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
    const e = edge([Fixtures.handBar("top", "pills"), Fixtures.handBar("top", "none")], "top", Fixtures.withBorder);
    compare(e.reserved, 8 + 22 + 18);
    compare(e.frame, 58);
    compare(e.inner.id, "top:none");
    compare(e.insideTaken, 22 + 18);
    // A pill bar inside a solid bar isn't on the border's frame: it
    // reaches back onto the stroke alone (the strip's, on the solid bar)
    const [, stacked] = placed([Fixtures.handBar("top", "solid", {
        "insideBorder": false
      }), Fixtures.handBar("top", "pills")], Fixtures.withBorder);
    compare(stacked.outerReach, 2);
    compare(stacked.stripCover, 0);
    compare(stacked.outer, 24 + 8 - 2);
    // Two transparent bars: only the inner one trims
    const [outer, inner] = placed([Fixtures.handBar("top", "none", {
        "id": "a"
      }), Fixtures.handBar("top", "none", {
        "id": "b"
      })], Fixtures.withBorder);
    compare(outer.trim, 0);
    compare(outer.zone, 30);
    compare(inner.trim, 10);
    compare(inner.outer, 8 + 28 - 2);
    // A bar reserving nothing inside: the last reserving one still trims
    const [kept] = placed([Fixtures.handBar("top", "none"), Fixtures.handBar("top", "pills", {
        "reserveSpace": false
      })], Fixtures.withBorder);
    compare(kept.trim, 10);
    verify(kept.facesWindows && !kept.innermost);
    // Borderless: end to end, nothing reached onto
    const [bp, bt] = placed([Fixtures.handBar("top", "pills", {
        "insideBorder": false
      }), Fixtures.handBar("top", "none", {
        "insideBorder": false
      })], Fixtures.borderless);
    compare(bp.frame, 30);
    compare(bt.outer, 30);
    verify(!bt.offBorder);
  }

  function test_floating_bars_stack_inside_full_ones() {
    // A floating bar is arranged last of the reserving kinds: always
    // inside a full bar on its edge, whatever the config order
    const bars = [Fixtures.handBar("top", "islandPills"), Fixtures.handBar("top", "island"), Fixtures.handBar("top", "pills")];
    const stack = BarStacks.stacksOn(bars, "DP-1").top.map(b => b.id);
    compare(stack, ["top:pills", "top:island", "top:islandPills"]);
    const [fp, f, p] = placed(bars, Fixtures.withBorder);
    compare(p.outer, 0);
    compare(f.outer, 8 + 22 - 2);
    compare(fp.outer, 8 + 22 + 28 - 2);
    verify(f.offBorder && fp.offBorder);
  }

  function test_a_transparent_bar_lies_inside_floating_ones() {
    // Transparent bars are laid last: inside a floating bar on its edge,
    // whatever the config order. The floating bar reserves its whole
    // extent, the transparent bar facing the windows trims its gaps_out
    const [t, p, f] = placed([Fixtures.handBar("top", "none"), Fixtures.handBar("top", "pills"), Fixtures.handBar("top", "islandPills", {
        "floatingGap": 6
      })], Fixtures.withBorder);
    compare(BarStacks.stacksOn([t, p, f], "DP-1").top.map(b => b.id), ["top:pills", "top:islandPills", "top:none"]);
    verify(!f.facesWindows && t.facesWindows);
    compare(f.trim, 0);
    compare(f.zone, 30);
    compare(t.trim, 10);
    compare(t.zone, 20);
    compare(t.outer, 8 + 22 + 28 - 2);
    // A transparent bar inside: nothing trimmed but by the innermost
    const [outer, inner] = placed([Fixtures.handBar("top", "none", {
        "id": "a"
      }), Fixtures.handBar("top", "none", {
        "id": "b"
      })], Fixtures.withBorder);
    compare(outer.trim, 0);
    compare(inner.trim, 10);
  }

  function test_the_facing_bar_reserves_last() {
    // A bar reserving nothing is innermost, but the reserved space ends
    // at the reserving bar outside it
    const bars = [Fixtures.handBar("top", "solid"), Fixtures.handBar("top", "none", {
        "reserveSpace": false
      })];
    const e = edge(bars, "top", Fixtures.withBorder);
    compare(e.inner.kind, "none");
    compare(e.facing.kind, "solid");
    compare(edge([Fixtures.handBar("top", "none", {
        "reserveSpace": false
      })], "top", Fixtures.withBorder).facing.kind, "none", "alone, it still decides");
  }

  function test_a_pinned_bar_zones_but_keeps_its_slot() {
    // An auto-hiding pill bar (reserving nothing as configured) inside a
    // solid one, beside a top-right pill bar: pinned, it reserves its
    // extent, but lies, stacks and yields as unpinned
    const solid = Fixtures.handBar("top", "solid", {
      "insideBorder": false
    });
    const auto = extra => Fixtures.handBar("top", "pills", Object.assign({
        "id": "auto",
        "reserveSpace": false
      }, extra));
    const side = Fixtures.handBar("right", "pills");
    const [, hidden] = placed([solid, auto({})], Fixtures.withBorder);
    const [, pinned] = placed([solid, auto({
        "pinned": true
      })], Fixtures.withBorder);
    compare(hidden.zone, 0);
    compare(hidden.taken, 0);
    compare(pinned.zone, 30);
    compare(pinned.taken, 28);
    compare(pinned.outer, hidden.outer, "the same slot");
    compare(pinned.stackIndex, hidden.stackIndex);
    compare(pinned.outerReach, hidden.outerReach);
    compare(pinned.frame, hidden.frame);
    // The edge's reserved space ends past it, pinned only
    compare(edge([solid, auto({})], "top", Fixtures.withBorder).reserved, 24 + 8);
    compare(edge([solid, auto({
        "pinned": true
      })], "top", Fixtures.withBorder).reserved, 24 + 8 + 28);
    // The solid bar faces the windows only while nothing reserving lies
    // inside it
    const [outerHidden] = placed([solid, auto({})], Fixtures.withBorder);
    const [outerPinned] = placed([solid, auto({
        "pinned": true
      })], Fixtures.withBorder);
    verify(outerHidden.facesWindows && !outerPinned.facesWindows);
    // Corners go by the configured reserve: the side bar never yields to it
    const sideEnds = withEnds => withEnds.find(b => b.id === "right:pills").ends.start.barId;
    compare(sideEnds(BarEnds.withEnds([auto({}), side], Fixtures.withBorder)), "");
    compare(sideEnds(BarEnds.withEnds([auto({
        "pinned": true
      }), side], Fixtures.withBorder)), "");
    // Alone on the border it lies on the frame, as a reserving pill bar
    const [lone] = placed([auto({
        "pinned": true
      })], Fixtures.withBorder);
    compare(lone.outerReach, 8);
    compare(lone.zone, 30);
    compare(lone.taken, 22);
  }

  function test_popouts_grow_out_of_the_connected_run() {
    const stack = [Fixtures.handBar("top", "solid", {
        "insideBorder": false
      }), Fixtures.handBar("top", "pills"), Fixtures.handBar("top", "none"), Fixtures.handBar("top", "islandPills")];
    const ids = placed(stack, Fixtures.withBorder).map(b => b.attachId);
    compare(ids, ["top:pills", "top:pills", "top:none", "top:islandPills"]);
    // Solid bars connect to each other and on to the pills
    compare(placed([Fixtures.handBar("top", "solid", {
        "id": "s1",
        "insideBorder": false
      }), Fixtures.handBar("top", "solid", {
        "id": "s2",
        "insideBorder": false
      }), Fixtures.handBar("top", "pills")], Fixtures.withBorder).map(b => b.attachId), ["top:pills", "top:pills", "top:pills"]);
    // A pill bar inside another pill bar strokes no outer side: no run
    compare(placed([Fixtures.handBar("top", "pills", {
        "id": "p1"
      }), Fixtures.handBar("top", "pills", {
        "id": "p2"
      })], Fixtures.withBorder).map(b => b.attachId), ["p1", "p2"]);
    // A pill bar reserving nothing is laid over, never joined
    compare(placed([Fixtures.handBar("top", "solid", {
        "insideBorder": false
      }), Fixtures.handBar("top", "pills", {
        "reserveSpace": false
      })], Fixtures.withBorder).map(b => b.attachId), ["top:solid", "top:pills"]);
    // Borderless: the pills hang off the solid bar's own stroke
    compare(placed([Fixtures.handBar("top", "solid", {
        "insideBorder": false
      }), Fixtures.handBar("top", "pills", {
        "insideBorder": false
      })], Fixtures.borderless).map(b => b.attachId), ["top:pills", "top:pills"]);
    // A bar alone is its own
    compare(placed([Fixtures.handBar("top", "pills")], Fixtures.withBorder)[0].attachId, "top:pills");
  }

  function test_outer_popouts_cover_inner_bars() {
    const stack = placed([Fixtures.handBar("top", "solid", {
        "insideBorder": false
      }), Fixtures.handBar("top", "pills"), Fixtures.handBar("top", "islandPills"), Fixtures.handBar("top", "none")], Fixtures.withBorder);
    const [s, p, f, t] = stack;
    const size = {
      "width": 1000,
      "height": 500
    };
    const claim = (barId, rects, extra) => Object.assign({
        "id": "popout-" + barId,
        "kind": "bar",
        "screen": "DP-1",
        "edge": "top",
        "barId": barId,
        "footprint": rects
      }, extra ?? {});
    // The solid bar's popout, grown out of the pill bar, reaching down past
    // the transparent bar: the two bars inside the pill bar give way under it
    const deep = [claim(s.id, [Qt.rect(100, 0, 200, 300)])];
    compare(BarStacks.coveredSpans({
      "barConfig": t,
      "stack": stack,
      "claims": deep,
      "screenName": "DP-1",
      "zone": 0,
      "size": size
    }), [
      {
        "id": "popout-" + s.id,
        "barId": s.id,
        "start": 100,
        "end": 300,
        "near": 0,
        "far": 300
      }
    ]);
    compare(BarStacks.coveredSpans({
      "barConfig": f,
      "stack": stack,
      "claims": deep,
      "screenName": "DP-1",
      "zone": 0,
      "size": size
    }).length, 1);
    // ...never the bar it grows out of (its pill stretches), nor its own
    compare(BarStacks.coveredSpans({
      "barConfig": p,
      "stack": stack,
      "claims": deep,
      "screenName": "DP-1",
      "zone": 0,
      "size": size
    }), []);
    compare(BarStacks.coveredSpans({
      "barConfig": s,
      "stack": stack,
      "claims": deep,
      "screenName": "DP-1",
      "zone": 0,
      "size": size
    }), []);
    // A popout not reaching a bar's band leaves it
    compare(BarStacks.coveredSpans({
      "barConfig": t,
      "stack": stack,
      "claims": [claim(s.id, [Qt.rect(100, 0, 200, f.frame - 4)])],
      "screenName": "DP-1",
      "zone": 0,
      "size": size
    }), []);
    // Other screens, edges and kinds, and a bar's own or inner popouts
    compare(BarStacks.coveredSpans({
      "barConfig": f,
      "stack": stack,
      "claims": [claim(s.id, [Qt.rect(0, 0, 50, 300)], {
          "screen": "HDMI-A-1"
        }), claim(s.id, [Qt.rect(0, 0, 50, 300)], {
          "kind": "menu"
        }), claim(t.id, [Qt.rect(0, 0, 50, 300)]), claim(f.id, [Qt.rect(0, 0, 50, 300)])],
      "screenName": "DP-1",
      "zone": 0,
      "size": size
    }), []);
    // A bottom edge measures across from the screen's bottom
    const low = placed([Fixtures.handBar("bottom", "pills"), Fixtures.handBar("bottom", "island")], Fixtures.withBorder);
    compare(BarStacks.coveredSpans({
      "barConfig": low[1],
      "stack": low,
      "claims": [claim(low[0].id, [Qt.rect(400, 500 - 200, 100, 200)], {
          "edge": "bottom"
        })],
      "screenName": "DP-1",
      "zone": 0,
      "size": size
    }), [
      {
        "id": "popout-" + low[0].id,
        "barId": low[0].id,
        "start": 400,
        "end": 500,
        "near": 0,
        "far": 200
      }
    ]);
  }

  function test_stacked_solid_bars() {
    // The border's strip lies over the inner solid bar alone: the outer
    // one reserves its whole extent, and has no stroke at its inner edge
    const bars = [Fixtures.handBar("top", "solid", {
        "id": "s1",
        "insideBorder": false
      }), Fixtures.handBar("top", "solid", {
        "id": "s2",
        "insideBorder": false
      })];
    const [s1, s2] = placed(bars, Fixtures.withBorder);
    compare(s1.zone, 30);
    compare(s1.frame, 30);
    verify(s1.offBorder);
    compare(s2.zone, 24);
    compare(s2.outer, 30);
    compare(s2.frame, 62);
    verify(!s2.offBorder);
    const e = edge(bars, "top", Fixtures.withBorder);
    compare(e.reserved, 62);
    compare(e.corner, 62);
    compare(e.solidZone, 54);
    // Borderless, each draws its own stroke
    const [b1, b2] = placed(bars, Fixtures.borderless);
    compare(b1.zone, 30);
    compare(b2.frame, 60);
    verify(!b1.offBorder && !b2.offBorder);
    // A pill bar inside a solid one lies on the border's stroke as ever
    const [s, p] = placed([Fixtures.handBar("top", "solid", {
        "insideBorder": false
      }), Fixtures.handBar("top", "pills")], Fixtures.withBorder);
    compare(s.zone, 24);
    compare(p.outer, 24 + 8 - 2);
    compare(p.frame, 60);
    verify(!p.offBorder);
    compare(edge([Fixtures.handBar("top", "solid", {
        "insideBorder": false
      }), Fixtures.handBar("top", "pills")], "top", Fixtures.withBorder).corner, 32);
  }

  function test_layer_ranks() {
    // Floating bars map before floating pills (one layer rule), then in
    // config order; each edge, rule and screen apart
    const bars = [Fixtures.handBar("top", "islandPills"), Fixtures.handBar("top", "island", {
        "id": "f1"
      }), Fixtures.handBar("bottom", "island", {
        "id": "f2"
      }), Fixtures.handBar("top", "pills"), Fixtures.handBar("top", "island", {
        "id": "other",
        "screenName": "HDMI-A-1"
      }), Fixtures.handBar("left", "island", {
        "id": "short"
      }), Fixtures.handBar("top", "island", {
        "id": "off",
        "enabled": false
      })];
    compare(placed(bars, Fixtures.withBorder).map(b => b.layerRank), [1, 0, 0, 0, 0, 0, 0]);
  }

  // A bar turning auto-hiding (a window rule hides it: reserveSpace false)
  // remaps no bar window: the layer ranks stay
  function test_layer_ranks_ignore_reserve_space() {
    const set = reserve => [Fixtures.handBar("top", "islandPills"), Fixtures.handBar("top", "island", {
          "id": "f1",
          "reserveSpace": reserve
        }), Fixtures.handBar("top", "pills", {
          "reserveSpace": reserve
        })];
    compare(placed(set(false), Fixtures.withBorder).map(b => b.layerRank), placed(set(true), Fixtures.withBorder).map(b => b.layerRank));
  }
}
