// The bar fixture for the bar tests: an enriched bar (BarEnrich.enrich, the
// per-bar step of BarEngine.model) from the schema's defaults
// with `rawOver` on top. Not a pragma library: BarEnrich is the importing
// test's. QML_XHR_ALLOW_FILE_READ (scripts/run_tests.sh) lets it read the
// built schema, as RepoFiles does.
//
//   Fixtures.bar(rawOver, envOver)
//     rawOver  a bar entry's keys (thickness, edge, surface, …); its
//              BarStyle keys (textScale, widgetStyle, …, shadow as
//              { enabled, color, size }) are the Bars section's style, the
//              bar's own `style` left to inherit it
//     envOver  keys of BarEnrich's env to replace
//   Fixtures.env(over)   that env: Theme and Appearance stand-ins
//   Fixtures.defaults(name)   a schema definition's defaults
//
// The bar layout golden's inputs (tst_BarMatrix):
//   Fixtures.topSolid() … topTransparentBorder()   a bar set: { bars (raw
//     Bar entries), env (overrides for Fixtures.env), gapsOut, islandGaps
//     (px per edge name), hiddenOn (screen names), pinned ({ [barId]: true }) }
//   Fixtures.barSet(entries, over)   a bar set of raw entries (the builders
//     above, and the placement fixtures: tests/placement/Fixtures.js)
//   Fixtures.withEndsInput(set)   { bars, options }: BarEnds.withEnds' arguments
//   Fixtures.withEndsOf(set)   the set's placed bars (BarEnds.withEnds)
//   Fixtures.modelInput(set, screenName)   BarEngine.model's input for a
//     set's run on one screen; Fixtures.modelInputs the rows' inputs by name
//   Fixtures.solveInput(set, barKey, widgets)   BarEngine.solve's input for
//     a chain bar ("<set>/<bar id>") laid out at rest with `widgets`
//     (chainWidgets() or chainEdgeWidgets()); the rows' solve inputs are in
//     Fixtures.modelInputs too
//   Fixtures.drawnInput(set, barKey, widgets)   BarEngine.drawn's input over
//     that solve's result: nothing gliding, no publisher, nothing covered; the
//     rows' drawn inputs are in Fixtures.modelInputs too
//   Fixtures.sampleInput(rawOver, envOver)   its input for a lone sample bar
//   Fixtures.barConfigOf(rawOver, envOver)   { barConfig, env } of bar()
//   Fixtures.withEndsValue(bar)   the string the withEnds group records
//   Fixtures.solveValue(result)   the string the solve group records
//   Fixtures.chainWidgets()   the widget measures the chain cases lay out
//   Fixtures.chainEdgeWidgets()   the second chain set: spacers, a divider,
//     an empty widget and a segmented one
//   Fixtures.chainLengths()   each chain bar's length at rest
//   Fixtures.measure(pref, min, priority), Fixtures.spacer(minGap)   a
//     widget's measure and a spacer's, as the layout tests lay them out
//   Fixtures.runLook(name, grouping, opaque, thickness)   a bar's
//     BarRuns.runLookOf for a widget shape and grouping
//   Fixtures.colorsClose(a, b)   whether two colours are equal to within
//     8-bit rounding
//   Fixtures.same(test, actual, expected, message), Fixtures.close(...)   a
//     colour assertion on `test`, exact or to within 8-bit rounding
//   Fixtures.handBar(location, background, extra)   an enriched bar built
//     by hand, as far as BarEnds and BarStacks read it, and
//     Fixtures.withBorder / Fixtures.borderless, their options

var _schema = null;

function schema() {
  if (_schema === null) {
    const xhr = new XMLHttpRequest();
    xhr.open("GET", Qt.resolvedUrl("../../qml/config/json/config.schema.json"), false);
    xhr.send();
    _schema = JSON.parse(xhr.responseText);
  }
  return _schema;
}

// The defaults of a definition's properties (an object property's, nested)
function defaults(name) {
  const walk = def => Object.keys(def.properties).reduce((out, key) => {
    const property = def.properties[key];
    if (property.type === "object" && property.properties)
      out[key] = walk(property);
    else if ("default" in property)
      out[key] = property.default;
    return out;
  }, {});
  return walk(schema().definitions[name]);
}

