# Adding a bar widget

A bar widget is a type users add to a bar from a bar's library in Layouts. You write a `schema.yaml` and a QML file that declares data on `BarWidget`; the base draws it, colours it and handles the pointer.

**Copy from** (`qml/components/surfaces/bar/widgets/<Name>/`): `Weather` (polled data, a popout), `Updates` (a request, both buttons, a state field), `Bluetooth` (a one-tap action), `LockKeys` (`items`, `segmentData`, boxes). Each has its `schema.yaml` beside it.
**Background:** [bar](../dev/bar.md), `qml/components/methods/bar/ValueGraphics.qml`, [config](../dev/config.md) (`order:`), the type's `schema.yaml`

## Files
1. `qml/components/surfaces/bar/widgets/<Type>/<Type>.qml` (a purpose comment above the root) and `schema.yaml` beside it, which the build expands over `definitions/kinds/WidgetBase.yaml`; nothing else lists the type.
2. A popout of its own: `qml/components/content/<Name>/<Name>.qml` ([bar-popout](bar-popout.md)); polled data: the service it acquires ([service](service.md)).

## Steps
1. **`schema.yaml`:** `label`, `icon`, `group` (one of `x-libraryGroups`); the parts it needs (`popout`, `colors: standard`, `appearance`, `boxes`); a colour field per state, `$ref: '#/definitions/WidgetColor'` with `title: <State> color`, a one-line `description` and an `x-autoColor` role (`accent` once per type; `alt`, `warning`, `critical`, `off`, `neutral`, `rise`, `fall`), plus `x-autoGradient: true` on an active state that isn't the accent; every key in `order:` in the settings' order (style, content, boxes, behaviour, actions, popout, colors, calm to loud, a switch's colour right under it; the build fails on a missing key; titles follow the settings around it, see `DevMode/schema.yaml`).
2. **`<Type>.qml`** on `BarWidget`, data only (settings are `properties.<key>`):

   | Kind | Properties |
   |---|---|
   | row | `icon`/`iconSource`, `text`, `minimumText`, `hidden` |
   | value | `ratio`, `history`, `subtext`, `labelShown` |
   | state | `accentField`, `muted`, `pulsing` |
   | marks | `badge`, `mark`, `iconField`, `busy` |
   | items | `items`, `segmentData`, read back as `shownItems` |
   | own content | `headIcon`/`headText`/`headItem`, `ownContent` drawn with `paint` |
   | interaction | `clickable`/`onClicked(button)`, `acceptedButtons`, `scrollable` |

   A widget names colour fields and never resolves a colour.
3. **`scripts/dev/verify.sh`:** the `bar_widget_template` guard holds each widget folder to it (the template; it names the rule per file and line), and `tst_Config` catches colour and field mistakes. Fix the widget; add an exception only when it really isn't icon plus label: `"<Type>": { "reason": "<what it draws instead>", "rules": [<the rules it breaks>] }` under `types` in `scripts/bar-widget-exceptions.json`, plus `fieldsReadIn` (files) when another file reads colour fields the widget's own files don't. A widget that merely needs data the base lacks gets that property in `BarWidget`, not an exception.
4. One nested screenshot of the widget on a bar (`docs/dev/testing.md`).
5. `docs/features.md`, if it lists bar widgets.

## Watch out for
1. **The popout gate:** an anchor's `active` goes through `MenusConfig.opensOwnPopout(root.properties)`, never `properties.popout.enabled` alone.
2. **Resizing:** a value that gains or loses digits sets `minimumText` to its widest usual form (`"00%"`).
3. **Own content taller than a line** declares `ownDepth` from config, never measured.
4. **Layout:** a widget sends no measure itself: its host (`BarWidgetHost`) sends what it measures to the bar's owner (`ScreenEdgeManager.setMeasure`). A widget calls the bar engine's kits and helpers (the `kits` and `helpers` of the `bar` entry in `scripts/engines.json`: `LockKeys` calls `BarBoxes.fromList`, Workspaces `BarCells` and `GridPosition`), never one of `BarEngine`'s stages or another file of `qml/components/methods/bar/`; `check_engines` › `facade-only` holds it.
5. **Room from the run place:** a widget whose parts take room from its run place (`segmented`, told its place in `runPlace`) lays them out in a positioner (a `Grid`, as the Workspaces strips do), never with a size bound straight from `runPlace`: that is a binding loop.
