# The compositor (detection, the facade, gating)

> **Files:** `qml/services/compositor/CompositorManager.qml`, `qml/services/compositor/HyprlandManager.qml`, `qml/services/compositor/SwayManager.qml`, `qml/services/compositor/FocusGrab.qml`, `qml/components/methods/HyprState.qml`, `qml/components/methods/SchemaLayout.qml`, `qml/services/ui/SettingsManager.qml`
> **Config:** `WindowLook.*`, `Workspaces.*`
> **Related:** [Backend contract](contract.md), [Sway backend](sway-backend.md), [Layer arrangement](layer-arrangement.md), [Hyprland IPC](../hyprland/ipc.md), [Workspaces](../hyprland/workspaces.md), [Schema annotations](../core/schema-annotations.md)

How axiom reaches the compositor it runs under. Read this before anything that reads windows, outputs or workspaces, switches workspace, focuses a window, or does something only one compositor can.

### Detection
- `CompositorManager.kind` is `"hyprland"`, `"sway"`, `"niri"` or `""` (unknown), from `HYPRLAND_INSTANCE_SIGNATURE` / `SWAYSOCK` / `NIRI_SOCKET`. With more than one set (one exported into the systemd user environment by an earlier session reaches the next compositor), the one whose process still runs wins: the daemon decides (`ipc.Detect`), uses only that compositor for everything of its own (the config layer, `outputs.apply`, `greeter.compositor`) and starts the shell (and the greeter's) without the others' variables, so the shell takes the one set (`methods/CompositorKind`). Daemon packages that talk to that compositor's socket (the manager, `compositor/windows`, `compositor/place`) take its client from `ipc.RunningFromEnv`: Detect's kind with only that kind's client set.
- `AXIOM_COMPOSITOR` overrides it for testing (`none` gives `""`).
- `CompositorManager.backend` is that compositor's backend singleton (`HyprlandManager`, `SwayManager`, `NiriManager`), or null. Only the one picked is created.

### The facade
- **Everything outside the backends goes through `CompositorManager`**: the window, output and workspace lists, focus, workspace switching, the keyboard layout, the cursor, the gaps, the blur, logging out. `check_structure.py` refuses `HyprlandManager.` anywhere else, and `SwayManager.`, `SwayIpcManager.` and `swaymsg` outside the `Sway*` services, and `NiriManager.`, `NIRI_SOCKET` and a `niri` process outside the `Niri*` services. Its `quickshell-use` fails every new `Quickshell.Hyprland` or `Quickshell.I3` use: `HyprlandManager`'s, `SwayManager`'s and `SwayIpcManager`'s are `scripts/structure-baseline.json` entries that only shrink, and `HyprlandGrab`'s focus grab is a `scripts/quickshell-exceptions.json` grant. A backend's text and state helpers (`HyprState`, `SwayState`, `NiriState`) are refused outside its own services and helpers too.
- The state comes in [neutral shapes](contract.md#shapes): plain snapshots rebuilt on events, the same from every backend. A compositor's own objects (`lastIpcObject`, `HyprlandMonitor`) past the backend.
- Logic that doesn't depend on the compositor lives in `CompositorManager`, so each backend only has primitives:
  - the workspace layout: `goToWorkspace`, `stepWorkspace`, `nthWorkspace`, `workspaceBase`, `workspaceIds`, `stepStrip`
  - the remap on a layout change (`WorkspaceGeometry.remapWorkspaces`)
  - the `workspaces` IPC target
  - `focusWindow` (switching workspace first), `hasFullscreen` (reads `OutputWindows.hasFullscreen`), `stripWindows`, `stripDirection` ("" without `supports.strips`, whatever the config lists), `withHoveredScreen`.
- With no backend everything is empty and does nothing, so an unknown compositor still gets the bar, launcher and notifications. The facade's defaults are what "unsupported" looks like.

### Capabilities
- `CompositorManager.supports` maps each capability to true or false. The keys are the ones the backends' `supports` declare ([contract.md › Capabilities](contract.md#capabilities) describes them). A backend lists what it does; anything it doesn't list is false.
- `AXIOM_COMPOSITOR_OFF=focusGrab,blur` turns capabilities off, so a fallback can be tried on a compositor that has the real thing.
- **Gate a compositor-specific feature on a capability, not on `kind`.** Only code that is Hyprland's by nature checks `kind === "hyprland"` (the greeter's Hyprland branch).

### Hyprland-only features
- None talks to `HyprlandManager` directly any more: the Keybinds and Monitors pages go through `CompositorManager` (`withBinds`, `captureKeys`, `withOutputDetails`, `applyOutputs`), and the greeter's Hyprland is set up by axiom (`CompositorManager.setUpGreeter` → `greeter.compositor`).
- Nothing may write Hyprland's config unless `supports.configModes` is set: under another compositor, managed mode would otherwise rewrite `~/.config/hypr/hyprland.lua`.

### Hiding what a compositor can't do
- **Settings.** An `x-showIf` key starting with `/$` reads the compositor, not the config ([schema-annotations](../core/schema-annotations.md)); a row it fails is hidden, and a window look row (`x-hintedIf`) greyed instead where an upgrade can ("SwayFX can."):
  - `"/$supports.<capability>": true`
  - `"/$compositor": "sway"`
- A section whose own `x-showIf` fails drops out of its category (`SchemaLayout.categories`): the `Hyprland` section needs `configModes`. The `WindowLook` fields each need their part (`windowBorders`, `windowShape`, `windowGaps`, `windowBlur`, `windowOpacity`), and a field one compositor's part lacks its own key (the blur's contrast `blurContrast`, the fullscreen opacity `fullscreenOpacity`). A key the schema gates on must be one a backend's `supports` (or SwayFX's `_fxCapabilities`) declares (`check_structure`); [contract.md › Capabilities](contract.md#capabilities) says what it gates.
- **Pages.** A view type's `x-needs` names the capability it needs (Keybinds: `keybinds`, Monitors: `monitors`, Window rules: `configModes`). `OverlayPages` leaves the page out, and the launcher's `/keybinds` and `/monitors` aren't listed.
- **Onboarding.** The Hyprland and Monitors pages need `configModes`.

### Focus grab
- Surfaces that close on an outside click use `FocusGrab` (`windows`, `active`, `cleared`), never `HyprlandGrab`.
  - With `supports.focusGrab` it loads Hyprland's grab.
  - Otherwise it clears once keyboard focus (each window's content `Window.active`) has left every one of its windows for 100 ms, or a click lands outside them. While such a grab is active:
    - `FocusGrab.exclusive` is true on the newest such grab (`BackdropManager.newestGrab`), and its surface asks for `WlrKeyboardFocus.Exclusive` instead of `OnDemand` (an on-demand layer surface gets the keyboard only once clicked, where no grab hands it over). Only the newest, and not while `SurfaceManager.modalShown` (the modal asks for it too): of two exclusive surfaces on one layer niri keeps the older, so a popout with a text field over the overlay would never get the keyboard. Grabs stay in that order while a modal is up, so the newest one gets the keyboard back after it;
    - every screen's backdrop window (`surfaces/backdrop/ScreenBackdrop`) covers its screen, transparent, under the grabbing surface, and a press on it clears the grab (`BackdropManager.catching`, `clickedOutside`). Bars and other surfaces above it take their own clicks; a bar reports a click once released (`BarPanel`'s `PointHandler`, `clickedOutside(window, since)`), after the click's own action, and it clears every grab that was on when it was pressed (`BackdropManager.grabs`: one the click opened isn't outside) and whose `windows` don't hold that bar.
  - `cleared` is also keyboard focus leaving (a prompt closing gives it back to an app), so a surface that must close only on a real click uses `FocusGrab.dismissed` (edge and floating popouts); the overlay closes only on its own background's click (`backgroundClicks`), never on its grab.
- `dismissed` is a real click on any compositor: one caught on a backdrop or a bar (`BackdropManager.clickedOutside`), or a native grab cleared while it's the newest active `FocusGrab` (`BackdropManager.newestGrab`): one native grab at a time, so a newer one starting clears it with no click, and it takes its native grab back once it's the newest again (the newer one ended with no click). A click that clears the newest one's native grab is outside the older ones too: they're dismissed with it (`BackdropManager.clickedOutside(null, null)`) and leave `BackdropManager.grabs`, so none takes the grab, and the keyboard, back from where the click landed.

### The window look
- `WindowLook` is compositor-neutral config, edited under Settings › Compositor.
- It is part of the layer `CompositorConfigManager` hands the backend's config writer ([config modes](config-modes.md), [window-look](window-look.md)).
- A backend without config modes gets no window look.

### Adding a backend
- [Recipe: compositor backend](../../recipes/compositor-backend.md). Sway's is [sway-backend](sway-backend.md).
