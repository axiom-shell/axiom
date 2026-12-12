# UI

## Purpose
How the UI reads colour, size, text and icons (`Style`, `Widget`, `I18n`, `StyledIcon`), how pages are built without freezing the shell, and how the settings page turns the schema into cards. The shared pieces are the generated `docs/dev/generated/shared-ui-pieces.md`.

## Model
### Style layer
`Tone` (pure colour math) → `StyleTokens` (pure: `theme` resolves the semantic map as `Theme` does, `derive(theme)` is every colour role as one object, `preview(theme)` is `derive` cut to a theme tile's nine roles) → `Style` (`qml/config/Style.qml`: `_roles` is `StyleTokens.derive` of `ThemeManager.currentTheme`, then typed properties). `StyleInk` and `StyleTextRole` are value holders `Style` instantiates once each.
- `Style` reads `ThemeManager`, `Appearance`, `Widget`, `StyleTokens`, `Tone`, `FlowColumns`, `StyleInk` and `StyleTextRole` and nothing else (`tests/scripts/test_scripts.py` › `StyleLayer` holds it): it is built on the lock screen and in the greeter. The bar's own colours (`BarColors`) sit beside it and are never read by it.
- The roles are formulas of the theme's resolved semantic map, never base slots, so a theme's own mapping is honoured. A light theme needs no branch in a piece: the map already inverts the ramp, and `StyleTokens.derive` steps surfaces toward the pole that exists.
- Colour roles are surfaces (tonal layering), text, accent and status, lines, state layers and washes, and inks. Shape, spacing, row heights, text roles and icon sizes are `Style` roles too; the member list is `qml/config/Style.qml`.

### Sizes
Everything outside the bars follows the Content size and Density through `Widget` (`qml/config/Widget.qml`): `height`, `padding`, `spacing`, `cardPadding`, `iconButton`, `smallHeight` and `smallPadding` are the density preset's times the Content size (`Widget.contentSize`, a %), which also scales `Appearance.fontSize`. `Widget.px(n)` is any other size at the Content size; `Widget.textPx(n)` is a width that holds text (`px(n)` grown with the font setting).
- A size setting in px outside the bars (`Launcher.width`, `Notifications.width`, tile sizes, `Popouts.padding`) is scaled in its reader (`Widget.px(_c.width)`), so it follows the Content size too; gaps that line up with the compositor's (the toasts' `gap`) stay as set, and hover strips are a fixed `ScreenEdge.triggerSize` deep.
- Bars size their own widgets (`BarEngine.model`) and never use the table below: a shared piece the bar uses takes its size from the bar (`CountBadge.textSize`, the bar's `iconGap`).

### Text
- English is the source: user-visible text is written inline as `I18n.tr("Text")`, with placeholders for values, so a sentence stays one key. Dates go through `I18n.formatDate`, named formats through `I18n.dateFormat`.
- The schema-driven forms (`qml/components/forms/`) translate their own text: labels and help through `FieldHeader`, dropdown options in `SchemaComboBox`, `SchemaField`'s notes, empty labels and tile hints. The settings page translates the category names and card titles. Callers pass English; schema titles and descriptions need no code.
- The region gives clock and date order, the language the words: `dateStyle` `language` keeps the language's named formats, `region` the region's order once one is set, and `I18n.dateFormat` applies `dateStyle`, so every caller follows.
- A language is `qml/config/i18n/<code>.json` (`{"_meta": {"name", "locale", "formats"}, "strings": {english: translation}}`); it then appears in the language dropdown, and a missing entry falls back to English. `qml/config/i18n/template/language.json` is what a new language is copied from; `scripts/check_i18n.py` generates it. It sits in a subfolder, so `I18n`'s scan (`showDirs: false`) and the checker's per-language pass don't take it for a language.
- A key chosen only at runtime is declared in a comment next to the call, as `I18n.tr("square") ...`, so the checker sees it; a file whose keys come from its callers or the schema says so instead (`// i18n: keys from callers`). Developer-facing strings (logs, validation errors, migration notes) stay English.

### Streaming
`BuildQueueManager` is one queue for the whole shell: a caller queues a job (a function that builds something) and drops its jobs when it goes away. A timer runs jobs every 16 ms within a 12 ms budget a step, and always at least one, so a job's own size is the frame it costs.
- A job whose owner is `visible` goes before its hidden neighbours.
- A job is held while its owner's holder says so (`BuildOrder.holderOf`: the nearest ancestor with a `buildHeld`, an `OverlayPage`): `BuildOrder.next` skips it wherever it stands, and the timer stops while everything is held. An overlay page holds while it isn't the current page or the overlay isn't open, so a neighbour builds its frame and its cards stream in when it becomes current, and a closed overlay's queued jobs wait. Page windows, popouts and menus have no holder.
- `StreamedLoader` (`reusable/`) is a Loader that queues its own build, then fades in; use it for a page's panels, cards, sections and anything built hidden. It streams while its page is first being built (the nearest ancestor's `buildStreaming`, true until the queue first drains); made later (a search narrowing a list, a tab switch) it builds at once like a plain Loader. `always` streams whenever it is made (the settings cards); with no `BaseView` above it (a popout, a menu) it always streams; `stream: false` never does.
- While an `always` loader fills in (`streamsInside`), the loaders inside it stream too: without this, a card switched to built all its fields in the frame it arrived.
- Opening or switching an overlay page builds only the page shown, and its neighbours' frames after it has slid in. A Custom page's `ModuleGrid` streams its modules, queued in reveal order, top left to bottom right (`GridPlacement.revealOrder`), fading in while sliding up `Style.enterOffset`; once all have arrived, modules added later build at once.
- Every tool page streams its parts; a page's own synchronous build is what's left (its frame, what it calls by id, the first frame of each loader). A slow single job is split so none is a frame of its own (a settings row, a rows card's row, a keyboard map's row of keys).
- `ConfigDraft.loadIfStale()` reloads an editor's draft on reopening only when it has no unsaved edits and is empty or the config isn't the object it was loaded from; editors that also clear their selection or history still `load()`.