// Theme stand-ins: what Theme.resolveColor gives for a name
var theme = {
  "foreground": "#ebdbb2",
  "background": "#282828",
  "backgroundAlt": "#3c3836",
  "backgroundHighlight": "#504945",
  "accent": "#83a598",
  "accentAlt": "#d3869b",
  "base00": "#282828",
  "base01": "#3c3836",
  "base02": "#504945",
  "base03": "#665c54",
  "base04": "#bdae93",
  "base05": "#d5c4a1",
  "base06": "#ebdbb2",
  "base07": "#fbf1c7",
  "base08": "#fb4934",
  "base09": "#fe8019",
  "base0A": "#fabd2f",
  "base0B": "#b8bb26",
  "base0C": "#8ec07c",
  "base0D": "#458588",
  "base0E": "#d3869b",
  "base0F": "#d65d0e",
  "warning": "#fabd2f",
  "error": "#fb4934",
  "success": "#98971a",
  "border": "#665c54"
};

// The same names in a light theme (a base16 light scheme)
var lightTheme = {
  "foreground": "#3c3836",
  "background": "#fbf1c7",
  "backgroundAlt": "#ebdbb2",
  "backgroundHighlight": "#d5c4a1",
  "accent": "#076678",
  "accentAlt": "#8f3f71",
  "base00": "#fbf1c7",
  "base01": "#ebdbb2",
  "base02": "#d5c4a1",
  "base03": "#bdae93",
  "base04": "#665c54",
  "base05": "#504945",
  "base06": "#3c3836",
  "base07": "#282828",
  "base08": "#9d0006",
  "base09": "#af3a03",
  "base0A": "#b57614",
  "base0B": "#79740e",
  "base0C": "#427b58",
  "base0D": "#076678",
  "base0E": "#8f3f71",
  "base0F": "#d65d0e",
  "warning": "#b57614",
  "error": "#9d0006",
  "success": "#79740e",
  "border": "#bdae93"
};

function resolverOf(colors) {
  return name => Qt.color(colors[name] ?? name);
}

function resolve(name) {
  return Qt.color(theme[name] ?? name);
}

// The env keys that make a theme: its resolver, foreground and background
function themeEnv(colors) {
  return {
    "resolve": resolverOf(colors),
    "foreground": Qt.color(colors.foreground),
    "background": Qt.color(colors.background)
  };
}

// The Auto color fields of the schema's widget types (BarAutoFields')
function autoColorFields() {
  return BarAutoFields.autoColorFields(schema());
}

function env(over) {
  return Object.assign({
    "barStyle": defaults("BarStyle"),
    "radius": 12,
    "widgetRadius": 8,
    "baseFontSize": 14,
    "borderWidth": 1,
    // Appearance.connectorGap: twice the radius, the stand-in the chain
    // cases use (end reach stub 24, pills apart 48)
    "connectorGap": 24,
    "screenBorder": false,
    "screenMargin": 8,
    "resolve": resolve,
    "foreground": resolve("foreground"),
    "background": resolve("background"),
    "outputs": [],
    "redForGains": false,
    "autoColorFields": autoColorFields(),
    "baseColorNames": ["base00", "base01", "base02", "base03", "base04", "base05", "base06", "base07", "base08", "base09", "base0A", "base0B", "base0C", "base0D", "base0E", "base0F"]
  }, over);
}

// A bar entry as the config holds it: the schema's defaults, no widgets, `own` on top
function _entry(own) {
  return Object.assign(defaults("Bar"), {
    "id": "test",
    "monitor": "",
    "style": {},
    "widgets": {
      "left": [],
      "center": [],
      "right": []
    }
  }, own);
}

// The config entry and env of bar(): { barConfig, env }, `rawOver` and
// `envOver` as bar() takes them
function barConfigOf(rawOver, envOver) {
  const styleKeys = Object.keys(schema().definitions.BarStyle.properties);
  const section = {};
  const own = {};
  Object.keys(rawOver ?? {}).forEach(key => (styleKeys.includes(key) ? section : own)[key] = rawOver[key]);
  const base = env();
  return {
    "barConfig": _entry(own),
    "env": env(Object.assign({
      "barStyle": Object.assign({}, base.barStyle, section)
    }, envOver))
  };
}

