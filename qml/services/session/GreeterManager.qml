pragma Singleton
import QtQuick

import qs.config
import qs.components.methods
import qs.services.core
import qs.services.system
import qs.services.ui

// Axiom as greetd's login screen, from the user's side (the greeter itself
// is greeter.qml, with GreetdManager). The greeter runs as greetd's user,
// who can't read the user's home, so:
//   - a copy of axiom made for it, owned by root (install/update/uninstall:
//     the daemon's greeter.apply, which runs the installer through pkexec,
//     one polkit prompt each). A change to axiom's code reaches the greeter only through
//     update(), so a copy behind the repo is `outdated`, notified once per
//     version (clicking it opens Settings → Login screen)
//   - the bundle: what the greeter shows (GreeterBundle.exportConfig: the
//     Greeter section, the look, the monitor layouts and the Input
//     options marked x-greeter, plus the theme and copies of
//     the wallpapers), exported to a folder of the user's whenever it
//     changes, so changing the login screen needs no root
//   - the layouts editor's draft of its layout (`editor`) and its preview
// Created from shell.qml's _services.
QtObject {
  id: root

  // -- The layout (Greeter.layout) and its preview --

  property ScreenLayoutEditor editor: ScreenLayoutEditor {
    path: ["Greeter", "layout"]
    host: "greeter"
    name: I18n.tr("Login screen")
  }

  // -- What's set up --

  // The last `check` (the daemon's greeter.status): { greetd, agreety,
  // compositor ("sway" | "hyprland": what the login screen runs in, "" for
  // neither), displayManager, installed, configured, helper, binaries,
  // installedSource, url, installedHash, currentHash, greeterUser,
  // bundleWritable, clone }, or null before the first
  readonly property var report: _report
  property var _report: null

  // Where the copy's code should come from, as check reports it:
  // "git:tags" | "git:main" (Greeter.source git, on axiom's own update
  // channel) | "local" | "package" (a packaged axiom, whatever
  // Greeter.source says: the greeter runs the package's own copy)
  readonly property string wantedSource: _source === "git" ? "git:" + SelfUpdate.channel : _source
  onWantedSourceChanged: root.check()

  // "checking" | "checkFailed" (lastError says why) | "noGreetd"
  // (greetd or its text login, agreety, isn't installed) | "noCompositor"
  // (neither sway nor Hyprland, which it runs in, is installed; a copy
  // already set up still shows, with Remove) | "noClone" (axiom's tree is
  // neither a git clone nor a package, so there's nothing to install
  // from; a copy already set up still shows) | "off" |
  // "notInstalled" (Greeter.enabled, but no copy: set up by hand, or
  // removed outside axiom) | "outdated" (the copy is behind its source,
  // came from another source, or greetd's command was changed; a source
  // that can't be reached isn't behind) | "installed"
  readonly property string status: {
    const report = root._report;
    if (!report)
      return root._checkFailed ? "checkFailed" : "checking";
    if (!report.greetd || !report.agreety)
      return "noGreetd";
    if (report.compositor === "" && !report.installed)
      return "noCompositor";
    if (!root.installable && !report.installed)
      return "noClone";
    if (!report.installed)
      return GreeterConfig.enabled ? "notInstalled" : "off";
    if (!report.configured || report.installedSource !== root.wantedSource || (report.currentHash && report.installedHash !== report.currentHash))
      return "outdated";
    return "installed";
  }

  // There's something to install from: a git clone, or a package (true
  // until the first check says otherwise)
  readonly property bool installable: Paths.packaged || _report?.clone !== false

  // pkexec is running (install, update or uninstall)
  readonly property bool elevating: _phase === "password" || _phase === "running"
  // Where the last install, update or uninstall (`action`) is: "" (none
  // yet) | "password" (its prompt is up) | "running" (the password was
  // given: it runs as root) | "done" | "failed" (lastError says why)
  readonly property string phase: _phase
  property string _phase: ""
  readonly property string action: _action
  property string _action: ""
  // What the last install, update or uninstall said went wrong ("" when
  // it worked)
  readonly property string lastError: _lastError
  property string _lastError: ""

  // What the user still runs for greetd to show the greeter: another
  // display manager disabled and greetd enabled. [] once greetd is the
  // display manager (it takes effect at the next login)
  readonly property var finishCommands: {
    const report = root._report;
    if (!report?.installed || report.displayManager === "greetd")
      return [];
    const commands = report.displayManager ? [`sudo systemctl disable ${report.displayManager}.service`] : [];
    return commands.concat(["sudo systemctl enable greetd.service"]);
  }

  function check() {
    if (root._checking) {
      root._checkAgain = true;
      return;
    }
    root._checking = true;
    BackendManager.call("greeter.status", {
      "source": root._source,
      "channel": SelfUpdate.channel
    }, (error, result) => {
      root._checking = false;
      // Asked again while running (the source changed): its answer is stale
      if (root._checkAgain) {
        root._checkAgain = false;
        root.check();
        return;
      }
      if (error) {
        console.warn("[GreeterManager] check:", error.message);
        root._checkFailed = root._report === null;
        root._lastError = error.message;
        return;
      }
      root._checkFailed = false;
      root._report = result;
      root._notifyOutdated();
    }, {
      "repeatable": true
    });
  }
  property bool _checking: false
  property bool _checkAgain: false
  // The first check failed: nothing is known (a later one keeps the last
  // good report)
  property bool _checkFailed: false

  function install() {
    root._elevate("install");
  }

  function update() {
    root._elevate("update");
  }

  function uninstall() {
    root._elevate("uninstall");
  }

  function openSettings() {
    SettingsManager.openSetting("Greeter");
  }

  // -- Private --

  readonly property string _source: Paths.packaged ? "package" : GreeterConfig.source
  readonly property string _desktopEntry: "axiom-greeter-update"

  // One polkit prompt for the script as root. Another agent's prompt is an
  // ordinary window, under the overlay and the onboarder: they step aside
  // while it's up (axiom's own draws over everything). Install and update
  // first stage the bundle in the user's runtime folder, which the script
  // snapshots as the copy's fallback; once they're done the bundle itself
  // is written at once, so the greeter never starts before it's there
  function _elevate(action) {
    if (root.elevating)
      return;
    root._action = action;
    root._phase = "password";
    root._lastError = "";
    const staging = action === "uninstall" ? "" : Paths.runtimePath + "greeter-bundle";
    if (!staging) {
      root._runElevated(action, "");
      return;
    }
    root._writeBundle(staging, false, ok => {
      if (!ok)
        console.warn("[GreeterManager] Staging the login screen's config failed; installing without a fallback");
      root._runElevated(action, ok ? staging : "");
    });
  }

  function _runElevated(action, staging) {
    const external = PolkitManager.status !== "running";
    if (external)
      SurfaceManager.beginStepAside("greeter");
    BackendManager.call("greeter.apply", {
      "action": action,
      "source": root._source,
      "channel": SelfUpdate.channel,
      "staged": staging
    }, (error, result) => {
      SurfaceManager.endStepAside("greeter");
      root._phase = error || !result.ok ? "failed" : "done";
      if (error || !result.ok) {
        root._lastError = error ? error.message : result.dismissed ? I18n.tr("The password prompt was dismissed.") : result.error;
        console.warn("[GreeterManager]", action, "failed:", root._lastError);
      } else {
        console.log("[GreeterManager]", action, "changed", result.changed.join(", "), result.backup ? "(backup: " + result.backup + ")" : "");
        if (action !== "uninstall") {
          root._written = "";
          root._writeBundle(Paths.greeterBundlePath, true, ok => root._written = ok ? root._bundleKey : "");
        }
        if (action === "install" && !GreeterConfig.enabled)
          SettingsManager.commitValues({
            "Greeter.enabled": true
          });
        else if (action === "uninstall" && GreeterConfig.enabled)
          SettingsManager.commitValues({
            "Greeter.enabled": false
          });
      }
      root.check();
    });
  }

  // -- Update notification --

  property var _state: StateManager.createStateHandler("greeterUpdates")
  // { notifiedHash }: each version of axiom the copy is behind is notified
  // once
  property var _saved: ({})

  // Notifies a new version the copy is behind; once it isn't (updated,
  // removed or turned off), takes the notification away
  function _notifyOutdated() {
    if (root.status !== "outdated")
      NotificationManager.dismissApp(root._desktopEntry);
    const hash = root._report?.currentHash ?? "";
    if (root.status !== "outdated" || !GreeterConfig.enabled || !hash || root._saved.notifiedHash === hash)
      return;
    // Silent and one entry, however often main moves
    NotificationManager.sendNotification("axiom", I18n.tr("Login screen update"), I18n.tr("Axiom changed since its login screen was set up. Click to update it (it asks for your password)."), {
      "desktopEntry": root._desktopEntry,
      "key": "greeter-outdated",
      "silent": true
    });
    root._saved = root._state.update({
      "notifiedHash": hash
    });
  }

  // -- The bundle --

  // Not while the dev image runs (on the dev config): the login screen
  // shows the live config, and the bundle is exported again from it once
  // the installed axiom runs again (dev mode off, or waiting for a build)
  readonly property bool _exporting: root._report?.installed === true && root._report.bundleWritable === true && !DevManager.active
  // The config with the wallpapers showing as its fixed ones (the
  // greeter keeps no rotation of its own), so it shows what the desktop does
  readonly property var _shownConfig: Object.assign({}, ConfigManager.config, {
    "Appearance": Object.assign({}, ConfigManager.config.Appearance, {
      "wallpaper": Object.assign({}, ConfigManager.config.Appearance.wallpaper, {
        "mode": "fixed",
        "file": ThemeManager.shownWallpapers.wallpaper,
        "perScreen": ThemeManager.shownWallpapers.wallpapers
      })
    })
  })
  readonly property var _wallpaperSources: GreeterBundle.wallpaperSources(root._shownConfig)
  // Each wallpaper's copy in the bundle, named by its url
  readonly property var _wallpaperCopies: root._wallpaperSources.reduce((copies, url) => {
    const extension = (url.match(/\.[A-Za-z0-9]+$/) ?? [""])[0].toLowerCase();
    copies[url] = "wallpapers/" + Qt.md5(url) + extension;
    return copies;
  }, {})
  readonly property string _bundleText: JSON.stringify(GreeterBundle.exportConfig(root._shownConfig, ConfigManager.configSchema.properties.Input, Object.keys(root._wallpaperCopies).reduce((urls, url) => {
    urls[url] = "file://" + Paths.greeterBundlePath + root._wallpaperCopies[url];
    return urls;
  }, {})), null, 2)
  readonly property string _themeText: JSON.stringify(ThemeManager.currentTheme, null, 2)
  // [source path, copy relative to the bundle] per wallpaper
  readonly property var _wallpaperPairs: [].concat(...root._wallpaperSources.map(url => [decodeURIComponent(url.replace("file://", "")), root._wallpaperCopies[url]]))
  // The cursor theme's companion (CursorThemeManager), copied to icons/:
  // greetd's user can't read the user's own, and the greeter's sway finds
  // the copy on its XCURSOR_PATH (greeter-session.sh). "" when the theme
  // needs none
  readonly property string _cursorCompanion: CursorThemeManager.xcursorTheme.startsWith(CursorThemeManager.companionPrefix) ? Paths.dataSearchDirs[0] + "/icons/" + CursorThemeManager.xcursorTheme : ""
  // Everything the bundle holds; written while installed, a moment after it
  // changes
  readonly property string _bundleKey: root._exporting ? [root._bundleText, root._themeText, root._cursorCompanion].concat(root._wallpaperPairs).join("\n") : ""
  on_BundleKeyChanged: if (root._bundleKey)
    _exportDelay.restart()

  property Timer _exportDelay: Timer {
    interval: 1000
    onTriggered: root._export()
  }

  // The _bundleKey last written ("" when the last write failed: retried
  // on the next change)
  property string _written: ""

  function _export() {
    const key = root._bundleKey;
    if (!key || key === root._written)
      return;
    root._written = key;
    root._writeBundle(Paths.greeterBundlePath, true, ok => {
      if (!ok && root._written === key)
        root._written = "";
    });
  }

  // Writes the bundle into `dir`: greeter.json and theme.json (each
  // through a temp file and a rename, so the greeter never reads half of
  // one) and, `withWallpapers`, the wallpapers' copies (copied when new or
  // changed; copies no longer used removed) and the cursor theme's
  // companion (its links followed). Everything is made readable to
  // greetd's user whatever the umask. then(ok). Without `withWallpapers`
  // it writes the JSON only (the staging folder, before an install or
  // update). Run as the user, so changing the login screen needs no root:
  // only code changes need Update
  function _writeBundle(dir, withWallpapers, then) {
    CommandManager.run(["sh", "-c", `dir=$1; bundle=$2; theme=$3; shift 3
mkdir -p "$dir" || exit 1
printf '%s\\n' "$bundle" >"$dir/.greeter.json.part" && mv -f -- "$dir/.greeter.json.part" "$dir/greeter.json" || exit 1
printf '%s\\n' "$theme" >"$dir/.theme.json.part" && mv -f -- "$dir/.theme.json.part" "$dir/theme.json" || exit 1
if [ "$1" = "--wallpapers" ]; then
  cursor=$2; shift 2
  mkdir -p "$dir/wallpapers" || exit 1
  keep=""
  while [ $# -ge 2 ]; do
    if [ -f "$1" ] && ! [ "$dir/$2" -nt "$1" ]; then cp -f -- "$1" "$dir/.part" && mv -f -- "$dir/.part" "$dir/$2" || exit 1; fi
    keep="$keep
$dir/$2"; shift 2
  done
  for file in "$dir"/wallpapers/*; do
    [ -e "$file" ] || continue
    printf '%s\\n' "$keep" | grep -Fqx -- "$file" || rm -f -- "$file"
  done
  rm -rf -- "$dir/icons"
  if [ -n "$cursor" ]; then mkdir -p "$dir/icons" && cp -RL -- "$cursor" "$dir/icons/" || exit 1; fi
fi
chmod -R go+rX "$dir"`, "sh", dir.replace(/\/$/, ""), root._bundleText, root._themeText].concat(withWallpapers ? ["--wallpapers", root._cursorCompanion].concat(root._wallpaperPairs) : []), (exitCode, out, err) => {
      if (exitCode !== 0)
        console.warn("[GreeterManager] Writing the login screen's config to", dir, "failed:", err.trim());
      then(exitCode === 0);
    });
  }

  // -- Startup --

  // A little after startup: the hash reads every file axiom ships
  property Timer _startup: Timer {
    interval: 5000
    running: true
    onTriggered: root.check()
  }

  Component.onCompleted: {
    root._saved = root._state.load({});
    NotificationManager.registerHandler(root._desktopEntry, () => root.openSettings());
    // pkexec ran its program: the password was given
    BackendManager.listen("greeter.authorized", () => {
      if (root._phase === "password")
        root._phase = "running";
    });
  }

  property IpcTarget _ipc: IpcTarget {
    target: "greeter"

    // Settings → Login screen
    function open(): void {
      root.openSettings();
    }

    // The layout's draft on screen, as the layouts editor's Show on screen
    function preview(): void {
      root.editor.startPreview();
    }
  }
}
