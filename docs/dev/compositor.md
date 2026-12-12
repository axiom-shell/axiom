# Compositor

## Purpose
How axiom runs under Hyprland, niri or sway, or under none: the contract `CompositorManager` holds and the three backends fill, config modes and the daemon's writers, the layer service, the window look, binds, monitors, workspaces and strips. A backend's file says what it supports and how it maps; this page holds what crosses files.

## Model

### Detection and the facade
- Which compositor axiom runs under is the daemon's to decide (`ipc.Detect`); the shell reads the one variable it leaves (`CompositorKind`, `CompositorManager.kind`). Their comments say how.
- State comes out of the facade as neutral shapes: plain snapshots rebuilt on events, the same from every backend. A compositor's own objects (`lastIpcObject`, `HyprlandMonitor`) stop at the backend, whose pure helper (`HyprState`, `SwayState`, `NiriState`) converts them and has a test.
- `supports.inputMethod` comes from `wayland.state` (`WaylandManager.inputMethod`) and is false until the daemon has said (`WaylandManager.known`), so the settings gated on it appear once known instead of showing and vanishing.
- Logic that doesn't depend on the compositor lives in `CompositorManager`, so each backend only has primitives: the workspace layout and stepping, focusing a window (switching workspace first), the strip direction.
- The facade's defaults are what "unsupported" looks like, for a member a backend leaves out as for no backend at all, so an unknown compositor still gets the bar, launcher and notifications.

