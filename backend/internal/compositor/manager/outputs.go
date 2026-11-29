package manager

import (
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"slices"
	"strings"
	"sync"
	"time"

	"github.com/axiom-shell/axiom/backend/internal/axerr"
	"github.com/axiom-shell/axiom/backend/internal/compositor/ipc"
	"github.com/axiom-shell/axiom/backend/internal/compositor/render"
	"github.com/axiom-shell/axiom/backend/internal/jsonx"
)

// Outputs are the connected outputs of the compositor running (one of
// Hyprland, niri and sway): read, and set by monitor rules (MonitorRule)
// in the compositor's own terms.
type Outputs struct {
	Hypr *ipc.Hypr
	Niri *ipc.Niri
	Sway *ipc.Sway
}

// OutputsFromEnv are the outputs of the compositor running (ipc.Detect).
func OutputsFromEnv(getenv func(string) string) Outputs {
	getenv = ipc.LiveEnv(getenv)
	return Outputs{Hypr: ipc.HyprFromEnv(getenv), Niri: ipc.NiriFromEnv(getenv), Sway: ipc.SwayFromEnv(getenv)}
}

// Read lists the outputs connected, disabled ones too.
func (o Outputs) Read(ctx context.Context) ([]render.Output, error) {
	switch {
	case o.Hypr != nil:
		return o.Hypr.Outputs(ctx)
	case o.Niri != nil:
		return o.Niri.Outputs(ctx)
	case o.Sway != nil:
		return o.Sway.Outputs(ctx)
	}
	return nil, axerr.New(axerr.Unavailable, "no compositor to read the outputs of")
}

// Apply sets the rules now. details are the outputs connected (Read's, or
// CompositorManager.withOutputDetails), which a rule naming its output or
// mirror by description is resolved in: on Hyprland in its spelling (a
// profile saved under niri may name a make as PNP(XXX)), on niri and sway
// as the connector.
func (o Outputs) Apply(ctx context.Context, rules, details any) error {
	return o.apply(ctx, rules, details, false)
}

// Revert is Apply for rules that picture the outputs as they were before
// an Apply (the Monitors page's revert): on Hyprland every key is said,
// vrr too, a rule's 0 as misc:vrr (render.RevertMonitorCalls). niri and
// sway say them anyway.
func (o Outputs) Revert(ctx context.Context, rules, details any) error {
	return o.apply(ctx, rules, details, true)
}

func (o Outputs) apply(ctx context.Context, rules, details any, revert bool) error {
	switch {
	case o.Hypr != nil:
		spelled, mirrorNames := render.Spelled(rules, details), render.MirrorNames(details)
		calls := render.MonitorCalls(spelled, mirrorNames)
		if revert {
			calls = render.RevertMonitorCalls(spelled, mirrorNames, o.globalVrr(ctx))
		}
		reply, err := o.Hypr.Eval(ctx, strings.Join(calls, "\n"))
		if err != nil {
			return axerr.Wrap(axerr.Unavailable, err, "no reply from Hyprland")
		}
		if reply != "" {
			return axerr.New(axerr.Refused, "Hyprland refused the monitor rules: %s", reply)
		}
	case o.Niri != nil:
		// Each request on its own: one niri refuses doesn't stop the rest
		var refused error
		for _, request := range render.NiriOutputRequests(rules, details).Items {
			if _, err := o.Niri.Request(ctx, json.RawMessage(jsonx.MarshalCompact(request))); errors.Is(err, ipc.ErrRefused) {
				if refused == nil {
					refused = axerr.Wrap(axerr.Refused, err, "")
				}
			} else if err != nil {
				return axerr.Wrap(axerr.Unavailable, err, "no reply from niri")
			}
		}
		if refused != nil {
			return refused
		}
	case o.Sway != nil:
		results, err := o.Sway.Run(ctx, render.SwayOutputCommands(render.SwayConnectorRules(rules, details)))
		if err != nil {
			return axerr.Wrap(axerr.Unavailable, err, "no reply from sway")
		}
		for _, r := range results {
			if !r.Success {
				return axerr.New(axerr.Refused, "sway refused an output command: %s", r.Error)
			}
		}
	default:
		return axerr.New(axerr.Unavailable, "no compositor to set the outputs on")
	}
	return nil
}