### Translucency
Two families, one opacity setting:
- **Free-standing surfaces** (cards, prompts, pickers' boxes, lock and greeter cards; `Surface { tone: "page" }`): `Style.surfaceAlpha` is `Appearance.surfaceAlpha` raised to the theme's readability floor (`Tone.alphaFloor`: the least alpha at which `text` on the page and on the card, over the variant's opposite pole, still reaches 3.0); `fillPage`, `fill`, `fillSunken`, `fillRaised`, `fillHighest` are the roles at that alpha. At 100 % opacity there is no floor.
- **The edge family** (whatever joins the screen frame or a bar: bars, `AttachedSurface` and what is built on it, docks, edge menus, `RoundedBorders`): fill `surfacePage`, outline `frameStroke` (bit-equal to the raw background and foreground the bar draws, so one colour runs where they join), at `Style._edgeAlpha` (the user's opacity raised to the wallpaper's edge floor, `Appearance.wallpaperEdgeFloor`) through `Style.edgeFill(color, opaque)`. Toasts take its fill but join nothing: their outline is `borderSubtle`.

The opacity reaches only the fills above: accent colours and hover tints are left alone, and only `text` is guaranteed over the translucent fill, the veil and the shade (at the Strong preset); muted and accent lines are guaranteed opaque.

### Over the wallpaper
Where text sits straight on the wallpaper, the style layer decides from what is under it: Go samples each shown wallpaper into a small luminance grid (`theme.backdrop`), `WallpaperToneManager` maps a rectangle onto it (`Backdrop.region`) and `Tone.alphaFloor(fill, ink, backs, 4.5 + margin)` gives the least alpha at which the ink reads. It serves a translucent bar's fill floor, a transparent bar's shade and a bare module's shade (`BackdropScrim`).
- The shade is the theme background (`Style.surfacePage`), never a halo. Until the daemon answers, nothing changes; a wallpaper the daemon can't decode, no daemon, or the lock or greeter before an answer is the pole under the dim (white behind a dark theme, black behind a light one), the worst case. `BackdropScrim` never waits for the daemon.
- A bare module's shade follows its layout's `shade` preset (`Backdrop.shade`, whose comment holds the table; the default is Medium). Strong is the guarantee; Light, Medium and Off trade it for show-through. No setting turns the bars' floor and shade off.

### Ink inheritance
Text and icons inside a Surface take its `ink` by default: `InkHost.find` walks from a text up its visual parents to the nearest item with an `inkScope` (or a relay, which answers for the host above it), in a binding, so it follows a reparent and the first colour is already the ink. Put content inside the Surface it sits on (a sibling fill is not inherited); a Popup's content sits in another window, finds no Surface, and takes the global roles. A colour set explicitly is still a role (`<surface>.ink.*`, `Style.*`), never a literal.

## Invariants
### Sizes
A size written as a number doesn't follow the Content size, and `scripts/check_sizes.py` fails on one of 3 px or more, set alone or added, subtracted or chosen in a size's expression (`Widget.height - 4` is `Widget.height - Widget.px(4)`; factors like `* 2` and grid units like `span(8)` are fine).

| What | Use |
|---|---|
| A gap: 3–6 / 8 / 12–14 px | `Widget.spacing` / `Widget.spacing * 2` / `Widget.padding` |
| Inner margins of a row, field or dropdown (6–8 px) | `Widget.smallPadding` |
| A panel's or card's padding (10–22 px) | `Widget.padding` (× 2 for 18–22) |
| A control's height (fields, switches, tabs) | `Widget.height` (or a fixed share of it); it, `smallHeight` and `iconButton` grow with the font size so a control always holds a line of its text (`StyleTokens.controlHeight`) |
| A square icon button | `Widget.iconButton` (`StyledIconButton`'s default `size`) |
| A chip, pill or small button (18–22 px) | `Widget.smallHeight` |
| A compact control beside a full one (a list row's action, a lane's tool button) | `Widget.compactHeight` |
| A switch's or segmented row's track, a chip or button sized to sit in a full-height line | `Widget.slimHeight` (`height` less 4 px at scale) |
| A draggable or listed chip's row (bar lanes, grid drag chips, keybind rows) | `Style.chipRowHeight` |
| A text or icon size | a `role` / `size` (`Style.textRole`, `Style.iconSize`) |
| A fitted text or icon size only | `Appearance.fontSizeBy(n)` for n px more or less (never `fontSize ± n`: the offset wouldn't scale), on a line marked `// fitted:` |
| A width, an avatar, a dot, a thin bar | `Widget.px(n)` (the Content size only) |
| An inspector sheet whose cards take two columns | `Style.twoColumnSheetMin` (the least; a host caps it), `Style.twoColumnSheetTarget` (each card a one-column sheet's width) |
| A hairline (0–2 px, `border.width`) | the number |
| Measured against the screen, a measuring font, a placeholder or stand-in, a layout weight | the number, marked `// fixed px: <reason>` |

### Roles
- Content on a fill reads that fill's ink (`Style.ink*`: `text`, `muted`, `faint`, `accent`, `icon`, `graphic`, `divider`); there are no `on*` colour properties. Global text roles are only for the four reading tones (`surfacePage`, `surface`, `surfaceSunken`, `surfaceRaised`).
- UI never reads `Widget.radius` (`widget-radius`): `Style.radius` and `Style.radiusInner`, which is concentric (the radius less the spacing, never under `radiusMin`; a row inside a rounded box uses it, never `Widget.radius / 2`). A shape inset inside another takes `Style.concentric(the holder's radius, its inset)`. `Style.radiusOuter` is for outer edges only.
- Every `StyledText` takes a `role` and a `tone`; an icon is a `StyledIcon` with a `size`.
- A new role is a formula in `StyleTokens.derive` (its constants at the top, each with a comment), a row in `tst_StyleTokens`, a property in `Style` and a reader in the same change (the `unused role` check fails a role nothing reads). Regenerate `tests/fixtures/style/expected.json` if the role is in it.

### Contrast pairs
Every colour a piece draws sits on a pair this list guarantees, on every bundled theme, the two hand-made edge fixtures (`tests/fixtures/style/flat-dark.json`, `flat-light.json`: the three backgrounds equal and a weak accent), the two fallback themes and the generated themes of `backend/internal/theme/palette/testdata/*.golden`. `tests/tst_StyleTokens.qml` › `test_contrast_targets` sweeps them:
- text roles 4.5 and `textFaint` 3.0 on the four reading tones; `textDisabled` 2.0 on `surface`.
- `accent`, `accentAlt`, `focusRing`, each status colour and every `series` colour 3.0 on the reading tones.
- an on-colour on its fill 4.5 (the best that exists, at least 3.0, where nothing reaches it), and the ink of every tone on its fill (`text`, `muted`, `accent`, `icon` 4.5; `faint`, `graphic` 3.0; a divider 1.12).
- the surfaces against each other (`surface` vs the page, `surfaceHighest` vs `surface`, `accentContainer` vs the page and the card), `borderSubtle` 1.12 and `borderStrong` 1.30 on the reading tones, and the key tints and `surfaceSunken` / `surfaceHighest` pairwise at least 0.06 apart in OKLab.
- `text` over the `veil` over mid grey 4.5; `text` over the page and the card at the translucency floor over the opposite pole 3.0; `text` over the unknown-tone shade, bare and under the lock's dim, 4.5, at the Strong preset.

A new pair is a row in `tst_StyleTokens` and a formula that meets it. Each `nudged` is derived at its minimum plus a margin (`StyleTokens.margin`), so rounding a colour to 8 bits never drops a pair under it.

### Pieces
- Every file in `reusable/`, `forms/`, `content/parts/` and `views/base/` (under `qml/components/`) is listed, with its purpose comment, in the generated pieces page: reach for one before writing a piece. A shared piece reads `Style` and takes no colour or size from its caller.
- A page may own a local piece only for special drawing (a canvas, a map or screen drawing, a preview that draws its own picture: `MonitorCanvas`, `ScreenSpotPicker`, `ExampleScreen`) or a single-use composition with no second user. A hand-built hover tint (`StateLayer`), key handler (`Keys.onSpacePressed`), `tone: "sunken"` box, loose `SegmentButton`, `onRowClicked` or `first:` literal in a view or onboarding file is a missing use of a shared piece, so `scripts/check_structure.py` fails it unless the file is listed in `scripts/ui-local-exceptions.json` with a one-line reason. The list grows only in review.
- Every slider, bar, meter or ring is one of five (`StyledSlider`, `StyledVolumeBar`, `LevelMeter`, `SegmentMeter`, `PercentageCircle`); their trough is `Style.trough` (`check_style.py` `trough-read`).
- One card per feature: where a section has a status, its `x-intro` (`views/Settings/<Name>.qml`, an `IntroColumn` of `StatusLine`s exposing `status` and `statusTone`) sits on top of the section's own card, and `SettingsGroupCard` puts the chip in the card's header. With `x-intro: { file, setup: [keys] }` the rows named in `setup` stay under the intro and every other row sits behind a `Settings` fold, shut until opened.
- A `FoldingCard` ends by one rule (`endsShut`): when its last shown row is a shut fold row, that row's own padding closes the card; otherwise `Style.space3`.

### Performance
- Theme-level colours are computed once per theme change, in one binding: `Style._roles` depends only on `ThemeManager.currentTheme` and `ThemeManager.defaults`, so a theme switch evaluates `StyleTokens.derive` once, within a budget of 4 ms on the dev machine for the worst bundled theme. `StyleTokens` runs its inner math on plain `[r, g, b]` arrays and builds `color` values only for the returned roles.
- Setting-level values (`fill*`, text roles, icon sizes, `radius*`, `space*`) bind `Appearance` / `Widget` members directly, each a typed property.
- Per surface context, never per delegate: on-fill colours (`Style.ink*`), state layers and containers are precomputed.
- Delegates only read properties. No UI binding calls a colour function (`Tone.*`, `Utils` colour functions, `Qt.alpha/lighter/darker/tint/color`); `Style`'s lookups (`inkOf`, `toneColor`, `toneOn`, `toneFill`, `trendLine`, `textRole`, `iconSize`, `resolve`, `edgeFill`) are not colour math and are allowed.
- A page builds nothing hidden: gate hidden content with a Loader (`wanted`, `active`) or a `StreamedLoader`, and use a ListView for an unbounded list. A Repeater model is a count (`model: list.length`), read by index.

### Crisp text
Text and icons are native at rest (hinted, snapped to device pixels) and distance field only under a declared zoom: `StyledText.renderType` is `TextRender.typeFor(_drawnZoom, ...)`, `_drawnZoom` being the product of every `contentZoom` above it up to the nearest publisher (a Surface, a MenuRow or a relay such as `StreamedLoader`). `qml/shell.qml` and `qml/greeter.qml` carry `//@ pragma NativeTextRendering` and `//@ pragma Env QSG_DISTANCEFIELD_ANTIALIASING=gray` (no colour fringes on zoomed or rotated distance-field text).
- A raw `Text`, `TextInput`, `TextEdit`, `TextField` or `TextArea` carries `renderType: TextRender.typeFor(TextRender.zoomAt(parent), false, 0)` (`text-render-type`).
- Shows fade and slide; nothing scales over text but a declared zoom. An item with a persistent `scale` other than 1 that holds text declares `readonly property real contentZoom: scale` (`unhosted-scale`).
- Never `layer.enabled` / `layer.effect` on an item that holds text (a layer resamples it, blurred at any fractional scale): a soft shadow is a `RectangularShadow` (`Surface.shadowed`). Masks, shadow sources, art and blur sources keep theirs with `// style-exempt: no text`.
- `Screen.devicePixelRatio` is the rounded-up integer under fractional scaling: use `item.Window.window.devicePixelRatio`. `font.hintingPreference` is never set.

### Text layout
Three units for a size: control sizes from `Widget` (`Widget.px(n)`), text measures from `Widget.textPx(n)`, screen measures from `GridPlacement`. A text decides what happens when it does not fit through `overflow` (`line`, `wrap`, `none`) and `maxLines`, never `wrapMode`, `elide` or `maximumLineCount` on a `StyledText` (`styled-text-overflow`); an elided text needs a bound in a `RowLayout` (`dead-elide`); a fitted size is `Math.max(Style.typeMicro, ...)` on a line marked `// fitted:` (`text-size`). Sizes that hold a text round their width up (`Math.ceil`) so it never elides by a fraction.

## Decisions
- **Stream, don't wait.** QML builds synchronously: whatever a page instantiates is built in the frame it appears, and before the window has mapped when the overlay opens. On a slow laptop a page of 34 small modules once took 8.4 s to open this way, so a page shows at once and fills in over the next frames.
- **No unbounded Repeater of heavy rows.** Wi-Fi saw 52 networks, and a row each (with a password field) took 1.8 s: a ListView builds only the rows in view, and a row's expansion is built only while expanded. A Repeater model of whole objects is copied for every delegate and rebuilds them on any change.
- **Style derives from `ThemeManager.currentTheme` directly**, never from several `Theme.*` reads: those update one at a time on a theme switch, and a binding reading several would run up to 30 times and could pair new and stale values.
- **`expected.json` is the formulas' reference.** `tests/fixtures/style/expected.json` holds every role and ink of four themes, produced by an independent implementation, and `test_reference_values` compares `derive` with it within 1/255 per channel. It is the only bridge to that implementation: a formula change is a change in `StyleTokens` and a regenerated file, and drift on the other themes is caught by the pair sweep.
- **Contrast in QML and Go can't be one implementation.** The formula is WCAG 2.x relative luminance: one in QML (`Tone.luminance`, `Tone.contrast`), two in Go, `palette.Luminance` (Go's `math.Pow`) and `render.Luminance` (the JS `Math.pow` port, frozen to the shell's output for the compositor files). They cannot be one: `math.Pow` differs from the correctly rounded `pow` in the last bit for 109 of the 245 channel values above the linearisation knee. `tests/fixtures/style/contrast.json` is asserted on both sides.
- **Accent can collide with a status colour.** In 11 bundled themes the accent is within OKLab distance 0.05 of a status colour. `Style` keeps the theme's colours (they match the terminal and apps the integrations theme), so a piece never shows status by colour alone: a chip shows its word, a dot sits beside an icon or word. `tests/fixtures/style/collisions.json` lists the themes.
- **Icons are a bundled font.** Every icon is a Material Symbols name that `StyledIcon` draws in a font axiom ships, so there is nothing to install and every machine draws the same version. It is Google's variable font cut to the two axes `StyledIcon` sets (`FILL`, `wght`: 14.5 MB to about 4 MB) and renamed Axiom Material Symbols, so a system copy can never be drawn in its place. `Appearance` loads it (a reader, not a service) because every `StyledIcon` reads `iconFamily`, in the shell and the greeter alike. `scripts/gen_icons.py` builds it and the name catalog; `scripts/check_icons.py` fails an icon name the catalog doesn't have.
- **Typed text applies on Enter.** A text or number box shows its edit as unsaved on the first keystroke and applies it on Enter, focus loss, teardown or Save: each live apply re-evaluates the readers, and half-typed values had side effects (a font re-shaped every text, a notes folder ran `find` on `/`, a widget's label command ran per keystroke).

## Engines and patterns
### Settings page
- The page is an entry page (`EntryPage`, `views/base/`): a home (`SettingsHome`) and a detail (`SettingsDetail`) holding `SettingsContent` or a category's hand-built body (`x-categories[].detail`, `views/<Name>/<Name>.qml`: its own toolbar row, save model and `takeJump`), built only once a tile opens it, with the search, the jump strip and the switcher in its toolbar and header. The home has a section per heading the schema names (`x-categoryHeadings`: Look, Shell, Desktop, System; each category's `heading` puts it in one, and a category left out of `x-categories` goes in the last), each a row of tiles, a picture over the category's icon and name and its unsaved dot; the picture is the category's `sample` (`views/Settings/<sample>Sample.qml`, drawn from live config: the edge samples through `PlacementSample`, the palette through `PaletteDots`, the layouts through `LayoutSchematic`) or, with none, a large icon. A tile shows no values, count or chip, only its picture and the dot. The search sits centred above the tiles (`searchCentered`) and a typed letter anywhere on the home lands in it; the tool pages (`x-tools`, leaving the page) are a footer of `SettingsLink`s pinned under the tiles. Its state is `SettingsManager.page`; search and `openSetting` land in the detail.
- `methods/SchemaLayout` turns the schema into categories → groups → rows; only the settings page builds its own rows. Flat objects (array items, widget and module options, a bar's fields) render through `forms/SchemaPropertiesForm`.
- The cards are built from the schema, the category and the search only. What a card's showing depends on config (`x-showIf`) reaches the page as strings (`SettingsManager.categories`, `SettingsContent._shownKey`), so they notify only when the answer changes: a new array on every edit rebuilds every card, flashing the page.
- Each card streams in (`StreamedLoader`, `always`), so a category shows at once; the columns settle once no card height has changed for 150 ms (`SettledColumns`), so folding one card never moves cards across columns.
- Discarding has three sizes: the page header's Discard (every unsaved edit, `SettingsManager.resetChanges`), a generated card's Discard (its rows only) and a field's unsaved dot (that edit only); the last two go through `SettingsManager.discard(paths)`. A field's reset button is different: it sets the schema default, an edit Discard undoes.
- `SettingsManager.openSetting(path, link)` opens the page on the card showing a setting, object or section (`"Appearance.font.size"`, `"Calendar"`), found by `SchemaLayout.locate`, so callers don't depend on category names or card keys.

## Testing
Style, contrast and the sizes lint run in `scripts/dev/verify.sh`; a page or surface is seen through [testing](testing.md) › Seeing a page or surface.
