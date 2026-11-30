# Theming

## Purpose
How axiom gets its colours and themes other apps: the active theme and its families, themes generated from a wallpaper, how the daemon writes each app's axiom file and a hookup makes the app load it, the window look's translucency and blur, the wallpaper and its schedules, and the night light (screen color temperature, daily schedule). A file's comment says what it does; this page holds what crosses files.

## Model

### Themes
- A family's extra darks (Catppuccin Frappé and Macchiato, Tokyo Storm and Moon, Rosé Pine Moon and the like) share its one light (`ThemeFamilies.build`), as upstream does: those schemes ship one light, so no light themes are invented for them.

### App integrations
- One `QT_QPA_PLATFORMTHEME=qt5ct` (`render.SessionEnv`) serves qt6ct too: qt6ct's plugin answers to `qt5ct`. Apps started before the next login keep the old environment, so the `qt` switch reaches them at the next login.

## Invariants

### Exceptions to "only Apply edits a user's config"
- Two files are edited on every theme change with no Apply click, once the user has opted in (the rule is `IntegrationHookupManager`'s comment): ncspot's `config.toml`, between the two marker lines its hookup put there (`integrations.SpliceNcspot`), and `kdeglobals`, a file KDE's tools write too, once its `[General] ColorScheme` names Axiom (`effects.go`'s `kde`). They may because neither app can load a file of axiom's (`integrations.NcspotBegin`'s and `kde`'s comments say why), and the line that turns the edits on (the markers, `ColorScheme=Axiom`) is one an Apply or the user put there.

### Theme files
- Static themes keep the hue slots fixed, read by slot (`base08` red … `0E` magenta), even where an upstream base16 port reorders them, since the semantic names and the terminal's ANSI colours (`integrations.go`'s `ansiDark`, `ansiLight`) look a hue up by its slot. A scheme without a hue fills the slot with its nearest colour.

## Decisions
- An integration writes its file whether or not the app is installed (but a file with `Requires`, and an `Each` or `Profiles` integration with nowhere to write: `integrations.Integration`, `File`): an app installed later finds it, and only the reload needs the app.
- The Qt hookup's fourth target sets `[UiSettings] ColorScheme` to Axiom in `kdeglobals`: an app whose colour scheme menu is left at Default takes its scheme from there, else from the platform theme (only `kde`, or the portal under `XDG_CURRENT_DESKTOP=KDE`, has one), else hard-coded Breeze (KF 6.31); one that picked its own is warned of by `effects.go`'s `kde`.
- Neither `kdeglobals` target has an `accept`: one matches anywhere in the file (`hookup.Target.Accept`), so it would count the other group's line as done.
- Nothing watches the wallpaper folders; when the list is fetched is `WallpaperManager.images`' comment.

## Engines and patterns
- A theme integration is a `Table` entry plus a schema switch: [the theme-integration recipe](../recipes/theme-integration.md).
- A daily on and off window is a `DailySchedule`; its comment says how its owner declares it.

## Known gaps
- niri marks non-xray blur experimental, so the blur can vanish during open and close animations.
- An app with a colour scheme menu loads the scheme at start, so a theme change reaches it at its restart (the `qt` switch's `x-hookupNote`); `notifyChange` reaches only apps on the `kde` platform theme.
- A Flatpak KDE app finds no `Axiom` scheme (its sandbox doesn't share `$XDG_DATA_HOME/color-schemes` unless granted) and gets kdeglobals' copy only where its sandbox shares that file.

## Testing
- Applying a hookup edits real app configs: [testing](testing.md) › Unsafe against your live session.