function bar(rawOver, envOver) {
  const input = barConfigOf(rawOver, envOver);
  return BarEnrich.enrich({
    "barConfig": input.barConfig,
    "gapsOut": {},
    "islandGaps": {},
    "env": input.env
  });
}

// The same px on every edge name, as the compositor's gaps and the island gaps are
function _edges(px) {
  return {
    "top": px,
    "right": px,
    "bottom": px,
    "left": px
  };
}

// A bar set: raw entries (each with the screen it is on, as BarsConfig.expandBars
// leaves it) and what ScreenEdgeManager reads besides: the env's overrides,
// the compositor's gaps and the gaps an Automatic floating gap keeps, the
// screens a window rule hides bars on, and the pinned bars. `over` replaces
// any of them (its `env` adds to the default one); the default is one
// 2560x1440 screen, DP-1, border off, 10 px gaps.
function barSet(entries, over) {
  return Object.assign({
    "bars": entries.map(own => _entry(Object.assign({
      "monitor": "DP-1"
    }, own))),
    "gapsOut": _edges(10),
    "islandGaps": _edges(10),
    "hiddenOn": [],
    "pinned": {}
  }, over, {
    "env": Object.assign({
      "outputs": [
        {
          "name": "DP-1",
          "width": 2560,
          "height": 1440
        }
      ]
    }, over?.env)
  });
}

// One solid bar on the top edge, inside the screen border
function topSolid() {
  return barSet([
    {
      "id": "top",
      "surface": "bar"
    }
  ], {
    "env": {
      "screenBorder": true
    }
  });
}

// topSolid with a window rule hiding bars on its screen
function topSolidHidden() {
  return Object.assign(topSolid(), {
    "hiddenOn": ["DP-1"]
  });
}

// One solid bar whose center slides (lockCenter off)
function topSlidingCenter() {
  return barSet([
    {
      "id": "top",
      "surface": "bar",
      "lockCenter": false
    }
  ]);
}

// A solid bar and a pill bar on the same edge, inside the screen border
function twoTop() {
  return barSet([
    {
      "id": "outer",
      "surface": "bar"
    },
    {
      "id": "inner",
      "surface": "pills"
    }
  ], {
    "env": {
      "screenBorder": true
    }
  });
}

// Two pill bars on the same edge, inside the screen border
function twoTopPills() {
  return barSet([
    {
      "id": "outer",
      "surface": "pills"
    },
    {
      "id": "inner",
      "surface": "pills"
    }
  ], {
    "env": {
      "screenBorder": true
    }
  });
}

// A pill bar on the left and a bar with no surface on the top
function leftPillsTopTransparent() {
  return barSet([
    {
      "id": "left",
      "edge": "left",
      "surface": "pills"
    },
    {
      "id": "top",
      "surface": "none"
    }
  ]);
}

// An auto-hiding solid bar the user has pinned
function autoHidePinned() {
  return barSet([
    {
      "id": "top",
      "surface": "bar",
      "autoHide": "always"
    }
  ], {
    "pinned": {
      "top": true
    }
  });
}

// One bar on every screen of two (a portrait one among them), as expandBars leaves it
function twoScreens() {
  const all = monitor => ({
    "id": `all@${monitor}`,
    "sourceId": "all",
    "screen": {
      "mode": "all"
    },
    "surface": "bar",
    "monitor": monitor
  });
  return barSet([all("DP-1"), all("HDMI-1")], {
    "env": {
      "outputs": [
        {
          "name": "DP-1",
          "width": 2560,
          "height": 1440
        },
        {
          "name": "HDMI-1",
          "width": 1080,
          "height": 1920
        }
      ]
    }
  });
}

// A floating solid bar (one island) with tab-shaped widgets, inside the border
function topIsland() {
  return barSet([
    {
      "id": "top",
      "surface": "bar",
      "floating": true,
      "style": {
        "widgetShape": "tab"
      }
    }
  ], {
    "env": {
      "screenBorder": true
    }
  });
}

// A floating pill bar (an island per group) on an Automatic floating gap: no
// compositor backend, so the gaps it keeps are the screen margin
function topIslandPills() {
  return barSet([
    {
      "id": "top",
      "surface": "pills",
      "floating": true
    }
  ], {
    "gapsOut": _edges(0),
    "islandGaps": _edges(8)
  });
}

