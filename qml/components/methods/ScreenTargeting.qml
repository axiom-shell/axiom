pragma Singleton
import QtQuick

// Which screens a surface uses, from its ScreenTarget: one rule for every
// host. screensFor answers with three fields: `screens` (the screens it is
// built on), `screensShowing` (the screens it shows on now) and
// `targetScreenName` (the one screen that answers shortcuts and IPC), plus
// `mode` (the resolved mode) and `rules` (the id of the rule that decided
// mode, screens and targetScreenName). Screens are names, never objects.
// Pure: callers pass the target, General's own target, the connected
// screen names, the primary and the focused screen
// (tests/tst_ScreenTargeting.qml).
QtObject {
  id: root

  // Rule: a target of its own mode keeps it
  function ownMode() {
    return "ownMode";
  }

  // Rule: no mode of its own (or none known) follows General's, and
  // General's own falls back to the primary
  function inheritsGeneral() {
    return "inheritsGeneral";
  }

  // Rule: "focused" and "all" build on every screen
  function everyScreen() {
    return "everyScreen";
  }

  // Rule: "primary" builds on the primary only
  function primaryScreen() {
    return "primaryScreen";
  }

  // Rule: "named" builds on the chosen screens that are connected, in
  // screen order
  function namedConnected() {
    return "namedConnected";
  }

  // Rule: "named" with none chosen connected (or none chosen) builds on the
  // primary
  function namedFallsBackToPrimary() {
    return "namedFallsBackToPrimary";
  }

  // Rule: "focused" and "all" answer on the focused screen when it is
  // connected
  function targetIsFocused() {
    return "targetIsFocused";
  }

  // Rule: with no focused screen connected they answer on the primary
  function focusedFallsBackToPrimary() {
    return "focusedFallsBackToPrimary";
  }

  // Rule: "primary" and "named" answer on the first screen built on
  function targetIsFirstScreen() {
    return "targetIsFirstScreen";
  }

  // Rule: with no screen connected nothing answers
  function noScreen() {
    return "noScreen";
  }

  /**
   * Resolves a surface's target. Takes { target: { mode, names } or null (no
   * target follows General's), general: { mode }, outputs: [screen name]
   * in screen order, primary: a name or "", focused: a name or "" }.
   * Returns { mode, screens: [name], screensShowing: [name],
   * targetScreenName: name or "", rules: { mode, screens,
   * targetScreenName } } with a rule id for each.
   */
  function screensFor(input) {
    const {
      target,
      general,
      outputs,
      primary,
      focused
    } = input;
    const rules = {};
    let mode = target?.mode;
    if (["primary", "focused", "all", "named"].includes(mode)) {
      rules.mode = root.ownMode();
    } else {
      mode = ["primary", "focused", "all"].includes(general?.mode) ? general.mode : "primary";
      rules.mode = root.inheritsGeneral();
    }
    const names = target?.names ?? [];
    const connected = mode === "named" ? outputs.filter(name => names.includes(name)) : [];
    let screens;
    if (mode === "focused" || mode === "all") {
      screens = outputs.slice();
      rules.screens = root.everyScreen();
    } else if (connected.length > 0) {
      screens = connected;
      rules.screens = root.namedConnected();
    } else {
      screens = primary !== "" ? [primary] : [];
      rules.screens = mode === "named" ? root.namedFallsBackToPrimary() : root.primaryScreen();
    }
    let targetScreenName;
    if (outputs.length === 0) {
      targetScreenName = "";
      rules.targetScreenName = root.noScreen();
    } else if (mode === "focused" || mode === "all") {
      const isFocused = outputs.includes(focused);
      targetScreenName = isFocused ? focused : primary;
      rules.targetScreenName = isFocused ? root.targetIsFocused() : root.focusedFallsBackToPrimary();
    } else {
      targetScreenName = screens[0] ?? "";
      rules.targetScreenName = root.targetIsFirstScreen();
    }
    return {
      "mode": mode,
      "screens": screens,
      "screensShowing": mode === "focused" ? (targetScreenName !== "" ? [targetScreenName] : []) : screens.slice(),
      "targetScreenName": targetScreenName,
      "rules": rules
    };
  }
}
