package windowrules

import "strings"

// KindFor is the kind a rule made from a window with facts f starts with
// (Q1): its app id, a Steam game id for steam_app_N, else its process,
// else its title; one condition, op "is". Empty facts: appId is "". What a
// window gives a rule is decided once, in Go: the daemon's
// windowRules.fromWindow calls it, and the picker, /rule and
// `axiom ipc windowRules fromFocused` all go through that.
func KindFor(f Facts) Kind {
	c := Condition{Field: FieldAppID, Op: OpIs, Value: f.AppID}
	switch {
	case f.AppID != "":
		if n, ok := strings.CutPrefix(f.AppID, "steam_app_"); ok && AllDigits(n) {
			c = Condition{Field: FieldSteamGame, Op: OpIs, Value: n}
		}
	case f.Process != nil && f.Process.Name != "":
		c = Condition{Field: FieldProcess, Op: OpIs, Value: f.Process.Name}
	case f.Title != "":
		c = Condition{Field: FieldTitle, Op: OpIs, Value: f.Title}
	}
	return Kind{Conditions: []Condition{c}}
}