// A bar with no surface, tab-shaped widgets, inside the border
function topTransparentBorder() {
  return barSet([
    {
      "id": "top",
      "surface": "none",
      "style": {
        "widgetShape": "tab"
      }
    }
  ], {
    "env": {
      "screenBorder": true
    }
  });
}

// BarEnds.withEnds' arguments for a set: every bar of the set (all screens)
// through BarEnrich.enrichWithState, with the env, pins and hides modelInput
// gives the set and no wallpaper backdrop, and BarEnrich.endsOptions
function withEndsInput(set) {
  const {
    env,
    state
  } = modelInput(set, "");
  return {
    "bars": set.bars.map(entry => BarEnrich.enrichWithState({
      "barConfig": entry,
      "env": env,
      "state": state
    })),
    "options": BarEnrich.endsOptions(env.gapsOut, env.islandGaps, env)
  };
}

// The placed bars of a set, as the host gets them: the one
// BarEnds.withEnds call over withEndsInput
function withEndsOf(set) {
  const input = withEndsInput(set);
  return BarEnds.withEnds(input.bars, input.options);
}

// BarEngine.model's input for a bar set's run on one screen, as the live
// owner builds it: the set's bars on `screenName`, the env with the set's
// gaps, the set's window-rule hides and pins, no wallpaper backdrop
function modelInput(set, screenName) {
  return {
    "config": {
      "bars": set.bars.filter(entry => entry.monitor === screenName)
    },
    "env": Object.assign(env(set.env), {
      "gapsOut": set.gapsOut,
      "islandGaps": set.islandGaps
    }),
    "state": {
      "hiddenOn": set.hiddenOn,
      "pinned": set.pinned,
      "backdrops": {},
      "edgeAlpha": null,
      "preview": false
    }
  };
}

// BarEngine.model's input for a lone sample bar (BarManager.sampleOf): a
// bar entry as bar() builds it, no gaps, standing alone
function sampleInput(rawOver, envOver) {
  const input = barConfigOf(rawOver, envOver);
  return {
    "config": {
      "bars": [input.barConfig]
    },
    "env": Object.assign(input.env, {
      "gapsOut": {},
      "islandGaps": {}
    }),
    "state": {
      "hiddenOn": [],
      "pinned": {},
      "backdrops": {},
      "edgeAlpha": null,
      "preview": true
    }
  };
}

// BarEngine.solve's input for the chain bar `barKey` ("<set>/<bar id>") of
// `set` at rest, built from the builders alone: each widget of `widgets`
// (by section) as the measure a host sends, its `index` its place in the
// section, the length chainLengths()'s, the model the set's placed bars
function solveInput(set, barKey, widgets) {
  const id = barKey.split("/")[1];
  const entry = set.bars.find(bar => bar.id === id);
  return {
    "request": {
      "id": id,
      "start": 0,
      "length": chainLengths()[barKey],
      "measures": [].concat(...Object.keys(widgets).map(section => widgets[section].map((widget, index) => Object.assign({
            "screenName": entry.monitor,
            "barId": id,
            "widgetId": `${section}:${index}`,
            "section": section,
            "index": index
          }, widget))))
    },
    "model": {
      "bars": withEndsOf(set)
    },
    "env": modelInput(set, entry.monitor).env,
    "tuning": BarEngine.tuning
  };
}

// BarEngine.drawn's input for the bar `solveInput` lays out (same arguments):
// its result, nothing gliding, no publisher, nothing covering the bar
function drawnInput(set, barKey, widgets) {
  return {
    "result": BarEngine.solve(solveInput(set, barKey, widgets)),
    "motion": {
      "gliding": {}
    },
    "state": {
      "requests": [],
      "covered": []
    },
    "tuning": BarEngine.tuning
  };
}

// topSolid's bar run as the editor's draft: no screen, no state
function _topSolidDraft() {
  const input = modelInput(topSolid(), "DP-1");
  input.config.bars = input.config.bars.map(entry => Object.assign({}, entry, {
    "monitor": ""
  }));
  return input;
}

