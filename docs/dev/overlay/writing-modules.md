# Writing overlay modules

> **Files:** `qml/components/content/<Type>/<Type>.qml`, `qml/components/content/base/SlotContext.qml`, `qml/components/content/parts/`, `qml/components/methods/GridPlacement.qml`, `qml/config/json/config.schema.json` (`definitions.OverlayModule`)
> **Config:** `Overlay.items[].layout.modules[]`, `Menus.items[].layout.modules[]` (`{ type, place, properties }`)
> **Related:** [Content roots](content-roots.md), [Pages and grid](pages-and-grid.md), [Growing and expanding](grow-expand.md), [Utility modules](utility-modules.md), [Shared UI pieces](../generated/shared-ui-pieces.md)

How a module adapts to any size, the shared parts in `content/parts/`, where data comes from, and how to try a new module safely.

### Adding a module type
A module is a folder `content/<Type>/` with `<Type>.qml` and a `schema.yaml` beside it (the build expands it over `definitions/kinds/ModuleBase.yaml`, which adds the `place` property and the hosts; see [Config manager](../core/config-manager.md) › The shape of config.json). The steps: [overlay-module recipe](../../recipes/overlay-module.md).
- Every module takes every size, from one unit up. `defaultSize` in its `schema.yaml` is only the size it is added at (left out, a card: `OverlayConfig.defaultSize`); `minSize` is only how far a drop into a gap shrinks it.
- A module reads `root.properties.<key>` with no `??`: every host fills the schema defaults. `OverlaySlot` gets them from config (filled at load), `ModuleGrid.expand` and `BarPopouts` through `OverlayConfig.moduleProperties(type, properties)`; a new host loading content by URL goes through it too.
- Helpers used only by content go in `content/parts/` (subfolders for groups, e.g. `parts/settings/`).
- New types show up in the pickers automatically (see [Layouts editor](layouts-editor.md), module and view pickers).

### Any size
- `Card` and `Panel` (and `TitledCard`) take what they derive from their place from `base/SlotContext`, and expose:
  - `slotRect` (`[x, y, w, h]`)
  - `cols` / `rows` (grid units, four to a card)
  - `shape`: `square` while the longer side is under 1.5× the shorter, else `horizontal` / `vertical` (`GridPlacement.slotShape`)
  - `compact`, plus `pad`.
- A unit is 25 to 140 px depending on the screen or menu (`OverlayGrid`; a menu uses its screen's overlay's), and text doesn't scale with it.
  - So a module sets `fullMinWidth` / `fullMinHeight`, the px its full layout needs inside its padding (as `innerWidth` / `innerHeight` measure).
  - `compact` is a quarter card or less (`cols <= 2 && rows <= 2`) or, once laid out, its room inside the full layout's padding (`SlotContext.fullPad`) is smaller than those.
