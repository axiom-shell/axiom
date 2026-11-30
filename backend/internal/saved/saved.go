// Package saved keeps named snapshots of the config (saved/<name>.json in
// the config folder) and shares configs: the examples shipped in the tree,
// files imported, exports written to the home folder.
//
// A snapshot holds what share.Snapshot picks (the look, personal parts,
// commands, and the wallpaper setup), in the export format, so a saved file
// can be shared or imported as it is. Restoring applies it like an example,
// plus its wallpaper setup where the files are still there. Restoring one
// or applying a shared file (an example, an import, a community setup)
// first keeps the running config: its edits go into the active snapshot.
// One is always active: with none (a first start, or its file gone), the
// running config is saved as "My setup". An applied file (the defaults
// too) becomes the active snapshot at once; untouched, it goes once
// another replaces it, as that file applies it again. Nothing loaded
// changes a takeover setting (x-takeover): the store keeps them. Any format
// axiom reads is taken (an older file is converted on the way).
//
// An applied file is saved as its own snapshot (example-<name>,
// import-<title>, community-<id>, defaults). A name taken by one that isn't
// a copy takes the next free one, example-a 2, so applying an example again
// never replaces what was made of it, nor climbs to example-a 3. Restoring
// keeps the running config first and drops the untouched copy it replaces,
// except when restoring the active snapshot itself (Revert: its edits are
// discarded).
//
// An example setup is built in the shell, exported with both switches off
// unless it needs a command (an export holds only the look, minus defaults;
// wallpapers, accounts and paths are machine scope and monitors go only by
// place, so none is added by hand). Move it to data/examples/<name>.json
// and fill in its `meta`: { "title": "…", "description": "…" }.
package saved

import (
	"encoding/json"
	"errors"
	"fmt"
	"io/fs"
	"log/slog"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"sync"
	"time"

	"github.com/axiom-shell/axiom/backend/internal/axerr"
	"github.com/axiom-shell/axiom/backend/internal/config"
	"github.com/axiom-shell/axiom/backend/internal/fsx"
	"github.com/axiom-shell/axiom/backend/internal/jsonx"
	"github.com/axiom-shell/axiom/backend/internal/migrate/convert"
	"github.com/axiom-shell/axiom/backend/internal/migrate/legacy"
	"github.com/axiom-shell/axiom/backend/internal/migrate/steps"
	"github.com/axiom-shell/axiom/backend/internal/share"
	"github.com/axiom-shell/axiom/backend/internal/store"
)

// Options configure a Service.
type Options struct {
	Dir      string // the config folder: snapshots in saved/
	Examples string // the tree's examples/
	Home     string // where exports go
	UIState  string // the file remembering the active snapshot
	Store    *store.Store
	// Pipeline is the store's (it changes when the schema is rebuilt)
	Pipeline func() config.Pipeline
	Now      func() time.Time
	Log      *slog.Logger
	// OnState is told whenever State changes (pushed as saved.state); it
	// must not call back into the service
	OnState func(State)
	// LiveRestores, set for dev mode's config, says the installed axiom
	// can restore a snapshot (its file): one on disk it says so of is never
	// written over (saved/ is shared). A save of that name is refused, and
	// the running config is kept under another name (plan); nil: none.
	LiveRestores func(snapshot *jsonx.Object) bool
}

// State is what the settings page shows of the snapshots.
type State struct {
	// The snapshot the running config was last saved as or restored from,
	// "" only until Changed saves it as "My setup" (as it does once this
	// one's file is gone: hasActive)
	Active string `json:"active"`
	// The shared setup it was saved from, unchanged since ("" for one the
	// user saved)
	ActiveSource string `json:"activeSource"`
	// The running config's snapshot parts differ from the active one's
	Modified bool `json:"modified"`
	// The snapshot an apply or restore saves the running config into
	// first, "" when it's on disk already (plan)
	Keep string `json:"keep"`
}