// globalVrr is Hyprland's misc:vrr, 0 when it can't be read.
func (o Outputs) globalVrr(ctx context.Context) float64 {
	option, err := o.Hypr.JSON(ctx, "getoption misc:vrr")
	if err != nil {
		slog.Warn("outputs: reading misc:vrr", "err", err)
		return 0
	}
	if o, ok := option.(*jsonx.Object); ok {
		if v, ok := o.Value("int").(float64); ok {
			return v
		}
	}
	return 0
}

// Relight makes rules just applied while no output was on take effect:
// Hyprland sets its monitors again only as one draws a frame, which none
// does while only its headless FALLBACK is left, so it reloads its config
// (which sets them at once). Nothing elsewhere: niri and sway set them as
// they're told.
func (o Outputs) Relight(ctx context.Context) error {
	if o.Hypr == nil {
		return nil
	}
	reply, err := o.Hypr.Eval(ctx, "hl.dispatch(hl.dsp.reload_config())")
	if err != nil {
		return axerr.Wrap(axerr.Unavailable, err, "no reply from Hyprland")
	}
	if reply != "" {
		return axerr.New(axerr.Refused, "Hyprland refused to reload: %s", reply)
	}
	return nil
}

// outputsIO reads and sets the outputs (Outputs; a fake in tests).
type outputsIO interface {
	Read(ctx context.Context) ([]render.Output, error)
	Apply(ctx context.Context, rules, details any) error
	Relight(ctx context.Context) error
}

// profileRules are profiles' rules for outputs: render.HyprlandRules on
// Hyprland, render.SavedRules elsewhere.
func profileRules(hyprland bool, profiles any, outputs []render.Output) []any {
	if hyprland {
		return render.HyprlandRules(profiles, outputs)
	}
	return render.SavedRules(profiles, outputs)
}

// profileSwitch keeps the saved monitor profile (Monitors.items) for
// what's connected applied: read again on each hotplug, applied once per
// set of outputs and rules.
//
// Hyprland, by mode. Included and managed: the module (or the managed
// config) holds only the profile's calls (buildInputs' monitorCalls, which
// an output only turned off leaves alone), rewritten on each switch, so a
// Hyprland reload keeps the profile; a reload after which the file isn't
// loaded (the include line taken out) evaluates it as in detached mode.
// Until the daemon has read the outputs, the file keeps the calls it has
// (render.HyprFileMonitorCalls). Included, the user's own hl.monitor lines
// after the module win over its rules. Detached: nothing is written; the
// switch still runs on every hotplug and its eval is the only copy, which
// Hyprland keeps, the agreed rules for monitors the match leaves out too,
// until a reload drops them, after which the switch evaluates them again,
// so detached modesets once where the profiles agree as well. Without axiom
// running, Hyprland keeps the layout last written and switches no more. The
// greeter's axiom runs the same watch for the greeter's lifetime
// (ProfileWatch). The daemon switches profiles itself, the shell not
// needed: the Manager hears each change of its outputs, reads them once
// they've settled (hotplugDelay), applies the saved profile's rules for
// them (render.SavedRules, Outputs.Apply; once per set of outputs and
// rules, again on the next change after a failed apply), and writes them
// into the files (buildInputs' outputRules), where sway's reload would
// otherwise drop what was set at runtime.
type profileSwitch struct {
	io       outputsIO
	hyprland bool
	// outputs as last read, nil until then
	outputs []render.Output
	// applied: the outputs and rules applied last ("" after a reload,
	// which sets the outputs as the compositor's config says). The
	// Monitors page's outputs.apply leaves it: Hyprland mirroring an
	// output takes its wl_output away and back, a hotplug of the same
	// outputs, and applying the saved profile again then would end the
	// page's trial at once (seen in a nested Hyprland)
	applied string
	// relit: the outputs (by name) last relit with none on (Relight), so
	// the reload that is isn't repeated after it (when the compositor's
	// config keeps them dark)
	relit string
}

