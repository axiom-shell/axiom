# Developer docs

How every service and surface of axiom works. Read the area's doc (› Areas) before changing the area. One fact has one home: docs link to it rather than restate it. Root docs: [testing.md](testing.md) (checks, logs, the live shell), [qml-pitfalls.md](qml-pitfalls.md) (read before writing QML), [packaging.md](packaging.md) (install.sh, the packages); recipes for each recurring change: [../recipes/](../recipes/). Coding agents: [CLAUDE.md](../../CLAUDE.md).

## Layering

Dependencies point one way: pure helpers (`qml/components/methods/`) at the bottom, then the data owners (`ConfigManager`, `ThemeManager`, `I18n`), the config readers, the services (which own every side effect: processes, dispatches, file writes, polling), and the UI on top. A lower layer never reads a higher one; [services.md](services.md) and [config.md](config.md) have the detail. Side effects are moving into the Go daemon: the shell's services run commands, read files and keep state through `CommandManager`, `FileManager` and `StateManager`, which ask the `axiom` binary ([backend](backend/README.md)).

## Layout

The tree itself is `generated/files.md` (grep it). Where a file goes:

- A file lives in the folder of the one domain that owns what it decides, meaning the domain whose rules change when the file changes. A file several domains use lives in the narrowest folder that holds all of its users:
  - one module → `content/<Type>/`
  - several modules → `content/parts/`
  - one page → `views/<Type>/`
  - several pages → `views/base/`
  - one stack → `surfaces/<stack>/`
  - two or more stacks → `hosts/<kind>/`
  - two or more areas → `reusable/`
