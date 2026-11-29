pragma Singleton
import QtQuick
import Quickshell
import qs.services.core
import qs.components.methods

// Reader for the General section.
QtObject {
  id: root

  readonly property var _c: ConfigManager.live.General

  readonly property string displayName: _c.displayName || Quickshell.env("USER") || "user"
  // Monitor for the lockscreen input, launcher, power menu and overlay
  // Language for the shell's text, dates and clock (see I18n): "en" | "ja"
  readonly property string language: _c.language
  // The primary monitor as configured (the first screen when unset), even
  // while it's unplugged: what the Monitors page marks, and what keeps a
  // monitor's workspace block and the fallback wallpaper where they are
  readonly property string configuredPrimary: _c.primaryMonitor || (root.outputs[0]?.name ?? "")
  // The primary monitor connected: the configured one, else (unset or
  // unplugged) the first screen. Surfaces, targets and the lock screen's
  // password field go here, so an unplugged primary never leaves them
  // nowhere
  readonly property string primaryMonitor: root.outputs.some(s => s.name === _c.primaryMonitor) ? _c.primaryMonitor : (root.outputs[0]?.name ?? "")
  // Where the power menu (and the overlay, launcher and OSD, unless their
  // own `screen` says otherwise) appear: a ScreenTarget whose mode is
  // "primary" | "focused" | "all", the primary monitor, the focused one, or
  // every monitor at once (see ShellManager.showsOn). The workspace
  // overview is on every screen.
  readonly property var screen: _c.screen
  // The connected monitors: Quickshell.screens without the stand-ins shown
  // while none is (Qt's nameless placeholder, Hyprland's headless FALLBACK).
  // Surfaces are built only on these: a window left on a stand-in when the
  // monitors come back is moved off a screen Qt then frees, which can crash qs.
  readonly property var outputs: Array.from(Quickshell.screens).filter(s => s.name !== "" && s.name !== "FALLBACK")

  // The screen named `name` (as a one-screen list), else the primary
  // monitor, else the first screen
  function screensNamed(name) {
    const all = root.outputs;
    const named = all.filter(s => s.name === name);
    if (named.length > 0)
      return named;
    const primary = all.filter(s => s.name === root.primaryMonitor);
    return primary.length > 0 ? primary : all.slice(0, 1);
  }

  // What a ScreenTarget ({ mode, names }) resolves to, by ScreenTargeting's
  // rule: { screens, screensShowing, targetScreenName, rules }, with
  // `focused` the focused monitor's name ("" when unknown). No target is
  // General's own
  function targetingFor(target, focused) {
    return ScreenTargeting.screensFor({
      "target": target,
      "general": root.screen,
      "outputs": root.outputs.map(s => s.name),
      "primary": root.primaryMonitor,
      "focused": focused
    });
  }

  // The screens a ScreenTarget ({ mode, names }) builds a surface on, by
  // mode: "inherit" (General's own `screen`) | "primary" (the primary
  // monitor) | "focused" (every screen, opening on the focused one) |
  // "all" (every screen, opening on all of them) | "named" (those of
  // `names` connected, else the primary monitor). The rule is
  // ScreenTargeting's; this never reads the focus
  function screensFor(target) {
    return root.targetingFor(target, "").screens.map(name => root.outputs.find(s => s.name === name));
  }
}
