pragma Singleton

import QtQuick

// What each end of a bar meets, where bars on perpendicular edges share a
// corner (pure). The compositor hands a corner to the bar it arranges first,
// the one mapped first, which LayerStack's order decides (LayerManager maps
// the bars in it):
// solid bars, then the border, then pill bars (`pills`), then `island` bars,
// then `islandPills`, then bars with no surface (`none`); between two of a kind the bar on the screen's shorter
// edge first (`shortEdge`: the side bars on a landscape monitor), so the
// longer bar gives up its length. The other bar's window then ends at the
// owner's reserved line.
//
// Bars may stack on one edge: the compositor arranges them outer first in
// that same order of kinds (stacksOn), each in what the ones before it
// left, and placeStack says where each lies; an end then meets the bars on
// the perpendicular edge it makes way for (endsOf).
//
// A bar is an enriched bar entry (BarEngine.model): `id`,
// `vertical`, `shortEdge`, `solid`, `kind`, `insideBorder`, `island`,
// `depth`, `floatingGap`, `floatingGapAuto`, `trim` (how much less than its
// extent it reserves, alone on its edge), `enabled`, `reserveSpace` (as
// configured: never for an auto-hiding bar), `pinned` (an auto-hiding bar
// pinned shown, which reserves too: `reserves`), `screenName`,
// `top`/`bottom`/`left`/`right`, `edgeName`, `layerNamespace`.
//
// Stack order, corners and connected runs go by the configured reserve
// alone, and zones by the effective one (`reserves`), so an auto-hiding
// bar keeps its slot and pinning it never hands a corner over.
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
// - barId, from: see endsOf
// A preview (the editor's lone bar) has none of the cross-bar fields: each of
// its ends is `{ kind: "bare", reach: 0, joinable: false, rule }`
QtObject {
  id: root

  // Whether a bar reserves its space now: as configured, or pinned shown
  // (an auto-hiding bar)
  function reserves(barConfig) {
    return root.reservesOf(barConfig).value;
  }

  // Whether a bar reserves its space and which rule says so: `{ value,
  // rule }` from the first of these that applies
  function reservesOf(barConfig) {
    return root.pinnedReserves(barConfig) ?? root.hiddenByRuleAutoHides(barConfig) ?? root.autoHidingReservesNothing(barConfig) ?? root.reservesAsConfigured(barConfig);
  }

  // An auto-hiding bar pinned shown reserves its space
  function pinnedReserves(barConfig) {
    return barConfig.pinned ? {
      "value": true,
      "rule": "pinnedReserves"
    } : null;
  }

  // A bar a window rule hides auto-hides, so it reserves nothing
  function hiddenByRuleAutoHides(barConfig) {
    return barConfig.hiddenByRule ? {
      "value": false,
      "rule": "hiddenByRuleAutoHides"
    } : null;
  }

  // An auto-hiding bar not pinned reserves nothing, whatever it is
  // configured to
  function autoHidingReservesNothing(barConfig) {
    return barConfig.autoHiding ? {
      "value": false,
      "rule": "autoHidingReservesNothing"
    } : null;
  }

  // Any other bar reserves what it is configured to
  function reservesAsConfigured(barConfig) {
    return {
      "value": !!barConfig.reserveSpace,
      "rule": "reservesAsConfigured"
    };
  }

  // Where a kind of bar is arranged on its edge, lowest first: solid bars
  // (then the border), `pills`, `island`, `islandPills`, then
  // bars with no surface (`none`). `island` and `islandPills` bars share a
  // namespace (`axiom-bar-floating`), so their order is LayerSlot's rank (layerRank)
  readonly property var stackRanks: [
    {
      "name": "solid",
      "rank": 0,
      "why": "a solid bar is arranged first, outside the border"
    },
    {
      "name": "pills",
      "rank": 1,
      "why": "a pill bar lies inside the border's strip"
    },
    {
      "name": "island",
      "rank": 2,
      "why": "a floating bar is held off the edge, after the pill bars"
    },
    {
      "name": "islandPills",
      "rank": 3,
      "why": "floating pills share the floating namespace and follow its bars"
    },
    {
      "name": "none",
      "rank": 4,
      "why": "a bar with no surface lies on whatever is left"
    }
  ]

  // Where `barConfig` is arranged among the kinds (stackRanks), lowest first
  function rankOf(barConfig) {
    return root.stackRanks.find(row => row.name === barConfig.kind).rank;
  }

  // Who wins a shared corner, lowest first: solid, then pills, then
  // floating (bars and pills held off the edge, alike), then transparent
  function cornerRankOf(barConfig) {
    return barConfig.island ? root.rankOf({
      "kind": "island"
    }) : root.rankOf(barConfig);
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
   * (placeStack's outerReach), so solid and pills reserve the same and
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
   * Where a tab (widgetShape tab) reaches out to across a bar, in from its
   * window's outer edge: the outer edge of what its widgets sit on, inside
   * any stroke there. A solid bar's is its window's edge (the screen edge,
   * or the bar outside it). A pill bar on the border reaches back over the
   * frame, its pills one with it, so its tabs run to the screen edge too.
   * Any other bar inside the border lies on a stroke (the border's, or a
   * bar's outside it): its tabs stop inside it. A floating bar's reach its
   * island's stroke. With the border off a transparent bar's run to the
   * screen edge. `barConfig`: an enriched bar (with placeStack's stripCover).
   */
  function tabEdge(barConfig, borderWidth) {
    if (barConfig.island)
      return barConfig.islandNear + borderWidth;
    if (barConfig.insideBorder && !(barConfig.stripCover > 0))
      return borderWidth;
    return 0;
  }

  /**
   * How far in from a bar's window's outer edge its accent line (its
   * look's accentLine: { side, width }, or null) starts across it, inside
   * whatever stroke is there. Along the outer edge: a floating bar's
   * inside its island's stroke; a pill bar's past the frame it reaches
   * back over (stripCover) and the stroke it overlaps; a bar inside the
   * border inside the border's stroke; else at the edge. Along the inner
   * edge, its width back from it: a pill bar's from its pills' far stroke
   * (pillDepth), a solid or floating bar's from its own stroke there, a
   * transparent bar's from its extent. `barConfig`: an enriched bar (with
   * placeStack's stripCover).
   */
  function accentInset(barConfig, borderWidth) {
    const line = barConfig.look.accentLine;
    const width = line?.width ?? 0;
    if (line?.side === "outer") {
      if (barConfig.island)
        return barConfig.islandNear + borderWidth;
      return barConfig.pills ? barConfig.stripCover + barConfig.overlap : barConfig.insideBorder ? borderWidth : 0;
    }
    if (barConfig.pills)
      return barConfig.pillDepth - borderWidth - width;
    return barConfig.depth - width - (barConfig.solid || barConfig.island ? borderWidth : 0);
  }

  /**
   * What bounds tabs along a bar (BarTabs.tabLimits), from its start:
   * where a corner's curve takes a tab's outer corner at its end. A
   * floating bar's islands (`islands`, [{ start, length }] along the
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
            "end": island.start + island.length - bw,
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
   * isn't held: past the line its window counts from (`from`), as both
   * are part of the frame, so solid and pills place them alike: the screen
   * margin (with the border off, at least the bar's `edgePadding`), from
   * the perpendicular screen edge or past the bars there it makes way
   * for. A bar inside the border counts `from` from the border's margin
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
  // name, outer first (stacksOn, each with its place: placeStack). An end
  // meets the bars on the perpendicular edge it makes way for, which
  // Hyprland arranges before it: a prefix of that edge's stack, as layer
  // rules order kinds the same way on every edge. What it meets is the
  // innermost of them, and its window ends past them all: `from` is how
  // far from that perpendicular screen edge (the border's margin too,
  // for a bar inside it), before its `reach`, and `barId` the id of the
  // bar it meets ("" for the frame).
  function endsOf(barConfig, stacks, options) {
    const end = side => {
      const before = (stacks[side] ?? []).filter(other => root.yieldsTo(barConfig, other));
      const meets = before.length > 0 ? before[before.length - 1] : null;
      const from = before.reduce((sum, other) => sum + other.taken, options.border && !barConfig.solid ? options.margin : 0);
      return Object.assign(root.endOf({
        "barConfig": barConfig,
        "meets": meets,
        "side": side,
        "options": options,
        "preview": false
      }), {
        "barId": meets?.id ?? "",
        "from": from
      });
    };
    const [s, e] = root.endEdges(barConfig);
    return {
      "start": end(s),
      "end": end(e)
    };
  }

  function _edgeName(barConfig) {
    return barConfig.top ? "top" : barConfig.bottom ? "bottom" : barConfig.left ? "left" : "right";
  }

  // The enabled bars on a screen (`screenName`) by edge name, each edge's
  // outer first, as the compositor arranges them: those reserving space
  // by kind (rankOf), then those reserving none (laid out in what's
  // left once everything has reserved); within a kind, in config order
  function stacksOn(bars, screenName) {
    const stacks = {
      "top": [],
      "bottom": [],
      "left": [],
      "right": []
    };
    bars.forEach((bar, index) => {
      if (bar.enabled && bar.screenName === screenName)
        stacks[root._edgeName(bar)].push({
          "bar": bar,
          "index": index
        });
    });
    const key = e => [e.bar.reserveSpace ? 0 : 1, root.rankOf(e.bar), e.index];
    const compare = (a, b) => {
      const ka = key(a), kb = key(b);
      return ka[0] - kb[0] || ka[1] - kb[1] || ka[2] - kb[2];
    };
    for (const edge in stacks)
      stacks[edge] = stacks[edge].sort(compare).map(e => e.bar);
    return stacks;
  }

  // The innermost enabled bar on each edge of a screen (`screenName`), or
  // null: what surfaces arranged after every bar (edge popouts, docks,
  // floating menus) meet
  function edgesOn(bars, screenName) {
    const stacks = root.stacksOn(bars, screenName);
    const edges = {};
    for (const edge in stacks)
      edges[edge] = stacks[edge].length > 0 ? stacks[edge][stacks[edge].length - 1] : null;
    return edges;
  }

  /**
   * Each bar of an edge's stack (stacksOn, outer first) with its place in
   * it, as the compositor arranges them: the reserving solid bars from
   * the screen edge, the border's margin, the other reserving bars, then
   * those reserving nothing, laid over what's left. Adds:
   *   stackIndex (0 outermost), innermost (the last on the edge),
   *   facesWindows (no bar inside it reserves space, so windows start
   *     right past it), trim (reserveTrim while it faces the windows; a
   *     bar with one reserving inside it reserves its whole extent),
   *   offBorder (the border's stroke isn't on it: a bar inside the border
   *     with another inside the border outside it, or a solid bar with
   *     the border on that the border's strip doesn't lie over, one with
   *     another solid bar inside it),
   *   zone (the exclusive zone it sets: BarWindow), taken (how much it
   *     reserves: its zone and its -borderWidth margin inside the border),
   *   outer (where its window's outer edge is, from the screen edge),
   *   band (the span its window covers across the edge, from the screen
   *     edge: { near: outer, far: outer + depth }),
   *   outerReach (how far its window reaches back past where it's laid:
   *     onto the border's stroke for a bar inside the border, or for a
   *     pill bar on the border itself, over the whole frame: BarWindow's
   *     outer margin), stripCover (how far in from its window's outer
   *     edge the border's stroke lies under such a pill bar, where its
   *     pills hang off; else 0),
   *   frame (its inner side, from the screen edge: its inner edge, the
   *     border's stroke for a solid bar it lies over, or where a solid bar
   *     reserving nothing is laid, inside the border, which it covers)
   * Integrated edge menus' zones, arranged before it all, aren't counted.
   */
  function placeStack(stack, options) {
    const w = options.border ? options.borderWidth : 0;
    const solids = stack.filter(bar => bar.solid && bar.reserveSpace);
    const strip = options.border && solids.length > 0 ? solids[solids.length - 1] : null;
    const placed = [];
    let line = 0;
    let borderLaid = !options.border;
    let insideBefore = false;
    stack.forEach((bar, index) => {
      // The border's strip is arranged after the reserving solid bars
      if (!borderLaid && !(bar.solid && bar.reserveSpace)) {
        line += options.margin;
        borderLaid = true;
      }
      const next = stack.slice(index + 1).find(other => root.reserves(other)) ?? null;
      const facesWindows = next === null;
      // Only a bar facing the windows trims (a transparent bar's gaps_out,
      // its reserveTrim): one with a reserving bar inside it reserves its
      // whole extent. (Transparent bars are laid last, so nothing but
      // another transparent bar reserves inside one.)
      const trim = facesWindows ? bar.trim : 0;
      const onStrip = bar === strip;
      let zone = 0;
      if (root.reserves(bar))
        zone = Math.max(0, (onStrip ? bar.depth - options.margin + options.borderWidth : bar.depth) - trim);
      // A bar inside the border reaches back onto its stroke. A pill bar
      // lying on the border itself reaches back over the whole frame to
      // the screen edge, its pills over the strip (`stripCover`, past
      // which they hang off the stroke), so it lies, reserves and places
      // its widgets as a solid bar would
      const onFrame = options.border && bar.kind === "pills" && line === options.margin;
      const reach = onFrame ? options.margin : bar.insideBorder ? w : 0;
      const taken = zone > 0 ? zone - reach : 0;
      const outer = line - reach;
      let frame = outer + bar.depth;
      if (bar.solid && options.border)
        frame = !bar.reserveSpace ? outer : onStrip ? outer + bar.depth + options.borderWidth : outer + bar.depth;
      placed.push(Object.assign({}, bar, {
        "stackIndex": index,
        "innermost": index === stack.length - 1,
        "facesWindows": facesWindows,
        "trim": trim,
        "offBorder": options.border && (bar.solid ? bar.reserveSpace && !onStrip : bar.insideBorder && insideBefore),
        "zone": zone,
        "taken": taken,
        "outer": outer,
        "band": {
          "near": outer,
          "far": outer + bar.depth
        },
        "frame": frame,
        "outerReach": reach,
        "stripCover": onFrame ? options.margin - options.borderWidth : 0
      }));
      if (bar.insideBorder && bar.reserveSpace)
        insideBefore = true;
      line += taken;
    });
    return placed;
  }

  /**
   * The bar a bar's own popouts grow out of, in its edge's placed stack
   * (placeStack, outer first): past every connected bar lying inside it,
   * the innermost of the run. A solid or pill bar connects to the
   * reserving solid or pill bar next inside it (the border's strip lies
   * between them, or the pills hang off the solid bar's stroke), so its
   * popout grows out of that bar as an edge popout would: from its pill,
   * stretched to carry it, or between them from the border. The run stops
   * at a transparent or floating bar (nothing joins them: covered), at
   * one reserving nothing and at a pill bar off the border (its pills
   * stroke no outer side). Any other bar is its own.
   */
  function joinedFrom(placed, barConfig) {
    const index = placed.findIndex(other => other.id === barConfig.id);
    if (index < 0)
      return barConfig;
    const connects = other => other.reserveSpace && (other.solid || (other.kind === "pills" && !other.offBorder));
    if (!connects(placed[index]))
      return placed[index];
    let last = index;
    while (last + 1 < placed.length && connects(placed[last + 1]))
      last++;
    return placed[last];
  }

  /**
   * Where the popouts of the bars outside a bar on its edge lie over it,
   * as spans along the edge in screen px ({ start, end }): what gives way
   * on it while they're open (its islands and sections fade, as a popout's
   * fill, drawn in the blur window under every bar, can't cover them).
   * `barConfig` and `stack` are placed (placeStack), `claims` PopoutManager's
   * entries (footprints in screen px), `zone` what integrated menus
   * reserve before the stack, `size` the screen's { width, height }. Only
   * bar popouts on its screen from a bar outside it that doesn't grow out
   * of it or a bar inside it (joinedFrom: their pills stretch to carry
   * them) count, and only where a footprint crosses its band across.
   */
  function coveredSpans(barConfig, stack, claims, screenName, zone, size) {
    const edge = root._edgeName(barConfig);
    const index = id => stack.findIndex(other => other.id === id);
    const own = index(barConfig.id);
    if (own < 0)
      return [];
    const covering = claims.filter(c => {
      if (c.kind !== "bar" || c.screen !== screenName || c.edge !== edge)
        return false;
      const from = index(c.barId);
      return from >= 0 && from < own && index(stack[from].attachId ?? stack[from].id) < own;
    });
    const near = zone + barConfig.outer, far = zone + barConfig.frame;
    const spans = [];
    covering.forEach(c => (c.footprint ?? []).forEach(r => {
        const across = edge === "top" ? [r.y, r.y + r.height] : edge === "bottom" ? [size.height - r.y - r.height, size.height - r.y] : edge === "left" ? [r.x, r.x + r.width] : [size.width - r.x - r.width, size.width - r.x];
        if (across[1] <= near || across[0] >= far)
          return;
        spans.push(barConfig.vertical ? {
          "start": r.y,
          "end": r.y + r.height
        } : {
          "start": r.x,
          "end": r.x + r.width
        });
      }));
    return spans;
  }

  /**
   * What an edge's placed stack (placeStack) leaves on it, from its screen
   * edge, integrated menus not counted: reserved (where windows start,
   * before gaps_out: the border's margin and every bar's taken space),
   * frame (the innermost bar's inner side, else the border's), corner
   * (where the border's rounded inner corner lies: past the reserving
   * solid bars, its strip on the last; 0 with the border off), strip (the
   * border's strip lies over a reserving solid bar), solidZone
   * (what the reserving solid bars reserve, before the border's strip),
   * insideTaken (what the bars inside the border take, which the
   * border's corner pieces are pulled back out past), inner (the
   * innermost bar in place, or null), facing (the innermost reserving
   * bar, which `reserved` ends at, else the innermost). `options.away`: the
   * ids of the auto-hiding bars out of place (hidden, or sliding): the
   * edge is measured as if they were absent (inner, frame), `reserved`
   * and the rest from the whole stack, a hidden bar reserving nothing
   * already.
   */
  function edgeOf(placed, options) {
    const margin = options.border ? options.margin : 0;
    const inPlace = placed.filter(bar => !(options.away ?? []).includes(bar.id));
    const inner = inPlace.length > 0 ? inPlace[inPlace.length - 1] : null;
    const reserving = placed.filter(bar => root.reserves(bar));
    const sum = (bars, key) => bars.reduce((total, bar) => total + bar[key], 0);
    const solids = placed.filter(bar => bar.solid && bar.reserveSpace);
    const solidZone = sum(solids, "zone");
    return {
      "reserved": margin + sum(placed, "taken"),
      "frame": inner ? inner.frame : margin,
      "corner": options.border ? solidZone + margin : 0,
      "strip": options.border && solids.length > 0,
      "solidZone": solidZone,
      "insideTaken": sum(placed.filter(bar => bar.insideBorder), "taken"),
      "inner": inner,
      "facing": reserving.length > 0 ? reserving[reserving.length - 1] : placed.length > 0 ? placed[placed.length - 1] : null
    };
  }

  // Among the enabled bars on its screen edge sharing its namespace (its
  // record's `layerNamespace`: `island` and `islandPills` bars share
  // `axiom-bar-floating`), where a bar maps: `island` before `islandPills`, then in config
  // order, so bars of a kind on one edge stack in that order wherever the
  // compositor breaks a tie by map order (LayerSlot's rank). Bars on other
  // edges never meet across it, so they keep no order (one remade doesn't
  // map the others again). `bars` the set `barConfig` is in.
  function layerRankOf(barConfig, bars) {
    if (!barConfig.enabled)
      return 0;
    const group = other => other.edgeName + ":" + other.layerNamespace;
    const own = bars.indexOf(barConfig);
    const before = (other, index) => root.rankOf(other) < root.rankOf(barConfig) || (root.rankOf(other) === root.rankOf(barConfig) && index < own);
    return bars.filter((other, index) => other.enabled && other.screenName === barConfig.screenName && group(other) === group(barConfig) && before(other, index)).length;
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

  // The bars, each placed in its edge's stack (placeStack; a disabled bar
  // as if alone there), with its LayerSlot rank (`layerRank`, layerRankOf),
  // its `ends` (endsOf) among the bars on its screen and the id of the bar
  // its popouts grow out of (`attachId`, joinedFrom), whether it reserves
  // its space (`reserves`) and the rule that says so (`rules.reserves`)
  function withEnds(bars, options) {
    const placedByBar = new Map();
    const screenNames = [...new Set(bars.map(bar => bar.screenName))];
    for (const screenName of screenNames) {
      const stacks = root.stacksOn(bars, screenName);
      for (const edge in stacks)
        root.placeStack(stacks[edge], options).forEach(p => placedByBar.set(stacks[edge][p.stackIndex], p));
    }
    const placed = bars.map(bar => Object.assign(placedByBar.get(bar) ?? root.placeStack([bar], options)[0], {
        "layerRank": root.layerRankOf(bar, bars)
      }));
    const stacksByScreen = new Map();
    const stacksOf = screenName => {
      if (!stacksByScreen.has(screenName))
        stacksByScreen.set(screenName, root.stacksOn(placed, screenName));
      return stacksByScreen.get(screenName);
    };
    return placed.map(bar => Object.assign(bar, {
        "ends": root.endsOf(bar, stacksOf(bar.screenName), options),
        "attachId": root.joinedFrom(stacksOf(bar.screenName)[root._edgeName(bar)], bar).id,
        "reserves": root.reserves(bar),
        "rules": {
          "reserves": root.reservesOf(bar).rule
        }
      }));
  }
}