// Entry is one snapshot on disk.
type Entry struct {
	Name     string    `json:"name"`
	Title    string    `json:"title"`
	Modified time.Time `json:"modified"`
}

// Example is one of the tree's examples, with what a preview draws of it:
// its theme, the screen border, and its shown bars and docks.
type Example struct {
	Name         string        `json:"name"`
	Title        string        `json:"title"`
	Description  string        `json:"description"`
	Theme        string        `json:"theme"`
	ScreenBorder bool          `json:"screenBorder"`
	Bars         []ExampleBar  `json:"bars"`
	Docks        []ExampleDock `json:"docks"`
}

// ExampleBar is an example's bar: its edge, its surface (bar, pills,
// none) and whether it floats.
type ExampleBar struct {
	Location string `json:"location"`
	Surface  string `json:"surface"`
	Floating bool   `json:"floating"`
}

// ExampleDock is an example's dock: its edge.
type ExampleDock struct {
	Edge string `json:"edge"`
}

// Preview is a shared file read for the settings page to confirm.
type Preview struct {
	Name        string `json:"name"`
	Title       string `json:"title"`
	Description string `json:"description"`
	Path        string `json:"path"`
	// It holds preferences, keybinds or apps (personal), or commands
	HasPersonal bool `json:"hasPersonal"`
	HasCommands bool `json:"hasCommands"`
}

// Applied says what an apply or restore did: the snapshot the config
// before it was saved into ("" when it was already on disk), and the one
// the result is.
type Applied struct {
	Name  string `json:"name"`
	Kept  string `json:"kept"`
	Saved string `json:"saved"`
}

// Service is the snapshots and sharing, over one store.
type Service struct {
	opts Options

	mu sync.Mutex // one change at a time: a keep, then its apply
	// the active snapshot's parts as it loads, for Modified
	baseline *jsonx.Object
	state    State
	// the active snapshot's meta.kind: kindCopy or "" (the user's)
	activeKind string
}

// New returns a service, its active snapshot read back.
func New(opts Options) *Service {
	if opts.Now == nil {
		opts.Now = time.Now
	}
	if opts.Log == nil {
		opts.Log = slog.New(slog.DiscardHandler)
	}
	s := &Service{opts: opts}
	// Made up front: the shell's file list watches it from the start
	if opts.Dir != "" {
		_ = os.MkdirAll(s.savedDir(), 0o700)
	}
	var remembered struct {
		Active string `json:"active"`
	}
	if got, r, _ := fsx.ReadJSON[struct {
		Active string `json:"active"`
	}](opts.UIState, fsx.ReadOptions{}); r.Status == fsx.OK {
		remembered = got
	}
	s.setActive(remembered.Active, nil, "", "")
	return s
}

func (s *Service) savedDir() string { return filepath.Join(s.opts.Dir, "saved") }

var unsafeName = regexp.MustCompile(`[^A-Za-z0-9 _.-]`)

// Sanitize is a snapshot's file name for a name typed: letters, digits,
// space, _ . -, no leading dot.
func Sanitize(name string) string {
	return strings.TrimLeft(unsafeName.ReplaceAllString(strings.TrimSpace(name), "_"), ".")
}

// What a snapshot is for, in its meta.kind: a decision about a snapshot
// reads this, never its name. None (every file saved before kinds) is the
// user's: never replaced or deleted unasked.
//
// kindCopy is the copy an applied file (an example, a community setup, the
// defaults) was saved as: deleted once something else replaces it, as that
// file applies it again.
const kindCopy = "copy"

// mySetup is the name the running config is saved under when no snapshot
// is active (a free one past the user's).
const mySetup = "My setup"

func (s *Service) path(name string) string {
	return filepath.Join(s.savedDir(), Sanitize(name)+".json")
}

