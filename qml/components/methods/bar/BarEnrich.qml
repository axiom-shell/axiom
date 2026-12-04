pragma Singleton
import QtQuick
import qs.components.methods

// A bar's entry from the Bars section with its derived layout, look and
// palette (`enrich`: what BarEngine.model hands out), pure: the
// shell's values it reads come in as `env`, so tests run the real path.
// `env`: { barStyle (the Bars section's style), radius (Appearance's),
// widgetRadius (Widget.radius), baseFontSize, borderWidth, screenBorder,
// screenMargin, resolve (a color name to a color), foreground, background,
// outputs (the screens: name, width, height), autoColorFields
// (BarsConfig's), baseColorNames (Theme's), redForGains (Markets' Red for gains,
// which swaps the rise and fall roles), and over a wallpaper backdrop (the
// bars that need one: BarEngine.model) backdrop (the grey levels
// under its band: Backdrop.region), edgeAlpha (Style.edgeAlphaSettled) and margin
// (Tone's readability margin) }. A bar entry with `hiddenByRule`
// (a window rule hides the bar on its monitor: ScreenEdgeManager sets it)
// is enriched as an always-auto-hiding bar.
QtObject {
  id: root

  // Adds derived orientation flags to a bar entry from the Bars section
  // (whose keys are always filled in from the schema defaults). Laid out
  // with the compositor's outer gaps (`gapsOut`: per edge name,
  // CompositorManager's) and the gaps an Automatic floating gap keeps
  // (`islandGaps`: ScreenEdgeManager.barEnv's), which a floating bar's
  // islands keep from the screen edges as windows do. Takes one object:
  // { barConfig, gapsOut, islandGaps, env }.
  function enrich(input) {
    const {
      barConfig,
      gapsOut,
      islandGaps,
      env
    } = input;
    // Its sizes, look and kind (_basisOf), then the record in its key
    // order: across the bar, inside it, and how it hides and lies
    const basis = root._basisOf({
      barConfig,
      islandGaps,
      env
    });
    const bar = Object.assign(root._geometryOf(basis), root._insideOf(basis), root._hidingOf(basis));
    bar.layerNamespace = root.layerNamespaceOf(bar);
    if (basis.backdrop && basis.kind === "none") {
      // The shade along its edge (BarContainer), and the room its fade past
      // the bar takes in the window, reserved whether or not a shade shows,
      // so the window never grows when the wallpaper changes
      bar.scrim = basis.backdrop.scrim;
      bar.scrimReach = Math.ceil(bar.depth / 2);
    }
    // How much less than its depth it reserves alone on its edge
    // (reserveTrim). Where it lies among the other bars on its edge, what
    // it reserves there and what its ends meet depend on the other bars on
    // its screen: BarEngine.model adds them (BarEnds.withEnds).
    bar.trim = root.reserveTrim(bar, gapsOut[basis.edge] ?? 0);
    // The one fillet radius its flared tabs share (BarTabs.tabFillet):
    // within the gap between widgets and the room at its ends
    basis.look.shape.tabFillet = BarTabs.tabFillet({
      "radius": bar.radius,
      "thickness": basis.thickness,
      "corners": basis.look.shape.tabCorners,
      "spacing": bar.groupSpacing,
      "endRoom": BarEnds.tabEndRoom(bar, Object.assign(root.endsOptions(gapsOut, islandGaps, env), {
        "radius": env.radius
      }))
    });
    return bar;
  }

  // What `enrich`'s parts read (its basis): the bar's sizes, look and kind, its floating
  // gap and hiding, and its palette
  function _basisOf(input) {
    const {
      barConfig,
      islandGaps,
      env
    } = input;
    const loc = ScreenEdge.fromConfig(barConfig.edge);
    // The bar is sized by its widgets, never the other way round, so no
    // setting can leave them cut off
    const thickness = barConfig.thickness;
    // How much bigger than a 26 px bar it is: what's inside it scales so
    const scale = thickness / root.referenceThickness;
    const innerGap = Math.round(barConfig.innerGap * scale);
    const sizes = {
      "thickness": thickness,
      "innerPadding": Math.round(barConfig.innerPadding * scale),
      "innerGap": innerGap,
      "iconGap": innerGap * 1.5
    };
    // Its widget style, accents and shadow resolved (BarLook): its own
    // style's, each key it leaves null the Bars section's
    const look = BarLook.resolve(env.barStyle, barConfig.style ?? {}, Object.assign({}, sizes, {
      "radius": env.widgetRadius,
      "far": loc === ScreenEdge.Right || loc === ScreenEdge.Bottom
    }));
    // What it draws as: its surface (one bar, a pill per group, none) and
    // whether that floats. With no surface it doesn't float.
    const kind = root.kindOf(barConfig);
    const edge = ScreenEdge.name(loc);
    const floatingGapAuto = barConfig.floatingGap === null;
    // An auto-hiding bar reserves nothing unless pinned (ScreenEdgeManager
    // sets `pinned`; BarStacks zones it by `reserves`)
    const hidden = barConfig.hiddenByRule === true;
    const autoHiding = hidden || barConfig.autoHide !== "never";
    const colors = root._paletteOf(look, kind, env);
    return Object.assign(sizes, {
      barConfig,
      env,
      loc,
      edge,
      "edgePadding": barConfig.edgePadding,
      look,
      kind,
      "solid": kind === "solid",
      // Floating bars are islands held off the edge: one along the bar, or
      // one per group of widgets
      "island": kind === "island" || kind === "islandPills",
      floatingGapAuto,
      "floatingGap": floatingGapAuto ? islandGaps[edge] ?? 0 : barConfig.floatingGap,
      hidden,
      autoHiding,
      "reserves": barConfig.reserveSpace && !autoHiding,
      "palette": colors.palette,
      "backdrop": colors.backdrop
    });
  }

  // The look's colors, and with a wallpaper backdrop (`env.backdrop`) what
  // they read on and the shade a transparent bar needs (backdropOf)
  function _paletteOf(look, kind, env) {
    const palette = BarPalette.palette(look, env.resolve, env.foreground, env.background);
    const backdrop = root.backdropOf(kind, palette, env);
    if (backdrop) {
      palette.backs = backdrop.backs;
      palette.scrim = backdrop.scrim;
    }
    return {
      palette,
      backdrop
    };
  }

  // `enrich`'s record for its place and depth, from its basis (_basisOf): its
  // ids, depth, where its widgets start, its kind, islands and pills
  function _geometryOf(basis) {
    // Every bar but a solid one sits inside the screen border
    const insideBorder = !basis.solid && basis.env.screenBorder;
    // What covers the bar's own pixels: the outer edge of a bar inside the
    // border lies on the border's stroke.
    const outerCover = insideBorder ? basis.env.borderWidth : 0;
    // Across: a full bar's depth, where its widgets start and how deep
    // its pills reach (BarEnds.crossGeometry: pills and solid alike; an
    // island's are its own, below)
    const cross = BarEnds.crossGeometry(basis.kind, basis.thickness, basis.edgePadding, root.endsOptions({}, {}, basis.env));
    // Laid out like a tiled window: an island sits its floating gap in
    // from the border's stroke (or the bare screen edge), across the bar
    // and from both its ends (Automatic, null: the compositor's gaps_out on
    // its edge, as windows keep, or the screen margin with no backend; the
    // ends take the same, so a gaps_out differing per side leaves them off
    // the windows' edges), and holds the widgets and
    // their padding inside a stroke. Windows keep gaps_out from it, as from
    // a screen edge: gaps_in is only between windows.
    const islandNear = outerCover + basis.floatingGap;
    const islandDepth = basis.env.borderWidth + basis.edgePadding + basis.thickness + basis.edgePadding + basis.env.borderWidth;
    return {
      "id": basis.barConfig.id,
      // The config entry's id: a bar on every monitor has one per screen
      "sourceId": basis.barConfig.sourceId ?? basis.barConfig.id,
      "enabled": basis.barConfig.enabled,
      "screenName": basis.barConfig.monitor,
      // A pill bar is as thick as its pills, so the padding always fits
      // and nothing is left between them and the windows
      "depth": basis.island ? islandNear + islandDepth : cross.depth,
      "thickness": basis.thickness,
      "edgePadding": basis.edgePadding,
      // How far the widgets sit in from the bar's outer edge: an island's
      // past its gap, stroke and padding, else BarEnds.crossGeometry's
      // (centred in a solid or pill bar, past the padding with no surface)
      "crossStart": basis.island ? islandNear + basis.env.borderWidth + basis.edgePadding : cross.crossStart,
      // solid, pills, none (no surface), island, islandPills
      "kind": basis.kind,
      "solid": basis.solid,
      "pills": basis.kind === "pills",
      "island": basis.island,
      "islandPills": basis.kind === "islandPills",
      // Where islands start, in from the bar window's outer edge and both
      // its ends, and the gap from their widgets to their ends
      "islandNear": islandNear,
      "floatingGap": basis.island ? basis.floatingGap : 0,
      // Its floating gap is Automatic (the compositor's gaps_out)
      "floatingGapAuto": basis.floatingGapAuto,
      "islandGap": basis.env.borderWidth + basis.edgePadding,
      "insideBorder": insideBorder,
      // A solid bar's inner stroke is the border strip's; with the border
      // off it draws its own, on its innermost pixels
      "innerStroke": basis.solid && !basis.env.screenBorder,
      // A pill covers the screen border's stroke where it joins it
      "overlap": basis.env.screenBorder ? basis.env.borderWidth : 0,
      // A pill's free ends sit the padding and its stroke out from its
      // widgets, as its far side does
      "pillGap": basis.edgePadding + basis.env.borderWidth,
      "pillDepth": cross.pillDepth
    };
  }

  // `enrich`'s record inside the bar, from its basis (_basisOf): its gaps,
  // text, look, palette and shadow
  function _insideOf(basis) {
    const look = basis.look;
    // Between the widgets within a section: a powerline's touch, and
    // dividers drawn between them take their own room and margins
    const groupSpacing = root._groupSpacing(look, basis.thickness, basis.barConfig.widgetGap);
    // Cast by what the bar paints: a transparent one paints nothing. A
    // solid bar reserving its edge under the border leaves it to the
    // border, whose stroke is its inner edge (RoundedBorders)
    const shadow = basis.kind !== "none" && !(basis.solid && basis.env.screenBorder && basis.reserves) && look.values.shadow;
    return {
      "widgetGap": basis.barConfig.widgetGap,
      "groupSpacing": groupSpacing,
      // Neighbouring groups closer than this share a pill (or an island)
      "mergeGap": Math.max(basis.barConfig.widgetGap, groupSpacing),
      // What's drawn inside the bar follows the bar, never the Widget
      // section (that's for panels, popouts and controls): its text, icons
      // and inner spacing scale with its thickness, as set at 26 px (its
      // text scale of Appearance's font size there)
      "innerPadding": basis.innerPadding,
      "innerGap": basis.innerGap,
      // The gap between an icon and its label (6 px at the default inner spacing of 4)
      "iconGap": basis.iconGap,
      "fontSize": root.fontSize(basis.env.baseFontSize, basis.thickness, look.textScale),
      // Widget chips only, else the interior radius: pills and fillets keep
      // Appearance's, to meet the border
      "radius": look.radius,
      // How its widgets are drawn: their style, shapes, runs, split, the
      // gradient, separators and accent line (BarLook.resolve)
      "look": look,
      // The look's colors, resolved (BarPalette.palette)
      "palette": basis.palette,
      // The gap a split widget keeps between its parts
      // (BarShapes.splitRoom), -1 on other styles
      "splitRoom": look.split ? look.split.room : -1,
      "shadow": shadow,
      "shadowColor": look.values.shadowColor,
      "shadowSize": look.values.shadowSize,
      // How far past the bar a shadow reaches (its blur and offset), which
      // the bar window takes on its inner side
      "shadowReach": shadow ? Math.ceil(look.values.shadowSize * 1.25) : 0
    };
  }

  // The gap between groups in a section: none for a powerline, a divider's
  // room and margins with dividers, else the widget gap
  function _groupSpacing(look, thickness, widgetGap) {
    const separators = look.separators;
    if (look.grouping === "powerline")
      return 0;
    if (separators.style === "none")
      return widgetGap;
    return BarShapes.dividerGap(separators.style, separators.thickness, thickness, separators.gap);
  }

  // `enrich`'s record for how the bar hides and where it lies, from its
  // basis (_basisOf), with its widgets' Auto colors
  function _hidingOf(basis) {
    const barConfig = basis.barConfig;
    const hidden = basis.hidden;
    const vertical = basis.loc === ScreenEdge.Left || basis.loc === ScreenEdge.Right;
    const screen = basis.env.outputs.find(s => s.name === barConfig.monitor) ?? null;
    return {
      "lockCenter": barConfig.lockCenter,
      // never, always, whenCovered; what shows a hidden bar, and how long
      "autoHide": hidden ? "always" : barConfig.autoHide,
      "autoHiding": basis.autoHiding,
      // A window rule hides it on its monitor: auto-hiding, reserving
      // nothing, revealed only at its edge (BarRevealManager hides it as
      // this turns on)
      "hiddenByRule": hidden,
      // Pinned shown by the `bar` IPC toggle: it then reserves its space
      // (BarRevealManager; ScreenEdgeManager sets it)
      "pinned": false,
      "revealOnWorkspace": !hidden && barConfig.revealOnWorkspace,
      "revealOnActivity": !hidden && barConfig.revealOnActivity,
      "revealFor": barConfig.revealFor,
      "timing": barConfig.timing,
      "edgeName": basis.edge,
      // As configured: never for an auto-hiding bar (what its stack slot
      // and corners go by, so hiding, showing and pinning never move them)
      "reserveSpace": basis.reserves,
      // Each Auto color picked for its place on this bar
      "widgets": BarAutoFields.withAutoColors(barConfig.widgets, basis.look, basis.env, basis.palette),
      "vertical": vertical,
      // Along its screen's shorter edge: of two bars of a kind meeting at a
      // corner, it takes the corner (BarEnds)
      "shortEdge": screen ? BarEnds.onShortEdge(vertical, screen.width, screen.height) : vertical,
      "left": basis.loc === ScreenEdge.Left,
      "right": basis.loc === ScreenEdge.Right,
      "top": basis.loc === ScreenEdge.Top,
      "bottom": basis.loc === ScreenEdge.Bottom
    };
  }

  // `enrich` with the screen's gaps (`env`) and what the owner gathers
  // (`state`): hidden by a window rule where `state.hiddenOn` holds its
  // `monitor`, the wallpaper under it (`state.backdrops[id]`), `pinned`
  function enrichWithState(input) {
    const {
      barConfig,
      env,
      state
    } = input;
    const hidden = state.hiddenOn.includes(barConfig.monitor);
    const region = state.backdrops[barConfig.id];
    const config = hidden ? Object.assign({}, barConfig, {
      "hiddenByRule": true
    }) : barConfig;
    const shown = region ? Object.assign({}, env, {
      "backdrop": region,
      "edgeAlpha": state.edgeAlpha
    }) : env;
    const bar = root.enrich({
      "barConfig": config,
      "gapsOut": env.gapsOut,
      "islandGaps": env.islandGaps,
      "env": shown
    });
    bar.pinned = bar.autoHiding && state.pinned[bar.id] === true;
    return bar;
  }

  // The color resolver of `env` and what is wrong with it: `env.resolve`
  // when it is a function, else a stand-in that answers a name starting
  // with `background` with `env.background` and any other with
  // `env.foreground`, and a `missingResolve` problem
  function resolverOf(env) {
    if (typeof env.resolve === "function")
      return {
        "resolve": env.resolve,
        "problems": []
      };
    return {
      "resolve": name => String(name).startsWith("background") ? env.background : env.foreground,
      "problems": [
        {
          "code": "missingResolve",
          "key": "resolve",
          "detail": "no colour resolver: colours fall back to foreground and background"
        }
      ]
    };
  }

  // The gaps an Automatic floating gap keeps (per edge name): the
  // compositor's when a backend answered them (`gapsKnown`), else the screen
  // margin, so an island isn't flush on the border
  function islandGapsFromMargin(input) {
    const {
      gapsOut,
      gapsKnown,
      screenMargin
    } = input;
    const margin = {
      "top": screenMargin,
      "right": screenMargin,
      "bottom": screenMargin,
      "left": screenMargin
    };
    return Object.assign({}, gapsKnown ? gapsOut : margin, {
      "rule": "islandGapsFromMargin"
    });
  }

  // A bar window's layer namespace, whose rule's `order` decides where
  // Hyprland arranges it (render.LayerRulesLua): by its kind (`solid`; `pills`;
  // `island` and `islandPills`: bars and pills held off the edge; `none`) and, along its
  // screen's longer edge, a -long one arranged after the shorter edge's (BarEnds)
  function layerNamespaceOf(barConfig) {
    const key = ["solid", "island"].find(flag => barConfig[flag]) ?? (barConfig.kind === "none" ? "transparent" : "pill");
    const namespace = {
      "solid": "axiom-bar",
      "island": "axiom-bar-floating",
      "transparent": "axiom-bar-transparent",
      "pill": "axiom-bar-pill"
    }[key];
    return barConfig.shortEdge ? namespace : namespace + "-long";
  }

  // What a bar's colors are read on over the wallpaper (`env.backdrop`: the
  // grey levels { mean, low, high } under its band, Backdrop.region), or
  // null with none (today's palette exactly). `backs`: the opaque colors its
  // content reads on, `scrim`: the alpha of the theme background shade along
  // a transparent bar (0 where its content adapts instead). A translucent bar
  // is read on its fill at the edge family's alpha (`env.edgeAlpha`).
  // The reference ink is the bar's text color: Auto's, as it reads on the
  // opaque bar, or the user's pick as set (never nudged: the shade is
  // computed from it, and stops at the opaque background where it can't read).
  function backdropOf(kind, palette, env) {
    const region = env.backdrop ?? null;
    if (!region)
      return null;
    const bg = env.background;
    const min = Tone.textContrast + env.margin;
    if (kind !== "none")
      return {
        "backs": Backdrop.backs(region, bg, env.edgeAlpha),
        "scrim": 0
      };
    const user = palette.override;
    const ref = user ?? Tone.nudged([bg], palette.barText, min);
    const bare = Backdrop.backs(region, bg, 0);
    // One color reads on the whole wallpaper (the content adapts through
    // its own nudge): no shade
    if (Tone.reaches(bare, user ?? Tone.nudged(bare, ref, min), Tone.textContrast))
      return {
        "backs": bare,
        "scrim": 0
      };
    const scrim = Tone.alphaFloor(bg, ref, bare, min);
    return {
      "backs": Backdrop.backs(region, bg, scrim),
      "scrim": scrim
    };
  }

  // What a bar draws as, from its surface and floating: solid, pills,
  // none (no surface: a bar with none never floats), island or
  // islandPills
  function kindOf(barConfig) {
    if (barConfig.surface === "none")
      return "none";
    if (barConfig.surface === "pills")
      return barConfig.floating ? "islandPills" : "pills";
    return barConfig.floating ? "island" : "solid";
  }

  // BarEnds' options, from the screen border and margin (`env`), the
  // compositor's gaps_out and the gaps an Automatic floating gap keeps
  // (enrich)
  function endsOptions(gapsOut, islandGaps, env) {
    return {
      "border": env.screenBorder,
      "borderWidth": env.borderWidth,
      "margin": env.screenMargin,
      "gapsOut": gapsOut,
      "islandGaps": islandGaps
    };
  }

  // How much less than its extent a bar reserves, given Hyprland's
  // gaps_out on its edge. A transparent bar has no inner edge to see:
  // windows start where it would be, so the gap from the widgets to them
  // (padding + gaps_out, taken off here) matches the gap to the screen
  // edge. An inner accent line gives it one, on its innermost pixels:
  // windows keep gaps_out from it, as from a solid bar's stroke or a
  // floating bar's islands.
  function reserveTrim(barConfig, gapsOut) {
    if (barConfig.kind === "none" && barConfig.look.accentLine?.side !== "inner")
      return gapsOut;
    return 0;
  }

  // The thickness a bar's inner sizes (text scale, inner padding and gap)
  // are set at: they scale with the bar's thickness from there
  readonly property int referenceThickness: 26

  // A bar's text size (px): the base font size scaled by how much thicker the
  // bar is than the reference, then by its text scale (a %)
  function fontSize(baseFontSize, thickness, textScale) {
    return Math.round(baseFontSize * (thickness / root.referenceThickness) * textScale / 100);
  }

  // A bar's text size and the rule that says how it scales: `{ size, rule }`
  function fontScalesWithThickness(input) {
    const {
      baseFontSize,
      thickness,
      textScale
    } = input;
    return {
      "size": root.fontSize(baseFontSize, thickness, textScale),
      "rule": "fontScalesWithThickness"
    };
  }
}
