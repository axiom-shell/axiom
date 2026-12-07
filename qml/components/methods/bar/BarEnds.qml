pragma Singleton

import QtQuick

// What each end of a bar meets, where bars on perpendicular edges share a
// corner (pure). The compositor hands a corner to the bar it arranges first,
// the one mapped first, which LayerStack's order decides (LayerManager maps
// the bars in it):
// solid bars, then the border, then pill bars (`pills`), then `island` and
// `islandPills` bars alike (one rank: `cornerRankOf`), then bars with no
// surface (`none`); between two of a kind the bar on the screen's shorter
// edge first (`shortEdge`: the side bars on a landscape monitor), so the
// longer bar gives up its length. The other bar's window then ends at the
// owner's reserved line.
//
// Bars stack per edge (BarStacks). An end then meets the bars on the
// perpendicular edge it makes way for (endsOf).
//
// A bar is an enriched bar entry (BarEngine.model): `id`,
// `vertical`, `shortEdge`, `solid`, `kind`, `insideBorder`, `island`,
// `depth`, `floatingGap`, `floatingGapAuto`, `trim` (how much less than its
// depth it reserves, alone on its edge), `enabled`, `reserveSpace` (as
// configured: never for an auto-hiding bar), `pinned` (an auto-hiding bar
// pinned shown, which reserves too: BarStacks' `reserves`), `screenName`,
// `top`/`bottom`/`left`/`right`, `edgeName`, `layerNamespace`.
//
// `options`: { border (the screen border is on), borderWidth, margin (the
// border's width, Appearance.screenMargin), gapsOut (per edge name),
// islandGaps (what an Automatic island gap keeps, per edge name) }.
//
// An end is { kind, joinable, straight, held, reach, over, gap, rule } (rule:
// the id of the `endRows` row that decided it):
// - kind: "border" (the border's stroke), "bare" (a bare screen edge),
//   "solid" (a solid bar's inner stroke, with the border off),
//   "pillBar" (a pill bar it yields to, as a pill bar itself: its end pill
//   merges into that bar's end pill, joining its far stroke as a solid
//   bar's; BarContainer has that bar grow one there if it has none) or
//   "bar" (a bar it yields to that has no stroke to join: a held end)
// - joinable: a pill at that end may join what's there; straight: the
//   join runs straight off it (a bare screen edge) rather than curving
//   into a stroke with a fillet
// - reach: how far the bar's window reaches past its end onto the stroke
//   there (BarWindow's margin), so bar-window 0 is the stroke's outer edge
// - held: the end keeps clear of the bar it yields to, as a surface held
//   off an edge: `over` is how far into the window that bar's frame line
//   (its inner edge) lies, `gap` how far past it the bar's end keeps
// - barId, yieldLine: see endsOf
// A preview (the editor's lone bar) has none of the cross-bar fields: each of
// its ends is `{ kind: "bare", reach: 0, joinable: false, rule }`
QtObject {
  id: root

  // Who wins a shared corner, lowest first: solid, then pills, then
  // `island` and `islandPills` bars alike (both held off the edge), then `none`
  function cornerRankOf(barConfig) {
    return barConfig.island ? BarStacks.rankOf({
      "kind": "island"
    }) : BarStacks.rankOf(barConfig);
  }

  /**
   * How a full bar of `kind` ("solid", "pills" or "none") is built
   * across, from its widgets' `thickness` and its `edgePadding`, with
   * `options` (border, borderWidth, margin). The body is the widgets and
   * their padding either side, at least as deep as the border's strip
   * laid over a solid bar's inner part (so no gap opens under it). A
   * solid bar is the body, and its own stroke deeper with the border off.
   * Pills are the body and their own far stroke, border on or off: a pill
   * bar on the border reaches back over the frame to the screen edge
   * (BarStacks.placeStack's outerReach), so solid and pills reserve the same and
   * place their widgets alike. A transparent bar lies on the border's
   * stroke, its widgets their padding past it.
   * -> { depth (from the window's outer edge), crossStart (where its
   *    widgets start, from there), pillDepth (how far a pill reaches from
   *    there; 0 off a pill bar) }
   */
  function crossGeometry(kind, thickness, edgePadding, options) {
    const bw = options.borderWidth;
    const body = Math.max(options.border ? options.margin - bw : 0, edgePadding + thickness + edgePadding);
    if (kind === "solid")
      return {
        "depth": body + (options.border ? 0 : bw),
        "crossStart": (body - thickness) / 2,
        "pillDepth": 0
      };
    if (kind === "pills")
      return {
        "depth": body + bw,
        "crossStart": (body - thickness) / 2,
        "pillDepth": body + bw
      };
    const outer = options.border ? bw : 0;
    return {
      "depth": outer + edgePadding + thickness + edgePadding,
      "crossStart": outer + edgePadding,
      "pillDepth": 0
    };
  }

  /**
   * What bounds tabs along a bar (BarTabs.tabLimits), from its start:
   * where a corner's curve takes a tab's outer corner at its end. A
   * floating bar's islands (`islands`, [{ start, end }] along the
   * bar), inside their stroke, their corners' curve inside it; on a
   * transparent bar inside the border, the frame's inner sides, the
   * border's rounded corner at an end meeting the border. Other bars'
   * ends fill the corner: nothing bounds them. `options`: { border,
   * borderWidth, radius (the surfaces' corner radius) }.
   * -> [{ start, end, startCornerRadius, endCornerRadius }]
   */
  function tabBounds(barConfig, length, islands, options) {
    const bw = options.borderWidth;
    const curve = Math.max(0, options.radius - bw);
    if (barConfig.island)
      return (islands ?? []).map(island => ({
            "start": island.start + bw,
            "end": island.end - bw,
            "startCornerRadius": curve,
            "endCornerRadius": curve
          }));
    if (barConfig.kind !== "none" || !options.border)
      return [];
    const ends = barConfig.ends ?? {};
    const reach = end => end?.reach ?? 0;
    const corner = end => end?.kind === "border" ? curve : 0;
    return [
      {
        "start": reach(ends.start),
        "end": length - reach(ends.end),
        "startCornerRadius": corner(ends.start),
        "endCornerRadius": corner(ends.end)
      }
    ];
  }

  /**
   * The room a flared tab's fillet has at a bar's ends, for the one
   * fillet radius its tabs share (BarTabs.tabFillet), from config: a
   * pill's free end its pill gap (padding and stroke) past the widgets; a
   * solid bar's end widgets the screen margin in (BarEnds.endInset; with
   * the border off, at least the padding); a transparent bar's the
   * compositor's gaps (`islandGaps`, its ends' edges) past the frame, less
   * the rounded border's corner there. Where a corner's curve takes a
   * tab's outer corner instead (an island's end, a gap within the
   * border's curve) no fillet sits: no limit. `options`: { border,
   * borderWidth, margin, radius, islandGaps }.
   */
  function tabEndRoom(barConfig, options) {
    if (barConfig.kind === "island" || barConfig.kind === "islandPills")
      return Infinity;
    if (barConfig.kind === "pills")
      return barConfig.edgePadding + options.borderWidth;
    if (barConfig.kind === "solid")
      return options.border ? options.margin : Math.max(options.margin, barConfig.edgePadding);
    const gap = Math.min(...root.endEdges(barConfig).map(side => options.islandGaps?.[side] ?? 0));
    const curve = options.border ? Math.max(0, options.radius - options.borderWidth) : 0;
    return gap < curve ? Infinity : gap - curve;
  }

  /**
   * How far along a solid or pill bar its first or last widgets sit from
   * its window's start at `end` (one of its ends, endsOf), where that end
   * isn't held: past the line its window counts from (`yieldLine`), as both
   * are part of the frame, so solid and pills place them alike: the screen
   * margin (with the border off, at least the bar's `edgePadding`), from
   * the perpendicular screen edge or past the bars there it makes way
   * for. A bar inside the border counts `yieldLine` from the border's margin
   * already, and its window reaches `reach` back onto the stroke there.
   * An end pill joins the frame (or the stroke it meets) squarely, filling
   * the corner as a solid bar does, so no fillet's room is kept and the
   * radius never counts. `options`: { border, margin }.
   */
  function endInset(barConfig, end, options) {
    const line = options.border ? options.margin : Math.max(options.margin, barConfig.edgePadding);
    const counted = options.border && !barConfig.solid ? options.margin : 0;
    return line - counted + end.reach;
  }

  /**
   * Where windows start along a bar not part of the frame (floating,
   * floating pills, transparent), from its window's start at an unheld
   * `end` (its start with `atStart`, endsOf): past the frame, or the bars
   * there it makes way for, by the compositor's gaps_out on that side
   * (`islandGaps`: with no backend, what an Automatic float gap keeps).
   * A floating bar's islands end on that line; a transparent
   * bar's first and last widgets do. Its own float gap never counts along
   * it. `options`: { islandGaps }.
   */
  function windowInset(barConfig, end, atStart, options) {
    const side = root.endEdges(barConfig)[atStart ? 0 : 1];
    return end.reach + (options.islandGaps?.[side] ?? 0);
  }

  // Whether a bar lies along its screen's shorter edge (`width` × `height`
  // the screen's): a side bar on a landscape or square screen, a top or
  // bottom one on a portrait screen. Of two bars of a kind, it takes the
  // corner.
  function onShortEdge(vertical, width, height) {
    return vertical ? width >= height : width < height;
  }

  // Whether `barConfig` makes way at a corner for `other`, the bar on the
  // perpendicular edge there. A bar that reserves nothing pushes nothing
  // aside, so nothing yields to it.
  function yieldsTo(barConfig, other) {
    if (!other || other === barConfig || !other.enabled || !other.reserveSpace)
      return false;
    const a = root.cornerRankOf(barConfig), b = root.cornerRankOf(other);
    return b < a || (b === a && !barConfig.shortEdge && !!other.shortEdge);
  }

  // The edges a bar's start and end meet: top and bottom for a side bar,
  // left and right for a top or bottom one
  function endEdges(barConfig) {
    return barConfig.vertical ? ["top", "bottom"] : ["left", "right"];
  }

  // What one end of a bar meets, first row of `endRows` that holds: each
  // row's `when` names a predicate and its `then` the function that gives
  // the end, both taking `input`. `meets` is the bar on the perpendicular
  // edge there (or null), `side` that edge's name, `preview` a bar standing
  // alone (the bar editor's live one). The end carries its row's id as
  // `rule`.
  function endOf(input) {
    const row = root.endRows.find(candidate => candidate.when === true || root[candidate.when](input));
    return Object.assign(root[row.then](input), {
      "rule": row.id
    });
  }

  // The end rules, first match wins: a preview stands alone; a bar that
  // doesn't yield meets the frame; a solid bar sits outside the border, so
  // a bar inside it meets the border's stroke as ever, the border strip
  // lying on the solid bar, and with the border off it meets the solid
  // bar's own inner stroke, which it joins as it would the border (a fillet
  // into it); two pill bars: the yielding one's window ends at the other's
  // reserved line, the far side of its pills, so it reaches back onto their
  // far stroke; anything else is held clear of it
  readonly property var endRows: [
    {
      "id": "previewStandsAlone",
      "when": "standsAlone",
      "then": "endAlone",
      "why": "a bar the editor previews has no other bar to meet"
    },
    {
      "id": "frameEnd",
      "when": "meetsFrame",
      "then": "endOnFrame",
      "why": "a bar that makes way for nothing, or only a solid bar the border lies on, ends on the frame"
    },
    {
      "id": "solidStrokeEnd",
      "when": "meetsSolidStroke",
      "then": "endOnSolidStroke",
      "why": "with the border off, a solid bar's own inner stroke is what the end meets"
    },
    {
      "id": "pillBarMeetsPillBar",
      "when": "meetsPillBar",
      "then": "endOnPillBar",
      "why": "a pill bar meeting a pill bar reaches back onto its far stroke"
    },
    {
      "id": "heldEnd",
      "when": true,
      "then": "endHeldClear",
      "why": "a bar with no stroke to join is kept clear of"
    }
  ]

  // A bar standing alone (a preview)
  function standsAlone(input) {
    const {
      preview
    } = input;
    return preview === true;
  }

  // A bar that makes way for no bar, or for a solid bar the border (or its
  // own solid look) hides the stroke of
  function meetsFrame(input) {
    const {
      barConfig,
      meets,
      options
    } = input;
    return !root.yieldsTo(barConfig, meets) || (meets.solid && (options.border || barConfig.solid));
  }

  // The bar it makes way for is a solid one
  function meetsSolidStroke(input) {
    const {
      meets
    } = input;
    return meets.solid;
  }

  // Both it and the bar it makes way for are pill bars
  function meetsPillBar(input) {
    const {
      barConfig,
      meets
    } = input;
    return barConfig.kind === "pills" && meets.kind === "pills";
  }

  // An end of a bar standing alone: a bare one that joins nothing
  function endAlone(input) {
    return {
      "kind": "bare",
      "reach": 0,
      "joinable": false
    };
  }

  // An end meeting the frame: the border's stroke, or a bare screen edge
  function endOnFrame(input) {
    const {
      barConfig,
      options
    } = input;
    return {
      "kind": options.border ? "border" : "bare",
      "joinable": true,
      "straight": !options.border,
      "held": false,
      "reach": barConfig.insideBorder ? options.borderWidth : 0,
      "over": 0,
      "gap": 0
    };
  }

  // An end joining the inner stroke of the solid bar it yields to, its
  // window reaching back onto that stroke
  function endOnSolidStroke(input) {
    return root._barStroke("solid", input);
  }

  // An end joining the far stroke of the pill bar it yields to
  function endOnPillBar(input) {
    return root._barStroke("pillBar", input);
  }

  // An end joining the far stroke of the bar it yields to (`kind` "solid"
  // or "pillBar"), its window reaching back onto that stroke
  function _barStroke(kind, input) {
    const {
      options
    } = input;
    return {
      "kind": kind,
      "joinable": true,
      "straight": false,
      "held": false,
      "reach": options.borderWidth,
      "over": 0,
      "gap": 0
    };
  }

  // An end held clear of the bar it yields to: its window ends at that
  // bar's reserved line, `trim` short of its inner edge (a transparent
  // bar's gaps_out). Its own island gap past that edge, or (Automatic, and
  // for bars without one) as far as windows start past it: a floating bar's
  // Automatic gap is islandGaps', the screen margin with no backend.
  function endHeldClear(input) {
    const {
      barConfig,
      meets,
      side,
      options
    } = input;
    const over = meets.trim ?? 0;
    const auto = Math.max(0, ((barConfig.island ? options.islandGaps : options.gapsOut)?.[side] ?? 0) - over);
    return {
      "kind": "bar",
      "joinable": false,
      "straight": false,
      "held": true,
      "reach": 0,
      "over": over,
      "gap": barConfig.island && !barConfig.floatingGapAuto ? barConfig.floatingGap : auto
    };
  }

  // { start, end } for a bar, `stacks` the bars on its screen by edge
  // name, outer first (BarStacks.stacksOn, each with its place: BarStacks.placeStack). An end
  // meets the bars on the perpendicular edge it makes way for, which
  // Hyprland arranges before it: a prefix of that edge's stack, as layer
  // rules order kinds the same way on every edge. What it meets is the
  // innermost of them, and its window ends past them all: `yieldLine` is how
  // far from that perpendicular screen edge (the border's margin too,
  // for a bar inside it), before its `reach`, and `barId` the id of the
  // bar it meets ("" for the frame).
  function endsOf(barConfig, stacks, options) {
    const end = side => {
      const before = (stacks[side] ?? []).filter(other => root.yieldsTo(barConfig, other));
      const meets = before.length > 0 ? before[before.length - 1] : null;
      const yieldLine = before.reduce((sum, other) => sum + other.taken, options.border && !barConfig.solid ? options.margin : 0);
      return Object.assign(root.endOf({
        "barConfig": barConfig,
        "meets": meets,
        "side": side,
        "options": options,
        "preview": false
      }), {
        "barId": meets?.id ?? "",
        "yieldLine": yieldLine
      });
    };
    const [s, e] = root.endEdges(barConfig);
    return {
      "start": end(s),
      "end": end(e)
    };
  }

  // Each bar of a preview standing alone: no bar meets either end of it, and
  // it keeps no place in a stack
  function withEndsAlone(bars, options) {
    return bars.map(barConfig => {
      const [s, e] = root.endEdges(barConfig);
      const end = side => root.endOf({
          "barConfig": barConfig,
          "meets": null,
          "side": side,
          "options": options,
          "preview": true
        });
      return Object.assign({}, barConfig, {
        "ends": {
          "start": end(s),
          "end": end(e)
        },
        "outerReach": 0,
        "stripCover": 0,
        "rules": {
          "outerReach": "previewStandsAlone",
          "stripCover": "previewStandsAlone"
        }
      });
    });
  }

  // The bars, each placed in its edge's stack (BarStacks.placeStack; a
  // disabled bar as if alone there), with its LayerSlot rank (`layerRank`,
  // BarStacks.layerRankOf), its `ends` (endsOf) among the bars on its screen
  // and the id of the bar its popouts grow out of (`attachId`,
  // BarStacks.joinedFrom), whether it reserves its space (`reserves`) and the
  // rule that says so (`rules.reserves`), and whether its pills close on
  // their outer side (`pillsClosed`, BarStacks.innerPillsCloseOutside; its
  // rule `rules.pillsClosed` only where they do)
  function withEnds(bars, options) {
    const placedByBar = new Map();
    const screenNames = [...new Set(bars.map(bar => bar.screenName))];
    for (const screenName of screenNames) {
      const stacks = BarStacks.stacksOn(bars, screenName);
      for (const edge in stacks)
        BarStacks.placeStack(stacks[edge], options).forEach(p => placedByBar.set(stacks[edge][p.stackIndex], p));
    }
    const placed = bars.map(bar => Object.assign(placedByBar.get(bar) ?? BarStacks.placeStack([bar], options)[0], {
        "layerRank": BarStacks.layerRankOf(bar, bars)
      }));
    const stacksByScreen = new Map();
    const stacksOf = screenName => {
      if (!stacksByScreen.has(screenName))
        stacksByScreen.set(screenName, BarStacks.stacksOn(placed, screenName));
      return stacksByScreen.get(screenName);
    };
    return placed.map(bar => {
      const closed = BarStacks.innerPillsCloseOutside(bar, stacksOf(bar.screenName)[bar.edgeName]);
      return Object.assign(bar, {
        "ends": root.endsOf(bar, stacksOf(bar.screenName), options),
        "attachId": BarStacks.joinedFrom(stacksOf(bar.screenName)[bar.edgeName], bar).id,
        "reserves": BarStacks.reserves(bar),
        "pillsClosed": closed,
        "rules": Object.assign({
          "reserves": BarStacks.reservesOf(bar).rule
        }, closed ? {
          "pillsClosed": "innerPillsCloseOutside"
        } : {})
      });
    });
  }
}