// The inputs of tests/bar/Rows.js, each a zero-argument builder run by name
// (tst_BarEngine's `fixtures`): every bar set on its first bar's screen, and
// the cases a set can't hold
var modelInputs = {
  "topSolid": () => modelInput(topSolid(), "DP-1"),
  "topSolidHidden": () => modelInput(topSolidHidden(), "DP-1"),
  "topSlidingCenter": () => modelInput(topSlidingCenter(), "DP-1"),
  "twoTop": () => modelInput(twoTop(), "DP-1"),
  "twoTopPills": () => modelInput(twoTopPills(), "DP-1"),
  "leftPillsTopTransparent": () => modelInput(leftPillsTopTransparent(), "DP-1"),
  "autoHidePinned": () => modelInput(autoHidePinned(), "DP-1"),
  "twoScreens": () => modelInput(twoScreens(), "DP-1"),
  "topIsland": () => modelInput(topIsland(), "DP-1"),
  "topIslandPills": () => modelInput(topIslandPills(), "DP-1"),
  "topTransparentBorder": () => modelInput(topTransparentBorder(), "DP-1"),
  // The solve inputs, topSolid's bar at rest with the chain widgets: a
  // request that names no bar, a second measure at one index, a hole
  "topSolidUnknownBar": () => {
    const input = solveInput(topSolid(), "topSolid/top", chainWidgets());
    input.request.id = "missing";
    return input;
  },
  "topSolidDuplicateIndex": () => {
    const input = solveInput(topSolid(), "topSolid/top", chainWidgets());
    input.request.measures.push(Object.assign({}, input.request.measures[0], {
      "widgetId": "left:0:later"
    }));
    return input;
  },
  "topSolidHole": () => {
    const input = solveInput(topSolid(), "topSolid/top", chainWidgets());
    input.request.measures.filter(measure => measure.section === "right").pop().index = 3;
    return input;
  },
  // A segmented widget in a run, its section joined to the right's across
  // an empty center: chain and chainEdge widgets on topSolid's bar (BAR-37)
  "topSolidSegmented": () => {
    const chain = chainWidgets();
    const edge = chainEdgeWidgets();
    return solveInput(topSolid(), "topSolid/top", {
      "left": [chain.left[0], edge.right[2]],
      "center": [],
      "right": [chain.right[1], edge.left[1]]
    });
  },
  // A left section too wide for its half of the bar: its lowest priority
  // widget is hidden (BAR-21); a long start section on a locked center,
  // squeezed to its half beside it (BAR-22)
  "topSolidCrowded": () => {
    const widgets = chainWidgets();
    Object.assign(widgets.left[1], {
      "preferred": 3000,
      "minimum": 3000
    });
    return solveInput(topSolid(), "topSolid/top", widgets);
  },
  "topSolidLongStart": () => {
    const widgets = chainWidgets();
    Object.assign(widgets.left[0], {
      "preferred": 1250,
      "minimum": 100
    });
    return solveInput(topSolid(), "topSolid/top", widgets);
  },
  // The top bar's request on a left bar: solve reads the length from the
  // request alone, so a left bar 2560 long gives the top bar's numbers along
  // the bar (BAR-24)
  "topSolidLeftBar": () => {
    const set = topSolid();
    set.bars[0].edge = "left";
    return solveInput(set, "topSolid/top", chainWidgets());
  },
  // The editor's preview as the host sends it (BarManager.previewLayoutOf):
  // the lone preview bar (the bar model's record) and the left chain widgets
  // as one section on a length with no bound (BAR-36)
  "lonePreviewChain": () => {
    const bar = BarEngine.model(modelInputs.lonePreview()).bars[0];
    const input = solveInput(topSolid(), "topSolid/top", {
      "left": chainWidgets().left
    });
    Object.assign(input.request, {
      "id": bar.id,
      "preview": true,
      "length": Infinity
    });
    input.model = {
      "bars": [bar]
    };
    return input;
  },
  // The chain widgets on the pill bar (three pills, BAR-25) and on the island
  // bar (one island, BAR-26)
  "twoTopChain": () => solveInput(twoTop(), "twoTop/inner", chainWidgets()),
  "topIslandChain": () => solveInput(topIsland(), "topIsland/top", chainWidgets()),
  // The pill bar's widgets with the right section empty and the left squeezed against the centre, so its group ends 4 px before the centre's, within the bar's mergeGap of 4: the two groups are one (BAR-23)
  "twoTopCloseGroups": () => {
    const widgets = chainWidgets();
    widgets.right = [];
    Object.assign(widgets.left[0], {
      "preferred": 1250,
      "minimum": 100
    });
    widgets.left[1].minimum = widgets.left[1].preferred;
    return solveInput(twoTop(), "twoTop/inner", widgets);
  },
  // The pill bar's chain widgets as drawn, at rest (BAR-30) and with its left
  // section drawn 12 px before its rest place, as a glide leaves it (BAR-31)
  "twoTopChainAtRest": () => drawnInput(twoTop(), "twoTop/inner", chainWidgets()),
  "twoTopChainGliding": () => {
    const input = drawnInput(twoTop(), "twoTop/inner", chainWidgets());
    const left = input.result.sections[0];
    input.motion.gliding = {
      "section:left": {
        "start": left.mainPos - 12,
        "length": left.usedLength
      }
    };
    return input;
  },
  // The solid bar's chain widgets as drawn on a screen that starts at 1000,
  // with an accent line and a popout of the outer bar over its left (BAR-33)
  "topSolidChainCovered": () => {
    const input = drawnInput(topSolid(), "topSolid/top", chainWidgets());
    const solve = solveInput(topSolid(), "topSolid/top", chainWidgets());
    solve.request.start = 1000;
    input.result = BarEngine.solve(solve);
    input.state.covered = [
      {
        "id": "popout:x",
        "barId": "outer",
        "start": 1100,
        "end": 1300,
        "near": 0,
        "far": 40
      }
    ];
    input.result.drawnInputs.barConfig.look.accentLine = {
      "side": "inner",
      "color": "accent",
      "fade": "none",
      "width": 2
    };
    return input;
  },
  // The draft bar as the editor runs it: unexpanded (no screen)
  "topSolidDraft": () => _topSolidDraft(),
  // The editor's live lone bar: 26 px thick, along the top, standing alone
  "lonePreview": () => {
    const input = _topSolidDraft();
    input.config.bars = input.config.bars.map(entry => Object.assign({}, entry, {
      "thickness": 26,
      "edge": "top"
    }));
    input.state.preview = true;
    return input;
  },
  // topSolid with no compositor gaps (the palette-only owner's env)
  "topSolidNoGaps": () => modelInput(Object.assign(topSolid(), {
    "gapsOut": {},
    "islandGaps": {}
  }), "DP-1"),
  // topSolid whose env has no colour resolver
  "topSolidNoResolve": () => {
    const input = modelInput(topSolid(), "DP-1");
    delete input.env.resolve;
    return input;
  },
  // An auto-hiding bar nobody pinned
  "autoHideUnpinned": () => modelInput(Object.assign(autoHidePinned(), {
    "pinned": {}
  }), "DP-1"),
  // A solid bar on the left and a bar with no surface on the top, border off
  "leftSolidTopTransparent": () => modelInput(barSet([
    {
      "id": "left",
      "edge": "left",
      "surface": "bar"
    },
    {
      "id": "top",
      "surface": "none"
    }
  ]), "DP-1"),
  // A pill bar on the left and one on the top, border off
  "leftPillsTopPills": () => modelInput(barSet([
    {
      "id": "left",
      "edge": "left",
      "surface": "pills"
    },
    {
      "id": "top",
      "surface": "pills"
    }
  ]), "DP-1"),
  // topIsland on an Automatic floating gap with no compositor backend: the
  // gaps the island keeps are the screen margin
  "topIslandNoBackend": () => modelInput(Object.assign(topIsland(), {
    "gapsOut": _edges(0),
    "islandGaps": BarEnrich.islandGapsFromMargin({
      "gapsOut": _edges(0),
      "gapsKnown": false,
      "screenMargin": 8
    })
  }), "DP-1"),
  // An island bar on the top, an island pill bar on the bottom and a bar with
  // no surface on the left, border off
  "topIslandBottomIslandPillsLeftTransparent": () => modelInput(barSet([
    {
      "id": "top",
      "surface": "bar",
      "floating": true
    },
    {
      "id": "bottom",
      "edge": "bottom",
      "surface": "pills",
      "floating": true
    },
    {
      "id": "left",
      "edge": "left",
      "surface": "none"
    }
  ]), "DP-1")
};

