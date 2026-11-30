# Backend

## Purpose
The `axiom` binary (`backend/`): the parent process of the shell (`axiom run`) and of the login screen (`axiom greeter`), the owner of config.json and of the command line. A package's comment says what it does; this page holds what crosses packages. Every method, push and topic is in the generated `docs/dev/generated/rpc-shapes.json`, not here.

## Model

### Writable or read-only
- Whether the config may be written is the daemon's (`compatible`, with dev mode's exception `aheadReason`, in `daemon/daemon.go`), told to the shell in the hello and each `daemon.state`; the shell's notice is `BackendManager.incompatible`.

### Dev mode
- Dev mode runs a dev tree on its own build and its own config, switched while axiom runs: its model is `daemon/dev.go`'s file comment, the session start and the boot guard before every exec `devstart.go`'s, the two configs `devsync.go`'s.
- The shell's side is `DevManager`, read by Settings › Development and the `DevMode` bar widget.

### Re-exec
- A re-exec hands the locks, the socket, the shell and its commands to the next image: what it carries is `handoff`'s comments (`daemon/reexec.go`), why no child inherits a lock (close-on-exec only under ForkLock) the comment in `Daemon.reexec`, and how `Run` takes an adopted shell back (locked when it was, its supervisor before the socket serves) its comments in `daemon/daemon.go`.

