# ShellManager, screen targeting and the surface registry

> **Files:** `qml/services/ui/ShellManager.qml`, `qml/services/ui/SurfaceManager.qml`, `qml/config/General.qml`, `qml/components/reusable/SurfaceGroup.qml`, `qml/components/hosts/overlay/ReservedAreaWindow.qml`
> **Config:** `General.screen`, `General.primaryMonitor`; each surface's own `screen` (a `ScreenTarget`: OSD, overlay, launcher, notifications, power menu, docks, bars, menus)
> **Related:** [Popout registry](../popouts/registry.md), [Lockscreen](../features/lockscreen.md), [Greeter runtime](../features/greeter-runtime.md), [Polkit](../features/polkit.md), [Screenshots and recording](../features/screenshots-recording.md)

`ShellManager` holds the shell's signals (power menu, launcher, overlays, the OSD's Show and messages, with the `osd` IPC target that sends them) that modules connect to instead of calling each other directly, link navigation, and which screen answers a shortcut. Which surfaces are up, and which windows focus grabs let through, is `SurfaceManager`: [The surface registry](#the-surface-registry).

### "all": every monitor at once
- `everywhere(target)`, `showsOn(screen, target)`.
- A `reusable/SurfaceGroup` per instance opens and closes the others with it (`SurfaceManager.surfaceShown`).
- Only one focus grab (`HyprlandGrab`) can be active, so only the target's instance holds one, covering every instance's window (`SurfaceManager.surfaceWindows`).
- The launcher's instances share `LauncherManager.text`.

### The surface registry
`SurfaceManager` (`qml/services/ui/SurfaceManager.qml`) keeps what the shown surfaces report:
- `surfaceWindows` (each `SurfaceGroup`'s window), `openSurfaces` (`surfaceOpen(kind)`, `surfaceOpenOn(kind, screen)`) and `surfaceShown`, which keeps "all" instances in step.
- `grabPartners` (`grabPartnersFor(screen)`): the bars and their popouts, which a full-screen surface's focus grab lets input through to.
- `borderOpenings` (`setBorderOpening`): surfaces joined to the border's inner stroke, which leaves it open under them.
- Modal windows, stepping aside and required fields, below.

#### Modal windows
- Every focus grab lets input through to `modalWindows`:
  - the screenshot pickers (`captureWindows`)
  - modal prompts while visible (`registerModal` at creation, `unregisterModal` at destruction; every `ModalCard` with a `window`: the polkit and monitor prompts and the power menu), so a window created already shown counts too.
- `modalShown`: one of them is up. A grab's `FocusGrab.exclusive` is off meanwhile, so the modal gets the keyboard.
  - While it is true, time stops: the toasts', popouts' (`PopoutWrapperBase._holdsOpen`), OSD's (`OSD.paused`, `OSDHost._pointerHolds`) and dock's close timers wait and start again from their full time; an auto-hiding bar that is out is held (`BarRevealManager.hold` key `modal`); new windows on its output and layer wait to show (`waitsUnderModal`); and popup windows hide (`popupsHidden`: tooltips, submenus, the dock's menu, once a picker's frame is in). An instant action surface's own timers (the monitor prompt's countdown, the power menu's confirm timeout) run.

#### Stepping aside
- `beginStepAside(owner)` / `endStepAside(owner)` (`steppedAside`) is for a prompt axiom doesn't draw: another polkit agent's window, or a file picker, which opens under the Overlay layer.
- While stepped aside, the overlay and the onboarder (`ReservedAreaWindow`):
  - stay mapped, so their pages and state survive
  - hide their content, take no input or keys (an empty `mask`) and drop their backdrop.
- The overlay's grab is off (and a click outside ignored) until the last owner ends it.

#### Required fields
- `newSurfaceKey(kind)` / `reportRequiredField(key, present)` / `requiredFields` are the screen layouts' required-field reports.
- The lock screen's Password ([Lockscreen](../features/lockscreen.md)) and the greeter's Login ([Greeter runtime](../features/greeter-runtime.md)).
