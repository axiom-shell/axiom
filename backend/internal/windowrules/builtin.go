package windowrules

import (
	"regexp"
	"strings"

	"github.com/axiom-shell/axiom/backend/internal/jsonx"
)

// builtin is one built-in switch as a rule: key is its WindowRules.switches
// key, rule its icon, windows, window and shell in config form (what a user would
// save), so Builtins and Copy as rule read one source.
type builtin struct {
	key, name string
	on        func(Switches) bool
	rule      func(Switches) *jsonx.Object
}

// builtins is the table; its order is the priority, below every rule of the
// user's. The ids start with "_", outside the pattern of a rule id the page
// makes, and valid in a Hyprland rule name.
var builtins = []builtin{
	{
		key: "steamFloat", name: "Float Steam's small windows",
		on: func(s Switches) bool { return s.SteamFloat },
		// Every Steam window but the main one and Big Picture, in any Steam
		// language: only the main window's title is the same in all. The
		// positive "matches ." keeps a window with no title yet tiled, so the
		// main window never floats by mistake.
		rule: func(Switches) *jsonx.Object {
			return jsonx.Obj(
				"icon", "picture_in_picture",
				"windows", jsonx.Arr(jsonx.Obj("conditions", jsonx.Arr(
					condObj("appId", "is", "steam"),
					condObj("title", "matches", "."),
					condObj("title", "isNot", "Steam"),
					condObj("title", "isNot", "Steam Big Picture Mode"),
				))),
				"window", jsonx.Obj("float", true),
			)
		},
	},
	{
		key: "gamesSpecial", name: "Send games to a special workspace",
		on: func(s Switches) bool { return s.GamesSpecial.Enabled },
		// Kind 0 is written (Steam games), kind 1 is live: the other
		// launchers' games are moved just after they open.
		rule: func(s Switches) *jsonx.Object {
			return jsonx.Obj(
				"icon", "sports_esports",
				"windows", jsonx.Arr(
					jsonx.Obj("conditions", jsonx.Arr(condObj("appId", "matches", `^steam_app_\d+$`))),
					jsonx.Obj("conditions", jsonx.Arr(condObj("game", "is", ""))),
				),
				"window", jsonx.Obj("special", jsonx.Obj("id", s.GamesSpecial.Special.ID, "silent", s.GamesSpecial.Special.Silent)),
			)
		},
	},
	{
		key: "pictureInPicture", name: "Float picture-in-picture videos",
		on: func(s Switches) bool { return s.PictureInPicture },
		// Title only: Firefox and Chromium name the window, no other signal
		// tells it from the browser's. No app id, so every Firefox and Chromium
		// fork matches; no size, so the browser's own keeps the video's aspect.
		// English titles; translated browsers miss.
		rule: func(Switches) *jsonx.Object {
			return jsonx.Obj(
				"icon", "picture_in_picture_alt",
				"windows", jsonx.Arr(jsonx.Obj("conditions", jsonx.Arr(
					condObj("title", "matches", `^(Picture-in-Picture|Picture in picture)$`),
				))),
				"window", jsonx.Obj("float", true, "pin", true),
			)
		},
	},
	{
		key: "utilityFloat", name: "Float utility windows",
		on: func(s Switches) bool { return s.UtilityFloat },
		// Compositors float a window with a parent or a fixed size on their
		// own, so a picker may open floating without the rule (floating twice
		// is a no-op). sway also matches the app id on class, but these apps'
		// X11 classes are capitalised, so an X11 build doesn't match. A wrong
		// id floats nothing.
		rule: func(Switches) *jsonx.Object {
			quoted := make([]string, len(utilityAppIDs))
			for i, id := range utilityAppIDs {
				quoted[i] = regexp.QuoteMeta(id)
			}
			return jsonx.Obj(
				"icon", "tune",
				"windows", jsonx.Arr(jsonx.Obj("conditions", jsonx.Arr(
					condObj("appId", "matches", "^("+strings.Join(quoted, "|")+")$"),
				))),
				"window", jsonx.Obj("float", true),
			)
		},
	},
	{
		key: "fullscreenAwake", name: "Keep the screen awake while fullscreen",
		on: func(s Switches) bool { return s.FullscreenAwake },
		// "appId matches .*" is how a rule says any window (a kind with no
		// condition is refused). A shell-only rule is never written. Any
		// window on any workspace counts, so a fullscreen window on a hidden
		// workspace holds it; on niri a maximized one as big as its output
		// does too (compositor/windows).
		rule: func(Switches) *jsonx.Object {
			return jsonx.Obj(
				"icon", "coffee",
				"windows", jsonx.Arr(jsonx.Obj("conditions", jsonx.Arr(condObj("appId", "matches", ".*")))),
				"shell", jsonx.Obj("keepAwake", jsonx.Obj("enabled", true, "when", "fullscreen")),
			)
		},
	},
}

