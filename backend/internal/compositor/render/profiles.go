package render

import (
	"regexp"
	"slices"
	"strings"

	"github.com/axiom-shell/axiom/backend/internal/jsonx"
)

// Output is a connected output as the profile picker sees it: its
// connector, its description as the shell gives it ("make model serial",
// the parts the compositor knows) and whether it's off.
type Output struct {
	Name        string `json:"name"`
	Description string `json:"description"`
	Disabled    bool   `json:"disabled"`
}

// names is whether a rule's output ("desc:" and a description, or a
// connector) is the output with this name and description.
func names(output, name, description string) bool {
	if desc, ok := strings.CutPrefix(output, "desc:"); ok {
		return sameDescription(description, desc)
	}
	return name == output
}

// pnpMake is niri's spelling of a make it has no name for ("PNP(AOC)"),
// which Hyprland and sway give as the bare code ("AOC")
var pnpMake = regexp.MustCompile(`^PNP\(([^)]*)\)`)

// sameDescription is whether two descriptions name one monitor: trimmed,
// and with niri's PNP(XXX) make the bare code, so a profile saved under
// one compositor matches under another
func sameDescription(a, b string) bool {
	return pnpMake.ReplaceAllString(trim(a), "$1") == pnpMake.ReplaceAllString(trim(b), "$1")
}

// spelled is rule with a "desc:" output in the running compositor's
// spelling, as a profile saved under another may name a make its own way:
// the description of the output it names among outputs, or, naming none,
// with niri's PNP(XXX) make the bare code (only Hyprland, which gives the
// bare code, writes a rule for a monitor not connected).
func spelled(rule any, outputs []Output) any {
	desc, ok := strings.CutPrefix(ruleOutput(rule), "desc:")
	if !ok {
		return rule
	}
	spelling := pnpMake.ReplaceAllString(trim(desc), "$1")
	for _, o := range outputs {
		if sameDescription(o.Description, desc) {
			spelling = trim(o.Description)
			break
		}
	}
	if spelling == desc {
		return rule
	}
	// a "desc:" output means rule is an object (get)
	copied := jsonx.Clone(rule).(*jsonx.Object)
	copied.Set("output", "desc:"+spelling)
	return copied
}

// Spelled is rules with each "desc:" output in the running compositor's
// spelling (spelled) against details (the outputs connected, as
// Outputs.Read or the shell's withOutputDetails gives them): what
// outputs.apply sends Hyprland, as the profile switch's rules are.
func Spelled(rules, details any) *jsonx.Array {
	var outputs []Output
	for _, d := range items(details) {
		outputs = append(outputs, Output{Name: str(or(get(d, "name"), "")), Description: str(or(get(d, "description"), ""))})
	}
	out := jsonx.Arr()
	for _, rule := range items(rules) {
		out.Append(spelled(rule, outputs))
	}
	return out
}

// ruleOutput is a rule's output, "" when it has none.
func ruleOutput(rule any) string { return str(or(get(rule, "output"), "")) }

// connected is whether a rule's output names one of outputs.
func connected(output string, outputs []Output) bool {
	for _, o := range outputs {
		if names(output, o.Name, o.Description) {
			return true
		}
	}
	return false
}

// MatchProfile is the index of the saved profile (Monitors.items) for
// what's connected, or -1 when none turns any output on. Only enabled
// outputs count, unless none is (a profile that turned the laptop's panel
// off, its external monitor unplugged): then every connected output does,
// so the profile turning one on is picked rather than none. A profile
// listing exactly those wins (a disabled rule's output may be missing),
// else the one turning on most of them; ties go to the earlier profile
// (compositor.state names it for Settings › Monitors).
func MatchProfile(profiles any, outputs []Output) int {
	on := enabled(outputs)
	if len(on) == 0 {
		on = outputs
	}
	best, bestScore := -1, 0
	for i, profile := range items(profiles) {
		rules := items(get(profile, "outputs"))
		score, exact := 0, true
		for _, rule := range rules {
			found := connected(ruleOutput(rule), on)
			disabled := truthy(get(rule, "disabled"))
			if found && !disabled {
				score++
			}
			if !found && !disabled {
				exact = false
			}
		}
		for _, o := range on {
			exact = exact && slices.ContainsFunc(rules, func(rule any) bool { return names(ruleOutput(rule), o.Name, o.Description) })
		}
		if exact && score > 0 {
			score += 1000
		}
		if score > bestScore {
			best, bestScore = i, score
		}
	}
	return best
}