// List is every snapshot, newest first.
func (s *Service) List() ([]Entry, error) {
	entries, err := os.ReadDir(s.savedDir())
	if errors.Is(err, fs.ErrNotExist) {
		return []Entry{}, nil
	}
	if err != nil {
		return nil, err
	}
	out := []Entry{}
	for _, e := range entries {
		name, ok := strings.CutSuffix(e.Name(), ".json")
		if !ok || !e.Type().IsRegular() {
			continue
		}
		info, err := e.Info()
		if err != nil {
			continue
		}
		title := name
		if parsed, err := readJSON(filepath.Join(s.savedDir(), e.Name())); err == nil {
			if t := header(parsed).Title; t != "" {
				title = t
			}
		}
		out = append(out, Entry{Name: name, Title: title, Modified: info.ModTime()})
	}
	sort.SliceStable(out, func(i, j int) bool { return out[i].Modified.After(out[j].Modified) })
	return out, nil
}

// State is the active snapshot and whether the config has changed since.
func (s *Service) State() State {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.state
}

// Changed recomputes Modified after the config changed (or at the start),
// telling OnState; with no snapshot active, it saves the running config as
// one (plan). The store's change events come while an apply may hold the
// service, so they call it on a goroutine of their own.
func (s *Service) Changed() {
	s.mu.Lock()
	before := s.state
	if _, st := s.opts.Store.Config(); !st.Blocked && !s.hasActive() {
		if _, err := s.save(s.plan(), "", ""); err != nil {
			s.opts.Log.Warn("could not save the running config", "err", err)
		}
	}
	s.state.Modified = s.modified()
	s.state.Keep = s.plan()
	after := s.state
	s.mu.Unlock()
	if after != before && s.opts.OnState != nil {
		s.opts.OnState(after)
	}
}

func (s *Service) modified() bool {
	if s.state.Active == "" || s.baseline == nil {
		return false
	}
	cfg, st := s.opts.Store.Config()
	if st.Defaults {
		// The file didn't load: nothing was changed, only not read
		return false
	}
	return !jsonx.Equal(share.Snapshot(s.opts.Pipeline().Schema(), cfg), s.baseline)
}

// Save writes the running config's snapshot parts as name (replacing one
// of that name), and makes it the active one. source: the shared setup it
// holds as applied. It returns the name it was saved as.
func (s *Service) Save(name, source string) (string, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.save(name, source, "")
}

func (s *Service) save(name, source, kind string) (string, error) {
	file := Sanitize(name)
	if file == "" {
		return "", axerr.New(axerr.BadRequest, "a snapshot needs a name")
	}
	cfg, st := s.opts.Store.Config()
	if st.Defaults {
		return "", axerr.New(axerr.Conflict, "config.json didn't load: the defaults running aren't saved as a config")
	}
	if s.protected(file) {
		return "", axerr.New(axerr.Conflict, "%q is a snapshot the installed axiom can restore: dev mode saves under a new name", file)
	}
	sch := s.opts.Pipeline().Schema()
	out := envelope(file, "", source, kind)
	body := share.Sparse(sch, share.Snapshot(sch, cfg)).(*jsonx.Object)
	for _, k := range body.Keys() {
		out.Set(k, body.Value(k))
	}
	if err := os.MkdirAll(s.savedDir(), 0o700); err != nil {
		return "", err
	}
	if err := fsx.WriteFile(s.path(file), jsonx.Marshal(out), 0o600); err != nil {
		return "", axerr.Wrap(axerr.Unavailable, err, "saving %s", file)
	}
	s.setActive(file, cfg, source, kind)
	s.opts.Log.Info("saved the config", "as", file)
	return file, nil
}

// envelope is a shared file's head: its format and version, and meta.
func envelope(title, description, source, kind string) *jsonx.Object {
	meta := jsonx.Obj("title", title, "description", description)
	if source != "" {
		meta.Set("source", source)
	}
	if kind != "" {
		meta.Set("kind", kind)
	}
	return jsonx.Obj("format", float64(convert.Format), "version", float64(steps.Current()), "meta", meta)
}