// read reads the outputs again.
func (p *profileSwitch) read(ctx context.Context) error {
	outputs, err := p.io.Read(ctx)
	if err != nil {
		return err
	}
	if outputs == nil {
		outputs = []render.Output{}
	}
	p.outputs = outputs
	return nil
}

// rules are profiles' rules for the outputs read ([] for none), nil until
// they're read.
func (p *profileSwitch) rules(profiles any) *jsonx.Array {
	if p.outputs == nil {
		return nil
	}
	return jsonx.Arr(profileRules(p.hyprland, profiles, p.outputs)...)
}

// matched is the name of the saved profile for the outputs read
// (compositor.state's monitorProfile), "" for none or before they're read
func (p *profileSwitch) matched(profiles any) string {
	if p.outputs == nil {
		return ""
	}
	i := render.MatchProfile(profiles, p.outputs)
	if i < 0 {
		return ""
	}
	name, _ := getAny(itemsOf(profiles)[i], "name").(string)
	return name
}

// apply applies profiles' rules for the outputs read, unless they're
// what was applied last for the same outputs or no profile matches. A
// failed apply is tried again on the next call.
func (p *profileSwitch) apply(ctx context.Context, profiles any) error {
	rules := p.rules(profiles)
	if rules == nil || len(rules.Items) == 0 {
		return nil
	}
	names := make([]string, len(p.outputs))
	for i, o := range p.outputs {
		names[i] = o.Name + " " + o.Description
	}
	slices.Sort(names)
	connected := strings.Join(names, "\n")
	key := connected + string(jsonx.MarshalCompact(rules))
	if key == p.applied {
		return nil
	}
	if err := p.io.Apply(ctx, rules, tree(p.outputs)); err != nil {
		return err
	}
	p.applied = key
	// None on (an unplug left only an output a profile turned off): the
	// rules lighting one take effect once, after the compositor's reload
	if slices.ContainsFunc(p.outputs, func(o render.Output) bool { return !o.Disabled }) {
		p.relit = ""
	} else if p.relit != connected {
		p.relit = connected
		return p.io.Relight(ctx)
	}
	return nil
}

// ProfileWatch keeps a saved monitor profile applied where no config
// layer runs (the greeter's Hyprland or sway), as the session's Manager
// does: after each hotplug (Changed), once the outputs have settled (at
// once on Hyprland), it reads them again and applies the profile for them,
// until ctx ends.
type ProfileWatch struct {
	ctx      context.Context
	log      *slog.Logger
	mu       sync.Mutex
	sw       profileSwitch
	profiles any
	timer    *time.Timer
	delay    time.Duration
}

// NewProfileWatch watches the outputs of o's compositor.
func NewProfileWatch(ctx context.Context, o Outputs, log *slog.Logger) *ProfileWatch {
	w := newProfileWatch(ctx, o, log)
	if o.Hypr != nil {
		w.sw.hyprland, w.delay = true, 0
	}
	return w
}

func newProfileWatch(ctx context.Context, io outputsIO, log *slog.Logger) *ProfileWatch {
	w := &ProfileWatch{ctx: ctx, log: log, sw: profileSwitch{io: io}, delay: 500 * time.Millisecond}
	w.timer = time.AfterFunc(time.Hour, w.apply)
	w.timer.Stop()
	context.AfterFunc(ctx, func() { w.timer.Stop() })
	return w
}

// SetProfiles takes the profiles (Monitors.items) and applies the one
// for what's connected.
func (w *ProfileWatch) SetProfiles(profiles any) {
	w.mu.Lock()
	w.profiles = profiles
	w.mu.Unlock()
	w.Changed()
}

// Changed tells of an output connected or gone.
func (w *ProfileWatch) Changed() {
	if w.ctx.Err() == nil {
		w.timer.Reset(w.delay)
	}
}

func (w *ProfileWatch) apply() {
	w.mu.Lock()
	defer w.mu.Unlock()
	if w.ctx.Err() != nil {
		return
	}
	if err := w.sw.read(w.ctx); err != nil {
		w.log.Warn("could not read the outputs", "err", err)
		return
	}
	if err := w.sw.apply(w.ctx, w.profiles); err != nil {
		w.log.Warn("could not apply the monitor profile", "err", err)
	}
}
