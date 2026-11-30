package binds

import (
	"context"
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"sort"
	"strings"
	"unicode"

	"github.com/axiom-shell/axiom/backend/internal/compositor/render"
	"github.com/axiom-shell/axiom/backend/internal/compositor/userconf"
	"github.com/axiom-shell/axiom/backend/internal/jsonx"
)

var (
	swayMods = map[string]string{"mod4": "SUPER", "super": "SUPER", "mod1": "ALT", "alt": "ALT", "ctrl": "CTRL", "control": "CTRL",
		"shift": "SHIFT", "lock": "CAPS", "mod2": "MOD2", "mod3": "MOD3", "mod5": "MOD5"}
	swayModOrder = []string{"SUPER", "CTRL", "ALT", "SHIFT", "CAPS", "MOD2", "MOD3", "MOD5"}
	// Options a moved bind keeps as axiom's flags, in this order
	swayFlags = [][2]string{{"--release", "release"}, {"--locked", "locked"}}
	// Options a moved bind can drop (not --to-code: axiom binds by keysym,
	// which would change the bind on another layout)
	swayHarmless = map[string]bool{"--no-warn": true, "--whole-window": true, "--no-repeat": true}

	swayBlock = regexp.MustCompile(`^(bindsym|bindcode)(\s+--\S+)*\s*\{$`)
	swayBind  = regexp.MustCompile(`^(bindsym|bindcode)\s+(.*)$`)
	swayParts = regexp.MustCompile(`^((?:--\S+\s+)*)(\S*)\s*(.*)$`)
)

func swayKey(combo string, code bool) string {
	var parts []string
	for _, p := range strings.Split(combo, "+") {
		if p != "" {
			parts = append(parts, p)
		}
	}
	if len(parts) == 0 {
		return ""
	}
	var mods []string
	for _, mod := range parts[:len(parts)-1] {
		name, ok := swayMods[strings.ToLower(mod)]
		if !ok {
			return ""
		}
		mods = append(mods, name)
	}
	last := parts[len(parts)-1]
	var key string
	if code {
		for _, r := range last {
			if !unicode.IsDigit(r) {
				return ""
			}
		}
		key = "code:" + last
	} else if m, ok := render.SwayMouseKeys[strings.ToLower(last)]; ok {
		key = m
	} else if len([]rune(last)) == 1 {
		key = strings.ToUpper(last)
	} else {
		key = last
	}
	sort.SliceStable(mods, func(i, j int) bool {
		return slices.Index(swayModOrder, mods[i]) < slices.Index(swayModOrder, mods[j])
	})
	return strings.Join(append(mods, key), " + ")
}

// How sway reads a bind's command (checked against sway 1.12): a config
// file's line is split into words (split_args), each unescaped
// (unescape_string) and joined again; an `exec` of a single quoted word
// then has its quotes taken out (strip_quotes), of several runs as joined
var swayEscapes = map[rune]rune{'\\': '\\', '"': '"', '\'': '\'', 'n': '\n', 't': '\t', 'r': '\r', 'a': '\a', 'b': '\b', 'f': '\f',
	'v': '\v'}

// splitArgs splits at whitespace outside quotes; a backslash escapes
func splitArgs(text string) []string {
	var words []string
	var word strings.Builder
	quote := rune(0)
	escaped := false
	for _, ch := range text {
		switch {
		case escaped:
			word.WriteRune(ch)
			escaped = false
		case ch == '\\':
			word.WriteRune(ch)
			escaped = true
		case quote != 0:
			word.WriteRune(ch)
			if ch == quote {
				quote = 0
			}
		case ch == '"' || ch == '\'':
			word.WriteRune(ch)
			quote = ch
		case unicode.IsSpace(ch):
			if word.Len() > 0 {
				words = append(words, word.String())
			}
			word.Reset()
		default:
			word.WriteRune(ch)
		}
	}
	if word.Len() > 0 {
		words = append(words, word.String())
	}
	return words
}

func unescape(text string) string {
	r := []rune(text)
	var out strings.Builder
	for i := 0; i < len(r); i++ {
		if r[i] == '\\' && i+1 < len(r) {
			if e, ok := swayEscapes[r[i+1]]; ok {
				out.WriteRune(e)
				i++
				continue
			}
		}
		out.WriteRune(r[i])
	}
	return out.String()
}