// Restore applies the snapshot name: its parts, and its wallpaper setup
// where the files are still there; it becomes the active one, after the
// running config is kept (keep).
func (s *Service) Restore(name string) (Applied, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	path := s.path(name)
	parsed, err := readJSON(path)
	if err != nil {
		return Applied{}, axerr.Wrap(axerr.NotFound, err, "%q can't be read", name)
	}
	loaded, err := s.load(parsed)
	if err != nil {
		return Applied{}, err
	}
	result := Applied{Name: Sanitize(name), Saved: Sanitize(name)}
	h := header(parsed)
	sch := s.opts.Pipeline().Schema()
	var existing []string
	for _, file := range share.SnapshotFiles(sch, loaded) {
		if _, err := os.Stat(file); err == nil {
			existing = append(existing, file)
		}
	}
	current, _ := s.opts.Store.Config()
	applied := share.Apply(sch, current, loaded, share.Everything, nil)
	applied = share.WithSnapshot(sch, applied, loaded, existing)
	// Restoring the active one itself discards its edits (Revert)
	if result.Name != s.state.Active {
		if err := s.keep(&result); err != nil {
			return Applied{}, err
		}
	}
	previous, copied := s.state.Active, s.activeKind == kindCopy
	if _, err := s.opts.Store.Replace(applied.(*jsonx.Object), store.SetOptions{Restore: true}); err != nil {
		return result, err
	}
	after, _ := s.opts.Store.Config()
	s.setActive(result.Name, after, h.Source, h.Kind)
	if copied {
		s.drop(previous, result.Name)
	}
	s.opts.Log.Info("restored a saved config", "name", name, "kept", result.Kept)
	return result, nil
}

// Remove deletes the snapshot name; the active one's running config is
// then saved as "My setup" (Changed).
func (s *Service) Remove(name string) error {
	s.mu.Lock()
	err := s.remove(name)
	s.mu.Unlock()
	s.Changed()
	return err
}

func (s *Service) remove(name string) error {
	if err := os.Remove(s.path(name)); err != nil && !errors.Is(err, fs.ErrNotExist) {
		return err
	}
	if Sanitize(name) == s.state.Active {
		s.setActive("", nil, "", "")
	}
	return nil
}

// keep saves the running config where plan says, naming it in result.
// Saved into, a kindCopy one is the user's.
func (s *Service) keep(result *Applied) error {
	into := s.plan()
	if into == "" {
		return nil
	}
	if _, err := s.save(into, "", ""); err != nil {
		return err
	}
	result.Kept = into
	return nil
}

// plan says where the running config goes before something replaces it:
// into the active snapshot when it has edits ("" unchanged: it's on disk),
// and with none active a new snapshot of the user's, mySetup; nowhere
// while the store runs on the defaults.
func (s *Service) plan() string {
	if _, st := s.opts.Store.Config(); st.Defaults {
		return "" // the file didn't load: nothing of the user's runs
	}
	if !s.hasActive() {
		return s.freeName(mySetup, false)
	}
	if s.modified() {
		if s.protected(s.state.Active) {
			return s.freeName(s.state.Active+" (dev)", false)
		}
		return s.state.Active
	}
	return ""
}

// protected says the snapshot name is on disk and LiveRestores says the
// installed axiom restores it (one that can't be read counts: it may be
// the user's).
func (s *Service) protected(name string) bool {
	if s.opts.LiveRestores == nil {
		return false
	}
	parsed, err := readJSON(s.path(name))
	if errors.Is(err, fs.ErrNotExist) {
		return false
	}
	obj, ok := parsed.(*jsonx.Object)
	return err != nil || !ok || s.opts.LiveRestores(obj)
}

// hasActive says whether a snapshot is active: loaded, its file there.
func (s *Service) hasActive() bool {
	if s.state.Active == "" || s.baseline == nil {
		return false
	}
	_, err := os.Stat(s.path(s.state.Active))
	return err == nil
}