// The fields of a placed bar the golden records, and of each of its ends
var _barFields = ["stackIndex", "innermost", "facesWindows", "trim", "offBorder", "zone", "taken", "outer", "frame", "outerReach", "stripCover", "layerRank", "attachId", "sourceId", "enabled", "screenName", "kind", "solid", "island", "vertical", "shortEdge", "depth", "thickness", "edgePadding", "crossStart", "insideBorder", "islandNear", "floatingGap", "floatingGapAuto", "mergeGap", "pillGap", "islandGap", "reserveSpace", "autoHide", "autoHiding", "pinned", "hiddenByRule"];
var _endFields = ["kind", "joinable", "straight", "held", "reach", "over", "gap", "barId", "yieldLine"];

// `names` of `from`, by name (so a field a later change adds changes no data)
function _pick(from, names) {
  return names.reduce((out, name) => Object.assign(out, {
    [name]: from[name]
  }), {});
}

// What the withEnds group records for one placed bar: those fields, by name,
// as JSON
function withEndsValue(bar) {
  return JSON.stringify(Object.assign(_pick(bar, _barFields), {
    "ends": {
      "start": _pick(bar.ends.start, _endFields),
      "end": _pick(bar.ends.end, _endFields)
    }
  }));
}

// What the solve group records for one BarEngine.solve result: every output
// whole, but the bar record in `drawnInputs`, by id (the withEnds group pins
// its fields), as JSON
function solveValue(result) {
  return JSON.stringify(Object.assign({}, result, {
    "drawnInputs": Object.assign({}, result.drawnInputs, {
      "barConfig": _pick(result.drawnInputs.barConfig, ["id"])
    })
  }));
}

