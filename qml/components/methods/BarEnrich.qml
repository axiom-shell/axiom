pragma Singleton
import QtQuick

// A bar's entry from the Bars section with its derived layout, look and
// palette (`enrich`: what BarsConfig.enrichBarConfig hands out), pure: the
// shell's values it reads come in as `env`, so tests run the real path.
// `env`: { barStyle (the Bars section's style), radius (Appearance's),
// widgetRadius (Widget.radius), baseFontSize, borderWidth, screenBorder,
// screenMargin, resolve (a color name to a color), foreground, background,
// outputs (the screens: name, width, height), autoColorFields
// (BarsConfig's), baseColorNames (Theme's), redForGains (Markets' Red for gains,
// which swaps the rise and fall roles), and over a wallpaper backdrop (the
// bars that need one: BarsConfig.enrichBarConfig) backdrop (the grey levels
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
    const loc = ScreenEdge.fromConfig(barConfig.edge);
    // The bar is sized by its widgets, never the other way round, so no
    // setting can leave them cut off
    const thickness = barConfig.thickness;
    // How much bigger than a 26 px bar it is: what's inside it scales so
    const scale = thickness / root.referenceThickness;
    const edgePadding = barConfig.edgePadding;
    const innerPadding = Math.round(barConfig.innerPadding * scale);
    const innerGap = Math.round(barConfig.innerGap * scale);
    const iconGap = innerGap * 1.5;
    // Its widget style, accents and shadow resolved (BarLook): its own
    // style's, each key it leaves null the Bars section's
    const look = BarLook.resolve(env.barStyle, barConfig.style ?? {}, {
      "thickness": thickness,
      "innerPadding": innerPadding,
      "innerGap": innerGap,
      "iconGap": iconGap,
      "radius": env.widgetRadius,
      "far": loc === ScreenEdge.Right || loc === ScreenEdge.Bottom
    });
    // What it draws as: its surface (one bar, a pill per group, none) and
    // whether that floats. With no surface it doesn't float.
    const kind = root.kindOf(barConfig);
    const pills = kind === "pills";
    const solid = kind === "solid";
    // Floating bars are islands held off the edge: one along the bar, or
    // one per group of widgets
    const island = kind === "floating" || kind === "floatingPills";
    // Every bar but a solid one sits inside the screen border
    const insideBorder = !solid && env.screenBorder;
    // What covers the bar's own pixels: the outer edge of a bar inside the
    // border lies on the border's stroke.
    const outerCover = insideBorder ? env.borderWidth : 0;
    // Across: a full bar's extent, where its widgets start and how deep
    // its pills reach (BarEnds.crossGeometry: pills and solid alike; an
    // island's are its own, below)
    const cross = BarEnds.crossGeometry(kind, thickness, edgePadding, root.endsOptions({}, {}, env));
    // A pill covers the screen border's stroke where it joins it
    const overlap = env.screenBorder ? env.borderWidth : 0;
    // A pill's free ends sit the padding and its stroke out from its
    // widgets, as its far side does
    const pillGap = edgePadding + env.borderWidth;
    // Laid out like a tiled window: an island sits its floating gap in
    // from the border's stroke (or the bare screen edge), across the bar
    // and from both its ends (Automatic, null: the compositor's gaps_out on
    // its edge, as windows keep, or the screen margin with no backend; the
    // ends take the same, so a gaps_out differing per side leaves them off
    // the windows' edges), and holds the widgets and
    // their padding inside a stroke. Windows keep gaps_out from it, as from
    // a screen edge: gaps_in is only between windows.
    const edge = ScreenEdge.name(loc);
    const floatingGapAuto = barConfig.floatingGap === null;
    const floatingGap = floatingGapAuto ? islandGaps[edge] ?? 0 : barConfig.floatingGap;
    const islandStart = outerCover + floatingGap;
    const islandDepth = env.borderWidth + edgePadding + thickness + edgePadding + env.borderWidth;
    // An auto-hiding bar reserves nothing unless pinned (ScreenEdgeManager
    // sets `pinned`; BarEnds zones it by reserveSpace || pinned)
    const hidden = barConfig.hiddenByRule === true;
    const autoHiding = hidden || barConfig.autoHide !== "never";
    const reserves = barConfig.reserveSpace && !autoHiding;
    const borderShadowed = solid && env.screenBorder && reserves;
    // Between the widgets within a section: a powerline's touch, and
    // dividers drawn between them take their own room and margins
    const separators = look.separators;
    const groupSpacing = look.grouping === "powerline" ? 0 : separators.style !== "none" ? BarLayout.dividerGap(separators.style, separators.thickness, thickness, separators.gap) : barConfig.widgetGap;

    // The look's colors, and with a wallpaper backdrop (`env.backdrop`) what
    // they read on and the shade a transparent bar needs (backdropOf)
    const palette = BarWidgetStyle.palette(look, env.resolve, env.foreground, env.background);
    const backdrop = root.backdropOf(kind, palette, env);
    if (backdrop) {
      palette.backs = backdrop.backs;
      palette.scrim = backdrop.scrim;
    }
    const vertical = loc === ScreenEdge.Left || loc === ScreenEdge.Right;
    const screen = env.outputs.find(s => s.name === barConfig.monitor) ?? null;
    const bar = {
      "id": barConfig.id,
      // The config entry's id: a bar on every monitor has one per screen
      "sourceId": barConfig.sourceId ?? barConfig.id,
      "enabled": barConfig.enabled,
      "monitor": barConfig.monitor,
      // A pill bar is as thick as its pills, so the padding always fits
      // and nothing is left between them and the windows
      "extent": island ? islandStart + islandDepth : cross.extent,
      "thickness": thickness,
      "edgePadding": edgePadding,
      // How far the widgets sit in from the bar's outer edge: an island's
      // past its gap, stroke and padding, else BarEnds.crossGeometry's
      // (centred in a solid or pill bar, past the padding with no surface)
      "crossStart": island ? islandStart + env.borderWidth + edgePadding : cross.crossStart,
      // solid, pills, transparent (no surface), floating, floatingPills
      "kind": kind,
      "solid": solid,
      "pills": pills,
      "island": island,
      "islandPills": kind === "floatingPills",
      // Where islands start, in from the bar window's outer edge and both
      // its ends, and the gap from their widgets to their ends
      "islandStart": islandStart,
      "floatingGap": island ? floatingGap : 0,
      // Its floating gap is Automatic (the compositor's gaps_out)
      "floatingGapAuto": floatingGapAuto,
      "islandGap": env.borderWidth + edgePadding,
      "insideBorder": insideBorder,
      // A solid bar's inner stroke is the border strip's; with the border
      // off it draws its own, on its innermost pixels
      "innerStroke": solid && !env.screenBorder,
      "overlap": overlap,
      "pillGap": pillGap,
      "pillDepth": cross.pillDepth,
      "widgetGap": barConfig.widgetGap,
      "groupSpacing": groupSpacing,
      // Neighbouring groups closer than this share a pill (or an island)
      "joinGap": Math.max(barConfig.widgetGap, groupSpacing),
      // What's drawn inside the bar follows the bar, never the Widget
      // section (that's for panels, popouts and controls): its text, icons
      // and inner spacing scale with its thickness, as set at 26 px (its
      // text scale of Appearance's font size there)
      "innerPadding": innerPadding,
      "innerGap": innerGap,
      // The gap between an icon and its label (6 px at the default inner spacing of 4)
      "iconGap": iconGap,
      "fontSize": root.fontSize(env.baseFontSize, thickness, look.textScale),
      // Widget chips only, else the interior radius: pills and fillets keep
      // Appearance's, to meet the border
      "radius": look.radius,
      // How its widgets are drawn: their style, shapes, runs, split, the
      // gradient, separators and accent line (BarLook.resolve)
      "look": look,
      // The look's colors, resolved (BarWidgetStyle.palette)
      "palette": palette,
      // The gap a split widget keeps between its parts
      // (BarShapes.splitRoom), -1 on other styles
      "splitRoom": look.split ? look.split.room : -1,
      // Cast by what the bar paints: a transparent one paints nothing. A
      // solid bar reserving its edge under the border leaves it to the
      // border, whose stroke is its inner edge (RoundedBorders)
      "shadow": kind !== "transparent" && !borderShadowed && look.values.shadow,
      "shadowColor": look.values.shadowColor,
      "shadowSize": look.values.shadowSize,
      // How far past the bar a shadow reaches (its blur and offset), which
      // the bar window takes on its inner side
      "shadowReach": kind !== "transparent" && !borderShadowed && look.values.shadow ? Math.ceil(look.values.shadowSize * 1.25) : 0,
      "lockCenter": barConfig.lockCenter,
      // never, always, whenCovered; what shows a hidden bar, and how long
      "autoHide": hidden ? "always" : barConfig.autoHide,
      "autoHiding": autoHiding,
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
      "location": loc,
      "edgeName": edge,
      // As configured: never for an auto-hiding bar (what its stack slot
      // and corners go by, so hiding, showing and pinning never move them)
      "reserveSpace": reserves,
      // Each Auto color picked for its place on this bar
      "widgets": root.withAutoColors(barConfig.widgets, look, env, palette),
      "vertical": vertical,
      // Along its screen's shorter edge: of two bars of a kind meeting at a
      // corner, it takes the corner (BarEnds)
      "shortEdge": screen ? BarEnds.onShortEdge(vertical, screen.width, screen.height) : vertical,
      "left": loc === ScreenEdge.Left,
      "right": loc === ScreenEdge.Right,
      "top": loc === ScreenEdge.Top,
      "bottom": loc === ScreenEdge.Bottom
    };
    bar.layerNamespace = root.layerNamespaceOf(bar);
    if (backdrop && kind === "transparent") {
      // The shade along its edge (BarContainer), and the room its fade past
      // the bar takes in the window, reserved whether or not a shade shows,
      // so the window never grows when the wallpaper changes
      bar.scrim = backdrop.scrim;
      bar.scrimReach = Math.ceil(bar.extent / 2);
    }
    // How much less than its extent it reserves alone on its edge
    // (reserveTrim). Where it lies among the other bars on its edge, what
    // it reserves there and what its ends meet depend on the other bars on
    // its screen: ScreenEdgeManager.bars adds them (BarEnds.withEnds).
    bar.trim = root.reserveTrim(bar, gapsOut[edge] ?? 0);
    // The one fillet radius its flared tabs share (BarTabs.tabFillet):
    // within the gap between widgets and the room at its ends
    look.shape.tabFillet = BarTabs.tabFillet(bar.radius, thickness, look.shape.tabCorners, groupSpacing, BarEnds.tabEndRoom(bar, Object.assign(root.endsOptions(gapsOut, islandGaps, env), {
      "radius": env.radius
    })));
    return bar;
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
  // Hyprland arranges it (render.LayerRulesLua): by its kind (solid; pills;
  // floating: bars and pills held off the edge; transparent) and, along its
  // screen's longer edge, a -long one arranged after the shorter edge's (BarEnds)
  function layerNamespaceOf(barConfig) {
    const key = ["solid", "island"].find(flag => barConfig[flag]) ?? (barConfig.kind === "transparent" ? "transparent" : "pill");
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
    if (kind !== "transparent")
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
  // transparent (no surface: a bar with none never floats), floating or
  // floatingPills
  function kindOf(barConfig) {
    if (barConfig.surface === "none")
      return "transparent";
    if (barConfig.surface === "pills")
      return barConfig.floating ? "floatingPills" : "pills";
    return barConfig.floating ? "floating" : "solid";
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
    if (barConfig.kind === "transparent" && barConfig.look.accentLine?.side !== "inner")
      return gapsOut;
    return 0;
  }

  // A bar's widgets (by section) with each Auto color field (`x-autoColor`,
  // left empty) set to the color BarAutoColors picks for it among its shown
  // neighbours, seen against the bar or, filled and merged, the run
  // (`look`'s autoContrast trait, BarLook), and those fields' roles as the
  // widget's `autoColors` ({ key: { role, gradient } })
  function withAutoColors(widgets, look, env, palette) {
    const shown = [].concat(...root.sectionNames.map(section => (widgets?.[section] ?? []).map((widget, index) => ({
            "section": section,
            "index": index,
            "widget": widget
          })))).filter(entry => entry.widget.visible !== false);
    const fields = shown.map(entry => {
      const roles = env.autoColorFields[entry.widget.type] ?? {};
      const properties = entry.widget.properties ?? {};
      return {
        "roles": Object.keys(roles).reduce((byKey, key) => {
          byKey[key] = roles[key].role;
          return byKey;
        }, {}),
        "gradient": roles,
        "set": Object.keys(roles).filter(key => properties[key]).reduce((set, key) => {
          set[key] = env.resolve(properties[key]);
          return set;
        }, {})
      };
    });
    const seen = look.traits.autoContrast;
    const named = name => ({
          "name": name,
          "color": env.resolve(name)
        });
    const picks = BarAutoColors.assign(fields, {
      "accents": env.baseColorNames.slice(8).map(named),
      "neutrals": env.baseColorNames.slice(1, 5).map(named),
      "warning": named("warning"),
      "critical": named("error"),
      "rise": named(env.redForGains ? "error" : "success"),
      "fall": named(env.redForGains ? "success" : "error"),
      "backdrop": seen.onRun ? env.resolve(look.group.color) : palette?.backs?.[0] ?? env.background,
      // A fill need only show on the bar; otherwise the color is text or a stroke
      "minContrast": seen.minContrast
    });
    const result = Object.assign({}, widgets);
    shown.forEach((entry, n) => {
      if (Object.keys(picks[n]).length === 0)
        return;
      if (result[entry.section] === widgets[entry.section])
        result[entry.section] = widgets[entry.section].slice();
      result[entry.section][entry.index] = Object.assign({}, entry.widget, {
        "properties": Object.assign({}, entry.widget.properties, picks[n]),
        // Which of its fields are Auto ({ key: { role, gradient } }):
        // whether each gives way to the bar's gradient
        "autoColors": Object.keys(picks[n]).reduce((auto, key) => {
          auto[key] = {
            "role": fields[n].roles[key],
            "gradient": fields[n].gradient[key].gradient
          };
          return auto;
        }, {})
      });
    });
    return result;
  }

  // Each widget type's Auto color fields from the config schema (the
  // built config.schema.json): { type: { key: { role, gradient } } }: its
  // `x-autoColor` role, and whether it gives way to the bar's gradient
  // while Auto (an `accent` always, else `x-autoGradient`)
  function autoColorFields(schema) {
    return (schema?.definitions?.BarWidget?.oneOf ?? []).reduce((result, refObj) => {
      const def = schema.definitions[refObj.$ref.replace("#/definitions/", "")];
      const properties = def?.properties?.properties?.properties ?? {};
      result[def?.properties?.type?.const] = Object.keys(properties).filter(key => properties[key]["x-autoColor"]).reduce((roles, key) => {
        roles[key] = {
          "role": properties[key]["x-autoColor"],
          "gradient": properties[key]["x-autoColor"] === "accent" || properties[key]["x-autoGradient"] === true
        };
        return roles;
      }, {});
      return result;
    }, {});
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

  // The bar's sections, start to end
  readonly property var sectionNames: ["left", "center", "right"]
}