// freeName is base, or "base <n>": the first name no snapshot has, or with
// copies one an applied file was saved as (kindCopy: that file makes it
// again).
func (s *Service) freeName(base string, copies bool) string {
	name := base
	for n := 2; ; n++ {
		path := s.path(name)
		// Any error but "it's there" counts as free: save then says what's
		// wrong
		if _, err := os.Stat(path); err != nil {
			return name
		}
		// One that can't be read is taken: it may be the user's; so is one
		// dev mode keeps for the installed axiom
		if parsed, err := readJSON(path); copies && err == nil && header(parsed).Kind == kindCopy && !s.protected(name) {
			return name
		}
		name = fmt.Sprintf("%s %d", base, n)
	}
}

// drop deletes previous, the copy an applied file was saved as (active,
// unchanged since, when it was replaced), unless it's still the one in
// use: the file it came from applies it again.
func (s *Service) drop(previous, current string) {
	if previous == current {
		return
	}
	if err := s.remove(previous); err != nil {
		s.opts.Log.Warn("could not delete an applied copy", "name", previous, "err", err)
	}
}

// setActive makes name the active snapshot, baseline the config it holds
// (nil: read it, its source and kind from its file), remembered across
// restarts.
func (s *Service) setActive(name string, baseline *jsonx.Object, source, kind string) {
	s.state.Active, s.state.ActiveSource, s.activeKind = name, source, kind
	s.baseline = nil
	if name != "" {
		if baseline == nil {
			if parsed, err := readJSON(s.path(name)); err == nil {
				if cfg, err := s.load(parsed); err == nil {
					baseline = cfg
				}
				if source == "" && kind == "" {
					h := header(parsed)
					s.state.ActiveSource, s.activeKind = h.Source, h.Kind
				}
			} else {
				s.state.Active = ""
			}
		}
		if baseline != nil {
			s.baseline = share.Snapshot(s.opts.Pipeline().Schema(), baseline)
		}
	}
	if s.opts.UIState != "" {
		data, _ := json.Marshal(map[string]string{"active": s.state.Active})
		_ = fsx.WriteFileIn(s.opts.UIState, data, 0o600)
	}
	s.state.Modified = s.modified()
	s.state.Keep = s.plan()
	if s.opts.OnState != nil {
		s.opts.OnState(s.state)
	}
}

// Examples are the tree's examples, by name.
func (s *Service) Examples() []Example {
	entries, _ := os.ReadDir(s.opts.Examples)
	out := []Example{}
	for _, e := range entries {
		name, ok := strings.CutSuffix(e.Name(), ".json")
		if !ok {
			continue
		}
		parsed, err := readJSON(filepath.Join(s.opts.Examples, e.Name()))
		if err != nil {
			continue
		}
		h := header(parsed)
		title := h.Title
		if title == "" {
			title = name
		}
		example := Example{Name: name, Title: title, Description: h.Description, Bars: []ExampleBar{}, Docks: []ExampleDock{}}
		if loaded, err := s.load(parsed); err == nil {
			summarize(&example, loaded)
		}
		out = append(out, example)
	}
	sort.Slice(out, func(i, j int) bool { return out[i].Name < out[j].Name })
	return out
}

// Open reads a shared file (an export, an example, a whole config.json of
// any version) for the settings page to confirm: what it holds.
func (s *Service) Open(path string) (Preview, error) {
	parsed, err := readShared(path)
	if err != nil {
		return Preview{}, err
	}
	return s.preview(path, parsed)
}

// preview is Open's answer for a file already read.
func (s *Service) preview(path string, parsed any) (Preview, error) {
	if _, err := s.load(parsed); err != nil {
		return Preview{}, err
	}
	h := header(parsed)
	title := h.Title
	if title == "" {
		title = strings.TrimSuffix(filepath.Base(path), ".json")
	}
	name := Sanitize(title)
	if name == "" {
		name = "import"
	}
	// What the file holds, read converted but not filled: a file without
	// personal parts would otherwise bring their defaults
	held := s.held(parsed)
	sch := s.opts.Pipeline().Schema()
	look := share.Pick(sch, held, nil, nil)
	personal := share.Pick(sch, held, []string{"personal"}, nil)
	withCommands := share.Pick(sch, held, share.Everything, nil)
	return Preview{
		Name:        name,
		Title:       title,
		Description: h.Description,
		Path:        path,
		HasPersonal: !jsonx.Equal(personal, look),
		HasCommands: !jsonx.Equal(withCommands, personal),
	}, nil
}