### Talking to Hyprland
- Two routes, by what each reaches. `Quickshell.Hyprland` gives monitors, workspaces, toplevels, the event stream and `Hyprland.dispatch()`; `dispatch()` gives no reply and sends its string as is. `refreshToplevels()` never removes a closed window, so the window list (`HyprlandManager.windows`) takes the second route.
- The second is the daemon's `hypr.request`, for what Quickshell doesn't cover (`HyprlandManager`'s `_request` and the wrappers beside it).

### The config layer
- The layer every compositor with `supports.configModes` gets, its three modes and what the shell sends for it: the `manager` package comment (`backend/internal/compositor/manager/manager.go`) and `CompositorConfigManager`'s purpose comment. The runtime layer (`runtimeLayer`), what takes it out when axiom stops (`Manager.teardownSteps`) and when a takeover waits (`Manager.claimIfApproved`): those members' comments.
- The border width and rounding aren't among Hyprland's managed options (`Compositor.hyprland`): they are the window look's.

### Binds
- `Keybinds.binds` are compositor-neutral; each backend's writer turns them into its own binds (`render.BindLua` on Hyprland), by the daemon's one table of actions (`actions`).
- Paused binds stay in `Keybinds.binds` but aren't bound: the daemon leaves them out of what it binds (`buildInputs`), and the shell reads `KeybindsConfig.activeBinds`.
- `CompositorConfigManager.mergeUserBinds(only)` moves the binds in the user's `user/` files into `Keybinds.binds`, so axiom owns them and nothing is bound twice; how: `Manager.merge` and the `binds` package comment.

### The layer service
- What a window states (its row in `LayerStack.layers`, rendered in [layer stacking](generated/layers.md), and its `LayerSlot`), what the layer service answers and what it leaves to each compositor: `LayerManager`'s and `LayerSlot`'s purpose comments; the order windows map in, on every compositor: `LayerArrange.sequence`'s rules.

### Workspaces
- One workspace layout serves everything that shows workspaces or moves between them: the bar widget, the overview, the `workspaces` IPC target and the launcher.
- Layout changes and hotplugs: `CompositorManager`'s `WorkspaceRemap` (`_remap`) remaps, re-homes and returns the compositor's workspaces (`WorkspaceGeometry.remapWorkspaces`, `rehomeWorkspaces`, `returnWindows`) through the backend's `applyRemap`; those members' comments say how.
- Workspace strips: a monitor on Hyprland's scrolling layout (`render.StripsLua`), every output on niri (`supports.stripsAlways`), read through `CompositorManager.stripDirection`; `Workspaces.layout: scrolling` gives Hyprland niri's workspaces (`HyprlandManager.dynamicByLayout`). Their comments say how.

### Monitors
- Monitor profiles (`Monitors.items`): how one is matched under any compositor (`MonitorLayout.matches`, the daemon's `render.MatchProfile`), how the daemon applies it on every hotplug, in every mode (`profileSwitch`, `manager/outputs.go`), and how Settings › Monitors tries one and takes it back (`MonitorManager`): those members' comments.

### Window look
- The window look is compositor-neutral (`WindowLook`); `render.Look` decides the parts once and each backend's config writer turns them into its own text, in every mode.

## Invariants

### Fullscreen
- Hyprland hides Top layers over a fullscreen window by fading them, not by draw order (`m_aboveFullscreen`), so a Top layer that maps while one is up draws over it; a window that must go away stays mapped and draws nothing (`LayerSlot.held`).

### Takeover
- Only `Manager.AllowTakeover` records an approval (`approve` has no other caller), so no mode change is ever the approval: not a card's Save, not the onboarding, not a file read at start that already says managed. `approvals`' comment says why an imported mode doesn't count.

## Decisions
- Hyprland's profile rules (`render.HyprlandRules`) don't write a disabled rule for every monitor no profile names, so that nothing new lights before the daemon picks; it was weighed and not taken: `render.MatchProfile` counts only the outputs on while one is, so a monitor held dark beside another would never pick the profile naming it, and one no profile names, alone at login, would leave Hyprland with no monitor on.
- Unsaved rules don't preview (the window rules): `WindowRules` isn't in `CompositorConfigManager._layerSections`, as each edit would rewrite the module, or reload sway's config on a removal (`undoLive`); the editor asks `compositor.checkRules` instead.
- Detached, a live change of the look or input is evaluated alone (`liveChanged`), not by applying the whole layer again, which would redo every bind.
- Axiom writes no workspace-to-monitor rule, so nothing it writes holds a workspace on a monitor that's gone. What each compositor does with those workspaces (checked on nested sessions, 2026-11-07): Hyprland 0.57 moves them, a shown special workspace and one under axiom's strip rule (`m[<name>]`) included, with their windows to its first remaining monitor (not the focused one) and back when a monitor of that name connects, and keeps them on its headless `FALLBACK` with none left; sway 1.12 moves them to the remaining output; niri moves them to another output and back (its own documentation, not checked here).
- Which windows show on an output is `OutputWindows.shown`, never a hand-made id list (its purpose comment says why).
- A held window ordered before the bars (`LayerSlot.held`) is built with them and kept for the session: nothing done at runtime (opening, closing, popping out, docking, a free menu at a widget) builds, destroys or moves one, since one that maps after the bars maps them all again. Only a layout change, a monitor change and a fullscreen window's coming and going do.
- Some IPC calls have no bind action, on purpose (the `actions` table): the update, onboarding and greeter calls, monitors keep and revert, `list` and `status` queries, and calls that need free text other than a search or a timer length (todo add, chat ask, calendar add).
- niri in managed mode: a window rule's `opacity` and `background-effect` go after the look (`splitLookRules`), so axiom's opacity rule also beats a user's own for the same window: managed mode takes maximum control.

## Engines and patterns
- A pure helper the daemon also decides with has a Go port in `render` (`BindConditions.holds` is `render.BindHolds`); `TestSharedCases`' comment says how the two copies stay one.
- A new backend: [the compositor-backend recipe](../recipes/compositor-backend.md) and its copy-from files.

## Known gaps
- Hyprland 0.56.2: on scrolling-layout (strip) monitors, a fullscreen window on a special workspace goes under the bars.
- On sway, closing by a click outside (bar popouts with text fields, the launcher, the overlay, the power menu), the perMonitor and grid workspace blocks and a live remap are still unchecked.

## Testing
- Hyprland hotplugs, on a nested Hyprland: `hyprctl output create headless <name>` plugs a monitor in, `hyprctl output remove <name>` unplugs it; the nested daemon's `axiom --socket <its socket> config set --value-json Monitors.items '[…]'` sets the profiles. An undock: a profile turning `<laptop>` off and `<external>` on, another turning `<laptop>` on; plug `<external>`, then unplug it. On the live Hyprland, only harmless monitor evals: re-applying the current settings, or moving a lone monitor's origin and back.
- The writers' files: `TestGoldenFiles` (`manager/golden_test.go`) and `TestCompositorsReadTheFiles` (`render/files_test.go`); their comments say how the goldens are updated and what reads the files.
- A compositor to test against: `scripts/dev/nested.sh <sway|niri|hyprland>` runs one nested with a second axiom on scratch folders; its header holds the options, the log paths and `AXIOM_COMPOSITOR=none`, and it warns that a nested niri's window has to stay visible.
- After changing layer rules (`Tables.LayerRulesLua`), `WlrLayershell.layer` or `aboveWindows`, test a fullscreen window on a normal and on a special workspace (the rule: `.claude/rules/bar.md`).
- Seeing a page or surface: [testing](testing.md) › Seeing a page or surface.
