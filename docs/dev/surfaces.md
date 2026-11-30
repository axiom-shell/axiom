# Surfaces

## Purpose
The standalone windows (desktop, dock, lock screen, greeter, launcher, notifications, prompts, hot corners, screenshots) and the registry that tracks which of them are shown. Each is a layer-shell window the shell builds from config; `SurfaceManager` is where they report what is open and what a focus grab lets through.

## Model

### Screen layouts
- The desktop, the lock screen and the greeter are one view, `ScreenLayoutView`, in three hosts. It draws only the modules whose `x-hosts` list the host's `kind`.
- A module gets a `host` saying where it is. The desktop's is `{ kind: "desktop", screen, bare }` (the code also sets `preview: false`); the lock screen's is `{ kind: "lockscreen", target, preview, key, bare, passwordBorder, greetingBorder }`; the greeter's are the lock screen's with `kind: "greeter"`.
- `bare` is `!moduleBorders`: no card box. Unlike a bare menu module it keeps its padding (`SlotContext.pad`), since nothing else pads it. `Password` and `Greeting` ignore `bare`: their boxes follow the layout's own `passwordBorder` and `greetingBorder`.
- Every surface is opaque and nothing frosts in greeter mode: `Appearance.compositorBlurs` is false there, and `GreeterSurface` sets `frost: false` so the layouts editor's preview isn't frosted either. Its cards keep the session's translucency (`Style.fillPage` is global). The wallpaper still follows the layout's backdrop `blur` and `blurStrength`, Qt's own blur, which needs nothing of the compositor.

### Greeter mode
Greeter mode skips what belongs to a session:
- no compositor layer: `CompositorConfigManager.enabled` is false, so nothing writes or sends axiom's layer (binds, look, rules) to the greeter's compositor, or, from a greeter run in a session, to the session's;
- the theme is the `theme.json` beside the config `ConfigManager.greeterSource` names (the bundle's, else `fallback/`'s), so safe mode never loads a bundle theme;
- `Paths.statePath` and `userStatePath` point at the greeter's own `state/`;
- singletons are lazy, so nothing else from the session starts.

### Docks
Intellihide shows a dock while no window covers it. Where windows are comes from what the compositor `supports`, never from which compositor: their geometry with `supports.windowGeometry`, else their `cover` with `supports.windowCover` (niri's tiled windows: their column, or the whole output while the strip is wider than it). With neither, nothing covers the dock.

### Modal surfaces
The prompts, the power menu, the monitor prompt and the screen-share picker are built alike: a `ModalScrim` dims the screen and a `ModalCard` (head and foot `ModalHeader` and `ModalFooter`) holds the content; the card registers its window with `SurfaceManager.registerModal`, so a modal over the overlay closes no focus grab. A prompt's window is on `WlrLayer.Overlay` with the namespace `axiom-polkit` (named for the prompt it began as: the layer rules and their recorded test cases know it so; [layer stacking](generated/layers.md)). One window per screen; the card is on the request's screen only.

### Hot corners
In managed mode niri's own corner is always off, so a corner exists only where axiom sets one.

### The surface registry
- Which monitors a surface is built on (`General.screensFor`) and which instance answers a shortcut or IPC call (`ShellManager.isTarget`): [services.md](services.md) › Targeting and › Invariants.
- A surface on `"all"` monitors acts as one: a `SurfaceGroup` per instance opens and closes the others with it (`SurfaceManager.surfaceShown`), and the launcher's instances share `LauncherManager.text`.
- `SurfaceManager` holds what the shown surfaces report (the members are in its purpose comment). Grab partners are the bars and their popouts, which a full-screen surface's focus grab lets input through to. Border openings are surfaces joined to the border's inner stroke, which leaves it open under them.
- A surface stepping aside is for a prompt axiom doesn't draw (another polkit agent's window, a file picker, which opens under the Overlay layer). While one is out, the overlay and the onboarder stay mapped, so their pages and state survive, and hide their content, take no input or keys and drop their backdrop. The overlay's grab is off until the last owner ends it.