// Import applies the shared file at path (its personal parts too with
// personal, its commands with commands), after keeping the running config
// (keep); the result is saved as "import-<name>", kept like one the user
// saved (the file may not be there to apply it again).
func (s *Service) Import(path string, personal, commands bool, monitors share.Monitors) (Applied, error) {
	// Read once: what's applied is what the preview judged, even if the
	// file changes meanwhile
	parsed, err := readShared(path)
	if err != nil {
		return Applied{}, err
	}
	preview, err := s.preview(path, parsed)
	if err != nil {
		return Applied{}, err
	}
	var carry []string
	if personal && preview.HasPersonal {
		carry = append(carry, "personal")
	}
	if commands && preview.HasCommands {
		carry = append(carry, "commands")
	}
	// No source: its file may be gone, so its copy is the user's to keep
	return s.apply(preview.Name, parsed, carry, monitors, "import-"+preview.Name, "", "")
}

// summarize fills in what a preview of the example draws, from it loaded
// (converted and filled, as applying it would take it).
func summarize(e *Example, cfg *jsonx.Object) {
	at := func(path string) any {
		p, _ := config.ParsePath(path)
		v, _ := config.Lookup(cfg, p)
		return v
	}
	str := func(o *jsonx.Object, k string) string { v, _ := o.Value(k).(string); return v }
	shown := func(o *jsonx.Object) bool { v, ok := o.Value("enabled").(bool); return !ok || v }
	e.Theme, _ = at("Appearance.theme.name").(string)
	e.ScreenBorder, _ = at("Appearance.shape.screenBorder").(bool)
	if bars, ok := at("Bars.items").(*jsonx.Array); ok {
		for _, item := range bars.Items {
			if bar, ok := item.(*jsonx.Object); ok && shown(bar) {
				floating, _ := bar.Value("floating").(bool)
				e.Bars = append(e.Bars, ExampleBar{Location: str(bar, "edge"), Surface: str(bar, "surface"), Floating: floating})
			}
		}
	}
	if docks, ok := at("Dock.items").(*jsonx.Array); ok {
		for _, item := range docks.Items {
			if dock, ok := item.(*jsonx.Object); ok && shown(dock) {
				e.Docks = append(e.Docks, ExampleDock{Edge: str(dock, "edge")})
			}
		}
	}
}

// ApplyExample applies the tree's example name (its look), after keeping
// the running config (keep); the result is saved as "example-<name>".
func (s *Service) ApplyExample(name string, monitors share.Monitors) (Applied, error) {
	parsed, err := readJSON(filepath.Join(s.opts.Examples, Sanitize(name)+".json"))
	if err != nil {
		return Applied{}, axerr.Wrap(axerr.NotFound, err, "the example %q", name)
	}
	return s.apply(name, parsed, nil, monitors, "example-"+Sanitize(name), name, "")
}

// ApplyShared applies a shared file's look (a community setup's), after
// keeping the running config (keep); the result is saved as snapshot, its
// source the setup's name. wallpaper: a file:// URL set as
// the fixed wallpaper on every monitor ("" for none).
func (s *Service) ApplyShared(path, name, snapshot, wallpaper string, monitors share.Monitors) (Applied, error) {
	parsed, err := readShared(path)
	if err != nil {
		return Applied{}, err
	}
	return s.apply(name, parsed, nil, monitors, snapshot, name, wallpaper)
}

// Defaults applies the schema's defaults like an example (the look,
// personal parts and commands; machine settings stay), after keeping the
// running config (keep); the result is saved as "defaults".
func (s *Service) Defaults() (Applied, error) {
	return s.apply("defaults", s.opts.Pipeline().Defaults(), share.Everything, nil, "defaults", "defaults", "")
}

