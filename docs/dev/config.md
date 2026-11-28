# Config

## Purpose
config.json is owned by the axiom binary; the shell reads it through `ConfigManager`, edits it through drafts and writes it only by sending ops back.
The schema YAML is the source of truth: shape, defaults, the generated settings page, and what a shared file may carry.
This doc holds what spans those files: ownership, the file layout, the annotations' long forms, sharing and the editor family.

## Model

### Ownership and flow
- The binary is the shell's parent (`axiom run`) and owns config.json; the shell never reads or writes the file. At its start axiom loads it (converting an older file), writes the result as a snapshot and hands the shell its path (`$AXIOM_CONFIG`) and the schema it built (`$AXIOM_SCHEMA`). `ConfigManager` parses both at creation, so `config` is migrated and filled before any reader binds.
- axiom watches the file. An outside edit that loads is pushed (`config.changed`, carrying the ops from the revision before) and applied to `config`; when it doesn't follow the revision the shell has (one missed, a re-exec) the config is read again (`config.get`). One that doesn't load sets `savesBlocked` and the shell keeps the last good config.
- An outside edit never changes an `x-takeover` setting: the value in effect stays, the change is logged as ignored and the file is written back with the held value. A hand edit, a sync tool or a backup copied over config.json can't release a managed compositor config; only the setting's own card changes it.
- While a re-exec'd axiom runs on the defaults (it refused a newer file), the shell keeps the config it had and applies no push until `config.state` says axiom left the defaults.
- `schema.changed` (dev mode, after a YAML edit) reads the schema again, and `BackendManager` says its hash in the next hello. A refused hello (the binary and the files disagree) fails every queued call and those after it, rather than holding them.
- Every write path (`commit`, `setTheme`, `setWallpaper(s)`) fills defaults, applies the result at once and sends what differs from the running config as path ops (`config.set`: a set per changed value, a list whole, a delete per key gone). The running config is that save applied to the old one, so sections the save leaves alone stay the same objects and no reader of one re-runs.
- The shell doesn't validate: axiom does, and if it refuses (also when the file holds an outside edit not read yet), the running config is read back from it and `saveRefused` follows. A `ConfigDraft` whose `saved` is what was refused sets `saved` from the config read back, so its edits show unsaved again, and live again (its `refused` signal).
- A service reads config through a reader property, never `ConfigManager.live.<Section>.<key>` inline in a binding: the reader property re-evaluates on every commit but notifies only when its value object changed.

### Previews
- `ConfigManager.previews` holds unsaved edits by dotted key path, shown live without being part of `config`; `live` is `config` with them laid over it, and readers read `live`. Other saves and axiom's pushes don't touch them, and a save never carries another page's unsaved edit, because it starts from `config`.
- An editor previews its whole section (the bar editor previews `Bars` while dirty). The settings page previews each setting it changed, cleared when the draft loads again on Save or Reset, except takeover settings (`x-applyOnSave` or `x-takeover`), which wait for Save because their effect is a takeover.

