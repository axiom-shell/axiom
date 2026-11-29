.pragma library
// ScreenTargeting's contract rows (docs/dev/core/engines.md › The row
// format): which screens a surface is built on, shows on and answers on,
// one row per decision. Every row starts from the fixture twoScreens (no
// target, General's mode focused, outputs DP-1 and HDMI-1, primary DP-1,
// focused HDMI-1) and says what it changes in `with`.

var rows = [
  { "id": "TG-01", "why": "no target follows General's focused mode", "call": "screensFor", "fixture": "twoScreens",
    "expect": {"mode": "focused", "screens": ["DP-1", "HDMI-1"], "screensShowing": ["HDMI-1"], "targetScreenName": "HDMI-1", "rules": {"mode": "inheritsGeneral", "screens": "everyScreen", "targetScreenName": "targetIsFocused"}} },
  { "id": "TG-02", "why": "\"all\" builds everywhere and answers on the focused screen", "call": "screensFor", "fixture": "twoScreens",
    "with": {"target": {"mode": "all"}},
    "expect": {"screens": {"$count": 2}, "screensShowing": {"$count": 2}, "targetScreenName": "HDMI-1", "rules": {"mode": "ownMode"}} },
  { "id": "TG-03", "why": "\"primary\" builds on the primary only", "call": "screensFor", "fixture": "twoScreens",
    "with": {"target": {"mode": "primary"}},
    "expect": {"screens": ["DP-1"], "screensShowing": ["DP-1"], "targetScreenName": "DP-1", "rules": {"screens": "primaryScreen", "targetScreenName": "targetIsFirstScreen"}} },
  { "id": "TG-04", "why": "\"named\" keeps connected names in output order", "call": "screensFor", "fixture": "twoScreens",
    "with": {"target": {"mode": "named", "names": ["HDMI-1", "DP-9"]}},
    "expect": {"screens": ["HDMI-1"], "targetScreenName": "HDMI-1", "rules": {"screens": "namedConnected"}} },
  { "id": "TG-05", "why": "\"named\" with none connected falls back to the primary", "call": "screensFor", "fixture": "twoScreens",
    "with": {"target": {"mode": "named", "names": ["DP-9"]}},
    "expect": {"screens": ["DP-1"], "rules": {"screens": "namedFallsBackToPrimary"}} },
  { "id": "TG-06", "why": "\"named\" with no names falls back to the primary", "call": "screensFor", "fixture": "twoScreens",
    "with": {"target": {"mode": "named", "names": []}},
    "expect": {"screens": ["DP-1"], "rules": {"screens": "namedFallsBackToPrimary"}} },
  { "id": "TG-07", "why": "no focused output reported answers on the primary", "call": "screensFor", "fixture": "twoScreens",
    "with": {"focused": ""},
    "expect": {"targetScreenName": "DP-1", "rules": {"targetScreenName": "focusedFallsBackToPrimary"}} },
  { "id": "TG-08", "why": "a focused output that isn't connected answers on the primary", "call": "screensFor", "fixture": "twoScreens",
    "with": {"focused": "DP-9"},
    "expect": {"targetScreenName": "DP-1", "rules": {"targetScreenName": "focusedFallsBackToPrimary"}} },
  { "id": "TG-09", "why": "General's primary mode builds on the primary only", "call": "screensFor", "fixture": "twoScreens",
    "with": {"general": {"mode": "primary"}},
    "expect": {"mode": "primary", "screens": ["DP-1"], "rules": {"mode": "inheritsGeneral"}} },
  { "id": "TG-10", "why": "no outputs builds nowhere and answers nowhere", "call": "screensFor", "fixture": "twoScreens",
    "with": {"outputs": [], "primary": "", "focused": ""},
    "expect": {"screens": [], "screensShowing": [], "targetScreenName": "", "rules": {"targetScreenName": "noScreen"}} },
  { "id": "TG-11", "why": "the greeter's focused target answers on the focused screen, as every surface's", "call": "screensFor", "fixture": "twoScreens",
    "with": {"target": {"mode": "focused"}},
    "expect": {"targetScreenName": "HDMI-1", "rules": {"targetScreenName": "targetIsFocused"}} }
]