// apply: the running config kept, then the file's parts in carry applied,
// then (wallpaper not "") that wallpaper set, then the result saved as
// snapshot from source (a kindCopy one with a source: its file applies it
// again; freeName past the user's), and the untouched copy the last
// applied file was saved as dropped.
func (s *Service) apply(name string, parsed any, carry []string, monitors share.Monitors, snapshot, source, wallpaper string) (Applied, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	loaded, err := s.load(parsed)
	if err != nil {
		return Applied{}, err
	}
	result := Applied{Name: name}
	if err := s.keep(&result); err != nil {
		return Applied{}, err
	}
	previous, copied := s.state.Active, s.activeKind == kindCopy
	current, _ := s.opts.Store.Config()
	applied := share.Apply(s.opts.Pipeline().Schema(), current, loaded, carry, monitors).(*jsonx.Object)
	if wallpaper != "" {
		setWallpaper(applied, wallpaper, monitors)
	}
	if _, err := s.opts.Store.Replace(applied, store.SetOptions{Restore: true}); err != nil {
		return Applied{}, err
	}
	kind := ""
	if source != "" {
		kind = kindCopy
	}
	if result.Saved, err = s.save(s.freeName(Sanitize(snapshot), true), source, kind); err != nil {
		return result, err
	}
	if copied {
		s.drop(previous, result.Saved)
	}
	s.opts.Log.Info("applied a shared config", "name", name, "carry", carry, "kept", result.Kept)
	return result, nil
}

// setWallpaper makes url cfg's fixed wallpaper, on every monitor.
func setWallpaper(cfg *jsonx.Object, url string, monitors share.Monitors) {
	appearance, _ := cfg.Value("Appearance").(*jsonx.Object)
	if appearance == nil {
		appearance = jsonx.NewObject()
		cfg.Set("Appearance", appearance)
	}
	wallpaper, _ := appearance.Value("wallpaper").(*jsonx.Object)
	if wallpaper == nil {
		wallpaper = jsonx.NewObject()
		appearance.Set("wallpaper", wallpaper)
	}
	wallpaper.Set("mode", "fixed")
	wallpaper.Set("file", url)
	perScreen, _ := wallpaper.Value("perScreen").(*jsonx.Object)
	if perScreen == nil {
		perScreen = jsonx.NewObject()
		wallpaper.Set("perScreen", perScreen)
	}
	for _, output := range monitors {
		perScreen.Set(output, url)
	}
}

// Export writes the running config's look (its personal parts with
// personal, commands with commands) to ~/axiom-<active>-<date>-<time>.json,
// only what differs from the defaults. places: monitors are named by their
// place (monitors, left to right), so the file applies on another PC.
func (s *Service) Export(personal, commands, places bool, monitors share.Monitors) (string, error) {
	var carry []string
	if personal {
		carry = append(carry, "personal")
	}
	if commands {
		carry = append(carry, "commands")
	}
	if !places {
		monitors = nil
	}
	state := s.State()
	cfg, _ := s.opts.Store.Config()
	sch := s.opts.Pipeline().Schema()
	title := state.Active
	if title == "" {
		title = "axiom"
	}
	out := envelope(title, "", "", "")
	body := share.Sparse(sch, share.Pick(sch, cfg, carry, monitors)).(*jsonx.Object)
	for _, k := range body.Keys() {
		out.Set(k, body.Value(k))
	}
	named := ""
	if state.Active != "" {
		named = strings.ReplaceAll(Sanitize(state.Active), " ", "-") + "-"
	}
	path := filepath.Join(s.opts.Home, "axiom-"+named+s.opts.Now().Format("2006-01-02-150405")+".json")
	if err := fsx.WriteFile(path, jsonx.Marshal(out), 0o644); err != nil {
		return "", axerr.Wrap(axerr.Unavailable, err, "exporting")
	}
	return path, nil
}