// utilityAppIDs are the Wayland app ids Float utility windows matches: file
// picker portals, polkit agents, volume, network and Bluetooth apps, and the
// helpers axiom launches (screenshot editor, dialogs, Qt theme settings).
var utilityAppIDs = []string{
	"xdg-desktop-portal-gtk", "xdg-desktop-portal-gnome",
	"org.freedesktop.impl.portal.desktop.kde",
	"org.kde.polkit-kde-authentication-agent-1", "polkit-gnome-authentication-agent-1",
	"org.pulseaudio.pavucontrol", "pavucontrol", "com.saivert.pwvucontrol",
	"nm-connection-editor", "blueman-manager",
	// axiom's own helpers. Read from desktop files and binaries: com.gabm.satty
	// (older: satty), org.gnome.Zenity (older: zenity), qt5ct, qt6ct. Unverified:
	// swappy, kdialog, org.kde.kdialog, blueberry.py, pavucontrol-qt.
	"com.gabm.satty", "satty", "swappy", "zenity", "org.gnome.Zenity",
	"kdialog", "org.kde.kdialog", "blueberry.py", "pavucontrol-qt", "qt5ct", "qt6ct",
}

func condObj(field, op, value string) *jsonx.Object {
	return jsonx.Obj("field", field, "op", op, "value", value)
}

// Builtins are the switched-on built-in rules (WindowRules.switches) with no
// issue, in table order: they rank below every rule of the user's.
func Builtins(s Switches, issues []Issue) []Rule {
	var out []Rule
	for _, b := range builtins {
		if !b.on(s) || switchIssue(b.key, issues) {
			continue
		}
		r := parseRule(b.rule(s))
		r.ID, r.Name, r.Enabled = "_"+b.key, b.name, true
		out = append(out, r)
	}
	return out
}

// switchIssue: an issue of the switch (Rule "") at its path or under it.
func switchIssue(key string, issues []Issue) bool {
	p := "switches." + key
	for _, i := range issues {
		if i.Rule == "" && (i.Path == p || strings.HasPrefix(i.Path, p+".")) {
			return true
		}
	}
	return false
}

// BuiltinRule is the built-in switch key's rule in config form ({icon,
// windows, window, shell}) for s's values: what Copy as rule adds. false: no such key.
func BuiltinRule(key string, s Switches) (*jsonx.Object, bool) {
	for _, b := range builtins {
		if b.key == key {
			return b.rule(s), true
		}
	}
	return nil, false
}

// BuiltinIDs are the built-in rules' ids, which no rule of the user's can take.
func BuiltinIDs() []string {
	ids := make([]string, len(builtins))
	for i, b := range builtins {
		ids[i] = "_" + b.key
	}
	return ids
}

// Effective are the rules to write and match: Usable, then Builtins. It is the
// one entry point: the compositor manager (the writers and the report rows, so
// placement on sway and for the live kinds reads a switch like any rule) and the
// engine's configure (matching, placement, Apply) call it. Engine.Match stays on
// the draft's own rules, so Settings › Window rules counts only yours.
func Effective(c Config, issues []Issue) []Rule {
	return append(Usable(c, issues), Builtins(c.Switches, issues)...)
}