### The workspace overview
- `surfaces/workspaces/`, laid out by the pure `WorkspaceGeometry` (what a board shows: its and `OverviewGrid`'s purpose comments). Every backend's windows come in global coordinates past `reserved` (niri's too, `NiriState.windows`), so it has one rule and no compositor branch.

### The window switcher
- Alt+Tab: `WindowSwitcher` shows `SwitcherStrip` in an `EdgePopout`. Who holds its keys is `WindowSwitcherManager`'s purpose comment (Hyprland's submap, `render.SwitcherLua`; sway and niri, the daemon's `keyhold`); niri's own switcher is `niriWriter.parts`'s.

## Invariants

### Screen layouts
- A desktop module with a text field and no `x-keyboard` fails `check_structure`: the desktop takes keys on demand, only while a module that wants them is showing, so a field that never declared it would show and never type.
- Host filtering is the security boundary of the greeter's bundle: validation accepts any module in a `ScreenLayout`, the bundle's folder is writable by any of the user's programs, and only the filter stops a hand-made bundle from putting a launcher on the login screen.
- A real lock shows only the saved layout. Unsaved drafts never reach a real lock, because a draft that is half-edited or broken would be the screen the user has to unlock from.
- A broken layout can never lock anyone out. Each lock surface's `Password` module reports itself through `SurfaceManager.reportRequiredField` under a key from `newSurfaceKey`, never reused, so a surface torn down late can't clear a new one's report. A surface whose key has no report shows a `PasswordField` of its own on a `Surface { tone: "page" }`. Lock surfaces use only `Surface` and Style roles, no `AttachedSurface`, shadow or `*Config` the greeter's bundle lacks, because the lock-on-start budget has no room for them.

### Lock screen
- `lock.state` only informs, and the `lockscreen` IPC target takes no function but `lock`: nothing outside the shell can unlock. `tests/scripts/test_scripts.py` › `OnlyPamUnlocks` reads the QML for every other way out, and nothing on a lock surface runs commands.

### Greeter
- The greeter's own `axiom` is reachable only through a whitelist of calls the login screen's modules need, and owns no config, lock, idle or compositor layer. Any other call is `unavailable`, as with no axiom at all, so nothing of the session's daemon is reachable from the login screen.

### Docks
- Hidden-from-dock window rules apply at each place through `shownIn`, and the intellihide still counts them: coverage is the windows' geometry, not what the dock shows.
- A dock put away keeps its zone if it reserves one, and its edge trigger stays mapped, with no input (`takesInput` false). Unmapping it would delete the trigger's window and make it again each time an overlay opens or a popout covers the dock.

### Launcher
- A keystroke searches the apps once: the text's calculator, app and window rows are kept, and a files result only adds the files and the web row again. Frecency is the one `Search.useBonus` that apps, commands and emoji share.

### Modal surfaces
- `SurfaceManager.modalShown` says a modal is up. While it is true, time stops for whatever could close or cover it: the toasts', popouts', OSD's and dock's close timers wait and restart from their full time, an auto-hiding bar that is out is held, new windows on its output and layer wait to show, and popup windows hide. A grab's `exclusive` is off meanwhile so the modal gets the keyboard. A modal's own timers (the monitor prompt's countdown, the power menu's confirm timeout) run.
- A request the system starts is a prompt here; a form the user opens by clicking in a menu stays in its row.

### Onboarding
- The onboarder applies as you go. Only the compositor mode waits for Finish, since changing it moves the whole session.
- Its text names no compositor's tools: "any idle daemon you start yourself", "any other agent you run", and `axiom lock` as the command your own idle daemon locks with.
- Nothing restarts the portal while a share runs: the Recommended setup defers that step (`ScreenShareManager.shareActive`) and says "A share running now stops" on the card, with a Restart button for when the user chooses.

## Decisions
- Nothing under the lock reloads the shell, and new code never calls `Quickshell.reload` itself. Quickshell 0.3's `WlSessionLock` hands its lock to the reloaded generation but builds that generation's lock surfaces anew while the old ones still stand, and a second lock surface for an output is a protocol error on niri and sway that ends qs and leaves nothing to unlock with. So `Lockscreen.qml` turns `Quickshell.watchFiles` off while locked (a saved file loads at the next save after unlocking), and explicit reloads (`/reload`, an auto self-update) go through `LockManager.reload()`, which waits for the unlock. The log still shows `Session lock object was destroyed without unlocking` as the old generation goes, even on a reload that worked.
- A screenshot over several monitors is cropped into pieces that the daemon stitches (`screenshot.stitch`), never encoded in the shell: the GUI thread never encodes, so each picker saves its piece as an uncompressed BMP and the daemon lays them out and writes the PNG. The capture ends when its pieces are written, so `busy` does not cover the save and the next capture never waits; saves queue and run one at a time.
- Where the backend leaves out `CompositorManager.supports.outputCapture` (niri), the picker shows grim's picture of each screen, not a `ScreencopyView`: Quickshell's wlr-screencopy capture binds a `wl_output` of its own that Qt takes for a screen, and the shell then crashes the next time a surface leaves or enters an output (at once with a popout open, which unmaps as the picker opens).

## Engines and patterns
- Screen-layout fitting is one engine for the lock screen, the greeter and the desktop: `qml/components/surfaces/screenlayout/ScreenLayoutView.qml` fits the modules to each screen through `GridPlacement.screenArrangement`. Whole units fit the screen at the card size, each count rounded down to an even one so the centre falls between units, and each group of modules that touch moves to the new grid keeping to its nearest side, so corners stay corners on a wider screen. When that leaves modules overlapping or off the grid the cards shrink a step at a time until they fit. A host adds no fitting of its own.

## Known gaps
- On niri the screenshot picker's frame comes from grim, and the `grimFrames` path goes when Quickshell's wlr screencopy no longer binds its own `wl_output`: niri can then declare `outputCapture` and the key can go.

## Testing
- Seeing a page or surface live: [testing](testing.md) › Seeing a page or surface.
- Greeter: look at it in a window with `AXIOM_GREETER_WINDOWED=1 AXIOM_COMPOSITOR=none axiom greeter --tree "$PWD" --dir <scratch>`, with a scratch `XDG_RUNTIME_DIR` and `WAYLAND_DISPLAY` as an absolute path; qs started without it has no axiom and runs no command.
- Launcher: `axiom ipc appLauncher search "<text>"`, then a screenshot; the launcher takes keyboard focus, so anything typed meanwhile lands in its field.
- Lock screen: look at it through `LockManager.editor.startPreview()` from a temporary `IpcTarget` in `qml/shell.qml`, with demo layouts on the draft only, then `resetChanges`; never lock for real, since only you can type the password back in.
- Onboarding: `axiom ipc onboarding goTo <n>` jumps to a step, so the real config.json is never deleted to see it again.
- Polkit: trigger a prompt with `sh -c 'pkexec true' &`, because pkexec refuses when its parent has exited.
- Polkit: cancel it with `pkill -x pkexec`.
- Screen share: `axiom ipc screenshare test` shows the picker live (nothing is shared); end to end in a nested shell, run its `axiom` with `AXIOM_SOCKET=<nested socket>` and `XDPH_OUTPUT_SHARING_LIST='<len>:<name>:0:0:<w>:<h>;'`, and answer with `axiom --socket <nested socket> ipc screenshare share`.
- Screen share: only the Screen sharing card's Apply and Restart touch the real portal, on a click; test the hookup on scratch folders. The portal half is in [backend](backend.md) › Model.