- Pure code lives only under `qml/components/methods/`: `methods/<engine>/` for an engine, `methods/<domain>/` for a domain's other pure helpers, and the root only for generic helpers (they own no domain concept) that two or more domains use.
- One job per folder: a folder name says what its files are.
- `qml/shell/` holds only wiring: Variants over `General.screensFor(…)` that build a surface's window or a shared host.
- A plug-in root (`content/`, `views/`) holds `<Type>/` folders plus the lowercase shared folders `base/` (the kind's bases) and `parts/` (what the types share).
- `qml/services/`, one job per folder: `core/` plumbing and data owners (backend calls, commands, files, state, config, themes, secrets); `compositor/` the compositor contract, its backends, keybinds, monitors, layers and window rules; `session/` login, lock, idle, the greeter, accounts, polkit, onboarding; `system/` the machine (audio, battery, Bluetooth, brightness, networking, notifications, time, drives, updates); `ui/` the state of the shell's own surfaces (bars, popouts, menus, the overlay, the launcher, wallpaper, settings, editors); `apps/` what the user runs in it (calendar, chat, notes, todo, markets, screenshots, file search).
- Other top-level folders: `data/` runtime files that aren't QML (custom-widgets, greeter, templates, examples); `backend/` the axiom binary (Go); `scripts/` dev tooling only (the checks, generators, `scripts/dev/`); `tests/` qmltestrunner tests, fixtures, `tests/scripts/`; `docs/` user docs, `dev/` developer docs, `recipes/`; `packaging/` the AUR packages (install.sh stays at the root).
- Imports use the `qs.` namespace (`import qs.services.core`); no qmldir files. Every file starts with `pragma ComponentBehavior: Bound` or `pragma Singleton` (`check_structure`).
- Types are loaded by name (under `qml/components/`): `bar/widgets/<type>/<type>.qml`, `content/<Name>/<Name>.qml`, `views/<type>/<type>.qml`; a new one is the file plus its `schema.yaml` beside it (config.md › Model).

## Naming

Rules and their statements: `scripts/check_names.py` `RULES`, not restated here. Folder names: `scripts/check_structure.py` `folder-case`.

- One concept, one name; one name, one type and one meaning.
- Qt's word and spelling where Qt has one (`visible`, `enabled`, `running`, `center`, `color`); the config word over a code synonym.
- A name that crosses to Go keeps Go's spelling at the crossing.
- A name says the job; where two are equally clear, the one with more sites stays.
- Services `*Manager` (`EngineTrace`, a registry that owns no domain, is the one singleton service without the suffix), the non-singleton parts beside them named for what they are (`ConfigDraft`, `OwnerRegistry`, `DeadlineTicker`); readers per section, `Config`-suffixed where the name is a type (`OSDConfig`), and one exposing the saved config says so (`BarsConfig.savedBars`); hosts say what they host (`BarWidgetHost`, `OverlaySlot`); content by module type or popout name; Qt control stand-ins `Styled*`; composites named for what they are.
- A surface window gets a `Window` suffix when its shell entry shares the name (`qml/shell/PowerMenu` → `PowerMenuWindow`). Root ids are `root`. Bar widget and content names may overlap, but no file may see both.
- Tests: `tests/tst_<Stem>.qml` tests that stem. Scripts: `check_<what>.py|sh`, `gen_<what>.py`.
- Docs: kebab-case file names; an area doc is a flat file under `docs/dev/` named for its area, and an area without one is still in the folder docs › Areas names.

## Areas

One row per area doc and the folders it covers. A row without a link names an area doc not written yet; the folder docs listed under "today" still hold it.

| Area doc | Folders |
|---|---|
| [config.md](config.md) | `qml/config/`, `qml/config/schema/`, `backend/internal/config/`, `backend/internal/schema/`, `backend/internal/saved/` |
| [services.md](services.md) | `qml/services/` |
| [ui.md](ui.md) | `qml/components/reusable/`, `qml/components/forms/`, `qml/components/views/Settings/`, `qml/config/i18n/`, `qml/assets/` |
| [engines.md](engines.md) | `qml/components/methods/`, `tests/enginerows/` |
| [bar.md](bar.md) | `qml/components/bar/`, `qml/components/views/BarEditor/` |
| [popouts.md](popouts.md) | `qml/components/hosts/popout/`, `qml/components/surfaces/menu/` |
| overlay.md | `qml/components/hosts/overlay/`, `qml/components/content/`, `qml/components/views/` except `Settings/` and `BarEditor/`; today `docs/dev/overlay/`, `docs/dev/menus/editing-submenus.md` |
| osd.md | `qml/components/surfaces/osd/`; today `docs/dev/features/osd.md` |
| surfaces.md | `qml/components/surfaces/`, `qml/shell/`; today `docs/dev/features/`, `docs/dev/core/shell-manager-targeting.md` |
| compositor.md | `qml/services/compositor/`, `qml/components/hosts/window/`, `backend/internal/compositor/`; today `docs/dev/compositor/`, `docs/dev/hyprland/` |
| theming.md | `qml/config/themes/`, `data/templates/`; today `docs/dev/theming/` |
| backend.md | `backend/`; today `docs/dev/backend/` |

## Generated

(`scripts/gen_docs.py`, run by `scripts/generate.sh`; built, never committed)

| Page | What | Built from |
|---|---|---|
| [generated/config-usage.md](generated/config-usage.md) | every setting with the reader member that exposes it and the files that use it (the daemon's too: `x-compositor`, or its Go reading the key by name); a setting nobody reads, or a reader member with no user, fails `gen_docs.py` | the schema, the readers in `qml/config/`, a name search of the shell |
| [generated/files.md](generated/files.md) | every QML file, Go package and script with its purpose comment; long: grep it | the QML files, `backend/`, `scripts/` |
| [generated/shared-ui-pieces.md](generated/shared-ui-pieces.md) | the shared pieces of `reusable/`, `forms/`, `views/base/` and `content/parts/` with their whole purpose comments (reuse one before writing a new piece) | the QML files |
| [generated/ipc.md](generated/ipc.md) | every IPC target and its functions | the `IpcTarget`s |
| [generated/layers.md](generated/layers.md) | every layer namespace's `order` and why | `LayerStack.layers` |
| [generated/engine-manifest.md](generated/engine-manifest.md) | every engine `scripts/engines.json` lists, its edit points, rules tables and stage graph | the manifest and the engine files |
| `generated/rpc-shapes.json` | the daemon's methods, pushes and topics with their fields (`gen_docs.py` fails when the shell disagrees) | the daemon's registry (`backend/tools/rpcshapes`) |
