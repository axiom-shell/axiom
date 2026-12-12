pragma Singleton
import QtQuick

import qs.config
import qs.components.methods
import qs.components.methods.placement
import qs.components.methods.bar
import qs.services.core
import qs.services.compositor

// What's on each screen edge: the running bars (`bars`, while the bar
// editor has unsaved edits, those), laid out with the compositor's gaps
// and stacked on their edges (BarEngine.model, one run per screen: bars
// on one edge lie one inside the other), their windows (the bar windows),
// and the zones open integrated edge menus reserve, with what they leave
// on each edge: which bar is innermost there, where windows start, where
// surfaces held off it measure from.
QtObject {
  id: root

  // The running bars (while the bar editor has unsaved edits, those),
  // each placed in its edge's stack and with what its ends meet among the
  // bars on its screen (where it lies, what it reserves, which bar a
  // shared corner goes to). An auto-hiding bar pinned shown
  // (BarRevealManager.pinned, which changes only on a pin, never on hover)
  // reserves its space. A bar on a monitor a window rule hides it on runs
  // as auto-hiding (`hiddenByRule`). Each entry stays the same object while it is equal
  // (a KeptList), so a pass over equal content reaches no reader;
  // [] until this singleton has completed.
  readonly property var bars: root._keptBars.items
  property KeptList _keptBars: KeptList {
    fresh: root._freshBars
    idOf: b => b.id
  }
  // Builds its env with _barEnvFor inline, never through `barEnv`: a binding
  // over `barEnv` would read the gaps and the screens apart, so a hotplug or
  // margin change could re-run it with a stale env (a bar on a new screen
  // laid out for no screen, its window made twice). The per-screen run, the
  // state it gathers once and the problems it logs are _freshBarsFor's.
  readonly property var _freshBars: root._freshBarsFor(root._barEnvFor(CompositorManager.backend, CompositorManager.gapsOut), BarsConfig.liveBars, WindowRulesManager.hideBarOn)
  function _freshBarsFor(env, items, hiddenOn) {
    const expanded = BarsConfig.expandBars(items);
    const backdrops = {};
    expanded.forEach(bar => {
      const region = root._backdropOf(bar);
      if (region)
        backdrops[bar.id] = region;
    });
    const state = {
      "hiddenOn": hiddenOn,
      "pinned": BarRevealManager.pinned,
      "backdrops": backdrops,
      "edgeAlpha": Object.keys(backdrops).length > 0 ? Style.edgeAlphaSettled : null,
      "preview": false
    };
    const byId = new Map();
    let problems = [];
    [...new Set(expanded.map(bar => bar.monitor))].forEach(monitor => {
      const run = BarEngine.model({
        "config": {
          "bars": expanded.filter(bar => bar.monitor === monitor)
        },
        "env": env,
        "state": state
      });
      run.bars.forEach(bar => byId.set(bar.id, bar));
      problems = problems.concat(run.problems);
    });
    root._pendingProblems.model = problems;
    Qt.callLater(root._logProblems);
    return expanded.map(bar => byId.get(bar.id));
  }

  // The env every bar of the shell is laid out in: the reader's config
  // values (BarsConfig.enrichEnv), the compositor's gaps_out (`gapsOut`: per
  // edge name), the gaps an Automatic island gap keeps (`islandGaps`,
  // BarEngine.islandGapsOf: the one place it is decided) and the room a pill
  // keeps each side for its fillet (`connectorGap`). `barEnv` serves what
  // reads it beside `bars`.
  readonly property var barEnv: root._barEnvFor(CompositorManager.backend, CompositorManager.gapsOut)
  function _barEnvFor(backend, gapsOut) {
    return Object.assign(BarsConfig.enrichEnv(), {
      "gapsOut": gapsOut,
      "connectorGap": Appearance.connectorGap,
      "islandGaps": BarEngine.islandGapsOf({
        "gapsOut": gapsOut,
        "gapsKnown": !!backend,
        "screenMargin": Appearance.screenMargin
      })
    });
  }

  // What each bar's widgets last measured (setMeasure), one entry per widget
  property OwnerRegistry _measures: OwnerRegistry {}

  // A widget's measure (`{screenName, barId, widgetId, section, index,
  // preferred, minimum, priority, divides, fills, hasContent, hasBackground,
  // segments, contentDepth}`, px), again whenever it changes
  function setMeasure(owner, measure) {
    root._measures.set(owner, measure);
  }

  // A widget that's gone
  function dropMeasure(owner) {
    root._measures.drop(owner);
  }

  // Each bar of `bars` laid out at rest (BarEngine.solve) in its own entry
  // of the result, `{[bar id]: result}`: a bar with no window yet has none.
  // Built at once with `bars` (never a turn behind it, so a record and its
  // layout never pair across turns), each result kept the same object while
  // equal (a KeptList), so a bar nothing changed for reaches no reader. A
  // measure change solves every bar again, one run each.
  readonly property var barResults: root._keptResults.items.reduce((byId, result) => Object.assign(byId, {
      [result.id]: result
    }), {})
  property KeptList _keptResults: KeptList {
    fresh: root._freshResults
    idOf: r => r.id
  }
  // Built with _barEnvFor inline, as _freshBars is, so a result is never laid
  // out in an env apart from the bars it reads
  readonly property var _freshResults: root._freshResultsFor(root._barEnvFor(CompositorManager.backend, CompositorManager.gapsOut), root.bars, root.barWindows, root._measures.values)
  // One solve per bar with a window, its result with the bar's `id`, and
  // what it read and answered kept in the EngineTrace, its problems logged
  // as the model's are (_logProblems).
  function _freshResultsFor(env, bars, barWindows, measures) {
    const problems = [];
    const results = [].concat(...bars.map(bar => {
      const barWindow = root._barWindowOf(barWindows, bar.screenName, bar.edgeName, bar.id);
      if (!barWindow)
        return [];
      const input = {
        "request": root._solveRequestFor(bar, barWindow, measures.filter(m => m.barId === bar.id)),
        "model": {
          "bars": bars
        },
        "env": env,
        "tuning": BarEngine.tuning
      };
      const output = BarEngine.solve(input);
      EngineTrace.record({
        "engine": "bar",
        "stage": "solve",
        "id": bar.id,
        "input": input,
        "output": output
      });
      problems.push(...output.problems);
      return [Object.assign({
          "id": bar.id
        }, output)];
    }));
    root._pendingProblems.solve = problems;
    Qt.callLater(root._logProblems);
    return results;
  }
  // A bar's request from its window: the length its container has (the
  // compositor decides it) and where the container starts along the edge in
  // screen px (from where its window is, else where it most likely is:
  // BarWindow.screenPlaced, estimated from barStartOn)
  function _solveRequestFor(bar, barWindow, measures) {
    const container = barWindow.container;
    const placed = barWindow.screenPlaced;
    const offset = bar.vertical ? container.y : container.x;
    return {
      "id": bar.id,
      "start": (bar.vertical ? placed.y : placed.x) + offset,
      "length": container.length,
      "measures": measures
    };
  }

  // What BarEngine.model and BarEngine.solve reported, warned once per
  // problem until it clears. The stages' bindings put their problems in
  // _pendingProblems (`{model: [...], solve: [...]}`) in place, notifying
  // nothing, and the one deferred call (Qt.callLater, once per turn) warns them.
  property var _pendingProblems: ({})
  property var _warnedProblems: ({})
  function _logProblems() {
    const keyOf = problem => problem.code + " " + problem.key;
    Object.keys(root._pendingProblems).forEach(stage => {
      const problems = root._pendingProblems[stage];
      const warned = root._warnedProblems[stage] ?? {};
      problems.filter(problem => !warned[keyOf(problem)]).forEach(problem => console.warn("[BarEngine] " + keyOf(problem) + ": " + problem.detail));
      root._warnedProblems[stage] = problems.reduce((seen, problem) => Object.assign(seen, {
          [keyOf(problem)]: true
        }), {});
      delete root._pendingProblems[stage];
    });
  }

  // What the wallpaper is under a bar that needs it (one with no surface, or
  // any while the surfaces are translucent), else null: an opaque bar never
  // reads the wallpaper, so a new one re-enriches only the bars that do. The
  // band is from its config: the whole edge, its thickness and the screen
  // margin deep (never from the enriched bar, which this feeds).
  function _backdropOf(bar) {
    if (bar.surface !== "none" && !Appearance.translucent)
      return null;
    const screen = General.outputs.find(s => s.name === bar.monitor);
    if (!screen)
      return null;
    return WallpaperToneManager.regionOn(bar.monitor, Backdrop.band(bar.edge, bar.thickness, Appearance.screenMargin, screen), Appearance.blur, false);
  }
  // BarEnds' options from `barEnv` (BarEnrich.endsOptions)
  readonly property var endsOptions: BarEnrich.endsOptions(root.barEnv.gapsOut, root.barEnv.islandGaps, root.barEnv)

  // The innermost enabled bar on each edge of a screen ({ top, bottom,
  // left, right }, null where there is none): what surfaces arranged after
  // every bar meet
  function edgesFor(screen) {
    return BarStacks.innerBarsOn(root.bars, screen?.name);
  }

  // The enabled bars on a screen edge (a ScreenEdge), outer first
  function stackOn(screen, location) {
    return BarStacks.stacksOn(root.bars, screen?.name)[ScreenEdge.name(location)];
  }

  // The ids of the auto-hiding bars on a screen out of place (hidden, or
  // sliding): what surfaces measure past and what re-places them at once
  // as it changes
  function awayOn(screen) {
    return [].concat(...Object.values(BarStacks.stacksOn(root.bars, screen?.name))).filter(bar => bar.autoHiding && !(root.barOn(screen, ScreenEdge.fromName(bar.edgeName), bar.id)?.inPlace ?? false)).map(bar => bar.id).sort();
  }

  // What a screen edge's bars and the border leave on it (BarStacks.stackEdgeOf:
  // reserved, frame, corner, solidZone, insideTaken, inner, facing), integrated
  // menus not counted, the bars out of place (awayOn) absent
  function edgeOn(screen, location) {
    return BarStacks.stackEdgeOf(root.stackOn(screen, location), Object.assign({}, root.endsOptions, {
      "away": root.awayOn(screen)
    }));
  }

  // An edge whose bars are all out of place, with no border: what was
  // attached there is held, as over a fullscreen window
  function edgeAway(screen, location) {
    return !Appearance.screenBorder && root.stackOn(screen, location).length > 0 && root.edgeOn(screen, location).inner === null;
  }

  // Where the open popouts of the bars outside a bar (a `bars` entry)
  // lie over it, as this bar's spans along its edge in screen px: what
  // gives way on it while they're open (BarStacks.coveredSpans)
  function coveredOn(screen, bar) {
    if (!screen)
      return [];
    return BarStacks.coveredSpans({
      "barConfig": bar,
      "stack": root.stackOn(screen, ScreenEdge.fromName(bar.edgeName)),
      "claims": PopoutManager.entries,
      "screenName": screen.name,
      "zone": root.zoneOn(screen.name, bar.edgeName),
      "size": {
        "width": screen.width,
        "height": screen.height
      }
    });
  }

  // Where a bar's window (a `bars` entry) starts along its edge at its
  // start or end (`atStart`), in px from that end's screen edge, as
  // Hyprland arranges it (BarEnds.endsOf): past the bars there it makes way
  // for, and the border for a bar inside it, less its reach onto the
  // stroke there. Integrated menus on that edge, arranged before
  // everything, included.
  function barStartOn(screen, bar, atStart) {
    const end = atStart ? bar.ends.start : bar.ends.end;
    const side = BarEnds.endEdges(bar)[atStart ? 0 : 1];
    return root.zoneOn(screen?.name ?? "", side) + end.yieldLine - end.reach;
  }

  // What a surface's end reaching a screen edge (a ScreenEdge) along a
  // perpendicular one meets there (SurfaceContext.endKind): the one answer
  // every popout, dock and pill takes its joins, walls and openings from
  function surfaceEnd(screen, location) {
    const name = ScreenEdge.name(location);
    const bar = root.edgeOn(screen, location).inner;
    return SurfaceContext.endKind({
      "border": Appearance.screenBorder,
      "bar": bar,
      "menuZone": root.zoneOn(screen?.name ?? "", name)
    });
  }

  // Whether a screen edge (a ScreenEdge) is bare: no screen border and no
  // bar on it, so surfaces there run straight off the screen
  function screenEdgeOpen(screen, location) {
    if (Appearance.screenBorder)
      return false;
    return !root.edgesFor(screen)[ScreenEdge.name(location)];
  }

  // Where windows start on a screen edge (a ScreenEdge), in px from it:
  // the border's and every bar's reserved space there, Hyprland's gaps_out
  // not included, nor integrated edge menus' zones (reservedWithMenusOn
  // adds those)
  function barReservedOn(screen, location) {
    return root.edgeOn(screen, location).reserved;
  }

  // barReservedOn on each side of a screen ({ top, bottom, left, right }
  // px); all 0 without a screen
  function barInsetsOn(screen) {
    if (!screen)
      return {
        "top": 0,
        "bottom": 0,
        "left": 0,
        "right": 0
      };
    return {
      "top": root.barReservedOn(screen, ScreenEdge.Top),
      "bottom": root.barReservedOn(screen, ScreenEdge.Bottom),
      "left": root.barReservedOn(screen, ScreenEdge.Left),
      "right": root.barReservedOn(screen, ScreenEdge.Right)
    };
  }

  // The inner side of what's on a screen edge, in px from it: the
  // border's stroke, or the innermost bar there (a solid bar's inner
  // stroke, a floating bar's islands, a pill bar's far side, a transparent
  // bar's inner edge); 0 on a bare edge. Surfaces held off an edge measure
  // their gap from it (detachedGaps). Integrated edge menus' zones not
  // included (frameLineOn adds those).
  function frameLine(screen, location) {
    return root.edgeOn(screen, location).frame;
  }

  // How far past a frame line `frame` (px from the screen edge on
  // `location`, a ScreenEdge) windows start with the bar there
  // reserving its space, whether it does or not: past what reserves the
  // edge, gaps_out on, and at least gaps_out less `trim` (BarStacks.placeStack's:
  // where a reserving bar facing the windows puts them). Signed.
  function windowsPast(screen, location, frame, trim) {
    const gapsOut = CompositorManager.gapsOut[ScreenEdge.name(location)] ?? 0;
    return Math.max(root.barReservedOn(screen, location) + gapsOut - frame, gapsOut - trim);
  }

  // The same for one bar (a `bars` entry), wherever it lies in its edge's
  // stack (BarStacks.placeStack's `frame`), integrated menus on its edge
  // included: what its own popouts grow out of
  function barFrameLineOn(screen, bar) {
    return bar.frame + root.zoneOn(screen?.name ?? "", bar.edgeName);
  }

  // Where the border frame's rounded inner corner lies from a screen edge
  // (a ScreenEdge), in px: past the solid bars there its strip, else the
  // frame's own width, any other bar sitting inside it; 0 with the border
  // off. What an end with nothing to join keeps its fillet clear of
  // (SurfaceContext.wallFillet).
  function cornerLine(screen, location) {
    return root.edgeOn(screen, location).corner;
  }

  // The gaps a surface held off a screen edge (a ScreenEdge) keeps from
  // the frame lines (frameLine) across that edge and at its two ends (the
  // perpendicular edges at its start and end: top and bottom, or left and
  // right): `gap` on each when it's set. Automatic (null), it lines up
  // with a floating bar on that edge (its float gap across; its islands
  // end where windows start, BarEnds.windowInset), else with the windows:
  // how far past each frame line they start, with the bars there reserving
  // their space. `bare` (over a fullscreen
  // window, which covers the border and the bars): the screen's edges are
  // the frame lines, and Automatic is the gap windows keep from a bare
  // edge (barEnv.islandGaps).
  function detachedGaps(screen, location, gap, bare) {
    if (gap !== null)
      return {
        "across": gap,
        "start": gap,
        "end": gap
      };
    const bar = root.edgeOn(screen, location).inner;
    const windowGap = bare ? side => root.barEnv.islandGaps[ScreenEdge.name(side)] ?? 0 : side => bar?.island && side === location ? bar.floatingGap : side === location && bar ? Math.max(0, root.windowsPast(screen, side, root.frameLine(screen, side), bar.trim)) : Math.max(0, root.barReservedOn(screen, side) + (bar?.island ? root.barEnv.islandGaps : CompositorManager.gapsOut)[ScreenEdge.name(side)] - root.frameLine(screen, side));
    const vertical = location === ScreenEdge.Left || location === ScreenEdge.Right;
    return {
      "across": windowGap(location),
      "start": windowGap(vertical ? ScreenEdge.Top : ScreenEdge.Left),
      "end": windowGap(vertical ? ScreenEdge.Bottom : ScreenEdge.Right)
    };
  }

  // The gaps a box `depth` px deep held off a screen edge (a ScreenEdge)
  // keeps, `distance` (0-0.5) across the free screen from it: the
  // automatic gaps (detachedGaps), the one across that edge pushed in by
  // `distance` of the room left between the automatic gaps on that edge
  // and the opposite one, so 0 is where the automatic gap holds it and 0.5
  // centres it. Every detached surface (an OSD, a dock, a floating edge
  // menu, the launcher, the window switcher) is placed by it.
  function heldGaps(screen, location, distance, depth, bare) {
    const gaps = root.detachedGaps(screen, location, null, bare);
    if (!(distance > 0))
      return gaps;
    const far = ScreenEdge.opposite(location);
    const line = side => bare ? 0 : root.frameLineOn(screen, side);
    const vertical = location === ScreenEdge.Left || location === ScreenEdge.Right;
    const span = (vertical ? screen?.width : screen?.height) ?? 0;
    const room = span - line(location) - gaps.across - line(far) - root.detachedGaps(screen, far, null, bare).across;
    return {
      "across": gaps.across + Math.min(distance, 0.5) * Math.max(0, room - depth),
      "start": gaps.start,
      "end": gaps.end
    };
  }

  // Space open integrated menus reserve, by menu id: { screen, edge
  // ("top" | "bottom" | "left" | "right"), size }, for surfaces that place
  // themselves against the perpendicular edges (BarPopouts). A menu's
  // replaces what it set before, so one that moves edge or screen leaves
  // nothing behind; 0 clears it
  property var zones: ({})

  function setZone(menuId, screenName, edge, size) {
    const old = root.zones[menuId];
    if ((old?.size ?? 0) === size && (size === 0 || (old.screen === screenName && old.edge === edge)))
      return;
    root.zones = Utils.withEntry(root.zones, menuId, size > 0 ? {
      "screen": screenName,
      "edge": edge,
      "size": size
    } : undefined);
  }

  // What the menus open on a screen edge reserve, together
  function zoneOn(screenName, edge) {
    return Object.values(root.zones).filter(zone => zone.screen === screenName && zone.edge === edge).reduce((sum, zone) => sum + zone.size, 0);
  }

  // Where windows start on a screen edge (a ScreenEdge), in px from it,
  // integrated menus included: what surfaces inside the reserved space
  // (floating menus, docks) are placed from (barReservedOn)
  function reservedWithMenusOn(screen, location) {
    return root.barReservedOn(screen, location) + root.zoneOn(screen?.name ?? "", ScreenEdge.name(location));
  }

  // The inner side of what's on a screen edge, in px from it, integrated
  // menus included: what a surface held off an edge keeps its gaps from
  // (frameLine, detachedGaps)
  function frameLineOn(screen, location) {
    return root.frameLine(screen, location) + root.zoneOn(screen?.name ?? "", ScreenEdge.name(location));
  }

  // Where the border frame's rounded inner corner lies from a screen edge,
  // integrated menus included (cornerLine)
  function cornerLineOn(screen, location) {
    return root.cornerLine(screen, location) + root.zoneOn(screen?.name ?? "", ScreenEdge.name(location));
  }

  // How far past where windows start on a screen edge (a ScreenEdge;
  // reservedWithMenusOn) a surface held `gap` off its frame line (frameLineOn) is:
  // where a held box goes, in from its window's edge there. `bare` (over a
  // fullscreen window: its window spans the screen): `gap` from the
  // screen's edge
  function heldInset(screen, location, gap, bare) {
    if (bare)
      return Math.max(0, gap);
    return Math.max(0, root.frameLineOn(screen, location) + gap - root.reservedWithMenusOn(screen, location));
  }

  // The bar windows (BarWindow), for surfaces that attach to a bar without
  // being its popouts (floating edge menus)
  property var barWindows: []

  function registerBar(barWindow) {
    barWindows = barWindows.filter(w => w !== barWindow).concat([barWindow]);
  }

  function unregisterBar(barWindow) {
    barWindows = barWindows.filter(w => w !== barWindow);
  }

  // The window of the innermost bar in place on a screen edge (a
  // ScreenEdge; edgeOn's inner), or with `barId`, of that bar there; else null
  function barOn(screen, location, barId) {
    const id = barId || (root.edgeOn(screen, location).inner?.id ?? "");
    if (id === "")
      return null;
    return root._barWindowOf(root.barWindows, screen?.name, ScreenEdge.name(location), id) ?? null;
  }

  // The registered window of bar `barId` on `edgeName` of screen `screenName` among `barWindows`, else undefined
  function _barWindowOf(barWindows, screenName, edgeName, barId) {
    return barWindows.find(w => w.barConfig.enabled && w.barConfig.id === barId && w.barConfig.edgeName === edgeName && w.screen?.name === screenName);
  }
}