// stripQuotes takes unescaped quotes out; a ' inside "…" and a " inside
// '…' stay
func stripQuotes(text string) string {
	var out strings.Builder
	inStr, inChr, escaped := false, false, false
	for _, ch := range text {
		switch {
		case ch == '\'' && !inStr && !escaped:
			inChr = !inChr
		case ch == '"' && !inChr && !escaped:
			inStr = !inStr
		default:
			escaped = ch == '\\' && !escaped
			out.WriteRune(ch)
		}
	}
	return out.String()
}

// storedCommand is a bind's command (after its key) as sway keeps it from
// a config file
func storedCommand(text string) string {
	words := splitArgs(text)
	for i, w := range words {
		words[i] = unescape(w)
	}
	return strings.Join(words, " ")
}

// execText is what an `exec` of arguments (as sway keeps them) runs (sway
// drops a leading --no-startup-id)
func execText(arguments string) string {
	words := splitArgs(arguments)
	if len(words) > 0 && words[0] == "--no-startup-id" {
		words = words[1:]
	}
	if len(words) == 1 && (words[0][0] == '"' || words[0][0] == '\'') {
		return stripQuotes(words[0])
	}
	return strings.Join(words, " ")
}

// sway's workspace switches and moves by number or next/prev, the move as
// `move [container|window] [to] workspace`
var (
	swayWorkspace     = regexp.MustCompile(`^workspace (?:number )?([1-9][0-9]*|next|prev)$`)
	swayToWorkspace   = regexp.MustCompile(`^move (?:container |window )?(?:to )?workspace (?:number )?([1-9][0-9]*|next|prev)$`)
	swayWorkspaceStep = map[string]string{"next": "right", "prev": "left"}
)

// swayChained: whether sway runs command as several, split at a ; or ,
// outside quotes (argsep)
func swayChained(command string) bool {
	inStr, inChr, escaped := false, false, false
	for _, ch := range command {
		switch {
		case escaped:
			escaped = false
		case ch == '\\':
			escaped = true
		case ch == '"' && !inChr:
			inStr = !inStr
		case ch == '\'' && !inStr:
			inChr = !inChr
		case (ch == ';' || ch == ',') && !inStr && !inChr:
			return true
		}
	}
	return false
}

func swayAction(command string) *jsonx.Object {
	// Several commands stay sway's, as it splits them
	if swayChained(command) {
		return jsonx.Obj("action", "raw", "argument", command, "compositor", "sway")
	}
	words := strings.Fields(command)
	simple := map[string]string{"kill": "closeWindow", "fullscreen": "fullscreen", "fullscreen toggle": "fullscreen",
		"floating toggle": "toggleFloat", "sticky toggle": "pin", "layout toggle split": "toggleSplit",
		"move position center": "centerWindow", "exit": "exitSession"}
	if action, ok := simple[command]; ok {
		return jsonx.Obj("action", action)
	}
	if len(words) == 2 && words[0] == "focus" && directions[words[1]] {
		return jsonx.Obj("action", "focusDir", "argument", words[1])
	}
	if len(words) == 2 && words[0] == "move" && directions[words[1]] {
		return jsonx.Obj("action", "moveWindowDir", "argument", words[1])
	}
	for _, w := range []struct {
		re        *regexp.Regexp
		nth, step string
	}{{swayWorkspace, "workspaceNth", "workspaceStep"}, {swayToWorkspace, "moveWindowNth", "moveWindowStep"}} {
		if m := w.re.FindStringSubmatch(strings.Join(words, " ")); m != nil {
			if d, ok := swayWorkspaceStep[m[1]]; ok {
				return jsonx.Obj("action", w.step, "argument", d)
			}
			return jsonx.Obj("action", w.nth, "argument", m[1])
		}
	}
	if len(words) > 0 && words[0] == "exec" {
		return execBind(execText(string([]rune(command)[4:])))
	}
	return jsonx.Obj("action", "raw", "argument", command, "compositor", "sway")
}

// swayFiles are user/'s files as sway's `include user/*` reads them, no
// backups
func swayFiles(o Options) []string {
	return userFiles(o.Dir, o.Only, func(name string) bool { return !strings.Contains(name, ".axiom-backup-") })
}

