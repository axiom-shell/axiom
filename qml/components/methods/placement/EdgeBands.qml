pragma Singleton
import QtQuick

// What lies on each edge of one screen (pure): PlacementEngine.model's rules.
// A scene is each edge's stack (bar ids, outer first) and bands (the bars and
// the zones integrated menus and docks reserve, each naming its owner), what
// the bars and border leave on it, where windows start, what other programs
// reserve, the frame and corner lines, and the work area. A bar is the bar
// model's record, read as given: its `band`, `reserves` and place in its
// stack. The scene names a bar by its id.
//
// Menu zones lie at the screen edge (bars and everything inside shift in
// past them), dock zones inside what the bars reserve, windows past both.
// What the compositor reports beyond axiom's own layers counts as other
// programs' space, only where it reports (`env.supports.reservedReport`).
QtObject {
  id: root

  // The enabled bars on a screen (`screenName`) by edge name, each edge's
  // outer first, as the bar model placed them (`stackIndex`)
  function stacksOn(bars, screenName) {
    const stacks = {
      "top": [],
      "bottom": [],
      "left": [],
      "right": []
    };
    bars.filter(bar => bar.enabled && bar.screenName === screenName).sort((a, b) => a.stackIndex - b.stackIndex).forEach(bar => stacks[bar.edgeName].push(bar));
    return stacks;
  }

  /**
   * What an edge's placed stack (placeStack) leaves on it, from its screen
   * edge, integrated menus not counted: reserved (where windows start,
   * before gaps_out: the border's margin and every bar's taken space),
   * frame (the innermost bar's inner side, else the border's), corner
   * (where the border's rounded inner corner lies: past the reserving
   * solid bars, its strip on the last; 0 with the border off), borderStrip
   * (the border's strip lies over a reserving solid bar), solidZone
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
    const reserving = placed.filter(bar => bar.reserves);
    const sum = (bars, key) => bars.reduce((total, bar) => total + bar[key], 0);
    const solids = placed.filter(bar => bar.solid && bar.reserveSpace);
    const solidZone = sum(solids, "zone");
    return {
      "reserved": margin + sum(placed, "taken"),
      "frame": inner ? inner.frame : margin,
      "corner": options.border ? solidZone + margin : 0,
      "borderStrip": options.border && solids.length > 0,
      "solidZone": solidZone,
      "insideTaken": sum(placed.filter(bar => bar.insideBorder), "taken"),
      "inner": inner,
      "facing": last(reserving) ?? last(placed)
    };
  }

  // Each edge of the scene by name, from `input` `{ state, env }`: `state`
  // has `bars` (the bar model's records, one screen's), `zones`
  // (`{ id, kind, screenName, edgeName, size }`), `reported` (by screen name
  // `{ reserved, ownAtReport }`) and `revealedById` (`{ value, rule }` per
  // bar id, `value` true for a bar slid fully in). An edge has `stack`,
  // `bands`, stackEdgeOf's fields (`inner` and `facing` as `innerBarId` and
  // `facingBarId`), `frameLine` and `cornerLine` (menu zones included),
  // `foreign`, `rule` (why), `windowsLine` and `lags`, px whole where they
  // are new
  function sceneEdges(input) {
    const {
      state,
      env
    } = input;
    const stacks = root.stacksOn(state.bars, env.screen?.name);
    const edges = {};
    for (const edgeName of Object.keys(stacks))
      edges[edgeName] = root._sceneEdge(edgeName, stacks[edgeName], input);
    return edges;
  }

  // One edge of the scene, from its stack
  function _sceneEdge(edgeName, stack, input) {
    const {
      state,
      env
    } = input;
    const screenName = env.screen?.name;
    const zones = state.zones.filter(zone => zone.screenName === screenName && zone.edgeName === edgeName);
    const menus = zones.filter(zone => zone.kind === "menu");
    const docks = zones.filter(zone => zone.kind === "dock");
    const sum = list => list.reduce((total, zone) => total + zone.size, 0);
    const menuZone = sum(menus);
    const away = stack.filter(bar => state.revealedById[bar.id]?.value !== true).map(bar => bar.id);
    const facts = root.stackEdgeOf(stack, {
      "border": env.border,
      "margin": env.margin,
      "away": away
    });
    const other = root.foreignOf(state.reported[screenName], edgeName, env);
    const bars = stack.map(bar => root.bandFromBar(bar, menuZone, state.revealedById[bar.id]?.value === true, env.border));
    return {
      "stack": stack.map(bar => bar.id),
      "bands": root._zoneBands(menus, 0).concat(bars, root._zoneBands(docks, facts.reserved + menuZone)),
      "reserved": facts.reserved,
      "frame": facts.frame,
      "corner": facts.corner,
      "borderStrip": facts.borderStrip,
      "solidZone": facts.solidZone,
      "insideTaken": facts.insideTaken,
      "innerBarId": facts.inner?.id ?? null,
      "facingBarId": facts.facing?.id ?? null,
      "menuZone": menuZone,
      "frameLine": facts.frame + menuZone,
      "cornerLine": facts.corner + menuZone,
      "foreign": other.foreign,
      "rule": other.rule,
      "lags": other.lags,
      "windowsLine": Math.round(facts.reserved + menuZone + sum(docks) + other.foreign + env.gapsOut[edgeName])
    };
  }

  // The bands of `zones`, laid one after another from `near` (px from the
  // screen edge), in the order given
  function _zoneBands(zones, near) {
    const bands = [];
    zones.forEach(zone => bands.push(root.bandFromZone(zone, bands.length > 0 ? bands[bands.length - 1].far : near)));
    return bands;
  }

  // What a band is to an end that meets it (EndOutcomes' `face`), from its
  // `kind` (a bar's, or a zone's `menu` or `dock`) and whether the screen
  // border is on: a solid bar is the border's stroke while it is, else its
  // own; a dock is never met: an end meeting its edge keeps clear of its
  // band, free (SurfaceContext._surfaceEndOf), so it has none
  function faceOf(kind, border) {
    if (kind === "solid")
      return border ? "border" : "stroke";
    return root._faces[kind];
  }
  readonly property var _faces: ({
      "pills": "pills",
      "island": "islands",
      "islandPills": "islands",
      "none": "none",
      "menu": "strip",
      "dock": "none"
    })

  // A bar's band on its edge, shifted out by the menu zones before it
  // (`menuZone`, which the compositor arranges first); `shown` whether it is
  // slid fully in; `border` whether the screen border is on
  function bandFromBar(bar, menuZone, shown, border) {
    return {
      "owner": bar.id,
      "kind": bar.kind,
      "face": root.faceOf(bar.kind, border),
      "near": bar.band.near + menuZone,
      "far": bar.band.far + menuZone,
      "shown": shown,
      "reserves": bar.reserves,
      "rule": "bandFromBar"
    };
  }

  // A zone's band, its owner the zone's id, from `near` (px from the screen edge)
  function bandFromZone(zone, near) {
    return {
      "owner": zone.id,
      "kind": zone.kind,
      "face": root.faceOf(zone.kind, false),
      "near": near,
      "far": near + zone.size,
      "shown": true,
      "reserves": true,
      "rule": "bandFromZone"
    };
  }

  // What other programs reserve on an edge, px whole, from a screen's
  // report (undefined without one): `{ foreign, lags, rule }`
  function foreignOf(report, edgeName, env) {
    return root.reportedLessOwn(report, edgeName, env) ?? root.foreignOnlyWhereReported();
  }

  // Where the compositor reports what every program's layers reserve, what
  // it reports past axiom's own at that time (`ownAtReport`) is other
  // programs'; a report behind our own is not used (`lags`)
  function reportedLessOwn(report, edgeName, env) {
    if (!env.supports.reservedReport || !report)
      return null;
    const past = report.reserved[edgeName] - report.ownAtReport[edgeName];
    return {
      "foreign": Math.round(Math.max(0, past)),
      "lags": past < 0,
      "rule": "reportedLessOwn"
    };
  }

  // Without a report there is no way to tell other programs' space: none
  function foreignOnlyWhereReported() {
    return {
      "foreign": 0,
      "lags": false,
      "rule": "foreignOnlyWhereReported"
    };
  }

  // The scene's problems: one for each edge where the compositor's report
  // is behind axiom's own layers
  function sceneProblems(edges) {
    return Object.keys(edges).filter(edgeName => edges[edgeName].lags).map(edgeName => ({
          "code": "reportedLags",
          "key": edgeName,
          "detail": "the compositor reports less reserved on " + edgeName + " than axiom's own layers held when it reported"
        }));
  }

  // The screen less every windows line, `{ x, y, width, height, rule }` px
  // from its top left; 0 by 0 for no screen (null)
  function workAreaInsideWindowsLines(edges, screen) {
    const width = screen ? screen.width - edges.left.windowsLine - edges.right.windowsLine : 0;
    const height = screen ? screen.height - edges.top.windowsLine - edges.bottom.windowsLine : 0;
    return {
      "x": edges.left.windowsLine,
      "y": edges.top.windowsLine,
      "width": Math.round(Math.max(0, width)),
      "height": Math.round(Math.max(0, height)),
      "rule": "workAreaInsideWindowsLines"
    };
  }

  // One screen's scene: `{ edges, barsById, workArea, fullscreen, overlayOpen,
  // problems }`, `barsById` the bar records of `state` by id
  function screenSceneOf(input, tuning) {
    const {
      state,
      env
    } = input;
    const edges = root.sceneEdges({
      "state": state,
      "env": env
    });
    return {
      "edges": edges,
      "barsById": state.bars.reduce((byId, bar) => Object.assign(byId, {
          [bar.id]: bar
        }), {}),
      "workArea": root.workAreaInsideWindowsLines(edges, env.screen),
      "fullscreen": state.fullscreen,
      "overlayOpen": state.overlayOpen,
      "problems": root.sceneProblems(edges)
    };
  }

  // The scene over a fullscreen window: `{ model, env }` with every edge
  // empty (no bars, zones, border or other programs' space), windows
  // starting `env.islandGaps` in, built as screenSceneOf builds one
  function bareSceneOf(model, env) {
    const bareEnv = Object.assign({}, env, {
      "border": false,
      "gapsOut": env.islandGaps
    });
    const edges = root.sceneEdges({
      "state": {
        "bars": [],
        "zones": [],
        "reported": {},
        "revealedById": {}
      },
      "env": bareEnv
    });
    return {
      "model": {
        "edges": edges,
        "barsById": {},
        "workArea": root.workAreaInsideWindowsLines(edges, env.screen),
        "fullscreen": true,
        "overlayOpen": model.overlayOpen,
        "problems": []
      },
      "env": bareEnv
    };
  }
}