### Channels and sessions
- Six channels connect the shell and the daemon: the environment the shell starts with (`shellEnv`, read by `Paths`); the runtime files in `$XDG_RUNTIME_DIR/axiom/<display>/` (`config.json` and `config.schema.json`, which `ConfigManager` reads, and `compositor.json`, the daemon's own across re-execs, which the shell never reads); calls shell to daemon (`BackendManager.call`); pushes daemon to shell (`BackendManager.listen`); calls daemon to shell, `ipc.call` (`ipcroute`), which is how `axiom ipc <target> <fn>` reaches an `IpcTarget`; and the binary as a command (`Paths.toolBin`, `Paths.axiomBin`), for what needs no daemon and for the compositor's binds. `rpc`'s package comment has the wire.
- A session is `BackendManager`'s comments and `daemon/methods.go`'s: the hello and its refusal (`HelloParams.compatible`, `BackendManager._refused`), the calls sent again after a lost connection (`BackendManager.call`'s `repeatable`), and `daemon.closing` before a re-exec or a quit (`announceClosing`, `BackendManager._closing`).
- Who gets a push is its declaration's comment in `daemon/methods.go`: a hello topic's subscribers (the `topic*` constants), or only the connection that asked, as `exec.outputs`.

### Footprint
- Every change outside axiom's own folders is recorded by the package that makes it: Begin before, Done after (`Ledger.Begin`). The ledger's file, its lock and its order of undo are `footprint/footprint.go`'s.

### Session teardown
- What axiom leaves in a session (two records, `session/records.go`) is given back three ways: a clean stop (`Daemon.sessionTeardown`), the guard when the daemon dies without one (`axiom guard`, `session.RunGuard`), and a heal at the next fresh start (`Daemon.heal`). A re-exec does none of them and keeps its guard (`Daemon.startSession`).

### Screen sharing
- The portal backends ask the shell what to share through three paths, `xdg-desktop-portal-hyprland`'s picker binary, `xdg-desktop-portal-wlr`'s chooser command and axiom's own ScreenCast portal on niri (`screenshare`'s package comment). All three ask the daemon's broker (`screenshare.Broker`): `screenshare.pick` from the CLI, `Broker.Ask` from the portal. It pushes `screenshare.request` to the shell (topic `screenshare`), which answers with `screenshare.answer`.

### Window rules
- The list's order is the priority (`WindowRules.rules`), and that one list serves two kinds of effect: `window` effects are the compositor's config's, written by each backend's writer (`render/windowrules.go`, lowest priority first), and `shell` effects are axiom's own, held by the engine (`windowrules/engine`, published as `windowRules.state` and read by `WindowRulesManager`). The built-in switches sit below the user's rules (`windowrules/builtin.go`).

## Invariants
- Each security rule is its home's comment: a connection's peer must be the same user (`rpc.SamePeerUser`), and a hello as the shell must come from the shell axiom runs (`Daemon.isShell`); the runtime folder (`xdg.PrivateDir`, `xdg.RuntimeRoot`), the lock before a stale socket goes (`rpc.Listen`), writes (`fsx`), received descriptors (`unixmsg`), a command's environment and secrets (`command`), other processes (`procinfo`), and the lock screen's one way out ([surfaces](surfaces.md) › Invariants).
- A call meets one of three guards: shell only, writable, lock only. Shell only (`fromShell`) guards each method that reads or changes what is the user's: the clipboard, files, devices, clock and account, the session's processes, the compositor's config, IPC targets and the lock's state. Writable (`Daemon.writable`) is config writes, the `share.*` and `saved.restore` applies and the binds' commit, refused `incompatible`. Lock only is `ipc.call`'s `lockscreen` target (the lock screen's one way out, above).
- Bump `protocol` (`qml/config/json/backend.json`, whose comment says when) before saving the QML that speaks the new one: the shell reads the file for each hello (`BackendManager._protocol`), so QML saved first reloads into a shell the old daemon still accepts. A new method, push or topic needs no bump: an older peer never calls or hears it. A client newer than the daemon is `Daemon.upgradeTarget`'s.
- Machine setters are shell-only: setters `fromShell`, interactive authorization on the AccountsService ones (polkit asks through axiom's agent when the rules want it); a refusal is `refused`.
- Window rule problems come from Go only (`windowrules.Validate`), and there is no preview: `WindowRules` is not in `CompositorConfigManager._layerSections`. The rest is `WindowRulesEditor`'s comment.

## Decisions
- Hide from is decided once in Go (`holds.hideFrom`) and applied through `WindowRulesManager.shownIn` (`HideFromHold.shown`), not in `CompositorManager`: that would make a singleton cycle through the editor, and `CompositorManager.windows` has users that must see every window (`windowsCover`).
- The night light warms the screens by the color transform, gamma ramps or `wlsunset`, and the choice follows the globals the daemon bound (`wayland.state`'s `nightLight`), not the compositor, since one compositor offers different globals in different sessions: a nested niri offers neither, a niri on a TTY offers gamma control and gets it with no change.
- Pipewire (`AudioManager`, `PrivacyManager`) and PAM (`AuthManager`) stay in Quickshell, with no move to the daemon scheduled: they are native libraries, and the daemon is pure Go (`CGO_ENABLED=0`).

## Engines and patterns
- A new piece of the daemon is a `part` (`daemon/tasks.go`; copy-from `daemon/idle.go`, the `go-seam` family's `part` in `scripts/patterns.json`): it goes in `Run`'s parts and its methods in `methodSets` (`daemon/contract.go`); its goroutines go through `tasks.Go`, and work that mustn't overlap itself is a `kicker`.
- The window rules engine (`windowrules/engine/engine.go`) decides the shell effects for every compositor alike: its package comment says what it sees, its stages are the file's comments.
- A D-Bus follower (`udisks`, `bluez`, `nmvpn`) reads `GetManagedObjects` once, one subscription for every signal after it, so they arrive in order, and resyncs when the service restarts or the bus reconnects (`NameOwnerChanged`).
- A polled topic is a `topics.Source` (listed in `daemon/topics.go`), a push an `rpc.Push` declared in `daemon/methods.go`: [the service recipe](../recipes/service.md).

## Testing
- Shared fixtures, container tests, and what a test runs on instead of your live session (self-update, idle, the greeter): [testing](testing.md) › Shared fixtures, › Container tests and › Unsafe against your live session.
- Self-update's tests run on scratch clones (`selfupdate`'s: an upstream and its clone in a temp dir), and `TestReplaceInstalled` (`daemon`) on a served release and a fake go.
- The night light on niri: a nested or headless compositor has no real outputs and can lack the protocols tied to them, so check niri's gamma and output power on a real session before relying on their absence.
