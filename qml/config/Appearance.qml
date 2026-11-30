pragma Singleton
import QtQuick
import qs.services.core

// Reader for the Appearance section. Values are always present: schema
// defaults are filled in by ConfigManager at load time.
QtObject {
  id: root

  readonly property var _c: ConfigManager.live.Appearance

  // -- Theme (UI-owned, set on the overlay's Themes page) --
  readonly property string theme: _c.theme.name
  // From the active theme, not config: a theme is dark or light
  readonly property bool darkMode: ThemeManager.currentTheme.variant !== "light"
  // The wallpapers picked by hand (fixed mode): the primary monitor's, the
  // fallback for monitors without their own, and monitor name -> URL, set
  // per monitor on the Themes page. What's showing (rotated, light/dark)
  // is ThemeManager.wallpaperFor(monitor).
  readonly property string fixedWallpaper: _c.wallpaper.file
  readonly property var fixedWallpapers: _c.wallpaper.perScreen
  // As configured (for display), and with ~ expanded, no trailing slash
  readonly property string wallpaperFolder: _c.wallpaper.folder
  readonly property string wallpaperPath: Paths.expandHome(_c.wallpaper.folder)
  // "fixed" | "rotate" (wallpaperRotation) | "variant" (variantWallpapers),
  // driven by WallpaperManager
  readonly property string wallpaperMode: _c.wallpaper.mode
  // How often it rotates (ms)
  readonly property int rotationInterval: _c.wallpaper.rotation.interval
  // "random" | "sequential"
  readonly property string rotationOrder: _c.wallpaper.rotation.order
  readonly property bool rotationSameOnAll: _c.wallpaper.rotation.sameOnAll
  // Hold the rotation while a window is fullscreen, the screen is locked,
  // or on battery (WallpaperManager.rotationHeld)
  readonly property bool rotationPauseFullscreen: _c.wallpaper.rotation.pause.fullscreen
  readonly property bool rotationPauseLocked: _c.wallpaper.rotation.pause.locked
  readonly property bool rotationPauseBattery: _c.wallpaper.rotation.pause.battery
  // A subfolder of the folder to list from ("" for the folder itself), and
  // whether the folders under it count too (WallpaperManager.images)
  readonly property string wallpaperCollection: _c.wallpaper.collection
  readonly property bool wallpaperSubfolders: _c.wallpaper.subfolders
  // "random" | "none" | a WallpaperTransitions name; the ones random picks
  // from; how long one takes (ms)
  readonly property string wallpaperTransition: _c.wallpaper.transition.type
  readonly property var wallpaperTransitionPool: _c.wallpaper.transition.pool
  readonly property int wallpaperTransitionDuration: _c.wallpaper.transition.duration
  // The way it moves ("random" | "right" | … | "upLeft"), where it starts
  // ("random" | "click" | "center" | a corner) and its pace (an easing
  // name; WallpaperTransitions.pick / easing)
  readonly property string wallpaperTransitionDirection: _c.wallpaper.transition.direction
  readonly property string wallpaperTransitionPosition: _c.wallpaper.transition.position
  readonly property string wallpaperTransitionEasing: _c.wallpaper.transition.easing
  // "crop" | "fit" | "stretch" | "center" (WallpaperFill)
  readonly property string wallpaperFill: _c.wallpaper.fill
  // Slide with the workspaces, drawn this much (%) larger than the screen
  readonly property bool wallpaperParallax: _c.wallpaper.parallax.enabled
  readonly property int wallpaperParallaxStrength: _c.wallpaper.parallax.strength
  readonly property int wallpaperParallaxWorkspaces: _c.wallpaper.parallax.workspaces
  // { dark, light }: file URLs, "" for none
  readonly property string darkWallpaper: _c.wallpaper.variants.dark
  readonly property string lightWallpaper: _c.wallpaper.variants.light

  // -- Light/dark by time of day (WallpaperManager) --
  readonly property bool themeScheduled: _c.theme.schedule.enabled
  readonly property string lightAt: _c.theme.schedule.lightAt
  readonly property string darkAt: _c.theme.schedule.darkAt

  // -- Font --
  readonly property string fontFamily: _c.font.family
  // At the Content size (Widget.contentSize / 100); bars size their text from
  // baseFontSize, the setting itself
  readonly property int baseFontSize: _c.font.size
  readonly property int fontSize: Math.round(baseFontSize * Widget.contentSize / 100)
  // The font size `n` px bigger (smaller when negative) than the setting,
  // at the Content size: the offset grows with the text, where
  // `fontSize + n` would leave it the same at every scale
  function fontSizeBy(n: real): int {
    return Math.round((baseFontSize + n) * Widget.contentSize / 100);
  }
  // Icons are Material Symbols names drawn in this font (StyledIcon), so
  // they don't depend on the text font: the copy axiom bundles
  // (assets/fonts, built by scripts/gen_icons.py), renamed so a system
  // copy is never drawn in its place. Loaded here, not by a service: every
  // icon reads this, in the shell and the greeter alike, so the font is
  // there wherever one is drawn. If the file can't be loaded, it warns once
  // and icons show as their names
  readonly property string iconFamily: _iconFont.name || "Axiom Material Symbols"
  readonly property FontLoader _iconFont: FontLoader {
    source: Qt.resolvedUrl("../assets/fonts/MaterialSymbolsRounded.ttf")
    onStatusChanged: if (status === FontLoader.Error)
      console.warn("[Appearance] Could not load the bundled icon font (assets/fonts): icons will show as words")
  }

  // -- Shape --
  readonly property int borderRadius: _c.shape.radius
  // The radius of what sits inside something (cards, controls, rows, bar
  // widgets; Widget.radius): null in the config follows the main radius
  readonly property int innerRadius: _c.shape.innerRadius !== null ? _c.shape.innerRadius : _c.shape.radius
  // The gap a surface growing out of an edge keeps between its box and
  // that edge, which its fillets curve across (AttachedSurface, EdgeAttach)
  readonly property int connectorGap: borderRadius * 2
  readonly property int borderWidth: _c.shape.borderWidth
  readonly property bool screenBorder: _c.shape.screenBorder
  // The frame can't be thinner than its own outline (a narrower one would
  // draw the stroke over the screen edge); without a frame it's just a gap
  readonly property int screenMargin: screenBorder ? Math.max(borderWidth, _c.shape.screenMargin) : _c.shape.screenMargin

  // -- Translucency --
  // How solid the shell's surfaces are (0.6–1). Every surface fill goes
  // through Style (edgeFill, fill*), outer and nested alike, so nested fills
  // stack: a card on a 60% panel reads about 84%.
  // Solid where the compositor can't blur behind them (plain sway): a
  // translucent surface over another would show it through unblurred. The
  // setting keeps its value (greyed out, x-enabledIf).
  readonly property real surfaceAlpha: compositorBlurs ? _c.surface.opacity / 100 : 1
  // Whether the compositor blurs behind axiom's surfaces
  // (CompositorManager.supports.blur), handed over by CompositorManager: a
  // reader reads no service, and building CompositorManager reads this
  property bool compositorBlurs: false
  // The least alpha of the bars' fill (and what joins it) that keeps their
  // content readable over the wallpapers, 0 until the tone is known: handed
  // over by WallpaperToneManager (a reader reads no service)
  property real wallpaperEdgeFloor: 0
  // The floor's settled value, not glided: what bars judge their content
  // against, so a glide never re-enriches them each frame; handed over by
  // WallpaperToneManager
  property real wallpaperEdgeTarget: 0
  readonly property bool translucent: surfaceAlpha < 1
  // The compositor blurs behind them (Hyprland's layer rules, which leave
  // out pixels under blurThreshold: shadows, dims, fades; SwayFX's layer
  // effects), with its own blur (the window look's blur part, or the
  // user's config). The options are Appearance › Translucency's
  readonly property bool blur: translucent && _c.surface.blur.enabled
  readonly property bool blurBackdrops: blur && _c.surface.blur.backdrops
  // Blurring what's under each surface, windows included, rather than the
  // wallpaper alone (xray), which every surface shares
  readonly property bool blurThroughWindows: _c.surface.blur.throughWindows
  // The blur pauses while a fullscreen window is open (BlurManager.pausedOn)
  readonly property bool blurPauseFullscreen: _c.surface.blur.pauseFullscreen
  readonly property real blurThreshold: 0.5
  // A shadow's darkest alpha while blurring: under the threshold, so its
  // halo isn't blurred (the blur window casts the chrome's, and Hyprland
  // blurs the chrome's popups). Where the blur has no threshold (SwayFX),
  // a window it doesn't blur casts them (BlurBacking).
  readonly property real shadowAlphaMax: blur ? 0.45 : 1

  // -- Motion --
  // Every animation in the shell uses one of these durations, so the
  // single speed setting (and the on/off switch) applies uniformly.
  // Use `duration: Appearance.animNormal` — never a literal.
  readonly property bool animations: _c.motion.enabled
  readonly property real _motionScale: animations ? 100 / _c.motion.speed : 0
  readonly property int animFast: Math.round(100 * _motionScale)    // hover, colour, small state changes
  readonly property int animNormal: Math.round(150 * _motionScale)  // slides, popouts, expanding sections
  readonly property int animSlow: Math.round(300 * _motionScale)    // large panels, lockscreen, pulses
  readonly property int easing: Easing.OutCubic
}