// extractSway reads the bindsym and bindcode lines outside a mode, in
// files read in name order as sway includes them, with the $variables set
// so far as sway reads them: in user/'s earlier files (with --only) and
// what each includes
func extractSway(ctx context.Context, o Options) *jsonx.Object {
	result := emptyResult()
	vars := &render.Vars{}
	// The files whose variables are read: sway includes each once
	seen := map[string]bool{}
	if o.Only != "" {
		all := swayFiles(Options{Dir: o.Dir})
		userconf.SwayVars(all[:max(0, slices.Index(all, filepath.Join(o.Dir, "user", o.Only)))], vars, seen, o.Getenv)
	}
	for _, path := range swayFiles(o) {
		if o.Tracked(ctx, path) {
			push(result, "tracked", path)
		}
		data, err := os.ReadFile(path)
		if err != nil {
			continue
		}
		// The open blocks: whether each is a bindsym/bindcode one
		var blocks []bool
		// Whether the line before ended in \ (this one is part of its
		// statement), and this one does
		after, continued := false, false
		for n, raw := range userconf.SplitLines(strings.ToValidUTF8(string(data), "�")) {
			number := n + 1
			line := strings.TrimSpace(raw)
			after, continued = continued, strings.HasSuffix(strings.TrimRightFunc(raw, unicode.IsSpace), `\`)
			if after || line == "" || strings.HasPrefix(line, "#") {
				continue
			}
			if m := render.SwaySetLine.FindStringSubmatch(line); m != nil {
				vars.Set(m[1], strings.TrimSpace(vars.Expand(m[2])))
				continue
			}
			if names, ok := userconf.SwayIncludes(line, path, vars, o.Getenv); ok {
				userconf.SwayVars(names, vars, seen, o.Getenv)
				continue
			}
			if strings.HasSuffix(line, "{") {
				blocks = append(blocks, swayBlock.MatchString(line))
				continue
			}
			if line == "}" {
				if len(blocks) > 0 {
					blocks = blocks[:len(blocks)-1]
				}
				continue
			}
			if len(blocks) > 0 && !slices.Contains(blocks, false) {
				combo := strings.Fields(vars.Expand(line))[0]
				push(result, "kept", keptEntry(path, number, combo, "block", ""))
				continue
			}
			bind := swayBind.FindStringSubmatch(line)
			if bind == nil || len(blocks) > 0 {
				continue
			}
			parts := swayParts.FindStringSubmatch(vars.Expand(bind[2]))
			flags := strings.Fields(parts[1])
			combo := parts[2]
			command := storedCommand(parts[3])
			if continued {
				push(result, "kept", keptEntry(path, number, combo, "continued", ""))
				continue
			}
			var other []string
			for _, f := range flags {
				if !slices.ContainsFunc(swayFlags, func(s [2]string) bool { return s[0] == f }) && !swayHarmless[f] {
					other = append(other, f)
				}
			}
			key := swayKey(combo, bind[1] == "bindcode")
			// Without --whole-window, a mouse bind works only over a title
			// bar; axiom writes its own for the whole window
			if k := render.SwayKeyOf(key); len(other) == 0 && k != nil && k.Mouse && !slices.Contains(flags, "--whole-window") {
				other = append(other, "title bar")
			}
			if len(other) > 0 {
				push(result, "kept", keptEntry(path, number, combo, "options", strings.Join(other, " ")))
				continue
			}
			if key == "" || command == "" {
				push(result, "kept", keptEntry(path, number, combo, "key", ""))
				continue
			}
			extra := jsonx.NewObject()
			for _, f := range swayFlags {
				if slices.Contains(flags, f[0]) {
					extra.Set(f[1], true)
				}
			}
			// A moved bind repeats only where axiom's action does or as a raw
			// command without --no-repeat: sway's implicit repeat isn't
			// carried over, since the binds are shared with Hyprland
			entry := movedBind(key, swayAction(command), extra, !slices.Contains(flags, "--no-repeat"))
			push(result, "binds", entry)
			push(result, "sites", jsonx.Obj("file", path, "line", float64(number), "binds", jsonx.Arr(entry), "text", raw))
		}
	}
	return result
}