// SavedRules is the matched profile's rules naming a connected output
// (disabled ones too, so an output turned off stays off), or none when no
// profile matches: what a compositor is told to apply for what's
// connected, each output in its spelling (spelled).
//
// With no output on and no profile turning one on, it's a rule turning
// one on as the compositor would (lit), so an unplug never leaves every
// output dark.
func SavedRules(profiles any, outputs []Output) []any {
	index := MatchProfile(profiles, outputs)
	if index < 0 {
		if lit := lit(outputs); lit != "" {
			rule := jsonx.Obj()
			rule.Set("output", lit)
			return []any{rule}
		}
		return nil
	}
	var out []any
	for _, rule := range items(get(items(profiles)[index], "outputs")) {
		if connected(ruleOutput(rule), outputs) {
			out = append(out, spelled(rule, outputs))
		}
	}
	return out
}

// enabled are the outputs that are on.
func enabled(outputs []Output) []Output {
	var on []Output
	for _, o := range outputs {
		if !o.Disabled {
			on = append(on, o)
		}
	}
	return on
}

// lit is the connector of the output to turn on when every connected one
// is off: the laptop's panel (eDP, LVDS, DSI) if there is one, else the
// first; "" when one is on or none is connected.
func lit(outputs []Output) string {
	if len(outputs) == 0 || len(enabled(outputs)) > 0 {
		return ""
	}
	for _, o := range outputs {
		for _, panel := range []string{"eDP", "LVDS", "DSI"} {
			if strings.HasPrefix(o.Name, panel) {
				return o.Name
			}
		}
	}
	return outputs[0].Name
}

// HyprlandRules is SavedRules for Hyprland, which lays a monitor plugged in
// out itself before the daemon's switch lands: with them, for each output
// a profile names that the matched profile's rules leave out, connected or
// not, the rule every profile naming it agrees on (an external monitor
// always set the same way), so it's laid out once, on plug and after the
// switch alike. An output the profiles set differently gets no rule
// (Hyprland's own layout, then the switch: a second modeset), as do an
// unplugged monitor named by description and the connector a profile last
// saw it on (its label), named by another, when their rules disagree.
func HyprlandRules(profiles any, outputs []Output) []any {
	out := SavedRules(profiles, outputs)
	if out == nil {
		return nil
	}
	var covered []Output
	for _, o := range outputs {
		if slices.ContainsFunc(out, func(rule any) bool { return names(ruleOutput(rule), o.Name, o.Description) }) {
			covered = append(covered, o)
		}
	}
	var order []string
	agreed := map[string]any{}
	specs := map[string]string{}
	// seenOn: the connectors (rules' labels) each monitor named by
	// description and not connected was last seen on
	seenOn := map[string][]string{}
	for _, profile := range items(profiles) {
		for _, rule := range items(get(profile, "outputs")) {
			rule = spelled(rule, outputs)
			output := ruleOutput(rule)
			if output == "" || connected(output, covered) {
				continue
			}
			if label := str(or(get(rule, "label"), "")); strings.HasPrefix(output, "desc:") && label != "" && !connected(output, outputs) {
				seenOn[output] = append(seenOn[output], label)
			}
			spec := InlineSpec(MonitorSpec(rule))
			if seen, ok := specs[output]; !ok {
				order = append(order, output)
				specs[output], agreed[output] = spec, rule
			} else if seen != spec {
				agreed[output] = nil
			}
		}
	}
	// An unplugged monitor named by description may be the one another
	// profile names by the connector it was seen on: where the two rules
	// disagree, neither is written (Hyprland would apply the later)
	for output, labels := range seenOn {
		for _, label := range labels {
			if spec, ok := specs[label]; ok && !connected(label, outputs) && spec != specs[output] {
				agreed[output], agreed[label] = nil, nil
			}
		}
	}
	for _, output := range order {
		if agreed[output] != nil {
			out = append(out, agreed[output])
		}
	}
	return out
}
