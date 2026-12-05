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
// and the zones open integrated edge menus and docks reserve, with what
// they leave on each edge: each screen's scene (PlacementEngine.model, one
// run per screen), whose answers the queries below give: which bar is
// innermost on an edge, where windows start, where surfaces held off it
// measure from.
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
    root._pendingProblems["BarEngine.model"] = problems;
    root._logProblemsSoon.restart();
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
    root._pendingProblems["BarEngine.solve"] = problems;
    root._logProblemsSoon.restart();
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

  // What the stages (BarEngine.model, BarEngine.solve, PlacementEngine.model)
  // reported, warned once per problem until it clears. The stages' bindings
  // put their problems in _pendingProblems (`{"<Facade>.<stage>": [...]}`) in
  // place, notifying nothing, and _logProblemsSoon warns them once no stage
  // has run for 300 ms and no fresh report is on its way (_refreshSoon), once
  // per problem until it clears, prefixed with the facade.
  property Timer _logProblemsSoon: Timer {
    interval: 300
    onTriggered: {
      if (!root._refreshSoon.running)
        root._logProblems();
    }
  }
  property var _pendingProblems: ({})
  property var _warnedProblems: ({})
  function _logProblems() {
    const keyOf = problem => problem.code + " " + problem.key;
    Object.keys(root._pendingProblems).forEach(stage => {
      const problems = root._pendingProblems[stage];
      const warned = root._warnedProblems[stage] ?? {};
      problems.filter(problem => !warned[keyOf(problem)]).forEach(problem => console.warn("[" + stage.split(".")[0] + "] " + keyOf(problem) + ": " + problem.detail));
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
  // The env every screen's scene is placed in (PlacementEngine.model): the
  // border, the margin, the radius and the connector gap from Appearance, the
  // compositor's gaps_out (`gapsOut`: per edge name), the gaps an Automatic
  // island gap keeps (`islandGaps`, as `barEnv` has them), and whether the
  // compositor's report counts every program's layers. `margin` is the
  // screen margin, not `barEnv.margin`. `screen` is filled per run.
  // `placementEnv` serves what reads it beside `scenes`.
  readonly property var placementEnv: root._placementEnvFor(CompositorManager.backend, CompositorManager.gapsOut)
  // reads: Appearance.screenBorder, Appearance.borderWidth, Appearance.borderRadius, Appearance.screenMargin, Appearance.connectorGap
  function _placementEnvFor(backend, gapsOut) {
    return {
      "border": Appearance.screenBorder,
      "strokeWidth": Appearance.borderWidth,
      "radius": Appearance.borderRadius,
      "margin": Appearance.screenMargin,
      "connectorGap": Appearance.connectorGap,
      "gapsOut": gapsOut,
      "islandGaps": root._barEnvFor(backend, gapsOut).islandGaps,
      "supports": {
        "reservedReport": CompositorManager.supports.reservedReport === true
      }
    };
  }

  // Which bars are slid fully in, `{[bar id]: {value, rule}}`, over every
  // bar of `bars`: a bar that doesn't auto-hide is shown before its window
  // registers, an auto-hiding one once its window is in place
  readonly property var revealedById: root.bars.reduce((byId, bar) => Object.assign(byId, {
      [bar.id]: {
        "value": !bar.autoHiding || (root._barWindowOf(root.barWindows, bar.screenName, bar.edgeName, bar.id)?.inPlace ?? false),
        "rule": bar.autoHiding ? "revealedOnceInPlace" : "shownWithoutAutoHide"
      }
    }), {})

  // What the compositor last reported reserved on each screen and what
  // axiom's own layers held then, `{[screenName]: {reserved, ownAtReport}}`
  // (the pair is made when the report changes: _snapshotReported); a change
  // of axiom's own reserved asks for a fresh report (_layers)
  property var _reportedReserved: ({})
  property Connections _reports: Connections {
    target: CompositorManager
    function onOutputsChanged() {
      root._snapshotReported();
    }
  }
  Component.onCompleted: root._snapshotReported()
  // Pairs each screen's report with what axiom's own layers reserve now; a
  // screen whose report did not change keeps its pair
  function _snapshotReported() {
    const held = root._reportedReserved;
    const next = {};
    CompositorManager.outputs.forEach(output => {
      next[output.name] = Utils.deepEqual(held[output.name]?.reserved, output.reserved) ? held[output.name] : {
        "reserved": output.reserved,
        "ownAtReport": LayerManager.rects[output.name]?.reserved ?? output.reserved
      };
    });
    if (!Utils.deepEqual(next, held))
      root._reportedReserved = next;
  }
  // A change of what axiom's own layers reserve asks the compositor for a
  // fresh report where its report counts every program's layers: a read
  // made before the compositor applied the change would stay paired with
  // the new own space until something else made it report again
  property Connections _layers: Connections {
    target: LayerManager
    enabled: CompositorManager.supports.reservedReport === true
    function onReservedChanged() {
      root._refreshSoon.restart();
    }
  }
  property Timer _refreshSoon: Timer {
    interval: 200
    onTriggered: {
      CompositorManager.refresh();
      root._logProblemsSoon.restart();
    }
  }

  // Each screen's scene (PlacementEngine.model), `{[screenName]: scene}`,
  // built at once with `bars` and kept the same object while equal (a
  // KeptList); a screen has none until the first pass (sceneOn)
  readonly property var scenes: root._keptScenes.items.reduce((byName, scene) => Object.assign(byName, {
      [scene.screenName]: scene
    }), {})
  property KeptList _keptScenes: KeptList {
    fresh: root._freshScenes
    idOf: s => s.screenName
  }
  // Built with _placementEnvFor inline, as _freshBars is, and reading the
  // records and their results in one expression (as _freshResults does), so a
  // scene never pairs a bar with another turn's pills
  readonly property var _freshScenes: root._freshScenesFor(root._placementEnvFor(CompositorManager.backend, CompositorManager.gapsOut), root.bars, root.barResults, root.barWindows, root._zones.values, root._reportedReserved, root.revealedById, General.outputs)
  // One PlacementEngine.model per screen, its output with the screen's name,
  // what it read and answered kept in the EngineTrace, its problems logged
  // as the bar stages' are (_logProblems).
  function _freshScenesFor(env, bars, results, barWindows, zones, reported, revealed, screens) {
    let problems = [];
    const scenes = screens.map(screen => {
      const input = {
        "state": {
          "bars": bars.filter(bar => bar.screenName === screen.name).map(bar => Object.assign({}, bar, {
              "restPills": results[bar.id]?.pills ?? []
            }, root._spansOf(bar, root._barWindowOf(barWindows, bar.screenName, bar.edgeName, bar.id), results[bar.id]))),
          "zones": zones,
          "reported": reported,
          "revealedById": revealed,
          "fullscreen": CompositorManager.hasFullscreen(screen.name),
          "overlayOpen": SurfaceManager.surfaceOpenOn("overlay", screen)
        },
        "env": Object.assign({
          "screen": screen
        }, env),
        "tuning": PlacementEngine.tuning
      };
      const output = PlacementEngine.model(input);
      EngineTrace.record({
        "engine": "placement",
        "stage": "model",
        "id": screen.name,
        "input": input,
        "output": output
      });
      problems = problems.concat(output.problems.map(problem => Object.assign({}, problem, {
          "key": screen.name + "/" + problem.key
        })));
      return Object.assign({
        "screenName": screen.name
      }, output);
    });
    root._pendingProblems["PlacementEngine.model"] = problems;
    root._logProblemsSoon.restart();
    return scenes;
  }
  // Where a bar's container lies along its edge at rest (`restSpan`) and
  // where its islands may reach (`islandSpan`), `{start, end}` screen px: its
  // solve request's start and length (_solveRequestFor) and, for the
  // islands, the limits of its `result`; zero for a bar with no window
  // (or result) yet
  function _spansOf(bar, barWindow, result) {
    if (!barWindow || !result)
      return {
        "restSpan": {
          "start": 0,
          "end": 0
        },
        "islandSpan": {
          "start": 0,
          "end": 0
        }
      };
    const request = root._solveRequestFor(bar, barWindow, []);
    return {
      "restSpan": {
        "start": request.start,
        "end": request.start + request.length
      },
      "islandSpan": {
        "start": request.start + result.islandStart,
        "end": request.start + result.islandEnd
      }
    };
  }
  // What a screen with no scene (none given, a stand-in, or before the first
  // pass) has: the model over no bars, zones or report
  readonly property var _emptyScene: PlacementEngine.model({
    "state": {
      "bars": [],
      "zones": [],
      "reported": {},
      "revealedById": {},
      "fullscreen": false,
      "overlayOpen": false
    },
    "env": Object.assign({
      "screen": null
    }, root._placementEnvFor(CompositorManager.backend, CompositorManager.gapsOut)),
    "tuning": PlacementEngine.tuning
  })
  // Screen `screenName`'s scene, the empty one where it has none: what every
  // query below reads
  function sceneOn(screenName) {
    return root.scenes[screenName] ?? root._emptyScene;
  }

  // The bars by id, to give the scene's bar ids back as `bars` entries (a
  // prototype-less object: a Map in a singleton's var crashes the GC, see
  // docs/dev/qml-pitfalls.md)
  readonly property var _barsById: root.bars.reduce((byId, bar) => Object.assign(byId, {
      [bar.id]: bar
    }), Object.create(null))
  function _barById(id) {
    return root._barsById[id] ?? null;
  }

  // The innermost enabled bar on each edge of a screen ({ top, bottom,
  // left, right }, null where there is none): what surfaces arranged after
  // every bar meet
  function innerBarsOn(screenName) {
    const edges = root.sceneOn(screenName).edges;
    return Object.keys(edges).reduce((byEdge, edgeName) => Object.assign(byEdge, {
        [edgeName]: root._barById(edges[edgeName].stack[edges[edgeName].stack.length - 1])
      }), {});
  }

  // The enabled bars on a screen edge (a name), outer first
  function stackOn(screenName, edgeName) {
    return root.sceneOn(screenName).edges[edgeName].stack.map(id => root._barById(id));
  }

  // The ids of the auto-hiding bars on a screen out of place (hidden, or
  // sliding): what surfaces measure past and what re-places them at once
  // as it changes
  function awayOn(screen) {
    return [].concat(...Object.values(root.sceneOn(screen?.name ?? "").edges).map(edge => edge.stack)).filter(id => root.revealedById[id]?.value !== true).sort();
  }

  // What a screen edge's bars and the border leave on it (the scene's
  // reserved, frame, corner, solidZone, insideTaken, borderStrip; inner and facing
  // as bars), integrated menus not counted, the bars out of place (awayOn)
  // absent
  function edgeOn(screen, edge) {
    const facts = root.sceneOn(screen?.name ?? "").edges[ScreenEdge.name(edge)];
    return {
      "reserved": facts.reserved,
      "frame": facts.frame,
      "corner": facts.corner,
      "borderStrip": facts.borderStrip,
      "solidZone": facts.solidZone,
      "insideTaken": facts.insideTaken,
      "inner": root._barById(facts.innerBarId),
      "facing": root._barById(facts.facingBarId)
    };
  }

  // An edge whose bars are all out of place, with no border: what was
  // attached there is held, as over a fullscreen window
  function edgeAway(screen, edge) {
    return !Appearance.screenBorder && root.stackOn(screen?.name ?? "", ScreenEdge.name(edge)).length > 0 && root.edgeOn(screen, edge).inner === null;
  }

  // Where the open popouts of the bars outside a bar (a `bars` entry)
  // lie over it, as this bar's spans along its edge in screen px: what
  // gives way on it while they're open (BarStacks.coveredSpans)
  function coveredOn(screen, bar) {
    if (!screen)
      return [];
    return BarStacks.coveredSpans({
      "barConfig": bar,
      "stack": root.stackOn(screen.name, bar.edgeName),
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
  // Hyprland arranges it (the bar's `ends`): past the bars there it makes way
  // for, and the border for a bar inside it, less its reach onto the
  // stroke there. Integrated menus on that edge, arranged before
  // everything, included. Reads the bar's record and the zones, never the
  // scene: the scene reads the bars' rest pills, which read where this
  // puts a window.
  function barStartOn(screen, bar, atStart) {
    const end = atStart ? bar.ends.start : bar.ends.end;
    const side = (bar.vertical ? ["top", "bottom"] : ["left", "right"])[atStart ? 0 : 1];
    return root.zoneOn(screen?.name ?? "", side) + end.yieldLine - end.reach;
  }

  // What a surface's end reaching a screen edge (a ScreenEdge) along a
  // perpendicular one meets there (the scene's endKind): the one answer
  // every popout, dock and pill takes its joins, walls and openings from
  function surfaceEnd(screen, edge) {
    return root.sceneOn(screen?.name ?? "").edges[ScreenEdge.name(edge)].endKind;
  }

  // Whether a screen edge (a ScreenEdge) is bare: no screen border and no
  // bar on it, so surfaces there run straight off the screen
  function screenEdgeOpen(screen, edge) {
    if (Appearance.screenBorder)
      return false;
    return !root.innerBarsOn(screen?.name ?? "")[ScreenEdge.name(edge)];
  }

  // Where windows start on a screen edge (a ScreenEdge), in px from it:
  // the border's and every bar's reserved space there, Hyprland's gaps_out
  // not included, nor integrated edge menus' zones (reservedWithMenusOn
  // adds those)
  function barReservedOn(screen, edge) {
    return root.edgeOn(screen, edge).reserved;
  }

  // The inner side of what's on a screen edge, in px from it: the
  // border's stroke, or the innermost bar there (a solid bar's inner
  // stroke, a floating bar's islands, a pill bar's far side, a transparent
  // bar's inner edge); 0 on a bare edge. Surfaces held off an edge measure
  // their gap from it (autoGaps). Integrated edge menus' zones not
  // included (frameLineOn adds those).
  function frameLine(screen, edge) {
    return root.edgeOn(screen, edge).frame;
  }

  // How far past a frame line `frame` (px from the screen edge on
  // `edge`, a ScreenEdge) windows start with the bar there
  // reserving its space, whether it does or not: past what reserves the
  // edge, gaps_out on, and at least gaps_out less `trim` (BarStacks.placeStack's:
  // where a reserving bar facing the windows puts them). Signed.
  function windowsPast(screen, edge, frame, trim) {
    const gapsOut = CompositorManager.gapsOut[ScreenEdge.name(edge)] ?? 0;
    return Math.max(root.barReservedOn(screen, edge) + gapsOut - frame, gapsOut - trim);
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
  function cornerLine(screen, edge) {
    return root.edgeOn(screen, edge).corner;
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
  function autoGaps(screen, edge, gap, bare) {
    if (gap !== null)
      return {
        "across": gap,
        "start": gap,
        "end": gap
      };
    const bar = root.edgeOn(screen, edge).inner;
    const windowGap = bare ? side => root.barEnv.islandGaps[ScreenEdge.name(side)] ?? 0 : side => bar?.island && side === edge ? bar.floatingGap : side === edge && bar ? Math.max(0, root.windowsPast(screen, side, root.frameLine(screen, side), bar.trim)) : Math.max(0, root.barReservedOn(screen, side) + (bar?.island ? root.barEnv.islandGaps : CompositorManager.gapsOut)[ScreenEdge.name(side)] - root.frameLine(screen, side));
    const vertical = edge === ScreenEdge.Left || edge === ScreenEdge.Right;
    return {
      "across": windowGap(edge),
      "start": windowGap(vertical ? ScreenEdge.Top : ScreenEdge.Left),
      "end": windowGap(vertical ? ScreenEdge.Bottom : ScreenEdge.Right)
    };
  }

  // The gaps a box `depth` px deep held off a screen edge (a ScreenEdge)
  // keeps, `distance` (0-0.5) across the free screen from it: the
  // automatic gaps (autoGaps), the one across that edge pushed in by
  // `distance` of the room left between the automatic gaps on that edge
  // and the opposite one, so 0 is where the automatic gap holds it and 0.5
  // centres it. Every detached surface (an OSD, a dock, a floating edge
  // menu, the launcher, the window switcher) is placed by it.
  function detachedGaps(screen, edge, distance, depth, bare) {
    const gaps = root.autoGaps(screen, edge, null, bare);
    if (!(distance > 0))
      return gaps;
    const far = ScreenEdge.opposite(edge);
    const line = side => bare ? 0 : root.frameLineOn(screen, side);
    const vertical = edge === ScreenEdge.Left || edge === ScreenEdge.Right;
    const span = (vertical ? screen?.width : screen?.height) ?? 0;
    const room = span - line(edge) - gaps.across - line(far) - root.autoGaps(screen, far, null, bare).across;
    return {
      "across": gaps.across + Math.min(distance, 0.5) * Math.max(0, room - depth),
      "start": gaps.start,
      "end": gaps.end
    };
  }

  // What menus and docks reserve, one entry per reporting object (setZone):
  // `{id, kind, screenName, edgeName, size}`
  property OwnerRegistry _zones: OwnerRegistry {}

  // `owner`'s zone, `{id: "menu:<menu id>" | "dock:<dock id>", kind: "menu"
  // (outside the frame) | "dock" (inside it, reached past), screenName,
  // edgeName ("top" | "bottom" | "left" | "right"), size}`, for surfaces that
  // place themselves against the perpendicular edges. It replaces what
  // `owner` set before, so one that moves edge or screen leaves nothing
  // behind; size 0 or none drops it
  function setZone(owner, zone) {
    if (zone && zone.size > 0)
      root._zones.set(owner, zone);
    else
      root.dropZone(owner);
  }

  // An owner that's gone, or reserves nothing
  function dropZone(owner) {
    root._zones.drop(owner);
  }

  // What the zones of `kind` ("menu" or "dock") reserve on a screen edge, together
  function _zoneSumOn(screenName, edgeName, kind) {
    return root._zones.values.filter(zone => zone.kind === kind && zone.screenName === screenName && zone.edgeName === edgeName).reduce((sum, zone) => sum + zone.size, 0);
  }

  // What the menus open on a screen edge reserve, together
  function zoneOn(screenName, edgeName) {
    return root._zoneSumOn(screenName, edgeName, "menu");
  }

  // What the docks shown on a screen edge reserve, together
  function dockZoneOn(screenName, edgeName) {
    return root._zoneSumOn(screenName, edgeName, "dock");
  }

  // Where windows start on a screen edge (a ScreenEdge), in px from it,
  // integrated menus included: what surfaces inside the reserved space
  // (floating menus, docks) are placed from (barReservedOn)
  function reservedWithMenusOn(screen, edge) {
    return root.barReservedOn(screen, edge) + root.zoneOn(screen?.name ?? "", ScreenEdge.name(edge));
  }

  // The inner side of what's on a screen edge, in px from it, integrated
  // menus included: what a surface held off an edge keeps its gaps from
  // (frameLine, autoGaps)
  function frameLineOn(screen, edge) {
    return root.sceneOn(screen?.name ?? "").edges[ScreenEdge.name(edge)].frameLine;
  }

  // Where the border frame's rounded inner corner lies from a screen edge,
  // integrated menus included (cornerLine)
  function cornerLineOn(screen, edge) {
    return root.sceneOn(screen?.name ?? "").edges[ScreenEdge.name(edge)].cornerLine;
  }

  // How far past where windows start on a screen edge (a ScreenEdge;
  // reservedWithMenusOn) a surface held `gap` off its frame line (frameLineOn) is:
  // where a held box goes, in from its window's edge there. `bare` (over a
  // fullscreen window: its window spans the screen): `gap` from the
  // screen's edge
  function heldInset(screen, edge, gap, bare) {
    if (bare)
      return Math.max(0, gap);
    return Math.max(0, root.frameLineOn(screen, edge) + gap - root.reservedWithMenusOn(screen, edge));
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
  function barOn(screen, edge, barId) {
    const id = barId || (root.edgeOn(screen, edge).inner?.id ?? "");
    if (id === "")
      return null;
    return root._barWindowOf(root.barWindows, screen?.name, ScreenEdge.name(edge), id) ?? null;
  }

  // The registered window of bar `barId` on `edgeName` of screen `screenName` among `barWindows`, else undefined
  function _barWindowOf(barWindows, screenName, edgeName, barId) {
    return barWindows.find(w => w.barConfig.enabled && w.barConfig.id === barId && w.barConfig.edgeName === edgeName && w.screen?.name === screenName);
  }
}
