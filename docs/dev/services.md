# Services

## Purpose
`qml/services/` holds one singleton per domain, owning that domain's state and side effects; UI reads them and never runs a process, file or timer of its own.
This doc holds what spans services: the one catalogue of actions, which monitor answers, how secrets stay out of QML, and where the platform boundary sits.

## Model

### Actions
- Every one-tap thing the shell does (Wi-Fi, Bluetooth, the VPN, do not disturb, caffeine, night light, dark mode, the mutes, a recording, the session actions, opening a surface, …) is one action of one catalogue, offered in many places and run the same way from each.
- Its definition is a row of the keybind table (`backend/internal/compositor/actions/table.json`): its IPC call, label, section, icon, open/close calls and argument kind. The daemon sends the table to the shell, so the Go writers, the Keybinds page and every UI read one list. Until the daemon's hello the table is null: icons are `keyboard` and a run is logged as impossible.
- Its state is `ActionsManager`'s: `available(id)` (whatever it needs is here: a device, a tool, a compositor capability; it reads no on/off state, so a list of the actions shown can be a Repeater's model), `info(id)` (`{ active, status, icon }`, from its service), `label(id)` and `destructive(id)` (log out, restart, shut down).
- Its run is `ActionsManager.run(id, { call, argument, fromScreen })`. `fromScreen` marks the change as the pointer's first, so an OSD stays shut for it unless `OSD.onScreenChanges`. Then `ShellManager.runAction` makes the IPC call its keybind would and runs it in place (`BackendManager.callLocal`: the same checks as `axiom ipc`, with no round trip), so a tile, the OSD, a command, a key and a hot corner run the same IPC function. The session actions go to `SessionManager.sessionAction` instead, so lock works with a locker of the user's own.
- Offered in: keybinds (all of the table's, run by the compositor through `axiom ipc`); hot corners (the table's less what a stray pointer mustn't fire: losing state, moving a window, restart and shut down; not marked as the pointer's, so lock works with a locker of the user's own); QuickActions tiles and the Button bar widget (every action that takes no argument, plus the module's or widget's own; destructive ones ask for a second click); OSD status icons (each OSD system's definition names the action its tile's click runs; `ActionsManager` keeps no list of them); launcher commands (not marked: typed, and the launcher closes); bar widgets' clicks and the modules' own controls.
- `x-axiomActions` fills an action field's enum from the table at schema build time. Adding an action: [service recipe](../recipes/service.md) › Steps.

### Targeting
- Every surface placed on monitors has a `screen`: a `ScreenTarget`, `{ mode, names }`. `General.screen` is the default the others inherit, and `ShellManager.modeFor(target)` resolves `inherit`. Surfaces are built on `General.screensFor(target)`.
- `General.primaryMonitor` is the configured monitor while it is connected, else (unset or unplugged) the first screen: surfaces, targets, the lock screen's wallpaper and a strip on the primary monitor use it, and the daemon falls back the same way. `General.configuredPrimary` is the configured one even while unplugged (unset: the first screen): what the Monitors page marks, what orders the workspace blocks (so an unplug doesn't move a block) and what decides whether a wallpaper set is also the fallback one.

### Notifications
- A notification's `key` is held by one entry at a time: a newer one with it replaces the entry (and closes its toast) instead of piling up.
- The shell's own notifications go through `NotificationManager.sendNotification`, which asks the daemon (`notify.send`) to send them over the session bus, so the shell's own server shows them like any other; `axiom notify` sends through the same call. A silent one is filed by the shell, never sent over D-Bus.
- An event an OSD may show goes through `announce(system, key, notify, summary, body, opts)`, which routes it to the OSD's card (filed silently), a notification or nothing.
- Do not disturb is on when the user's own switch (`manual`) is, or a window rule holds it and the user hasn't turned it off since. The schedule sets only `manual`.

### Input sources
- One list, input sources, holds the keyboard layouts and the input method engines (fcitx5's, ibus's); axiom owns it, and every surface (bar, popout, OSD, module, keybinds, IPC, settings) reads it through `InputSourceManager`, so no surface can disagree with another. The engines count only while `Input.keyboard.method.enabled` is on; its pushes follow the saved switch (`InputConfig.saved*`). The member comments of `InputSourceManager` and `InputConfig` hold the rest.

