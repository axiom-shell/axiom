// Adapted from end-4's dots-hyprland
pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland

import qs.config
import qs.components.methods
import qs.services.core

// CompositorManager's backend on Hyprland (CompositorManager.qml):
// Hyprland's state as the compositor-neutral shapes (HyprState), and the
// primitives CompositorManager builds on. Also what only the Hyprland
// features use (options, binds, outputs as Hyprland has them). The
// only reader of Quickshell.Hyprland's state (HyprlandGrab only builds
// its focus grab; docs/dev/compositor.md).
Singleton {
  id: root

  // -- Backend state (CompositorManager.qml) --

  // The windows (HyprState.window), from j/clients
  property var windows: []
  // The monitors (HyprState.output)
  readonly property var outputs: Hyprland.monitors.values.map(m => HyprState.output(m, m === Hyprland.focusedMonitor))
  // The workspaces (HyprState.workspace). Under the scrolling layout,
  // niri's: each output's from its first id, with an empty one after the
  // last (DynamicWorkspaces.workspaces), kept so by _compaction
  readonly property var workspaces: root.dynamicByLayout ? DynamicWorkspaces.workspaces(root._realWorkspaces, root._bases, root.blockSize) : root._realWorkspaces
  // Every workspace Hyprland lists, specials too (the scrolling layout's
  // list above drops them)
  readonly property var _realWorkspaces: Hyprland.workspaces.values.map(ws => HyprState.workspace(ws))
  // The special workspaces (HyprState.specials)
  readonly property var specials: HyprState.specials(root._realWorkspaces, root.outputs, root.windows)
  // The focused monitor's name, or "" while Hyprland has none
  readonly property string focusedOutput: Hyprland.focusedMonitor?.name ?? ""
  // The focused window's id (its "0x…" address), or ""
  readonly property string activeWindowId: Hyprland.activeToplevel ? "0x" + Hyprland.activeToplevel.address : ""
  // The wallpapers Hyprland's package leaves in a data dir
  // (CompositorManager.stockWallpapers)
  readonly property string stockWallpapers: "hypr/wall*.png"
  // What Hyprland does (CompositorManager.supports)
  readonly property var supports: ({
      "configModes": true,
      "keybinds": true,
      "monitors": true,
      "switcher": true,
      "switcherRelease": true,
      "strips": true,
      "dynamicWorkspaces": root.dynamicByLayout,
      "focusGrab": true,
      "blurThreshold": true,
      "layerRestack": true,
      // Its outputs' `reserved` counts every program's layers
      "reservedReport": true,
      // Hyprland keeps axiom's order itself: true only while axiom's order
      // rules are in
      "layerOrder": _layerRules.ordered,
      "blur": true,
      "cursorPos": true,
      "cursorWarp": true,
      "windowGeometry": true,
      "outputCapture": true,
      "workspaceSlide": true,
      "windowBorders": true,
      "windowShape": true,
      "windowRounding": true,
      "windowGaps": true,
      "windowBlur": true,
      "windowShadow": true,
      "windowDim": true,
      "windowOpacity": true,
      "fullscreenOpacity": true,
      "blurContrast": true,
      "focusOnActivate": true,
      "inputConfig": true,
      "keyCapture": true,
      "modifierTap": true,
      "releaseBinds": true,
      "bindMerge": true,
      "monitorColor": true,
      "monitorMirror": true,
      "namedSpecial": true,
      "mouseBinds": true,
      "pseudoTile": true,
      "splitToggle": true,
      "pin": true,
      "ruleMaximize": true,
      "ruleTearing": true,
      "ruleLiveLook": true,
      "ruleNoScreenShare": true,
      "ruleXwayland": true,
      "windowGroups": true,
      "shareRestore": true
    })

  // Whether the workspaces are niri's, kept by axiom (the scrolling layout,
  // WorkspacesConfig.scrolling) rather than the layout's fixed ids. Never
  // in the greeter, which has no windows to keep
  readonly property bool dynamicByLayout: WorkspacesConfig.scrolling && !Paths.greeter
  // Ids in each output's block while the workspaces are dynamic
  // (CompositorManager.blockSize): more than anyone opens
  readonly property int blockSize: 100
  // Each output's first id while they're dynamic, as CompositorManager
  // numbers them (WorkspaceGeometry.blockBases)
  // reads: Monitors.items.*.outputs.*.output, Monitors.items.*.outputs.*.label
  readonly property var _bases: root.dynamicByLayout ? WorkspaceGeometry.blockBases(root.outputs, General.configuredPrimary, root.blockSize, MonitorsConfig.profiles) : ({})

  // Re-reads the monitors and the windows soon (Quickshell re-reads the
  // monitors' lastIpcObject only on monitor events)
  function refresh() {
    Hyprland.refreshMonitors();
    root._debounce.restart();
  }

  // -- Events, from Hyprland's event socket --

  // A layer surface opened or closed (openlayer / closelayer)
  signal layersChanged
  // A monitor was added or removed
  signal outputsHotplugged
  // Hyprland reloaded its config (binds, options and runtime state reset)
  signal configReloaded
  // The keyboard layout switched (activelayout)
  signal keyboardLayoutChanged
  // A window was focused; appId is its class
  signal windowFocused(string appId)
  // A window switcher key (a `custom>>axiom-switcher:<verb>` event the
  // switcher's submap sends: axiom's layer, internal/compositor/render's
  // SwitcherLua): verb `step` (argument the step), `commit` or `cancel`
  signal switcherKey(string verb, string argument)

  // Leaves the window switcher's submap and its release listener (a tile
  // was clicked while its keys were held)
  function leaveSwitcher() {
    root._eval("if axiom_switcher_leave then axiom_switcher_leave() end");
  }

  // The daemon's render.SwitcherSubmap and SwitcherEvent
  readonly property string _switcherSubmap: "axiom_switcher"
  readonly property string _switcherEvent: "axiom-switcher:"

  // -- Actions --

  // The Lua window selector for a window id (its "0x…" address).
  // Dispatchers take it as `window`; without one they act on the focused
  // window.
  function _window(id) {
    return `"address:${id}"`;
  }

  // Dispatches at once (Quickshell's socket), or behind the queued Lua
  // while some waits, so a quick action can't overtake a chunk acting on
  // the focused window
  function _dispatch(dispatcher) {
    if (_evaluating || _evalQueue.length > 0)
      _eval(`hl.dispatch(${dispatcher})`);
    else
      Hyprland.dispatch(dispatcher);
  }

  function closeWindow(id) {
    root._dispatch(`hl.dsp.window.close({ window = ${_window(id)} })`);
  }

  // Focuses a window where it is (CompositorManager.focusWindow switches
  // workspace first, sliding)
  function activateWindow(id) {
    root._dispatch(_focusWindowDispatcher(id));
  }

  function _focusWindowDispatcher(id) {
    return `hl.dsp.focus({ window = ${_window(id)} })`;
  }

  // Moves a window onto a workspace, tiling it on `side` ("left" | "right" |
  // "top" | "bottom") of `targetId`, or wherever when there's none.
  // Dwindle opens a moved window on the node nearest the cursor, and on the
  // focused window's when that's on the (active) workspace, then picks the
  // half by the cursor. So the chunk focuses the target if needed, warps the
  // cursor into the target's half and moves the window, then puts the cursor
  // back at `restore` (global). The target's box is read after the window has
  // left its workspace (`reinsert`: same workspace, moved out first), since
  // that reflows the layout. A floating window goes to `floatAt` instead.
  // On a strip the window opens as a new column after the focused target,
  // whatever the side.
  function placeWindow(id, workspaceId, targetId, side, restore, reinsert, floatAt) {
    const win = _window(id);
    const lines = [];
    if (floatAt) {
      if (!reinsert)
        lines.push(`run(function() return hl.dsp.window.move({ workspace = ${workspaceId}, follow = false, window = ${win} }) end)`);
      lines.push(`run(function() return hl.dsp.window.move({ x = ${Math.round(floatAt.x)}, y = ${Math.round(floatAt.y)}, window = ${win} }) end)`);
    } else {
      if (reinsert)
        lines.push(`run(function() return hl.dsp.window.move({ workspace = "name:axiom-drop", follow = false, window = ${win} }) end)`);
      if (targetId)
        lines.push(`aim(${_window(targetId)}, "${side}")`);
      lines.push(`run(function() return hl.dsp.window.move({ workspace = ${workspaceId}, follow = false, window = ${win} }) end)`);
      lines.push(`run(function() return hl.dsp.cursor.move({ x = ${Math.round(restore.x)}, y = ${Math.round(restore.y)} }) end)`);
    }
    _eval(_luaPrelude + lines.join("\n") + _luaEpilogue);
  }

  // Grows a window by (dw, dh) and moves it by (dx, dy). On a tiled window a
  // delta moves its nearest split by that much (dwindle smart resizing), so
  // the split follows the mouse; dx/dy only apply to floating windows.
  function resizeWindow(id, dw, dh, dx, dy) {
    const win = _window(id);
    const lines = [];
    if (dw !== 0 || dh !== 0)
      lines.push(`run(function() return hl.dsp.window.resize({ x = ${Math.round(dw)}, y = ${Math.round(dh)}, relative = true, window = ${win} }) end)`);
    if (dx !== 0 || dy !== 0)
      lines.push(`run(function() return hl.dsp.window.move({ x = ${Math.round(dx)}, y = ${Math.round(dy)}, relative = true, window = ${win} }) end)`);
    if (lines.length > 0)
      _eval(_luaPrelude + lines.join("\n") + _luaEpilogue);
  }

  // Moves the cursor to (x, y) inside one of axiom's layer surfaces: the
  // mapped one in `namespace` on `monitor` that is `width` × `height`
  // (layer-shell windows don't know where they are on screen, Hyprland
  // does). Nothing happens if none matches.
  function warpCursorToLayer(namespace, monitor, width, height, x, y) {
    _eval(`for _, l in ipairs(hl.get_layers({ namespace = ${JSON.stringify(namespace)} })) do
  if l.mapped and l.monitor and l.monitor.name == ${JSON.stringify(monitor)} and math.abs(l.w - ${Math.round(width)}) <= 1 and math.abs(l.h - ${Math.round(height)}) <= 1 then
    hl.dispatch(hl.dsp.cursor.move({ x = l.x + ${Math.round(x)}, y = l.y + ${Math.round(y)} }))
    return
  end
end`);
  }

  // Every step runs even if an earlier one fails (so the cursor always goes
  // back); the failures are raised together at the end, and logged.
  // aim(): focus the target if it's on its monitor's active workspace, then
  // warp into the middle of its `side` half. Dwindle splits side by side when
  // the box is wider than tall (split_width_multiplier), so a side along the
  // other axis falls back to first/second half on the axis dwindle will use.
  // mirrored in backend/internal/compositor/place/hypr.go
  readonly property string _luaPrelude: `local errs = {}
local function run(f)
  local ok, e = pcall(function() hl.dispatch(f()) end)
  if not ok then errs[#errs + 1] = tostring(e) end
end
local function aim(sel, side)
  local t = hl.get_window(sel)
  if not t then errs[#errs + 1] = "target not found"; return end
  local x, y = t.at.x or t.at[1], t.at.y or t.at[2]
  local w, h = t.size.x or t.size[1], t.size.y or t.size[2]
  local first = side == "left" or side == "top"
  local px, py = x + w / 2, y + h / 2
  if w > h * ${splitWidthMultiplier} then
    px = first and x + w / 4 or x + w * 3 / 4
  else
    py = first and y + h / 4 or y + h * 3 / 4
  end
  if t.workspace and t.workspace.active then
    run(function() return hl.dsp.focus({ window = sel }) end)
  end
  run(function() return hl.dsp.cursor.move({ x = px, y = py }) end)
end
`
  readonly property string _luaEpilogue: `
if #errs > 0 then error(table.concat(errs, "; ")) end`

  // Lua chunks run one at a time, in order (_evalLua):
  // [{ lua, callback }]
  property var _evalQueue: []
  property bool _evaluating: false

  // Re-reads the options axiom follows (gaps, split ratio, blur, the
  // workspaces animation), after something changed them at runtime (axiom's
  // config layer, the daemon's compositor.applied; a config reload): once
  // the queued Lua has run, which may be what changes them
  function layerApplied() {
    if (_evaluating || _evalQueue.length > 0) {
      _refreshAfterEval = true;
      return;
    }
    if (_readingOptions) {
      _optionsAgain = true;
      return;
    }
    _readingOptions = true;
    root._jsonBatch(["getoption general:gaps_out", "getoption dwindle:split_width_multiplier", "getoption decoration:blur:enabled", "getoption decoration:blur:size", "getoption decoration:blur:passes", "getoption animations:enabled", "animations"], replies => {
      root._readingOptions = false;
      root._readOptions(replies);
      if (root._optionsAgain) {
        root._optionsAgain = false;
        root.layerApplied();
      }
    });
  }

  property bool _readingOptions: false
  property bool _optionsAgain: false

  function _readOptions([gaps, split, blurEnabled, blurSize, blurPasses, animationsEnabled, animations]) {
    const nextGaps = HyprState.gapSides(gaps);
    if (nextGaps && !Utils.deepEqual(nextGaps, root.gapsOut))
      root.gapsOut = nextGaps;
    const multiplier = Number(split?.float);
    if (multiplier > 0)
      root.splitWidthMultiplier = multiplier;
    const blur = {
      "enabled": blurEnabled?.int === 1 || blurEnabled?.bool === true,
      "size": Number(blurSize?.int),
      "passes": Number(blurPasses?.int)
    };
    if (blur.size > 0 && blur.passes > 0 && JSON.stringify(blur) !== JSON.stringify(root.blur))
      root.blur = blur;
    // Hyprland's animations (j/animations: [leaves, curves]) under its
    // animations:enabled switch
    if (!animationsEnabled || !Array.isArray(animations))
      return;
    const leaves = Array.isArray(animations[0]) ? animations[0] : [];
    const leaf = name => leaves.find(a => a.name === name);
    const own = leaf("workspaces");
    const anim = own?.overridden ? own : leaf("global");
    const on = animationsEnabled.int !== 0 && animationsEnabled.bool !== false;
    root._workspaceAnim = on && own?.enabled !== false && anim?.enabled && anim.bezier && anim.speed > 0 ? {
      "speed": anim.speed,
      "bezier": anim.bezier,
      "style": (own?.overridden && own.style) || "slide"
    } : null;
  }

  function _eval(lua, callback) {
    _evalQueue.push({
      "lua": lua,
      "callback": callback
    });
    if (!_evaluating)
      _nextEval();
  }

  property bool _refreshAfterEval: false

  function _nextEval() {
    if (_evalQueue.length === 0) {
      if (_refreshAfterEval) {
        _refreshAfterEval = false;
        layerApplied();
      }
      root._debounce.restart();
      return;
    }
    _evaluating = true;
    const chunk = _evalQueue.shift();
    root._evalLua(chunk.lua, reply => {
      if (reply !== "ok")
        console.warn("[HyprlandManager] Lua eval:", reply || "no reply from Hyprland");
      root._evaluating = false;
      chunk.callback?.(reply);
      root._nextEval();
    });
  }

  // -- For the other services: what they need from the compositor, in
  // shapes that don't depend on it (HyprState) --

  // Calls back with the main keyboard's layouts ({ layouts, index, keymap },
  // HyprState.keyboard), or null. Hyprland reports the codes itself, so
  // `registry` goes unused
  function withKeyboard(callback, registry) {
    root._json("devices", devices => callback(HyprState.keyboard(devices)));
  }

  // Switches every keyboard to the layout at `index`, then calls back
  function setKeyboardLayout(index, callback) {
    root._request("switchxkblayout all " + Math.max(0, Math.floor(Number(index) || 0)), () => callback?.());
  }

  // Calls back with each monitor's layer surfaces (HyprState.layerRects),
  // or null when Hyprland didn't answer
  function withLayerRects(callback) {
    root._jsonBatch(["monitors", "layers"], ([monitors, layers]) => callback(Array.isArray(monitors) && layers ? HyprState.layerRects(monitors, layers) : null));
  }

  // Calls back with every output, disabled ones too, or null (the output
  // details of CompositorManager.qml, which are Hyprland's
  // monitors as JSON)
  function withOutputDetails(callback) {
    root._json("monitors all", outputs => callback(Array.isArray(outputs) ? outputs : null));
  }

  // axiom set the outputs (CompositorManager.applyOutputs): the windows,
  // which moving a monitor moves, are read again
  function outputsApplied() {
    root._debounce.restart();
  }

  // Whether axiom can set Hyprland up (CompositorManager.withSetupCheck):
  // only 0.55 and newer has the Lua config (not supported while the version
  // is unknown; `problem` says why once it's known to be older), and a
  // hyprland.conf is the older format axiom doesn't read (`legacyNote`)
  function withSetupCheck(callback) {
    const legacyNote = FileManager.read(Paths.hyprlandPath + "hyprland.conf") !== null ? I18n.tr("You have a hyprland.conf in the older format. axiom works with Hyprland's Lua config: letting it manage Hyprland writes a hyprland.lua, and your hyprland.conf is left as it is.") : "";
    root._json("version", reply => {
      // "0.56.2", or "" when Hyprland didn't answer
      const version = String(reply?.version ?? reply?.tag ?? "").replace(/^v/, "");
      const known = /^\d+\.\d+/.test(version);
      const [major, minor] = version.split(".").map(Number);
      const supported = known && (major > 0 || minor >= 55);
      callback({
        "supported": supported,
        "problem": known && !supported ? I18n.tr("Hyprland {0} is too old: axiom needs 0.55 or newer, with the Lua config. Update Hyprland, then run this again with /welcome.", version) : "",
        "legacyNote": legacyNote
      });
    });
  }

  // Calls back with the binds in effect outside axiom's own submaps (the
  // key recorder's, the window switcher's), or null (CompositorManager):
  // Hyprland's binds as JSON (modmask, key, keycode, submap, description,
  // dispatcher, arg, …)
  function withMainBinds(callback) {
    root._json("binds", binds => callback(Array.isArray(binds) ? binds.filter(entry => entry.submap !== root._captureSubmap && entry.submap !== root._switcherSubmap && entry.submap !== root._pauseSubmap) : null));
  }

  // While on, every key reaches axiom instead of a bind (the Keybinds
  // page's recorder): an empty submap (Hyprland only registers one with a
  // bind, hence the unreachable one; defined once, as redefining one adds
  // to it). A Hyprland timer leaves it even if the shell dies meanwhile,
  // unless a later recording started or this one ended (the generation).
  function captureKeys(on) {
    root._eval(on ? root._enterCaptureLua : root._leaveCaptureLua);
  }

  // The daemon's render.PauseSubmap
  readonly property string _pauseSubmap: "axiom_paused"
  readonly property string _captureSubmap: "axiom_record"
  readonly property string _leaveCaptureLua: `AXIOM_CAPTURE_GEN = (AXIOM_CAPTURE_GEN or 0) + 1
if hl.get_current_submap() == "${_captureSubmap}" then hl.dispatch(hl.dsp.submap("reset")) end`
  readonly property string _enterCaptureLua: `if not AXIOM_CAPTURE_DEFINED then
  hl.define_submap("${_captureSubmap}", function() hl.bind("SUPER + CTRL + ALT + SHIFT + F24", hl.dsp.submap("reset")) end)
  AXIOM_CAPTURE_DEFINED = true
end
AXIOM_CAPTURE_GEN = (AXIOM_CAPTURE_GEN or 0) + 1
local gen = AXIOM_CAPTURE_GEN
hl.timer(function() if AXIOM_CAPTURE_GEN == gen then ${_leaveCaptureLua} end end, { timeout = 30000, type = "oneshot" })
hl.dispatch(hl.dsp.submap("${_captureSubmap}"))`

  // Ends the Hyprland session (the power menu's log out)
  function exitSession() {
    root._dispatch("hl.dsp.exit()");
  }

  // Calls back with the cursor's global position ({ x, y }), or null if
  // Hyprland can't say. Calls made while one is running share its answer.
  function withCursorPos(callback) {
    _cursorCallbacks.push(callback);
    if (_cursorCallbacks.length > 1)
      return;
    root._json("cursorpos", pos => {
      const callbacks = root._cursorCallbacks;
      root._cursorCallbacks = [];
      callbacks.forEach(callback => callback(pos ?? null));
    });
  }

  property var _cursorCallbacks: []

  // The Wayland toplevel for a window id (its "0x…" address), for live
  // previews
  function toplevelFor(id) {
    for (const toplevel of Hyprland.toplevels.values) {
      if ("0x" + toplevel.address === id)
        return toplevel.wayland;
    }
    return null;
  }

  // -- Workspaces (the layout is CompositorManager's) --

  // Sends the focused window to workspace `id`, staying put
  function sendWindowToWorkspace(id) {
    root._dispatch(`hl.dsp.window.move({ workspace = ${id}, follow = false })`);
  }

  // Focuses output `name` (a dynamic workspaces' left or right step)
  function focusOutput(name) {
    root._dispatch(`hl.dsp.focus({ monitor = ${JSON.stringify(name)} })`);
  }

  // Toggles special workspace `name` on `output` (the focused one when ""
  // or already focused). On another output one chunk focuses it first: two
  // dispatches aren't ordered. "" is the bare special workspace
  // (`special:special`), toggled with no argument.
  function toggleSpecial(name, output) {
    const toggle = name === "" ? "hl.dsp.workspace.toggle_special()" : `hl.dsp.workspace.toggle_special(${JSON.stringify(name)})`;
    if (!output || output === root.focusedOutput)
      root._dispatch(toggle);
    else
      root._eval(`hl.dispatch(hl.dsp.focus({ monitor = ${JSON.stringify(output)} }))\nhl.dispatch(${toggle})`);
  }

  // Moves window `id` to special workspace `name`, leaving it as it was
  // (shown or not), or the focused window (what the generated binds send,
  // render/hyprconfig.go) when `id` is "" or left out
  function moveToSpecial(name, id) {
    const target = JSON.stringify("special:" + name);
    if (id)
      root._dispatch(`hl.dsp.window.move({ workspace = ${target}, follow = false, window = ${_window(id)} })`);
    else
      root._dispatch(`hl.dsp.window.move({ workspace = ${target} })`);
  }

  // Moves the focused window to the workspace output `name` shows, going
  // along with `follow` (a dynamic workspaces' left or right step)
  function moveWindowToOutput(name, follow) {
    const id = root.outputs.find(o => o.name === name)?.activeWorkspaceId ?? -1;
    if (id >= 1)
      root._dispatch(`hl.dsp.window.move({ workspace = ${id}, follow = ${follow === true} })`);
  }

  // Scrolls the focused workspace's strip a column on (1) or back (-1)
  function scrollStrip(direction) {
    root._dispatch(`hl.dsp.layout("move ${direction > 0 ? "+col" : "-col"}")`);
  }

  // A workspace switch (CompositorManager.goToWorkspace): `output` is
  // focused first when set; each of `legs` ([{ id, axis: "x" | "y" | "" }])
  // is gone to in turn, sliding along its axis, the last one arriving with
  // `mode` ("go" | "move") or by focusing window `focusId`. A new travel
  // replaces the rest of one still sliding.
  function travel(output, legs, mode, focusId) {
    root._slideSteps = [];
    _slideTimer.stop();
    const last = legs[legs.length - 1];
    const lead = output ? [`hl.dsp.focus({ monitor = ${JSON.stringify(output)} })`] : [];
    const arrive = focusId ? _focusWindowDispatcher(focusId) : _goDispatcher(last.id, mode);
    const anim = root._workspaceAnim;
    if (!anim || legs.some(leg => !leg.axis)) {
      lead.concat([arrive]).forEach(dispatcher => root._dispatch(dispatcher));
      root.travelingTo = -1;
      return;
    }
    // Two legs each take a fraction of the configured time, so going
    // diagonally across the grid is quicker than one plain switch
    const speed = legs.length > 1 ? Math.max(0.5, anim.speed * root._legSpeed) : anim.speed;
    root._slideSteps = legs.map((leg, i) => ({
          "id": leg.id,
          "style": leg.axis === "y" ? "slidevert" : "slide",
          "speed": speed,
          "anim": anim,
          "dispatchers": (i === 0 ? lead : []).concat([i === legs.length - 1 ? arrive : _goDispatcher(leg.id, mode)])
        }));
    _nextSlide();
  }

  // The workspace a slide still under way has reached, or -1
  property int travelingTo: -1

  function _goDispatcher(id, mode) {
    return mode === "move" ? `hl.dsp.window.move({ workspace = ${id} })` : `hl.dsp.focus({ workspace = ${id} })`;
  }

  property var _slideSteps: []
  // Each leg's share of the configured speed on a two-leg slide
  readonly property real _legSpeed: 0.35

  function _nextSlide() {
    const step = root._slideSteps.shift();
    if (!step) {
      root.travelingTo = -1;
      return;
    }
    // As travel read it: animations may go off between two legs
    const anim = step.anim;
    const set = (style, speed) => `hl.animation({ leaf = "workspaces", enabled = true, speed = ${speed}, bezier = "${anim.bezier}", style = "${style}" })`;
    _eval([set(step.style, step.speed)].concat(step.dispatchers.map(dispatcher => `hl.dispatch(${dispatcher})`), [set(anim.style, anim.speed)]).join("\n"));
    if (root._slideSteps.length > 0) {
      root.travelingTo = step.id;
      // Hyprland's speed is in tenths of a second
      _slideTimer.interval = Math.max(50, Math.round(step.speed * 100));
      _slideTimer.restart();
    } else {
      root.travelingTo = -1;
    }
  }

  // Lets the first slide finish before the second starts: switching again
  // mid-slide cuts it short, so the workspace would jump rather than slide
  property Timer _slideTimer: Timer {
    interval: 80
    onTriggered: root._nextSlide()
  }

  // Carries out a remap (WorkspaceGeometry.remapWorkspaces' plan) for
  // `outputs`, the monitors' names in block order. Hyprland creates a
  // workspace on the monitor it's first used from, so windows first go to a
  // named workspace each (on their own monitor, so a chain like 10 → 11,
  // 11 → 12 can't merge), every monitor leaves its old workspace for a
  // named one (so an empty old one is gone before its id is used again),
  // then the windows go to their ids and the monitors to theirs. The named
  // workspaces end up empty and go.
  function applyRemap(plan, outputs) {
    root._slideSteps = [];
    _slideTimer.stop();
    root.travelingTo = -1;
    _runPlan([].concat(plan.moves.map(m => _moveLua(m.id, `"name:axiom-remap-${m.to}"`)), [].concat(...outputs.map((name, i) => _focusLua(name, `"name:axiom-remap-mon-${i}"`))), plan.moves.map(m => _moveLua(m.id, m.to)), [].concat(...plan.focus.map(f => _focusLua(f.monitor, f.id)))));
  }

  // Puts re-homed windows back on their monitor (WorkspaceRemap._return;
  // plan: WorkspaceGeometry.returnWindows'), moving no focus: each window
  // to its workspace, staying put (one that doesn't exist is made on the
  // window's monitor, not shown), each workspace onto its monitor
  // (hl.dsp.workspace.move: one not shown moves without focus), then a
  // returning monitor to the workspace it shows (Monitor:set_workspace,
  // which focuses nothing). A monitor gone again is skipped
  function returnWorkspaces(plan) {
    const place = w => {
      const name = JSON.stringify(w.monitor);
      return [`do local ws = hl.get_workspace(${w.id}); if ws and hl.get_monitor(${name}) and not (ws.monitor and ws.monitor.name == ${name}) then`, `run(function() return hl.dsp.workspace.move({ workspace = ${w.id}, monitor = ${name} }) end)`, "end end"];
    };
    const show = s => [`do local m = hl.get_monitor(${JSON.stringify(s.monitor)}); if m then`, `local ok, e = pcall(function() m:set_workspace(${s.id}) end)`, "if not ok then errs[#errs + 1] = tostring(e) end", "end end"];
    _runPlan([].concat(plan.moves.map(m => _moveLua(m.id, m.to)), ...plan.workspaces.map(place), ...plan.show.map(show)));
  }

  // Runs a remap's or a compaction's Lua lines (in run()) with the
  // workspaces animation off, so nothing slides meanwhile
  function _runPlan(lines) {
    const anim = root._workspaceAnim;
    _eval(_luaPrelude + [].concat(anim ? [_animLua(false)] : [], lines, anim ? [_animLua(true)] : []).join("\n") + _luaEpilogue);
  }

  // The workspaces animation on or off, as configured otherwise (Lua)
  function _animLua(enabled) {
    const anim = root._workspaceAnim;
    return `hl.animation({ leaf = "workspaces", enabled = ${enabled}, speed = ${anim.speed}, bezier = "${anim.bezier}", style = "${anim.style}" })`;
  }

  // Window `id` to `workspace` (a Lua value), staying put (Lua, in run())
  function _moveLua(id, workspace) {
    return `run(function() return hl.dsp.window.move({ workspace = ${workspace}, follow = false, window = ${_window(id)} }) end)`;
  }

  // Monitor `monitor` focused, then its `workspace` unless `stay` (Lua
  // lines, in run()). Only while Hyprland has the monitor on: a plan made
  // as one is turned off or unplugged (`outputs` still listing it, a
  // profile's switch under way) skips it, rather than failing on it
  // (`hl.focus.monitor: monitor not found`) and sending its workspace to
  // whichever monitor has the focus. hl.get_monitor is nil for a disabled
  // one as for one gone.
  function _focusLua(monitor, workspace, stay) {
    const name = JSON.stringify(monitor);
    const lead = `run(function() return hl.dsp.focus({ monitor = ${name} }) end)`;
    return [`if hl.get_monitor(${name}) then`].concat(stay ? [lead] : [lead, `run(function() return hl.dsp.focus({ workspace = ${workspace} }) end)`], ["end"]);
  }

  // -- Dynamic workspaces (dynamicByLayout) --

  // Closes the gaps a workspace left empty in the middle leaves
  // (DynamicWorkspaces.compaction), once things have settled: after a
  // fetch, with no slide, fetch or Lua under way. The plan is worked out
  // when it's carried out, from the state then, and only ever moves windows
  // down, so a change made meanwhile (axiom's or anyone's) is simply
  // planned for next time.
  property Timer _compaction: Timer {
    interval: 300
    onTriggered: {
      if (!root.dynamicByLayout)
        return;
      if (root._fetching || root._debounce.running || root._evaluating || root._evalQueue.length > 0 || root._slideSteps.length > 0 || root.travelingTo > 0) {
        restart();
        return;
      }
      const monitors = root.outputs.map(o => ({
            "name": o.name,
            "active": o.activeWorkspaceId,
            "focused": o.focused
          }));
      const windows = root.windows.map(w => ({
            "id": w.id,
            "workspace": w.workspaceId
          }));
      const plan = DynamicWorkspaces.compaction(monitors, windows, root._bases, root.blockSize);
      if (!plan.changed)
        return;
      console.log(`[HyprlandManager] closing workspace gaps: ${plan.moves.length} windows, outputs to ${plan.focus.map(f => f.monitor + ":" + f.id).join(", ")}`);
      _runPlan([].concat(plan.moves.map(m => _moveLua(m.id, m.to)), [].concat(...plan.focus.map(f => _focusLua(f.monitor, f.id, f.stay)))));
    }
  }

  onDynamicByLayoutChanged: _compaction.restart()

  // Hyprland's general:gaps_out per side, which it adds after every
  // reserved zone (transparent bars subtract it, see BarWindow)
  property var gapsOut: ({
      "top": 0,
      "right": 0,
      "bottom": 0,
      "left": 0
    })
  // dwindle:split_width_multiplier: a box wider than tall times this splits
  // side by side (placeWindow, and the overview's drop preview)
  property real splitWidthMultiplier: 1
  // Hyprland's blur as in effect, { enabled, size, passes } (its defaults
  // until read): the one axiom's translucent surfaces blur with
  property var blur: ({
      "enabled": true,
      "size": 8,
      "passes": 1
    })
  // Hyprland's own "workspaces" animation ({ speed, bezier, style }), put
  // back after each slide (global's speed and curve when it isn't set,
  // sliding by default), read with the options (_readOptions); null when
  // animations are off, so there's nothing to slide with
  property var _workspaceAnim: null

  // Whether axiom's layer rules (`no_anim`, LayerStack.layers;
  // docs/dev/generated/layers.md) are in Hyprland. axiom adds them
  // (compositor.layerRules), and again on every configreloaded, since a
  // reload drops rules added at runtime; its config layer also writes them
  // into its Lua files. Hyprland reads a rule only as a surface maps, so the
  // surfaces that start with the shell (bars, border, docks, edge menus)
  // wait for this, or they would play the compositor's animation (the
  // detached mode, where hyprland.lua doesn't hold them). It stays set
  // across QML reloads, as the rules do.
  readonly property bool surfacesReady: _layerRules.ready

  PersistentProperties {
    id: _layerRules
    reloadableId: "axiomLayerRules"
    property bool ready: false
    // The last compositor.layerRules reply: Hyprland took every rule, order
    // included
    property bool ordered: false
  }

  // Shows the shell anyway if axiom never answers
  property Timer _layerRulesTimeout: Timer {
    interval: 2000
    onTriggered: _layerRules.ready = true
  }

  Component.onCompleted: {
    _fetch();
    layerApplied();
    // Added again on a QML reload too, as the rules replace themselves
    root._addLayerRules();
    if (!_layerRules.ready)
      _layerRulesTimeout.start();
  }

  // Asks axiom to add the layer rules (and again after a reload, which drops
  // them), and takes its answer: whether Hyprland took every one, so keeps
  // the order itself. An error (no axiom, the greeter's, whose surfaces have no
  // rule) is no reason to wait, and no order.
  // rpc: compositor.layerRules
  function _addLayerRules() {
    BackendManager.call("compositor.layerRules", {}, (error, result) => {
      _layerRules.ordered = !error && result?.ordered === true;
      _layerRules.ready = true;
    });
  }

  // A monitor made a mirror, or no longer one, sends no monitor event, yet
  // its wl_output goes or comes: read the monitors again then, so outputs
  // follows (Hyprland's monitor list leaves a mirror out), as on an unplug
  Connections {
    target: Quickshell

    function onScreensChanged() {
      Hyprland.refreshMonitors();
    }
  }

  Connections {
    target: Hyprland

    function onRawEvent(event) {
      root._announce(event);
      // Layer surfaces (including our own popouts) don't affect clients,
      // custom events are axiom's own (the window switcher's keys) and a
      // keyboard layout switch changes none
      if (event.name === "openlayer" || event.name === "closelayer" || event.name === "custom" || event.name === "activelayout")
        return;
      if (event.name === "configreloaded")
        root.layerApplied();
      // A fullscreen change decides which layer the layer service puts the
      // surfaces on: read at once, not after the debounce
      if (event.name === "fullscreen") {
        root._fetch();
        return;
      }
      // Quickshell doesn't track special workspaces: refresh the monitors'
      // lastIpcObject, which carries them (specialWorkspaceId)
      if (event.name === "activespecial" || event.name === "activespecialv2")
        Hyprland.refreshMonitors();
      root._debounce.restart();
    }
  }

  // Emits the event's signal, if it has one (Events above). Hyprland sends
  // monitoradded/monitorremoved alongside their v2s, so only those count.
  function _announce(event) {
    switch (event.name) {
    case "openlayer":
    case "closelayer":
      root.layersChanged();
      break;
    case "monitoradded":
    case "monitorremoved":
      root.outputsHotplugged();
      break;
    case "configreloaded":
      root.configReloaded();
      root._addLayerRules();
      break;
    case "activelayout":
      root.keyboardLayoutChanged();
      break;
    case "activewindow":
      root.windowFocused(event.data.split(",")[0]);
      break;
    case "custom":
      if (event.data.startsWith(root._switcherEvent)) {
        const [verb, argument = ""] = event.data.slice(root._switcherEvent.length).split(" ");
        root.switcherKey(verb, argument);
      }
      break;
    }
  }

  // Events arrive in bursts (a window opening fires several), so they are
  // coalesced into one fetch
  property Timer _debounce: Timer {
    interval: 50
    onTriggered: root._fetch()
  }

  // -- Hyprland's request socket, through axiom (hypr.request): what
  // Quickshell.Hyprland doesn't cover (options, Lua evals, binds, devices,
  // layers, the cursor), as hyprctl asks it but without a process each --

  // Sends `command` as hyprctl would ("j/clients", "switchxkblayout all
  // next") and calls back with the reply, or null when Hyprland didn't
  // answer (logged)
  function _request(command, callback) {
    BackendManager.call("hypr.request", {
      "command": command
    }, (error, result) => {
      if (error)
        console.warn("[HyprlandManager]", command.slice(0, 80) + ":", error.message);
      callback?.(error ? null : result.reply);
    });
  }

  // `command`'s JSON reply ("clients" asks j/clients), or null
  function _json(command, callback) {
    _request("j/" + command, reply => {
      const value = reply === null ? null : HyprReply.parse(reply);
      if (reply !== null && value === null)
        console.warn(`[HyprlandManager] ${command}: not JSON:`, reply.slice(0, 200));
      callback?.(value);
    });
  }

  // Several JSON replies in one request (["getoption general:gaps_out",
  // "animations"]), each a value or null
  function _jsonBatch(commands, callback) {
    _request(HyprReply.batch(commands.map(command => "j/" + command)), reply => {
      callback?.(HyprReply.splitBatch(reply ?? "", commands.length).map(text => HyprReply.parse(text)));
    });
  }

  // Runs a Lua chunk in Hyprland (hl.*) and calls back with its reply,
  // trimmed: "ok", or the error ("" when Hyprland didn't answer)
  function _evalLua(lua, callback) {
    _request("eval " + lua, reply => callback?.(String(reply ?? "").trim()));
  }

  // Set when a fetch is asked for while one is still running: it's run
  // again once the current one ends
  property bool _fetching: false
  property bool _pending: false

  function _fetch() {
    if (_fetching) {
      _pending = true;
      return;
    }
    _fetching = true;
    root._json("clients", clients => {
      root._fetching = false;
      if (Array.isArray(clients)) {
        const names = Hyprland.monitors.values.reduce((map, m) => {
          map[m.id] = m.name;
          return map;
        }, {});
        root.windows = clients.map(client => HyprState.window(client, names)).filter(win => win !== null);
        if (root.dynamicByLayout)
          root._compaction.restart();
      }
      if (root._pending) {
        root._pending = false;
        root._fetch();
      }
    });
  }
}