// The widgets the chain cases lay out, bare as BarWidgetHost measures them
// (preferred as preferredSize, minimum without the insets, hasContent as a
// natural size above 0, hasBackground, segments, contentDepth in px), by
// section: what a layout request carries per widget. Every widget has
// content and no segments; one is elastic (minimum below preferred); the
// three contentDepth values are a text row's (the bar's font size), one
// between and the bar's thickness, which a widget declaring none takes. The
// insets they get on the default look are in tst_BarMatrix's chain cases.
function chainWidgets() {
  const widget = (preferred, minimum, priority, hasBackground, contentDepth) => ({
    "preferred": preferred,
    "minimum": minimum,
    "priority": priority,
    "divides": false,
    "fills": false,
    "hasContent": true,
    "hasBackground": hasBackground,
    "segments": false,
    "contentDepth": contentDepth
  });
  return {
    "left": [widget(120, 120, 5, true, 14), widget(200, 80, 3, true, 26)],
    "center": [widget(160, 160, 5, true, 20)],
    "right": [widget(60, 60, 4, false, 14), widget(90, 90, 4, true, 14)]
  };
}

// The second chain set, in the shape of chainWidgets(): what the first leaves
// out. A spacer (a Spacer sizes 0 and fills, so it has no content and no
// background), a divider (a Separator sized 8, a fixed size of its own
// `size` setting: it divides and has no background), an empty widget (a text
// widget with nothing to show: a background, no content, so it takes no
// room) and a segmented one (it lays its parts out as the run's segments,
// which keep their own room). The locked center's spacers take the room its
// pinned widget leaves (centerFillWeights), a spacer given room splits a
// group, and the right section's divider faces the center.
function chainEdgeWidgets() {
  const widget = (preferred, minimum, priority, hasBackground, contentDepth) => ({
    "preferred": preferred,
    "minimum": minimum,
    "priority": priority,
    "divides": false,
    "fills": false,
    "hasContent": true,
    "hasBackground": hasBackground,
    "segments": false,
    "contentDepth": contentDepth
  });
  const spacer = {
    "preferred": 0,
    "minimum": 0,
    "priority": 0,
    "divides": false,
    "fills": true,
    "hasContent": false,
    "hasBackground": false,
    "segments": false,
    "contentDepth": 26
  };
  const divider = {
    "preferred": 8,
    "minimum": 8,
    "priority": 5,
    "divides": true,
    "fills": false,
    "hasContent": true,
    "hasBackground": false,
    "segments": false,
    "contentDepth": 26
  };
  const empty = {
    "preferred": 0,
    "minimum": 0,
    "priority": 5,
    "divides": false,
    "fills": false,
    "hasContent": false,
    "hasBackground": true,
    "segments": false,
    "contentDepth": 14
  };
  const segmented = {
    "preferred": 100,
    "minimum": 100,
    "priority": 5,
    "divides": false,
    "fills": false,
    "hasContent": true,
    "hasBackground": true,
    "segments": true,
    "contentDepth": 26
  };
  return {
    "left": [widget(120, 120, 5, true, 14), spacer, widget(90, 90, 4, true, 14)],
    "center": [spacer, widget(160, 160, 5, true, 20), spacer],
    "right": [divider, empty, segmented, widget(60, 60, 4, false, 14)]
  };
}