### Where files live
The tree is read-only to the shell (a package installs it where it can't write). Everything axiom writes is in the XDG folders, resolved once by `DataDirs.xdg` and handed out by `Paths`:

| What | Where | `Paths` |
|---|---|---|
| config.json, `saved/` | `$XDG_CONFIG_HOME/axiom/` | `userConfigPath` |
| The dev config (dev mode only; `saved/` stays shared) | `$XDG_CONFIG_HOME/axiom/dev/config.json` | `DevManager.configPath` |
| `StateManager` files (launcher, look, editors, onboarding, settings, clipboard pins, …) | `$XDG_STATE_HOME/axiom/ui/` (0700) | `statePath` |
| Secrets, chats, notification history, calendar cache, generated hypridle/Hyprland configs, integration outputs | `$XDG_STATE_HOME/axiom/` | `userStatePath` |
| Themes generated from the wallpaper (`generated/<name>`) | `$XDG_STATE_HOME/axiom/themes/` | `generatedThemesPath`, `themeFile(name)` |
| Palettes community setups brought (`community/<id>`) | `$XDG_DATA_HOME/axiom/themes/` | `communityThemesPath`, `themeFile(name)` |
| The default notes folder | `$XDG_DATA_HOME/axiom/notes/` | `defaultNotesPath` |
| What can be downloaded again (the community catalog, thumbnails, screenshots) | `$XDG_CACHE_HOME/axiom/` | `communityCachePath` (`community/`) |

### Schema
- The YAML under `qml/config/schema/` is read strictly: no anchors, aliases, merge keys or tags; quote `on`/`off`/`yes`/`no`, which YAML 1.1 reads as booleans; write `null` out. Every key of a node is a draft-07 keyword the validators read or an annotation registered in `qml/config/schema/annotations.yaml`, so a typo fails the build with its file and line.
- A list of objects with declared `properties` (one the generic settings list draws) may require only fields with a `default`, plus `id` (an `ItemId`, which has none: a new item gets one free in its list), so the list's + never adds an item the config refuses. The build refuses any other.
- A schema reaches QML as a map whose keys come out sorted, so order always comes from `x-order`. A `$ref` may carry keys beside it (`default`, `title`, …) that override the definition's. `oneOf`s (bar widgets, overlay views and modules) are discriminated by `type`.
- A `pattern` is RE2, read as JS reads it: the binary widens `\s`/`\S` to JS's Unicode whitespace and refuses a `\S` inside a character class.
- `x-inherit: "<path>"`: the setting may be `null`, and is by default, meaning the value at that dotted path. On a `$ref` the build makes an inheriting copy of the definition (every leaf `null`, inheriting from `<path>.<key>`). Validation lets the `null` through; the form shows "Follows … until set", and readers resolve it in one place.
- Build-time keys never reach the built schema: `x-inline: true` copies a definition into each use; `x-properties` beside a `$ref` makes a copy with its properties adjusted (a schema replaces or adds one, `null` removes one).
- A bar widget, overlay module or view type is a folder `<Type>/` holding `<Type>.qml`, `schema.yaml` and its private parts; the folder name is the type const, the one place a type's name is written. `axiom schema build` expands each `schema.yaml` over its kind's base (type, `id`, `required`, the kind's common keys), so a `schema.yaml` writes only what is particular to its type. A type folder never declares a section: a feature's shared settings stay a section under `qml/config/schema/sections/`.

### Conditions
One grammar for `x-showIf`, `x-enabledIf`, `x-enumShowIf` and `x-scopeIf`, implemented once in Go (`schema.Holds`) and once in `SchemaLayout` (`showIfHolds`), checked against shared fixtures.
- Form: `{ sibling: value | [values] | { not: value } | { notEmpty: true } | { includes: value } }`, every key holding; `anyOf: [conditions]` holds when one of them does.
- A key starting with `/` is a dotted path from the config root (`"/Workspaces.layout"`). `"/$supports.<capability>": true` reads `CompositorManager.supports` and `"/$compositor": "<kind>"` the running compositor; `check_structure` fails a capability no backend declares. `"/$distro"` reads the distribution family, `"/$dev"` and `"/$devOptions"` dev mode and the developer options, `"/$packaged"` whether this is a packaged install, `"/$clone"` whether the tree is a git clone.
- In a bar widget's options, `"$bar.<key>"` (no `/`) reads the look of the bar it sits on: a `BarStyle` key as that bar uses it, or a trait (`boxed`, `merged`, `underlined`, `ownColorShows`, `textColorShows`, `cellsFilled`) that is a function of the look. A widget's condition never lists styles: a new style is a trait record and every condition follows it. The `BarStyle` definition's own conditions do list them, on sibling keys, since the settings page has no `$bar` context.
- `x-showIf` on a whole section takes it out of its settings category when it fails.
- `x-enabledIf` keeps a failing field shown but greyed and not editable, with why above its description (`x-disabledNote`, or the compositor's reason). A `$` key reads the form's `context` (a bar widget's options have `$widget.opensOwnPopout`).
- `x-hintedIf` takes a compositor condition for a card the compositor might do with an upgrade: the row is hidden while it fails, unless the backend names an upgrade for it (SwayFX on plain sway), when it is greyed with that note; a card whose every row it hides goes too. It never says another compositor can.
- `x-enumShowIf` hides enum options whose condition fails (the current value stays listed; as tiles they are greyed instead). `x-keepsPlace` greys a failing field instead of hiding it, only in the Bar style block's forms, so it never moves under the pointer. `x-mustExist` shows an error under a picker whose value names no option or a disabled one; the value stays as it is.

### Controls
`x-control` picks how a field draws:
- `"slider"` or `"stepper"` overrides the integer choice below; `"readonly"` shows a string with a copy button.
- `"folder"`: a string with a Browse button opening the desktop's folder picker. It hands back `~/…`, so whatever reads the setting expands `~` (`Paths.expandHome`).
- `"search"`: a long option list (`timezones`) is typed into to filter it. `"icon"`: a field led by the icon itself, searching the bundled Material Symbols by name and tag; anything else typed or pasted (a Nerd Font glyph) is kept.
- `"tiles"`: a string enum as a wrapping row of equal tiles, every option shown, a failing `x-enumShowIf` greyed with why in a tooltip (`x-tileHint`). For a look choice a picture says best.
- `"toggle"`: a string enum of two or three values as a segmented track with a thumb that glides to the chosen one; a click on the row off the toggle cycles. For a choice that isn't on/off whose labels are short (about 15 characters each for two, 10 for three); longer ones, Hyprland's numeric enums, `x-takeover` fields and the monitor `mode` pickers stay dropdowns.
- Integers: a slider with a value box for 7–200 steps, else a stepper with ±10 buttons past 20 steps; steppers commit debounced, sliders on release. `x-unit` is shown after the value; the duration units `s`, `min`, `h`, `d` mean the value is stored in ms and shown in that unit, its default, bounds and `multipleOf` in ms.
- `x-auto: { value, start }`: a switch in front of an integer whose `value` (`null`) means automatic; turning it on stores `start`. Validation lets the `null` through and the number keeps the field's whole range.

### Compositor config (`x-compositor`)
A setting a compositor's config takes says how, per compositor: `x-compositor: { hyprland, sway, niri }`. The daemon collects a section's annotated fields (inside its objects too). A field is written, under a gated part, only while its `if` switch is on, else once changed from its default; a managed config writes every one.
- Every spec takes `key` (Hyprland's option path or a list of them; sway's command with `{}` for the value; niri's node path, its value the node's argument), `scale` (a factor for a value stored scaled), `if` (a boolean beside it, or a dotted path to one under the same object: written, default or not, only when it is on), `from` (the value is derived from the one stored: `xkbLayout`, `xkbVariant`) and `skip` (a value written as nothing, so the compositor's default stays). A list of specs instead of one writes several options.
- Hyprland (one value of a nested `hl.config({...})` table): `value` is `"int"` (a boolean as 0/1), `"not"` (negated), `"number"` (an enum of numbers written as strings) or `"color"` (a theme color as `rgba(hex + alpha)`); `device: <kind>` writes a per-device option for each device of that kind; `always: true` writes it even at the schema default, which other fields don't, so Hyprland's own default and the user's files stay in charge.
- sway: `value` is `"enabled"`, `"yesNo"`, `"enableDisable"` or `"raw"`, else the value is quoted as one argument; `map` renames an enum's values (one missing from it is left out); `configOnly: true` leaves it out of what is sent at runtime, for a command sway takes only from a config file.
- niri: a boolean is written both ways (`prefer-no-csd false`), so axiom's off wins over a user's own on. `value` is `"flag"` (the node alone when on), `"onOff"` (a child `on` or `off`), `"not"`, `"offFlag"` or `"float"` (written with a point).

### Sharing
Snapshots of the config, the shipped example setups and export/import carry only what `x-scope` says, so loading one never changes another machine setting, and never an `x-takeover` one. axiom does the work (package `saved` over the pure `share`); `SavedConfigsManager` calls it and keeps what the settings page shows.
- `x-scope` is inherited down the schema; the root is `machine`.
  - `look`: layout and style sections, theme, font, shape, motion, each surface's own sizing, compositor animations and decoration, cursor theme, theme schedule. Always carried.
  - `personal`: how big the UI is (`Interface.contentSize`, `cardSize`, `density`: a shared look keeps its proportions at your size), the workspace layout, preferences, binds, pins, the `CustomWidgets` section and every place a custom widget sits. Its own switch, off by default.
  - `commands`: anything that runs as you (every command field, exec and raw binds, idle listeners). Its own switch, off by default, warned.
  - `machine`: monitor names, wallpapers, accounts, paths, hardware, services, takeovers, and every section not marked. Never carried; a snapshot restores the wallpaper setup (`x-snapshot`) on the PC it was saved on.
- `x-scopeIf: { when, scope }` on an array's items gives an item its own scope by what it holds. `x-monitorRef` (`"off"` | `"drop"`) on a per-monitor part's monitor names: an export writes each monitor by its place (`#1` leftmost, `@primary`, `*` for all) and applying puts it on the user's monitor in that place; with none there the part is turned off or left out, so nothing piles up on the primary.
- The file is `{ "format": 2, "version": …, "meta": { "title", "description", "source"?, "kind"? }, …the sparse pick }`. `kind` says what a saved snapshot is for, and every decision about one reads it, never its name: `copy` (an applied example's, community setup's or the defaults', untouched: dropped once replaced) or none (the user's, never deleted unasked). Snapshots, exports and examples are one format, so any of them can be shared or imported as it is; a format-1 file is converted as config.json would be.
- Applying a file keeps the running config first (the active snapshot's edits are saved into it), replaces the config with the file's carried parts (takeovers kept) and saves the result as its own snapshot, made active. An untouched copy is deleted once something replaces it, so browsing examples leaves one copy.
- The community catalog is another repo (`axiom-shell/community-setups`) holding `setups/<id>/`: `setup.json`, `config.json` (an Export), a screenshot, optionally `theme.json` and a wallpaper. Its CI loads each setup with this binary (`axiom config share --places --json`) and refuses one holding anything dropped, so only the look is admitted. A setup is checked once against main, never again; a change to `x-scope` or the theme format changes what that repo accepts from its next submission on.
- Applying a shared file takes personal parts and commands off, with no confirm row, so even a setup that got past the CI can't bring a command. It also sets the wallpaper, when asked, as the fixed one on every monitor, and keeps `x-takeover` settings. The result is the snapshot `community-<id>`.
- `CommunityCatalog` (pure) parses the downloaded index: a malformed entry is dropped, `about` is made inert Markdown (raw HTML escaped, images become links), everything else is shown as plain text and only http(s) links open. Every download goes through the daemon's `community.fetch`, hash-checked and written atomically, to the cache, `communityThemesPath` or the wallpapers folder only.

## Invariants
- Names under `userStatePath` are kept: users' own configs point at several (the Hyprland include, the fzf/nvim/ncspot outputs). The greeter has its own folders and reads none of these.
- Data others installed (Wayland sessions, Hyprland's example config and wallpapers, cursor themes) is looked up in `Paths.dataSearchDirs`, never at a fixed `/usr/share` path: NixOS keeps nothing there. The binary's takeover does the same.
- One definition per concept: a concept used in two places is one `definitions/` entry reused by `$ref`, with sibling overrides where one use differs. Related keys are an object, not a prefix (`blur: { size, passes, … }`, a family's switch as its `enabled`).
- Collections are `<Section>.items`, and every item (also every bar widget and module) has a required, stable `id`, unique in its list. Ids are what editors, path ops, previews and import matching use; position never identifies anything.
- A value an item may take from its section is `null` by default (inherit); the key is still filled, and readers resolve it in one place.
- One unit per kind: durations are integer milliseconds, `x-unit` is what a form shows and types in, no key names its unit; enum values are lowerCamel. One screen-targeting shape, `ScreenTarget`, for everything that picks monitors (`names` is `machine` scope, `mode` is look).
- No UI or fetched state in config: what the user didn't choose (a calendar's server name or colour) lives in state files.
- The envelope is `{ "$schema", "format": 2, "version": N, … }`. `version` is the only migration counter; `format` names the file's grammar, so a reader refuses a format it doesn't know instead of guessing from a number. Saved and exported files add `meta`.
- `commit` refuses, changing nothing, only while saves can't be made (`savesBlocked`, the greeter, no axiom), so drafts stay dirty. A save sends `takeover` only from a takeover setting's own control, so a save made from a config predating a takeover write of axiom's can't put the stale value back; the launcher's `/config` refuses a takeover setting.
- `General.outputs` is `Quickshell.screens` without Qt's nameless placeholder and Hyprland's headless `FALLBACK`, which stand in while no monitor is connected: a window left on a stand-in when monitors return is moved off a screen Qt then frees, and qs crashed configuring it.
- `KeepTakeovers` puts back the current value of every `x-takeover` setting on every whole replacement unless the write is a takeover card's (a snapshot, the defaults, an example, an import), because those settings take something over (hyprland.lua, the session's locker, hypridle, the polkit agent, greetd): only their own cards switch them.
- The catalog holds configs of many versions: an older one is converted when it is applied, like any import, and only one newer than this axiom is refused. Migrations keep every old version working.

## Decisions
- A setting that serves every widget or module of a feature (accounts, a helper, a location) belongs in the feature's top-level section, not in each widget's `properties`: sections are matched by name, so it never depends on where the widget sits.
- What a compositor can't do: hide the row (`x-showIf` with a `/$` key). Grey it (`x-enabledIf`) only where a user would go looking for it (the Workspaces layout and counts under niri, whose intro says why), or as a whole card through `x-hintedIf`.

## Engines and patterns

### Editors
The settings, bar, layouts, keybinds and monitors editors share one shape; a new editor follows it ([tool-page recipe](../recipes/tool-page.md)).
- The manager owns a `ConfigDraft` of its config path. An editor that is one part of a page's manager is a non-singleton the manager holds, named `*Editor` (`MenuEditor`, `KeybindEditor`, a `ScreenLayoutEditor`). Mutate `draft.local` in place, then `changed()`: it re-clones next tick so bindings see it, and `isDirty` compares the data whatever its key order.
- Editors show unsaved edits live through `ConfigManager.setPreview`, never by changing `ConfigManager.config`. Save merges onto the latest config (`commit`, which may refuse: the draft stays dirty); discard, shown only while dirty, reloads.
- Typed text in a text or number box reaches the draft only on Enter, focus loss or Save, but shows Save at once: the box holds `EditsManager.typingField`, and `SaveResetActions` commit or drop it first, so half-typed commands and paths never reach the preview.
- An item another editor's shortcut saves at once into a list section (the bar editor's New menu…) joins the draft through `ConfigDraft.adopt(item)`, added to both its saved and its local copy, so it shows saved and a later save keeps it once.
- Drafts survive leaving a page or closing the overlay, so nothing blocks closing. `EditsManager.unsaved` lists the pages with dirty drafts: the navigator dots their tabs, and while another page has some it shows Save all / Discard all. Both skip `separate` pages: Monitors, which applies with a keep/revert step. A new editor adds its manager to both lists.
- Pages are rebuilt only after `keptFor`, or after a fullscreen window drops them. `ConfigDraft.loadIfStale()` reloads only when the draft has no unsaved edits and is empty or the config isn't the object it was loaded from (every change makes a new one); Settings and Keybinds reopen through it, and editors that also clear their selection or history on reopening still `load()`.

## Testing
Seeing a config change live, schema changes and the config of a running shell: [testing.md](testing.md) › Config and schema and › Reloads and logs.