// load is a shared or saved file as it applies: loaded as config.json is
// (an older format converted), keeping what an older file never held
// (share.KeepMovedKeys).
func (s *Service) load(parsed any) (*jsonx.Object, error) {
	loaded, err := s.opts.Pipeline().Load(withoutHeader(parsed))
	if err != nil {
		return nil, err
	}
	if len(loaded.Errors) > 0 {
		return nil, &axerr.Error{Kind: axerr.InvalidConfig, Message: "it isn't a valid config", Issues: axerr.IssuesFrom(loaded.Errors)}
	}
	cfg := loaded.Config
	if loaded.FromFormat1 {
		obj, _ := parsed.(*jsonx.Object)
		current, _ := s.opts.Store.Config()
		kept, _ := share.KeepMovedKeys(cfg, s.held(parsed), current, obj.Value("version")).(*jsonx.Object)
		cfg = kept
	}
	return cfg, nil
}

// held is a shared file migrated (and converted) but not filled: what it
// holds itself.
func (s *Service) held(parsed any) *jsonx.Object {
	obj, _ := withoutHeader(parsed).(*jsonx.Object)
	if obj == nil {
		return jsonx.NewObject()
	}
	if _, ok := obj.Get("format"); ok {
		return obj
	}
	migrated, err := legacy.Migrate(obj)
	if err != nil {
		return jsonx.NewObject()
	}
	return convert.ToV2(migrated.Config).Config
}

// withoutHeader drops a shared file's own keys (meta, format 1's
// _example), which the pipeline would prune anyway.
func withoutHeader(parsed any) any {
	obj, ok := parsed.(*jsonx.Object)
	if !ok {
		return parsed
	}
	out := jsonx.Clone(obj).(*jsonx.Object)
	out.Delete("meta")
	out.Delete("_example")
	return out
}

type headerInfo struct{ Title, Description, Source, Kind string }

// header is a shared file's meta (format 1: _example).
func header(parsed any) headerInfo {
	obj, _ := parsed.(*jsonx.Object)
	if obj == nil {
		return headerInfo{}
	}
	meta, _ := obj.Value("meta").(*jsonx.Object)
	if meta == nil {
		meta, _ = obj.Value("_example").(*jsonx.Object)
	}
	if meta == nil {
		return headerInfo{}
	}
	str := func(k string) string { v, _ := meta.Value(k).(string); return v }
	return headerInfo{Title: str("title"), Description: str("description"), Source: str("source"), Kind: str("kind")}
}

func readJSON(path string) (any, error) {
	data, err := os.ReadFile(path)
	if err != nil {
		return nil, err
	}
	return jsonx.Unmarshal(data)
}

// readShared reads a file to apply: an object with a version (a file
// without one would be taken for version 1), not from a newer axiom.
func readShared(path string) (any, error) {
	parsed, err := readJSON(path)
	if err != nil {
		return nil, axerr.Wrap(axerr.InvalidConfig, err, "%s", filepath.Base(path))
	}
	obj, err := versioned(parsed, filepath.Base(path))
	if err != nil {
		return nil, err
	}
	version := obj.Value("version").(float64)
	if format, has := obj.Get("format"); has && format != float64(convert.Format) || version > float64(steps.Current()) {
		return nil, axerr.New(axerr.InvalidConfig, "%s is from a newer axiom: update axiom to import it", filepath.Base(path))
	}
	return obj, nil
}

// versioned is parsed (the file name) when it's an object with a version:
// a file without one would be taken for version 1.
func versioned(parsed any, name string) (*jsonx.Object, error) {
	obj, ok := parsed.(*jsonx.Object)
	if !ok {
		return nil, axerr.New(axerr.InvalidConfig, "%s isn't a config", name)
	}
	version, ok := obj.Value("version").(float64)
	if !ok || version < 1 || version != float64(int64(version)) {
		return nil, axerr.New(axerr.InvalidConfig, "%s has no config version, so it can't be imported", name)
	}
	return obj, nil
}