## Invariants
- A UI file never calls an action's service toggle or setter, or `ShellManager.runAction`, directly: `check_structure` fails it. A call that must stay marks its line `// allowed: <reason>`; the bar widgets that also run on the lock screen do, because there `x-lockActions` cover their service calls and not `ActionsManager`.
- No secret is ever read back into QML. axiom keeps and reads them (package `secrets`); the only secret QML holds is what the user types into a key or password field, sent once to `secrets.set`.
- A secret never goes through the settings draft, and never into config.json: no migration step pulls one out of the file.
- A service polled by the daemon builds its request in one binding, with the interval inside it, read from config or the consumers' requests only there: never an interval of its own beside it, since a half-evaluated binding subscribed with `interval: 0` just before the right request.
- Only the instance on `targetFor(target)` answers a shortcut, IPC call or OSD event (`isTarget(screen, target)`), and its IPC handlers are `enabled` on that instance only, since a target name can have one handler.
- In "focused" and "all" the target is the focused monitor, or the primary one while the compositor still names a monitor that's gone: `CompositorManager.focusedOrPrimary`, which everything opening "on the focused monitor" reads. A target is always a connected monitor, so an unplug never leaves a lock screen without its password field, nor the window switcher nowhere.
- One opener: `DefaultAppsManager.open` opens what the shell shows the user (a notification's link, a screenshot, the wallpaper and config folders, a drive, a found file) in their default app, never `xdg-open` (the keybinds fall back to it only when the installed binary predates `axiom open`).
- Every text copy goes through `ClipboardManager.copyText` (a screenshot through `copyFile`), so it works with the history off.
- Calendar event titles are plain text, never styled: they are anyone's (a subscribed feed's), so styled text could load a remote image; and nothing calendar runs in the greeter (Calendar and Agenda leave `lockscreen` and `greeter` out of `x-hosts`).
- `{tree}` filled at run time in a custom widget's command (`CustomWidgetsManager._expand`, `CustomWidgetData.fillCommand`), so config never holds an install path and a dev or nested tree runs its own copy.
- Nothing imports `Quickshell.Bluetooth` (`check_structure`): the daemon is the one BlueZ client, and `BluetoothManager` reads its `bluetooth` topic.
- The todo list is user content, not config: never exported, imported or snapshotted, kept under XDG data (`TodoManager.path`).

## Decisions
- Axiom draws no picker of its own: a file or folder is asked of the desktop's (the portal's FileChooser, else zenity or kdialog), through `FilePickerManager`, one at a time.
- Apps the shell starts go through `CommandManager.runDetached`, never `DesktopEntry.execute()`, which would make them qs's children and so keep them off transparent huge pages, which the shell runs without.
- The split of notifications: status that nobody waits on is silent, what needs attention alerts, and answers to what was just done are OSD cards or toasts that aren't kept (`ShellManager.confirm` / `refuse`).
- The platform boundary: Quickshell APIs are for Wayland (windows, screens, layers, focus, the session lock, capture, blur) and for running the QML; system data, compositor IPC, files and processes are the daemon's. `scripts/quickshell-exceptions.json` lists each file that may use one with its reason, and `check_structure` `quickshell-use` refuses any other use; the baselined ones shrink as side effects move to the daemon. `CommandManager`, `FileManager` and `StateManager` are the funnels that let each switch to the daemon in one place.
- The candidate window stays the input method's: it must sit at the text cursor, which only input-method-v2's popup surface gives on all three compositors, and drawing it from axiom (kimpanel) would put a layer-shell window at a guessed spot and break per-engine features. The rest is themed by the fcitx5 and gtk theme integrations (`backend/internal/theme/integrations/table.go`).
- A todo's fields are a CalDAV VTODO's (`TodoItems`), so a later sync maps them one to one; two-way task sync (servers differ, offline edits, subtasks, repeating tasks) is not done and is its own job, since the calendar sync reads only VEVENTs.

## Engines and patterns
- A daemon-state service (`DrivesManager`, `BluetoothManager`) does get after each hello, then state: `X.get` after each hello, then `X.state` on every change.
- A feature whose widgets share settings (Weather, Markets, Tailscale, ClaudeUsage) holds them in its top-level section: the section holds what every widget shares, a widget or module only which of its symbols it shows and how.

### Polled data
A service with a poll keeps no Timer of its own: consumers acquire and release it, reference-counted through an `OwnerRegistry` (identical re-registrations are no-ops). A service whose side effect moved to the daemon hands the merged request to `BackendManager.acquire(topic, request)` while it has consumers and fills its properties from the topic's push.

### Custom widgets
A custom widget is a script drawn as a bar widget, its popout and a module: one definition, script runs once for all of them, in `CustomWidgets.items` (`CustomWidgetsManager`). [config](config.md) › Schema holds the element kinds.

## Testing
Seeing a service's behaviour live, its log and its reloads: [testing.md](testing.md) › Reloads and logs.