// Each chain bar's length at rest (BarContainer.length: the window's width,
// the screen's plus each end's reach), by "<bar set>/<bar id>"
function chainLengths() {
  return {
    // BarContainer.length: 2560 + ends.start.reach 0 + ends.end.reach 0
    "topSolid/top": 2560,
    // BarContainer.length: 2560 + ends.start.reach 0 + ends.end.reach 0
    "topSlidingCenter/top": 2560,
    // BarContainer.length: 2560 + ends.start.reach 1 + ends.end.reach 1
    "twoTop/inner": 2562,
    // BarContainer.length: 2560 + ends.start.reach 1 + ends.end.reach 1
    "topIsland/top": 2562,
    // BarContainer.length: 2560 + ends.start.reach 1 + ends.end.reach 1
    "topTransparentBorder/top": 2562
  };
}

// A widget's measure: BarSizes' and BarSections' input
function measure(pref, min = pref, priority = 0) {
  return {
    "pref": pref,
    "min": min,
    "priority": priority
  };
}

// A spacer keeping `minGap`
function spacer(minGap = 0) {
  return {
    "pref": minGap,
    "min": minGap,
    "priority": 0,
    "divides": true,
    "fill": true
  };
}

// A bar's run look: its look's shape, grouping and opaque trait, its
// sizes, the loose gap of a powerline
function runLook(name, grouping, opaque, thickness) {
  return BarRuns.runLookOf(bar({
    "widgetShape": name,
    "widgetGrouping": grouping,
    "widgetStyle": opaque ? "filled" : "tinted",
    "thickness": thickness ?? 30,
    "widgetGap": 6
  }));
}

// BarEnds' and BarStacks' options with the screen border on
var withBorder = {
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
};

// ...and with it off
var borderless = Object.assign({}, withBorder, {
  "border": false
});

// An enriched bar, as far as BarEnds and BarStacks read it: built by hand,
// not through Fixtures.bar, since the per-case extent and trim are their own
// inputs and deriving them through enrich would couple every row to its
// arithmetic
function handBar(location, background, extra) {
  const vertical = location === "left" || location === "right";
  const solid = background === "solid";
  const record = Object.assign({
    "id": location + ":" + background,
    "enabled": true,
    "screenName": "DP-1",
    "depth": 30,
    "reserveSpace": true,
    "kind": background,
    "solid": solid,
    "island": background === "island" || background === "islandPills",
    "insideBorder": !solid,
    "floatingGap": 0,
    "floatingGapAuto": true,
    "trim": background === "none" ? 10 : 0,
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

// Whether two colours are equal to within 8-bit rounding (a composite is
// computed in floats)
function colorsClose(a, b) {
  const x = Qt.color(a), y = Qt.color(b);
  return Math.abs(x.r - y.r) < 0.01 && Math.abs(x.g - y.g) < 0.01 && Math.abs(x.b - y.b) < 0.01;
}

// Whether a colour is the expected one, exactly, reported to `test` (a TestCase)
function same(test, actual, expected, message) {
  test.verify(Qt.colorEqual(actual, expected), `${message}: ${actual} != ${expected}`);
}

// Equal to within 8-bit rounding (a composite is computed in floats)
function close(test, actual, expected, message) {
  test.verify(colorsClose(actual, expected), `${message}: ${actual} != ${expected}`);
}
