pragma Singleton

import QtQuick

// Where each bar on a screen edge lies when bars stack there, and what each
// reserves (pure). A bar is BarEnds' record and `options` BarEnds' (withEnds
// passes both).
//
// Bars may stack on one edge: the compositor arranges them outer first by
// kind (stackRanks, stacksOn), each in what the ones before it left, and
// placeStack says where each lies.
//
// Stack order, corners and connected runs go by the configured reserve
// alone, and zones by the effective one (`reserves`), so an auto-hiding
// bar keeps its slot and pinning it never hands a corner over.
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
        stacks[bar.edgeName].push({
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
  function innerBarsOn(bars, screenName) {
    const stacks = root.stacksOn(bars, screenName);
    const edges = {};
    for (const edge in stacks)
      edges[edge] = stacks[edge].length > 0 ? stacks[edge][stacks[edge].length - 1] : null;
    return edges;
  }

  // The exclusive zone a bar sets (`zone`): 0 if it reserves nothing, else
  // its depth less `trim`; for the bar the border's strip lies over
  // (`onStrip`), its depth less the margin the strip takes plus the stroke
  function _exclusiveZone(barConfig, onStrip, trim, options) {
    if (!root.reserves(barConfig))
      return 0;
    return Math.max(0, (onStrip ? barConfig.depth - options.margin + options.borderWidth : barConfig.depth) - trim);
  }

  // A bar's inner side from the screen edge (`frame`): its outer edge and
  // its depth on, but a solid bar with the border on reserving nothing lies
  // inside it, covering it (its outer edge), and the one the border's strip
  // lies over (`onStrip`) reaches the strip's stroke too
  function _frameOf(barConfig, outer, onStrip, options) {
    if (barConfig.solid && options.border && !barConfig.reserveSpace)
      return outer;
    if (barConfig.solid && options.border && onStrip)
      return outer + barConfig.depth + options.borderWidth;
    return outer + barConfig.depth;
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
    for (let index = 0; index < stack.length; index++) {
      const bar = stack[index];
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
      const zone = root._exclusiveZone(bar, onStrip, trim, options);
      // A bar inside the border reaches back onto its stroke. A pill bar
      // lying on the border itself reaches back over the whole frame to
      // the screen edge, its pills over the strip (`stripCover`, past
      // which they hang off the stroke), so it lies, reserves and places
      // its widgets as a solid bar would
      const onFrame = options.border && bar.kind === "pills" && line === options.margin;
      let reach = bar.insideBorder ? w : 0;
      if (onFrame)
        reach = options.margin;
      const taken = zone > 0 ? zone - reach : 0;
      const outer = line - reach;
      const stripCover = onFrame ? options.margin - options.borderWidth : 0;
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
        "frame": root._frameOf(bar, outer, onStrip, options),
        "outerReach": reach,
        "stripCover": stripCover
      }));
      if (bar.insideBorder && bar.reserveSpace)
        insideBefore = true;
      line += taken;
    }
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

  // How far from the screen edge a footprint rect `r` (screen px) lies
  // across a bar on `edge`: its band { near, far }; `size` the screen's
  // { width, height }
  function _bandOf(edge, r, size) {
    if (edge === "top")
      return {
        "near": r.y,
        "far": r.y + r.height
      };
    if (edge === "bottom")
      return {
        "near": size.height - r.y - r.height,
        "far": size.height - r.y
      };
    if (edge === "left")
      return {
        "near": r.x,
        "far": r.x + r.width
      };
    return {
      "near": size.width - r.x - r.width,
      "far": size.width - r.x
    };
  }

  /**
   * Where the popouts of the bars outside a bar on its edge lie over it,
   * as spans along the edge in screen px ({ id, barId, start, end, near,
   * far }: the claim's id and the id of the bar whose popout covers, the span
   * along the edge, and the footprint's band across it, from the edge
   * inward): what gives way
   * on it while they're open (its islands and sections fade, as a popout's
   * fill, drawn in the blur window under every bar, can't cover them).
   * `barConfig` and `stack` are placed (placeStack), `claims` PopoutManager's
   * entries (footprints in screen px), `zone` what integrated menus
   * reserve before the stack, `size` the screen's { width, height }. Only
   * bar popouts on its screen from a bar outside it that doesn't grow out
   * of it or a bar inside it (joinedFrom: their pills stretch to carry
   * them) count, and only where a footprint crosses its band across.
   */
  function coveredSpans(input) {
    const {
      barConfig,
      stack,
      claims,
      screenName,
      zone,
      size
    } = input;
    const edge = barConfig.edgeName;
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
        const band = root._bandOf(edge, r, size);
        if (band.far <= near || band.near >= far)
          return;
        spans.push(barConfig.vertical ? {
          "id": c.id,
          "barId": c.barId,
          "start": r.y,
          "end": r.y + r.height,
          "near": band.near,
          "far": band.far
        } : {
          "id": c.id,
          "barId": c.barId,
          "start": r.x,
          "end": r.x + r.width,
          "near": band.near,
          "far": band.far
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
  function stackEdgeOf(placed, options) {
    const margin = options.border ? options.margin : 0;
    const inPlace = placed.filter(bar => !(options.away ?? []).includes(bar.id));
    const last = bars => bars.length > 0 ? bars[bars.length - 1] : null;
    const inner = last(inPlace);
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
      "facing": last(reserving) ?? last(placed)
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
}