- Compact shows the key figure: a `compactContent`, usually a `CompactFigure`, on Card, Panel or TitledCard.
- Otherwise the module picks its layout from `shape` and its px room:
  - side by side when wide, stacked when tall;
  - sections dropped or rearranged where they don't fit (Weather's hours and days, ClockCalendar's calendar, Disks' header and columns, Clock's label then date, SystemGraphs' columns whose rows would be shorter than a panel);
  - a one-row form for strips where it has one (NowPlaying, AudioMixer's slider, Network).
- Thresholds that depend on text are in px from `Appearance.fontSize`, not grid units.
- A module reads `Style` for its look: a header is `ModuleHeader`; text by `role` and `tone`, never `font.bold` or `Theme.`; a figure's size is fitted to its box (`// fitted:`); status colours are tone strings (`"error"`, `"warning"`, `"success"`) or `Style` roles (Battery, Disks). Battery, Disks, Caffeine and WeatherForecast are the copy targets.
- One key `style` for presentations that differ in kind. `auto` is resolved by `ModuleStyles.resolvedStyle(root.properties.style, [...], root.innerWidth, root.innerHeight)` into `readonly property string shownStyle`. Candidates go in preference order, in px from `Appearance.fontSize` (never cols/rows), ending with the fallback at `minWidth: 0, minHeight: 0`. Where a shared part draws the styles, that part resolves them from its own size and the module passes `style`. `SlotContext.compact` stays the compact decision.
- An edge menu's units aren't square. A layout choice that must match the slot's real proportions reads `innerWidth` / `innerHeight` rather than `shape` (NowPlaying's side-by-side).
- A bare edge menu module drops its padding, unless it draws a box of its own (`drawsBox`, e.g. NowPlaying's blurred cover), which keeps it inside that box.
- On an overlay page with `Overlay.moduleBorders` off a module is bare too, but keeps its padding (`host.padded`).

### Shared parts (`content/parts/`)
- `ModuleHeader` (an `md` accent icon, the title in role `title`, trailing items at their own width, a trailing label capped by itself (`Layout.maximumWidth: Widget.textPx(160)`, `overflow: "line"`); `RadioHeader` is one), `Sparkline` (between `minValue` and `maxValue`), `StatFigure`, `RateLabel`.
- `TileGrid`: lays out `reusable/ActionTile`s (the icon-well tiles the power menu also uses), or `ActionPill`s with a `minAspect`.
- `ExpandButton`: a strip's button growing its detail, hidden where it can't (see [Growing and expanding](grow-expand.md)).
- Radio menus, shared by WifiNetworks and BluetoothDevices:
  - `RadioHeader`
  - `DeviceList`: in a popout as high as its rows (at least one, off its message, up to `visibleRows`, then it scrolls; `growRoom` for the panel's `maxImplicitHeight`), off and empty states (`offAction` puts a button under the off message: Bluetooth's Unblock). A ListView, so only the rows in view are built (Wi-Fi can see dozens of networks), modelled by a `CountModel`, so a scan adding or dropping rows keeps the view's place; its rows are `DeviceRow`s, as wide as the list.
  - `DeviceRow`: confirm-to-forget, connect (or another end button: `actionIcon` / `actionTip`, a drive's eject; none with `connectable` off, Tailscale's peers); extras beside the title and content under it. Content under it that only shows while `expanded` goes in a Loader active then (as Wi-Fi's password field), or every row builds it.
- `ItemRow`: a plain list entry (a hover state layer, `label` title, `caption` subtitle, `micro` detail; `dimmed` for a done one; the name shows whole in a tooltip while cut). An icon or rounded thumbnail, a title of `titleLines`, a muted subtitle, a faint `detail` on the right (a value), `activated` on a click (unless not `clickable`), and its children as buttons after it, faint until hovered. Used for clipboard clips, calculator answers, recordings.
- `KeybindSection` (a section of binds as a card, grouped by modifiers), `KeybindRow` (keys first), `KeyCap` (a folded direction set in one cap) and `ModifierCap` draw keybinds read-only, for the Keybinds page and the Cheatsheet module.
- `FigureValue`: the value + unit row of `StatFigure` and `CompactFigure` (the value in `Style.roleDisplay.weight`; sizes fitted to their box, marked `// fitted:`).
- `CompactFigure`: fills its box (inside `pad`); its label is plain text. `clickable` makes it a `Pressable` button (`clicked`: tint, ring, Tab stop, Space/Enter): a toggle module's small mode is `CompactFigure { clickable; onClicked: ActionsManager.run(id, {"fromScreen": true}) }`.
  - Icon, value and label stacked, or the icon beside them in a wide box.
  - Drops the label and then the icon as room runs out, shrinking the value to fit.
- `EmptyState`: a faint `xl` icon over a `caption` line, with an optional `hint` and an `actionText` button (`triggered`); takes an `availableHeight` and drops to its icon when short.
- Data that arrives after build: a `Skeleton` while the service has none and no error; `EmptyState` for nothing there; a spinner only for an action in progress (copy target: Weather).
- `PasswordField` is the lock screen's field and `LoginField` the greeter's box (see [Lockscreen](../features/lockscreen.md)); `FocusKeeper` keeps the keyboard on them.
- Generic controls: see [Shared UI pieces](../generated/shared-ui-pieces.md).

### Data sources
- `SystemManager` adds:
  - `history: true` (the last minute of each graphed metric, one sample a second, kept by axiom: a configured graph's from launch);
  - a `net` metric (`/proc/net/dev` rates; the connection itself is `NetworkingManager.netInfo`);
  - a `processes` metric (`/proc/<pid>/stat`, %CPU since the last sample; `kill(pid)` sends SIGTERM through axiom's `system.kill`).
- Weather comes from `WeatherManager` (`acquire(owner, {location, units})`, read `stateFor({location, units})`: `place`, `weather`, `error`, `units`; no request is the Weather settings' place and unit; `conditionOf(weather)`, `detailsOf(weather)` and `dayLabel(daily, index)` turn a state's `weather` into text). A card or widget declares its request as a property and re-acquires when it changes (the Weather module's `location` and `units`).
  - Fetched by axiom (the `weather` topic, `backend/internal/weather`): each widget registers its own place and unit, the manager sends one request listing every distinct place, and the daemon pushes one state per place (each carrying its request); the greeter's axiom serves the topic too. `units` `"default"` follows Weather › Units (`WeatherConfig.unitsOf`).
  - It fetches only while acquired and keeps each place's last data when released or when a fetch fails.
- Acquire in `Component.onCompleted`, release in `onDestruction`: modules only exist while their page is shown.

### Repeater models
- For a derived set, use `model: rows.length` with the delegate reading `rows[index] ?? fallback`.
- An `int` / `string` only notifies when it actually changes, so delegates (and Canvases) survive each sample or keystroke.
- `check_structure` refuses a model reading a polled service's member (one polling through a `OwnerRegistry` or `DeadlineTicker`), directly or through a property of the same file, unless it counts it (`.length`, `.count`); and an `acquire()` request reading one at all.

### Testing
Trying a module on the running shell:
- A new module file only loads once something uses it, and the schema entry (its `schema.yaml`) is only known to the daemon after it rebuilds the schema: in dev mode that happens on a YAML edit, otherwise only when axiom restarts ([testing](../testing.md) › Reloads and logs, "A schema change and the live shell"). A config naming a module the running schema doesn't know fails validation, and the shell falls back to defaults until it's fixed.
- So confirm the daemon has the new schema before putting a new module into `config.json`, or try it in a nested shell first.
- Add modules one at a time and watch `qs`'s RSS.
