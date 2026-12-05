pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.config
import qs.components.methods
import qs.services.core

// The running compositor, for the rest of axiom: its windows, outputs and
// workspaces in shapes that don't depend on it, what it supports, and every
// workspace switch and window focus. The compositor's own work is its
// backend's (HyprlandManager, SwayManager); with none (an unknown compositor)
// everything here is empty and does nothing. What a backend gives axiom is
// said where axiom reads it: here, CompositorConfigManager and
// WindowSwitcherManager.
Singleton {
  id: root

  // The compositor's name as people know it ("Hyprland"; the backend's own
  // when it tells a variant apart, "SwayFX"), or "the compositor" for an
  // unknown one. I18n.tr("the compositor")
  readonly property string displayName: root.backend?.displayName || (kind !== "" ? nameOf(kind) : I18n.tr("the compositor"))

  // A compositor kind's name as people know it ("Hyprland")
  function nameOf(kind) {
    return ({
        "hyprland": "Hyprland",
        "sway": "Sway",
        "niri": "niri"
      })[kind] ?? kind;
  }

  // Why a setting needing `capability` (a supports key) is greyed out:
  // that the compositor can't do it, and what can, where the backend knows
  // (its unsupportedHint). I18n.tr("{0} can't do this.")
  function unsupportedNote(capability) {
    return [I18n.tr("{0} can't do this.", root.displayName), root.unsupportedHint(capability)].filter(text => text !== "").join(" ");
  }

  // What can do what this compositor can't, for `capability` (a supports
  // key): "SwayFX can." on plain sway; "" where the backend doesn't say
  function unsupportedHint(capability) {
    return root.backend?.unsupportedHint?.(capability) ?? "";
  }

  // Whether axiom can set the compositor up, for the onboarding's Compositor
  // page: calls back with { supported, problem, legacyNote }. A backend that
  // doesn't check calls back at once with supported and no notes.
  function withSetupCheck(callback) {
    if (root.backend?.withSetupCheck)
      root.backend.withSetupCheck(callback);
    else
      callback({
        "supported": true,
        "problem": "",
        "legacyNote": ""
      });
  }

  // Which compositor axiom runs under: "hyprland", "sway", "niri" or ""
  // (unknown, or none), from HYPRLAND_INSTANCE_SIGNATURE / SWAYSOCK /
  // NIRI_SOCKET, of which the daemon leaves only the running one's
  // (CompositorKind). AXIOM_COMPOSITOR overrides it, for testing ("none"
  // for no backend at all).
  readonly property string kind: {
    const forced = Quickshell.env("AXIOM_COMPOSITOR") ?? "";
    if (forced !== "")
      return forced === "none" ? "" : forced;
    return CompositorKind.kind(CompositorKind.envNames.reduce((all, name) => {
      all[name] = Quickshell.env(name) ?? "";
      return all;
    }, {}));
  }

  // The backend for `kind`, or null. Only the one picked is ever created.
  readonly property var backend: kind === "hyprland" ? HyprlandManager : kind === "sway" ? SwayManager : kind === "niri" ? NiriManager : null

  // Whether `supports` is final: a backend that finds out what it can do
  // by asking (sway: SwayFX or not) isn't until it knows
  readonly property bool ready: root.backend?.ready ?? true

  // What the compositor can do, by capability: false for anything the
  // backend doesn't say, and for what AXIOM_COMPOSITOR_OFF ("focusGrab,blur")
  // turns off, so the fallbacks can be tried on a compositor that has them.
  // `inputMethod` is the daemon's Wayland registry's (WaylandManager), with
  // or without a backend
  //   `configModes`: the daemon has a config writer for it: the Compositor,
  //     Input and Session settings, CompositorConfigManager, the onboarding's
  //     setup page
  //   `keybinds`: the Keybinds page (`x-needs`), KeybindManager
  //   `monitors`: the Monitors page, MonitorManager
  //   `switcher`: Alt+Tab driven by compositor keys (WindowSwitcherManager)
  //   `switcherRelease`: the compositor reports letting go of the switcher's
  //     modifier itself (Hyprland's submap), and leaveSwitcher() lets the keys
  //     go; without it the daemon holds the keyboard while the switcher is
  //     open (`switcher.hold`, sway and niri), to see the release
  //   `strips`: the strip settings, scrolling a strip
  //   `stripsAlways`: every output is a strip (niri): `stripDirection`
  //     is `horizontal` everywhere, the strip list is hidden
  //   `outputWorkspaces`: the compositor's workspaces belong to an output:
  //     every layout gets a block of ids per output (perMonitorBlocks), and
  //     nothing is remapped
  //   `dynamicWorkspaces`: the compositor makes and removes workspaces
  //     itself, one list per output (niri): `workspaceIds` are the ones it has,
  //     the Workspaces section's layout is greyed out (its `x-intro` says why),
  //     steps go through the list and to the next output
  //     (WorkspaceGeometry.outputToward), the bar shows its workspaces with
  //     windows and the active one, the overview a column;
  //     needs `outputWorkspaces`; a backend may also claim it for the scrolling
  //     layout (dynamicByLayout), and the layout stays editable
  //   `verticalWorkspaces`: an output's workspaces stack top to bottom
  //     (niri): the wallpaper's workspace parallax moves up and down
  //     (WallpaperFill.parallax)
  //   `focusGrab`: the native grab in FocusGrab
  //   `layerOrder`: the compositor keeps axiom's LayerStack order itself,
  //     wherever the windows map (Hyprland, while the daemon's layer
  //     rules, `order` included, are all in: `compositor.layerRules` replies `{
  //     ordered }`; reported only while that order is in); then a window moved
  //     to another layer keeps its place and nothing maps again at a fullscreen
  //     change
  //   `layerRestack`: a layer window moved to another layer lands on top of
  //     it, as if just mapped (Hyprland: appended to it; sway: its scene tree,
  //     checked in SwayFX 0.6), so LayerManager counts the move as a new map
  //     and the windows ordered over it map again; niri keeps the window's
  //     place (checked in 26.04)
  //   `reservedReport`: an output's `reserved` counts every program's layers,
  //     axiom's own included (Hyprland, sway); niri reports only axiom's own
  //   `blur`: the compositor blurs axiom's translucent surfaces
  //   `blurThreshold`: the blur leaves pixels under Appearance.blurThreshold
  //     out (Hyprland's `ignore_alpha`), so the blur window casts the chrome's
  //     shadows itself, under it (Appearance.shadowAlphaMax); without it
  //     (SwayFX, whose `blur_ignore_transparent` leaves out only clear pixels)
  //     windows of their own that aren't blurred cast them (`axiom-shadows`;
  //     qml/shell/BlurBacking.qml)
  //   `blurRegion`: the compositor blurs a window only where the window asks
  //     (ext-background-effect, Quickshell's BackgroundEffect.blurRegion;
  //     niri): no layer rule decides what blurs; the blur window sends its
  //     shapes as drawn (SurfaceOutline.blurRegion), each surface that blurs
  //     itself its box (reusable/BoxBlurRegion), while BlurManager.regionsOn
  //     their screen; the shadows stay in the blur window, outside every region
  //   `cursorPos`, `cursorWarp`: withCursorPos, warpCursorToLayer
  //   `windowGeometry`: window positions and sizes are real: without it the
  //     screenshot's window mode is left out (ScreenshotManager.kinds;
  //     a `window` request takes a region) and no window obscures a dock
  //     (windowsCover) unless `windowCover`; the overview still draws windows
  //     where they say they are
  //   `outputCapture`: Quickshell captures an output safely (the compositor
  //     has ext-image-copy-capture): the screenshot picker's frozen frame is a
  //     ScreencopyView; without it (niri, wlr-screencopy only, whose capture in
  //     Quickshell crashes the shell) grim takes it
  //     (ScreenshotManager.grimFrames)
  //   `windowCover`: without `windowGeometry`, windows carry a `cover`
  //     (niri's tiled ones), which obscures a dock (windowsCover)
  //   `workspaceSlide`: `travel` legs slide
  //   `windowBorders`, `windowShape`, `windowGaps`, `windowBlur`, `windowOpacity`:
  //     the WindowLook parts shown and applied; `windowBlur`
  //     and `windowOpacity` also gate the window rule effects No blur and
  //     Opacity
  //   `fullscreenOpacity`: the window look's fullscreen opacity (niri's
  //     opacity rules can't match a fullscreen window)
  //   `blurContrast`: the window blur's contrast (Hyprland, SwayFX; niri's
  //     blur has none)
  //   `focusOnActivate`: Windows and focus > Focus windows that ask for it
  //     (niri has no such switch: it always focuses a window that asks with a
  //     valid token)
  //   `windowRounding`: the shape part's rounding (plain sway's shape is the
  //     border width alone)
  //   `windowShadow`, `windowDim`: the window look's shadow and dim parts
  //   `inputConfig`: axiom sets the keyboard, mouse and touchpad (the Input
  //     section's keyboard, mouse, touchpad and cursor cards; its sources and
  //     input method show without it)
  //   `inputMethod`: the compositor offers `zwp_input_method_manager_v2`,
  //     which fcitx5 and ibus type through
  //   `keyCapture`: the Keybinds page's recorder can take keys from the
  //     compositor's binds: captureKeys, or the recorder window's shortcut
  //     inhibitor alone (niri)
  //   `modifierTap`: a bind can be on a modifier key alone, fired when it's
  //     tapped (KeyNames.tapModifier: Hyprland, sway); without it such a bind
  //     is warned about and left out (niri fires binds only on press)
  //   `releaseBinds`: a bind can fire on release (its `release` flag):
  //     without it the Keybinds inspector's Fire on release is greyed out and a
  //     bind carrying the flag (axiom's own `restartShell` and `exitSession`,
  //     one merged from another compositor) is written as a press bind (niri)
  //   `bindMerge`: the user's own binds can be read (the Keybinds page's
  //     List, conflicts, Merge)
  //   `monitorColor`: a monitor rule's bit depth, color management and SDR
  //     fields
  //   `monitorMirror`: a monitor rule can mirror another output
  //   `namedSpecial`: named special workspaces (the `toggleSpecial`
  //     / `moveToSpecial` binds, the switcher's special workspaces: specials,
  //     knownSpecials; capability and config: the Workspaces section's Special
  //     workspaces card) and the window rule effect Special workspace (sway's
  //     is placed by the daemon after the window opens)
  //   `mouseBinds`: binds on mouse buttons (`mouseDrag`, `mouseResize`)
  //   `pseudoTile`: the `pseudo` bind
  //   `splitToggle`: the `toggleSplit` bind (Hyprland's dwindle layout: on
  //     its scrolling layout the bind gets an info note)
  //   `pin`: the `pin` bind (a floating window shown on every workspace) and
  //     the window rule effect Show on every workspace
  //   `ruleMaximize`, `ruleTearing`, `ruleNoScreenShare`: the window rule
  //     effects Maximize, Allow tearing and Hide from screen sharing, written
  //     into the compositor's config (`render` HyprRuleLines, NiriRuleNodes,
  //     SwayRuleLines); without one the effect is dropped
  //   `ruleLiveLook`: the window rule effects maximize, pin, opacity, no
  //     blur, hide from screen sharing and tearing given to an open window by
  //     the daemon (live kinds, Apply to open windows); without it they apply
  //     only through the compositor's config
  //   `ruleXwayland`: a window rule's "Runs under XWayland" condition can be
  //     written (niri has no such matcher: a kind with it isn't written)
  //   `windowGroups`: the `toggleGroup` bind
  //   `compositorSwitcher`: the compositor has a window switcher of its own
  //     its config can bind (niri's `recent-windows`): while
  //     WindowSwitcher.compositorSwitcher is on (shown only with it), the
  //     daemon's writer binds the switch windows keys to it instead of axiom's
  //     IPC, in the included and managed files only, managed writing them empty
  //     when no such bind is axiom's or the setting is
  //     off (`render.NiriRecentWindows`, `manager` `niriWriter.parts`)
  //   `overview`: the compositor has an overview of its own, the
  //     backend's `overview(verb)` (compositorOverview): while
  //     WorkspaceOverlay.compositorOverview is on (shown only with it),
  //     everything that opens axiom's workspace overview (its IPC,
  //     binds, `/overview`, bar buttons) opens that instead
  //     (qml/shell/WorkspaceOverlay.qml)
  //   `shareRestore`: the screen-share portal keeps restore tokens, so a
  //     share can remember the user's choice (Hyprland, niri; sway's portal
  //     asks every time): what ScreenSharing's "Remember choices" depends on
  readonly property var supports: {
    const own = Object.assign({}, root.backend?.supports ?? {}, {
      "inputMethod": WaylandManager.inputMethod
    });
    const off = String(Quickshell.env("AXIOM_COMPOSITOR_OFF") ?? "").split(",").map(name => name.trim());
    return Object.keys(own).reduce((result, name) => {
      result[name] = own[name] === true && !off.includes(name);
      return result;
    }, {});
  }

  // The binds the compositor carries out itself, so it can't be told to
  // (niri's Mod + drag): { action: key, as axiom writes it }. The Keybinds
  // page says so of a bind with that action instead of flagging it
  readonly property var builtInBinds: root.backend?.builtInBinds ?? ({})

  // Where the compositor's package leaves its wallpapers, as a glob under
  // a data dir ("hypr/wall*.png"), for the onboarding's Look page; "" for
  // a compositor that ships none
  readonly property string stockWallpapers: root.backend?.stockWallpapers ?? ""

  // Appearance's surfaces are translucent only where the compositor blurs
  // behind them (Appearance.compositorBlurs: readers don't read services).
  // Never at the login screen: its compositor runs no blur rules, and the
  // greeter draws solid, unfrosted cards (a SwayFX there blurs nothing)
  property Binding _appearanceBlur: Binding {
    target: Appearance
    property: "compositorBlurs"
    value: root.supports.blur === true && !Paths.greeter
  }

  // -- State --

  // Each list is a KeptList: the same array and objects while its content
  // is equal (as ScreenEdgeManager.bars), so a backend rebuilding one on a
  // switch or an unrelated event reaches no reader. `windows` and
  // `workspaces` are kept once per event turn (`oncePerTurn`): a backend
  // assigns them event by event, so one switch passes through several
  // transient states, and only the readers' redraws depend on them.
  // `outputs` and `specials` are kept at once: the actions read `outputs`
  // synchronously in the turn of the event, beside the at-once
  // `focusedOutput` (`focused`, activeWorkspaceId, the workspace steps and
  // goes), which a deferred `outputs` would pair with the old outputs for a
  // turn; and the backends build `specials` from the outputs, so it moves in
  // step with them.

  // Every mapped window: [{ id, appId, initialAppId, title, workspaceId,
  // workspaceName, output, floating, fullscreen, maximized, hidden,
  // focusRank, x, y, w, h }]. `id` is a string, stable while the window
  // lives (Hyprland's "0x…" address), `output` an output's name. A named
  // workspace has a negative id of its own (Hyprland's; sway's: minus its
  // con id), not -1 (unknown), so consumers tell them apart. `fullscreen` is
  // real fullscreen (a maximized window is `maximized`). `focusRank` 0 is
  // the focused window, higher means used less recently, undefined when
  // unknown. The geometry is global, in logical pixels.
  readonly property var windows: root._keptWindows.items
  property KeptList _keptWindows: KeptList {
    fresh: root.backend?.windows ?? []
    idOf: w => w.id
    oncePerTurn: true
  }
  // Every monitor: [{ name, description, x, y, width, height, scale,
  // focused, activeWorkspaceId, specialWorkspaceId, reserved }]. `width` and
  // `height` are logical. `reserved` ({ top, right, bottom, left }) is what
  // layer surfaces take from each edge: the compositor's own count where it
  // gives one (Hyprland, sway), else axiom's layers' alone (niri,
  // NiriState.outputs). `specialWorkspaceId` is 0 when none is open; the
  // optional `specialWorkspaceName` is Hyprland's (`special:magic`, "" when
  // none), as 0.57 gives a special workspace no id (HyprState.specials).
  readonly property var outputs: root._keptOutputs.items
  property KeptList _keptOutputs: KeptList {
    fresh: root.backend?.outputs ?? []
    idOf: o => o.name
  }
  // Every workspace: [{ id, name, output, windowCount, active, focused,
  // urgent }] (urgent: a window on it asks for attention); `id` is the
  // number axiom's layout uses (WorkspacesConfig)
  readonly property var workspaces: root._keptWorkspaces.items
  property KeptList _keptWorkspaces: KeptList {
    fresh: root.backend?.workspaces ?? []
    idOf: w => w.id
    oncePerTurn: true
  }
  // The special workspaces ([{ name, id, open, output, windowCount, urgent,
  // windows }], HyprState.specials and SwayState.specials), [] without
  // namedSpecial. `name` is the id a toggleSpecial bind takes (Hyprland's
  // `special:magic` is `magic`); the unnamed one, "", is filled by the
  // compositor's own binds alone, and only toggleSpecial("") opens it. `id`
  // is the compositor's workspace id where it is one (Hyprland's), else 0 (a
  // sway scratchpad group): match a special by name, never id
  readonly property var specials: root._keptSpecials.items
  property KeptList _keptSpecials: KeptList {
    fresh: root.supports.namedSpecial ? (root.backend?.specials ?? []) : []
    idOf: s => s.name
  }
  // The fields of the config that hold a special workspace's id (the
  // schema's `x-ref`s of that kind: SchemaRefs.sites)
  readonly property var specialRefSites: SchemaRefs.sites(ConfigManager.configSchema, "specialWorkspace")
  // The same for a keybind's id (a window rule's pause shortcuts)
  readonly property var keybindRefSites: SchemaRefs.sites(ConfigManager.configSchema, "keybind")
  // Every special workspace that exists, as SpecialWorkspaces.list's rows:
  // those with an entry (Workspaces.specialWorkspaces), the ids the shown
  // (live) config refers to and the live ones; [] without namedSpecial
  // reads: Workspaces.specialWorkspaces, Keybinds.binds, HotCorners.items
  readonly property var knownSpecials: root.supports.namedSpecial ? SpecialWorkspaces.list(WorkspacesConfig.specialWorkspaces, root.specials, SchemaRefs.references(ConfigManager.live, root.specialRefSites)) : []
  // The focused monitor's name, or "" with none
  readonly property string focusedOutput: root.backend?.focusedOutput ?? ""
  // The focused monitor's name while it's connected (a screen surfaces are
  // built on: focusedOutput can name one just gone, for a moment), else the
  // primary monitor's (ScreenTargeting's rule): where something opens on
  // the focused monitor
  readonly property string focusedOrPrimary: General.targetingFor({
    "mode": "focused"
  }, root.focusedOutput).targetScreenName
  // The focused window's id, or ""
  readonly property string activeWindowId: root.backend?.activeWindowId ?? ""
  // The gaps the compositor leaves at the screen edges, after reserved
  // zones ({ top, right, bottom, left })
  readonly property var gapsOut: root.backend?.gapsOut ?? ({
      "top": 0,
      "right": 0,
      "bottom": 0,
      "left": 0
    })
  // The compositor's blur as in effect ({ enabled, size, passes }). With
  // none, the strength is Hyprland's default, which the lock screen's and
  // the desktop's own frosting imitate (ScreenLayoutView.hyprBlur)
  readonly property var blur: root.backend?.blur ?? ({
      "enabled": false,
      "size": 8,
      "passes": 1
    })
  // A tiled box wider than tall times this splits side by side
  readonly property real splitWidthMultiplier: root.backend?.splitWidthMultiplier ?? 1
  // Whether the wallpaper stays put while workspaces slide (a backend
  // that says nothing keeps its background layer still): the wallpaper's
  // workspace parallax moves along the workspaces' axis only then
  readonly property bool wallpaperStill: root.backend?.wallpaperStill ?? true
  // Whether surfaces with a fixed stacking order (bars, border, docks,
  // edge menus, the desktop) may map yet: the backend's stacking is in
  readonly property bool surfacesReady: root.backend?.surfacesReady ?? true

  // The output showing a screen, or null
  function outputFor(screen) {
    return screen ? root.output(screen.name) : null;
  }

  // The output named `name`, or null
  function output(name) {
    return root.outputs.find(o => o.name === name) ?? null;
  }

  // The focused output, or null
  readonly property var focused: root.output(root.focusedOutput)

  // The focused output's active workspace id (1 while unknown)
  function activeWorkspaceId() {
    const id = root.focused?.activeWorkspaceId ?? -1;
    return id > 0 ? id : 1;
  }

  // Re-reads the outputs and windows soon
  function refresh() {
    root.backend?.refresh();
  }

  // -- Events --

  // A layer surface opened or closed (Hyprland's alone: the Connections
  // below ignore the rest)
  signal layersChanged
  // A monitor was added or removed
  signal outputsHotplugged
  // The compositor reloaded its config
  signal configReloaded
  // The keyboard layout switched
  signal keyboardLayoutChanged
  // A window was focused; appId is its app id (class)
  signal windowFocused(string appId)

  Connections {
    target: root.backend
    ignoreUnknownSignals: true

    function onLayersChanged() {
      root.layersChanged();
    }
    function onOutputsHotplugged() {
      root.outputsHotplugged();
    }
    function onConfigReloaded() {
      root.configReloaded();
    }
    function onKeyboardLayoutChanged() {
      root.keyboardLayoutChanged();
    }
    function onWindowFocused(appId) {
      root.windowFocused(appId);
    }
  }

  // -- Windows --

  // Focuses a window. One on another workspace goes through goToWorkspace,
  // to slide like any other switch.
  function focusWindow(id) {
    const win = root.windows.find(w => w.id === id);
    const out = root.output(win?.output ?? "");
    const workspaceId = win?.workspaceId ?? -1;
    if (!out || workspaceId <= 0 || workspaceId === out.activeWorkspaceId)
      root.backend?.activateWindow(id);
    else
      root.goToWorkspace(workspaceId, "go", out.name, id);
  }

  function closeWindow(id) {
    root.backend?.closeWindow(id);
  }

  // Opens, closes or toggles the compositor's own overview (`verb`: open,
  // close, toggle), with `supports.overview`: axiom's workspace overview
  // stands aside for it when WorkspaceOverlay's compositorOverview is on
  function compositorOverview(verb) {
    if (root.supports.overview)
      root.backend.overview(verb);
  }

  // The overview's drag and drop (the backend's placeWindow)
  function placeWindow(id, workspaceId, targetId, side, restore, reinsert, floatAt) {
    root.backend?.placeWindow(id, workspaceId, targetId, side, restore, reinsert, floatAt);
  }

  // The overview's resize (the backend's resizeWindow)
  function resizeWindow(id, dw, dh, dx, dy) {
    root.backend?.resizeWindow(id, dw, dh, dx, dy);
  }

  // The live Wayland toplevel of a window (for previews), or null
  function toplevelFor(id) {
    return root.backend?.toplevelFor(id) ?? null;
  }

  // Whether the named output's active workspace, or the special workspace
  // open on it, shows a fullscreen window (maximized ones don't count:
  // they leave reserved space alone)
  function hasFullscreen(name) {
    return OutputWindows.hasFullscreen(root.output(name), root.windows);
  }

  // Whether a window on the screen's active workspace (or the special
  // workspace open over it) covers `rect` (screen-local), where it is or
  // (supports.windowCover) where it surely is. Never where the compositor
  // doesn't say where windows are: what asks (an intellihide dock, an
  // auto-hiding bar) then stays shown rather than hiding behind nothing
  function windowsCover(screen, rect) {
    if (root.supports.windowGeometry !== true && root.supports.windowCover !== true)
      return false;
    const output = root.outputFor(screen);
    const workspaceId = output?.activeWorkspaceId ?? -1;
    if (workspaceId === -1)
      return false;
    const windows = OutputWindows.shown(output, root.windows).filter(w => !w.hidden);
    return DockLayout.covered({
      "x": rect.x + screen.x,
      "y": rect.y + screen.y,
      "width": rect.width,
      "height": rect.height
    }, windows);
  }

  // Toggles special workspace `id` on `output` (the focused one when ""). The
  // id must be valid (SpecialWorkspaces.validId) or "", the unnamed special
  // workspace (the switcher's cell for it).
  function toggleSpecial(id, output) {
    if (!root.supports.namedSpecial)
      return;
    if (id !== "" && !SpecialWorkspaces.validId(id)) {
      console.warn("[CompositorManager] toggleSpecial: not a special workspace id:", JSON.stringify(id));
      return;
    }
    root.backend.toggleSpecial(id, output || "");
  }

  // Moves window `windowId` (the focused one when "" or left out) to
  // special workspace `id` (a valid one); a special shown or hidden stays so
  function moveToSpecial(id, windowId) {
    if (!root.supports.namedSpecial)
      return;
    if (!SpecialWorkspaces.validId(id)) {
      console.warn("[CompositorManager] moveToSpecial: not a special workspace id:", JSON.stringify(id));
      return;
    }
    root.backend.moveToSpecial(id, windowId || "");
  }

  // A workspace's windows, the biggest (by area) first, ties in the
  // windows' order
  function windowsBySize(workspaceId) {
    return WorkspaceCells.bySize(root.windows.filter(w => w.workspaceId === workspaceId));
  }

  // A workspace's windows in strip order (WorkspaceGeometry.stripOrder)
  function stripWindows(workspaceId, vertical) {
    return WorkspaceGeometry.stripOrder(root.windows.filter(w => w.workspaceId === workspaceId && !w.hidden), vertical);
  }

  // Of `windows`, the one focused last (focused now, if any is), or null
  function lastFocused(windows) {
    return windows.reduce((last, w) => last === null || (w.focusRank ?? Infinity) < (last.focusRank ?? Infinity) ? w : last, null);
  }

  // -- Session, input, cursor --

  // Sets up a compositor running no config of axiom's (the greeter's) from
  // the bundle's monitor profiles and Input values (greeter.compositor):
  // axiom sends Hyprland Lua keeping the monitors in the profile for what's
  // connected and the x-greeter input, then the cursor; sway its input and
  // seat commands (its monitors: applyOutputs); niri takes input from its
  // config file alone. `then` is called on the reply, failed or not
  function setUpGreeter(profiles, input, then) {
    BackendManager.call("greeter.compositor", {
      "profiles": profiles,
      "input": input
    }, error => {
      if (error)
        console.warn("[CompositorManager] setting up the greeter's compositor:", error.message);
      then?.();
    });
  }

  // Calls back with the main keyboard's layouts ({ layouts, index,
  // keymap }), or null. `registry` (the xkb registry, input.layouts) gives
  // the codes of layouts a backend knows only by full name (niri, sway)
  function withKeyboard(callback, registry) {
    if (root.backend)
      root.backend.withKeyboard(callback, registry ?? null);
    else
      callback(null);
  }

  // Switches every keyboard to the layout at `index` (into withKeyboard's
  // layouts), then calls back
  function setKeyboardLayout(index, callback) {
    if (root.backend)
      root.backend.setKeyboardLayout(index, callback);
    else
      callback?.();
  }

  // Calls back with each output's layer surfaces ({ [output]: { w, h,
  // layers: [{ namespace, x, y, w, h }] } }), or null when unknown
  function withLayerRects(callback) {
    if (root.backend?.withLayerRects)
      root.backend.withLayerRects(callback);
    else
      callback(null);
  }

  // Calls back with the cursor's global position ({ x, y }), or null when
  // the compositor can't say
  function withCursorPos(callback) {
    if (root.supports.cursorPos)
      root.backend.withCursorPos(callback);
    else
      callback(null);
  }

  // Calls back with the name of the screen under the cursor (the focused
  // one if the compositor can't say)
  function withHoveredScreen(callback) {
    root.withCursorPos(pos => callback((pos ? root._screenAt(pos.x, pos.y) : "") || root.focusedOrPrimary));
  }

  function _screenAt(x, y) {
    for (const screen of General.outputs) {
      if (x >= screen.x && x < screen.x + screen.width && y >= screen.y && y < screen.y + screen.height)
        return screen.name;
    }
    return "";
  }

  // Moves the cursor to (x, y) inside one of axiom's layer surfaces (the
  // one in `namespace` on `output`, `width` × `height`), where the
  // compositor can
  function warpCursorToLayer(namespace, output, width, height, x, y) {
    if (root.supports.cursorWarp)
      root.backend.warpCursorToLayer(namespace, output, width, height, x, y);
  }

  // Ends the session (the power menu's log out)
  function exitSession() {
    root.backend?.exitSession();
  }

  // -- Outputs (the Monitors page) --

  // Calls back with every output in detail, disabled ones too ({ name,
  // description, width, height, refreshRate, x, y, scale, transform,
  // disabled, mirrorOf, vrr, availableModes, … }), or null.
  // Needs monitors
  function withOutputDetails(callback) {
    if (root.supports.monitors)
      root.backend.withOutputDetails(callback);
    else
      callback(null);
  }

  // Sets the outputs as `rules` (MonitorRule) say, now; `details` are the
  // outputs as withOutputDetails gave them. axiom sends them to the
  // compositor (outputs.apply); the backend reads its state again after
  // (outputsApplied). `revert`: the rules picture the outputs before an
  // Apply, every part said (Hyprland's vrr 0 too). Needs monitors
  function applyOutputs(rules, details, revert) {
    if (!root.supports.monitors)
      return;
    BackendManager.call("outputs.apply", {
      "rules": rules,
      "details": details,
      "revert": revert === true
    }, error => {
      if (error)
        console.warn("[CompositorManager] setting the outputs:", error.message);
      root.backend.outputsApplied();
    });
  }

  // -- Binds (the Keybinds page) --

  // Calls back with the compositor's binds in effect ({ modmask, key,
  // keycode, description, submap }, BindKeys), or null: the backend's own
  // where it reads them (Hyprland), else those the daemon reads from the
  // config (the user's and axiom's). Needs bindMerge
  function withBinds(callback) {
    if (!root.supports.bindMerge)
      callback(null);
    else if (root.backend.withMainBinds)
      root.backend.withMainBinds(callback);
    else
      CompositorConfigManager.withEntries(callback);
  }

  // While on, every key reaches axiom instead of the compositor's binds
  // (the key recorder). Needs keyCapture
  function captureKeys(on) {
    if (root.supports.keyCapture)
      root.backend.captureKeys(on);
  }

  // -- Workspaces (laid out by WorkspacesConfig) --

  // Goes to workspace `id`. mode: "go" (default), "move" (taking the
  // focused window along) or "moveSilent" (sending it there, staying put).
  // In a grid or perMonitor layout only the output's own workspaces (and
  // with dynamic workspaces, those it borrows) are reachable (`output`, a
  // name, the focused one by default), and it goes
  // by column, then row, sliding along each in turn (WorkspacesConfig.
  // animate). The standard and perMonitor layouts are one row (columns =
  // count), so they only ever slide sideways. Callers on an output's
  // surface pass its name, and it's focused first. `focusId` (focusWindow)
  // arrives by focusing that window instead of the bare workspace.
  function goToWorkspace(id, mode, output, focusId) {
    if (!Number.isInteger(id) || id < 1) {
      console.warn(`[CompositorManager] Not a workspace id: ${id}`);
      return;
    }
    if (!root.backend)
      return;
    mode = mode || "go";
    output = output || root.focusedOutput;
    const base = workspaceBase(output);
    const size = root.blockSize;
    if (root.perMonitorBlocks && (id < base || id >= base + size) && workspaceIds(output).indexOf(id) < 0) {
      if (focusId)
        root.backend.activateWindow(focusId);
      else
        console.warn(`[CompositorManager] workspace ${id} is outside ${output || "the focused output"}'s workspaces (${base}-${base + size - 1})`);
      return;
    }
    const focused = output === root.focusedOutput;
    const current = focused ? _currentWorkspaceId() : (root.output(output)?.activeWorkspaceId ?? -1);
    if (id === current) {
      if (focusId)
        root.backend.activateWindow(focusId);
      return;
    }
    if (mode === "moveSilent") {
      root.backend.sendWindowToWorkspace(id);
      return;
    }
    // A new switch replaces the rest of one still sliding, and slides on
    // from wherever that one has got to
    const midway = root.backend.travelingTo ?? -1;
    const at = midway > 0 ? midway : current;
    root._lastGo = {
      "id": id,
      "time": Date.now()
    };
    // Dynamic workspaces are one column: every switch slides vertically
    const cols = root.dynamicWorkspaces ? 1 : WorkspacesConfig.columns;
    const from = at - base;
    const to = id - base;
    const legs = [];
    // Legs only within the block: an id past it (the standard layout's
    // past `count`) is a plain switch
    if (WorkspacesConfig.animate && root.supports.workspaceSlide && from >= 0 && from < size && to >= 0 && to < size) {
      if (from % cols !== to % cols)
        legs.push({
          "id": base + Math.floor(from / cols) * cols + to % cols,
          "axis": "x"
        });
      if (Math.floor(from / cols) !== Math.floor(to / cols))
        legs.push({
          "id": id,
          "axis": "y"
        });
    }
    if (legs.length === 0)
      legs.push({
        "id": id,
        "axis": ""
      });
    // Without the output focused, a new workspace would open on the
    // focused one
    root.backend.travel(focused || !output ? "" : output, legs, mode, focusId ?? "");
  }

  // A step about to wrap round the grid's ends on `output` (its name):
  // along a row (`alongRow`, the standard layout's only kind) or a column,
  // `forward` past the last. The bar switchers' active box leaves one end
  // and comes in at the other instead of sliding back across.
  signal workspaceWrapped(string output, bool alongRow, bool forward)

  // One step left/right/up/down from the current workspace: within the
  // output's grid, or through 1..count in the standard layout (where up is
  // previous and down next). Stops at the edges unless WorkspacesConfig.wrap.
  function stepWorkspace(direction, mode) {
    if (root.dynamicWorkspaces) {
      root._stepDynamic(direction, mode);
      return;
    }
    const base = workspaceBase(root.focusedOutput);
    const size = WorkspacesConfig.size;
    const index = _currentWorkspaceId() - base;
    if (index < 0 || index >= size) {
      goToWorkspace(base, mode);
      return;
    }
    const cols = WorkspacesConfig.columns;
    const rows = WorkspacesConfig.rows;
    if (!WorkspacesConfig.grid && (direction === "up" || direction === "down"))
      direction = direction === "up" ? "left" : "right";
    let col = index % cols + (direction === "left" ? -1 : direction === "right" ? 1 : 0);
    let row = Math.floor(index / cols) + (direction === "up" ? -1 : direction === "down" ? 1 : 0);
    if (col < 0 || col >= cols || row < 0 || row >= rows) {
      if (!WorkspacesConfig.wrap)
        return;
      root.workspaceWrapped(root.focusedOutput, col < 0 || col >= cols, direction === "right" || direction === "down");
      col = (col + cols) % cols;
      row = (row + rows) % rows;
    }
    goToWorkspace(base + row * cols + col, mode);
  }

  // A step where the compositor keeps one list of workspaces per output
  // (dynamicWorkspaces): up and down through the focused output's list
  // (wrapping round with WorkspacesConfig.wrap), left and right to the
  // output that way, taking the focused window along unless `mode` is "go"
  function _stepDynamic(direction, mode) {
    if (direction === "left" || direction === "right") {
      const to = WorkspaceGeometry.outputToward(root.outputs, root.focusedOutput, direction);
      if (to === "")
        return;
      if (mode === "move" || mode === "moveSilent")
        root.backend.moveWindowToOutput(to, mode === "move");
      else
        root.backend.focusOutput(to);
      return;
    }
    const ids = workspaceIds(root.focusedOutput);
    if (ids.length === 0)
      return;
    const at = ids.indexOf(_currentWorkspaceId());
    let next = at < 0 ? 0 : at + (direction === "up" ? -1 : 1);
    if (next < 0 || next >= ids.length) {
      if (!WorkspacesConfig.wrap)
        return;
      root.workspaceWrapped(root.focusedOutput, true, direction === "down");
      next = (next + ids.length) % ids.length;
    }
    goToWorkspace(ids[next], mode);
  }

  // The n-th workspace (1-based) of the current row in a grid or perMonitor
  // layout, or workspace n in the standard layout (number keybinds)
  function nthWorkspace(n, mode) {
    // The n-th of the output's list, its last (the empty one) past its end
    if (root.dynamicWorkspaces) {
      const ids = workspaceIds(root.focusedOutput);
      if (n >= 1 && ids.length > 0)
        goToWorkspace(ids[Math.min(n, ids.length) - 1], mode);
      return;
    }
    if (!root.perMonitorBlocks) {
      goToWorkspace(n, mode);
      return;
    }
    const cols = WorkspacesConfig.columns;
    if (n < 1 || n > cols)
      return;
    const base = workspaceBase(root.focusedOutput);
    const index = Math.min(Math.max(_currentWorkspaceId() - base, 0), WorkspacesConfig.size - 1);
    goToWorkspace(base + Math.floor(index / cols) * cols + n - 1, mode);
  }

  // "horizontal" | "vertical" on a strip monitor (its name), else "",
  // always "" where the compositor has no strips (a config from Hyprland
  // may still list them), always "horizontal" where it has nothing else
  function stripDirection(screenName) {
    // Every output is a strip where the compositor only scrolls (niri)
    if (root.supports.stripsAlways === true)
      return "horizontal";
    return root.supports.strips ? WorkspacesConfig.stripDirection(screenName) : "";
  }

  // Scrolls the strip of an output's active workspace a column on (1) or
  // back (-1). Layout messages act on the focused workspace, so only on the
  // focused output, and only with windows to scroll.
  function stepStrip(direction, output) {
    if (!root.supports.strips || !output || output !== root.focusedOutput)
      return;
    const active = root.output(output)?.activeWorkspaceId ?? -1;
    if (root.windows.some(w => w.workspaceId === active))
      root.backend.scrollStrip(direction);
  }

  // A scroll bind's step (the scrollStep action): along the focused
  // output's strip where it has one (focus follows), else to the workspace
  // that way. Right and down go forward.
  function scrollStep(direction) {
    if (root.stripDirection(root.focusedOutput) !== "")
      root.stepStrip(direction === "right" || direction === "down" ? 1 : -1, root.focusedOutput);
    else
      root.stepWorkspace(direction, "go");
  }

  // The last workspace gone to, for a moment: key presses can come faster
  // than the compositor reports the switch
  property var _lastGo: ({
      "id": -1,
      "time": 0
    })

  function _currentWorkspaceId() {
    if ((root.backend?.travelingTo ?? -1) > 0 || Date.now() - root._lastGo.time < 300)
      return root._lastGo.id;
    return activeWorkspaceId();
  }

  // First workspace id an output (its name) shows: 1 in the standard
  // layout, else its block's (grid/perMonitor: one block per monitor the
  // saved profiles name, connected or not, then per connected one they
  // don't, so a hotplug never moves a named one's block (an unnamed one's
  // can shift, its windows re-homed after it: WorkspaceRemap._rehome);
  // WorkspaceGeometry.blockBases)
  function workspaceBase(output) {
    return root.perMonitorBlocks ? (root._bases[output] ?? 1) : 1;
  }

  // Whether each output has a block of ids of its own: the grid and
  // perMonitor layouts, and every layout where the compositor's workspaces
  // belong to an output (supports.outputWorkspaces: niri's), as the
  // standard layout's shared ids can't
  readonly property bool perMonitorBlocks: WorkspacesConfig.perMonitorBlocks || root.supports.outputWorkspaces === true
  // reads: Monitors.items.*.outputs.*.output, Monitors.items.*.outputs.*.label
  readonly property var _bases: WorkspaceGeometry.blockBases(root.outputs, General.configuredPrimary, root.blockSize, MonitorsConfig.profiles)

  // Whether the compositor makes and removes workspaces itself, one list
  // per output (supports.dynamicWorkspaces: niri's). The Workspaces
  // section's layout doesn't apply: its workspaces are the ones it has
  readonly property bool dynamicWorkspaces: root.supports.dynamicWorkspaces === true
  // Whether they're axiom's, kept so by the backend for the scrolling
  // layout (Hyprland: WorkspacesConfig.scrolling), rather than the
  // compositor's own (niri), where the layout doesn't apply at all
  readonly property bool dynamicByLayout: root.dynamicWorkspaces && root.backend?.dynamicByLayout === true
  // Whether the workspaces are laid out in a grid: the grid layout, where
  // the compositor leaves the workspaces to axiom
  readonly property bool workspaceGrid: WorkspacesConfig.grid && !root.dynamicWorkspaces
  // How many ids each output's block holds: the layout's size, or the
  // backend's own where its workspaces are dynamic
  readonly property int blockSize: root.dynamicWorkspaces ? root.backend.blockSize : WorkspacesConfig.size

  // The workspace ids an output (its name) shows, in order: the layout's,
  // or the ones the compositor has where they're dynamic
  function workspaceIds(output) {
    if (root.dynamicWorkspaces)
      return root.workspaces.filter(ws => ws.output === output).map(ws => ws.id);
    const base = workspaceBase(output);
    const ids = [];
    for (let i = 0; i < WorkspacesConfig.size; i++)
      ids.push(base + i);
    return ids;
  }

  // The outputs in block order, each with its block (its index, from
  // _bases)
  function orderedOutputs() {
    return root.outputs.map(o => ({
          "name": o.name,
          "block": Math.round((root._bases[o.name] - 1) / root.blockSize),
          "active": o.activeWorkspaceId,
          "focused": o.focused
        })).sort((a, b) => a.block - b.block);
  }

  // A switch made outside goToWorkspace (a remap), as the last one gone to
  function noteSwitch(id) {
    root._lastGo = {
      "id": id,
      "time": Date.now()
    };
  }

  // Remaps the workspaces on a layout change, starts them on their start workspace
  property WorkspaceRemap _remap: WorkspaceRemap {
    manager: root
  }

  Component.onCompleted: _remap.begin()

  // `axiom ipc workspaces …`, for workspace keybinds. mode:
  // "go", "move" (take the focused window along) or "moveSilent"
  property IpcTarget _ipc: IpcTarget {
    target: "workspaces"

    function go(id: string): void {
      root.goToWorkspace(_int(id), "go");
    }

    function move(id: string): void {
      root.goToWorkspace(_int(id), "move");
    }

    function moveSilent(id: string): void {
      root.goToWorkspace(_int(id), "moveSilent");
    }

    // The n-th of the current row (grid), or workspace n (standard)
    function nth(n: string, mode: string): void {
      root.nthWorkspace(_int(n), mode);
    }

    // Moves workspaces left outside their output's ids (by a change made
    // while axiom wasn't running) back into them
    function reconcile(): void {
      root._remap.reconcile();
    }

    // direction: left, right, up or down
    function step(direction: string, mode: string): void {
      root.stepWorkspace(direction, mode);
    }

    // A column along the focused output's strip, else a workspace step
    // (scrollStep); direction: left, right, up or down
    function scroll(direction: string): void {
      root.scrollStep(direction);
    }

    // verb: toggle (show or hide special workspace `name`) or move (the
    // focused window into it)
    function special(verb: string, name: string): void {
      if (verb === "toggle")
        root.toggleSpecial(name, "");
      else if (verb === "move")
        root.moveToSpecial(name);
      else
        console.warn("[CompositorManager] special: not a verb:", verb);
    }

    function left(): void {
      root.stepWorkspace("left", "go");
    }

    function right(): void {
      root.stepWorkspace("right", "go");
    }

    function up(): void {
      root.stepWorkspace("up", "go");
    }

    function down(): void {
      root.stepWorkspace("down", "go");
    }
  }
}
