package daemon

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"net"
	"os"
	"path/filepath"
	"reflect"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/axiom-shell/axiom/backend/internal/axerr"
	"github.com/axiom-shell/axiom/backend/internal/buildinfo"
	"github.com/axiom-shell/axiom/backend/internal/config"
	"github.com/axiom-shell/axiom/backend/internal/fileindex"
	"github.com/axiom-shell/axiom/backend/internal/fsx"
	"github.com/axiom-shell/axiom/backend/internal/ipcroute"
	"github.com/axiom-shell/axiom/backend/internal/migrate/steps"
	"github.com/axiom-shell/axiom/backend/internal/rpc"
	"github.com/axiom-shell/axiom/backend/internal/store"
	"github.com/axiom-shell/axiom/backend/internal/testkit"
	"github.com/axiom-shell/axiom/backend/internal/topics"
	"github.com/axiom-shell/axiom/backend/internal/xdg"
)

// testDaemon is a daemon on scratch folders, running no shell.
type testDaemon struct {
	env     map[string]string
	socket  string
	dirs    xdg.Dirs
	runtime xdg.Runtime
	// registered sees the running daemon's registry
	registered func(*rpc.Registry)
	// goBin is the go dev mode builds with ("": go)
	goBin string
	// The file search's settings and tuning ("": the config's)
	fileSearch        *fileindex.Settings
	fileSearchOptions func(*fileindex.Options)
	// session replaces the session effects
	session *sessionTest
}

func (td *testDaemon) getenv(k string) string { return td.env[k] }

// startDaemon runs a daemon until the test ends. isShell, when set,
// replaces the check that a peer is the shell.
func startDaemon(t *testing.T, isShell func(int) bool, sources ...topics.Source) *testDaemon {
	t.Helper()
	td := newTestDaemon(t)
	td.start(t, isShell, sources...)
	return td
}

// newTestDaemon is a daemon's scratch folders, not yet running.
func newTestDaemon(t *testing.T) *testDaemon {
	t.Helper()
	// Short: the socket path must fit a sockaddr_un
	runtimeDir, err := os.MkdirTemp("", "ax")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { os.RemoveAll(runtimeDir) })
	home := t.TempDir()
	td := &testDaemon{env: map[string]string{
		"HOME":                     home,
		"XDG_RUNTIME_DIR":          runtimeDir,
		"WAYLAND_DISPLAY":          "wayland-test",
		"DBUS_SESSION_BUS_ADDRESS": "unix:path=" + filepath.Join(runtimeDir, "bus"),
		"XDG_CONFIG_HOME":          filepath.Join(home, "config"),
		"XDG_STATE_HOME":           filepath.Join(home, "state"),
		"XDG_DATA_HOME":            filepath.Join(home, "data"),
		"XDG_CACHE_HOME":           filepath.Join(home, "cache"),
		// Never the live system bus: the Bluetooth part would register a
		// pairing agent with the machine's BlueZ
		"DBUS_SYSTEM_BUS_ADDRESS": "unix:path=" + filepath.Join(home, "no-system-bus"),
	}}
	td.dirs = xdg.Resolve(td.getenv)
	rt, err := xdg.ForDisplay(td.getenv, true)
	if err != nil {
		t.Fatal(err)
	}
	td.runtime = rt
	td.socket = rt.Socket()
	return td
}

// start runs the daemon until the test ends, once its socket is there.
func (td *testDaemon) start(t *testing.T, isShell func(int) bool, sources ...topics.Source) {
	t.Helper()
	ctx, cancel := context.WithCancel(context.Background())
	done := make(chan error, 1)
	go func() {
		done <- Run(ctx, td.options(isShell, sources...))
	}()
	t.Cleanup(func() {
		cancel()
		select {
		case err := <-done:
			if err != nil {
				t.Errorf("run: %v", err)
			}
		case <-time.After(testkit.Bound(10 * time.Second)):
			t.Error("the daemon didn't stop")
		}
	})
	// Ready once a connection gets through: the socket's file is there
	// from the bind, a moment before the listen, and a connect between
	// the two is refused
	ready := testkit.Eventually(func() bool {
		select {
		case err := <-done:
			t.Fatalf("the daemon stopped: %v", err)
		default:
		}
		nc, err := net.Dial("unix", td.socket)
		if err == nil {
			nc.Close()
		}
		return err == nil
	})
	if !ready {
		t.Fatal("no socket")
	}
}

func (td *testDaemon) options(isShell func(int) bool, sources ...topics.Source) Options {
	return Options{Tree: testkit.RepoRoot(), NoShell: true, Getenv: td.getenv, isShell: isShell, topics: sources, registered: td.registered, Go: td.goBin,
		fileSearch: td.fileSearch, fileSearchOptions: td.fileSearchOptions, session: td.session,
		GSettings: func(context.Context, ...string) (string, error) { return "", errors.New("no gsettings in tests") }}
}

// connect dials the daemon and says hello as client; the connection's
// pushes go to pushes (nil: dropped).
func (td *testDaemon) connect(t *testing.T, client string, subscribe any, pushes chan<- string) (*rpc.Conn, error) {
	t.Helper()
	reg := rpc.NewRegistry()
	if pushes != nil {
		for _, method := range []string{"config.changed", "config.state", "schema.changed", "saved.state", "daemon.state", "dev.state", "probe.state"} {
			rpc.Handle(reg, method, func(context.Context, *rpc.Conn, json.RawMessage) (struct{}, error) {
				pushes <- method
				return struct{}{}, nil
			})
		}
	}
	c, err := rpc.Dial(context.Background(), td.socket, reg, nil)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { c.Close() })
	params := map[string]any{"protocol": buildinfo.Protocol(), "client": client, "pid": os.Getpid()}
	if subscribe != nil {
		params["subscribe"] = subscribe
	}
	var hello HelloResult
	return c, c.Call(context.Background(), "daemon.hello", params, &hello)
}

func TestOnlyTheShellMaySayItIsTheShell(t *testing.T) {
	t.Parallel()
	td := startDaemon(t, nil) // no shell runs: no peer is it
	if _, err := td.connect(t, "shell", nil, nil); axerr.KindOf(err) != axerr.Refused {
		t.Errorf("a stranger as the shell: %v", err)
	}
	c, err := td.connect(t, "cli", nil, nil)
	if err != nil {
		t.Fatal(err)
	}
	ctx := context.Background()
	if err := c.Call(ctx, "lock.state", map[string]any{"locked": true, "surfaces": 1, "outputs": 1}, nil); axerr.KindOf(err) != axerr.Refused {
		t.Errorf("lock.state from the CLI: %v", err)
	}
	if err := c.Call(ctx, "ipc.register", map[string]any{"targets": []any{}}, nil); axerr.KindOf(err) != axerr.Refused {
		t.Errorf("ipc.register from the CLI: %v", err)
	}
}

func TestShellPeerIsAccepted(t *testing.T) {
	t.Parallel()
	td := startDaemon(t, func(pid int) bool { return pid == os.Getpid() })
	if _, err := td.connect(t, "shell", true, nil); err != nil {
		t.Errorf("the shell's hello: %v", err)
	}
}

func TestLockScreenOnlyTakesLock(t *testing.T) {
	t.Parallel()
	td := startDaemon(t, nil)
	c, err := td.connect(t, "cli", nil, nil)
	if err != nil {
		t.Fatal(err)
	}
	for _, fn := range []string{"unlock", "toggle", "Unlock", ""} {
		err := c.Call(context.Background(), "ipc.call", ipcroute.CallParams{Target: "lockscreen", Function: fn}, nil)
		if axerr.KindOf(err) != axerr.Refused {
			t.Errorf("lockscreen %q: %v", fn, err)
		}
	}
}

// A hello from another version hears the protocol mismatch even when it
// carries a key this binary doesn't know (params are otherwise strict).
func TestHelloFromAnotherVersion(t *testing.T) {
	t.Parallel()
	td := startDaemon(t, nil)
	c, err := rpc.Dial(context.Background(), td.socket, nil, nil)
	if err != nil {
		t.Fatal(err)
	}
	defer c.Close()
	ctx := context.Background()
	newer := map[string]any{"protocol": buildinfo.Protocol() + 1, "client": "cli", "pid": os.Getpid(), "later": true}
	if err := c.Call(ctx, "daemon.hello", newer, nil); axerr.KindOf(err) != axerr.Incompatible {
		t.Errorf("a newer client's hello: %v", err)
	}
	newer["protocol"] = buildinfo.Protocol()
	if err := c.Call(ctx, "daemon.hello", newer, nil); err != nil {
		t.Errorf("a hello with an extra key: %v", err)
	}
}

func TestNothingBeforeHello(t *testing.T) {
	t.Parallel()
	td := startDaemon(t, nil)
	c, err := rpc.Dial(context.Background(), td.socket, nil, nil)
	if err != nil {
		t.Fatal(err)
	}
	defer c.Close()
	if err := c.Call(context.Background(), "config.get", nil, nil); axerr.KindOf(err) != axerr.BadRequest {
		t.Errorf("config.get before hello: %v", err)
	}
}

func TestPushesFollowTopics(t *testing.T) {
	t.Parallel()
	td := startDaemon(t, nil)
	all := make(chan string, 16)
	savedOnly := make(chan string, 16)
	writer, err := td.connect(t, "cli", true, all)
	if err != nil {
		t.Fatal(err)
	}
	if _, err := td.connect(t, "cli", []string{"saved"}, savedOnly); err != nil {
		t.Fatal(err)
	}
	if _, err := td.connect(t, "cli", []string{"nope"}, nil); axerr.KindOf(err) != axerr.BadRequest {
		t.Errorf("an unknown topic: %v", err)
	}
	ops := []config.Op{config.SetValue(config.Keys("Battery", "lowThreshold"), 15.0)}
	if err := writer.Call(context.Background(), "config.set", map[string]any{"ops": ops}, nil); err != nil {
		t.Fatal(err)
	}
	// The one saved.state sends at the start may come first
	m := "saved.state"
	for m == "saved.state" {
		select {
		case m = <-all:
		case <-time.After(testkit.Bound(5 * time.Second)):
			t.Fatal("no push to a subscriber of everything")
		}
	}
	if m != "config.changed" {
		t.Errorf("first push %s", m)
	}
	select {
	case m := <-savedOnly:
		if strings.HasPrefix(m, "config.") {
			t.Errorf("a config push to a saved-only subscriber: %s", m)
		}
	case <-time.After(200 * time.Millisecond):
	}
}

// An outside edit of config.json (an editor, a sync tool) is read and
// pushed: the config part runs the store's watch.
func TestOutsideEditIsPushed(t *testing.T) {
	t.Parallel()
	td := startDaemon(t, nil)
	pushes := make(chan string, 64)
	c, err := td.connect(t, "cli", []string{"config"}, pushes)
	if err != nil {
		t.Fatal(err)
	}
	path := filepath.Join(td.dirs.Config, store.FileName)
	edit := fmt.Sprintf(`{"format": 2, "version": %d, "Battery": {"lowThreshold": 17}}`, steps.Current())
	// The watch starts with the daemon, a moment after its socket: the
	// edit is written again until it's seen
	pushed := testkit.Eventually(func() bool {
		if err := fsx.WriteFile(path, []byte(edit), 0o600); err != nil {
			t.Fatal(err)
		}
		for {
			select {
			case m := <-pushes:
				if m == "config.changed" {
					return true
				}
			case <-time.After(300 * time.Millisecond):
				return false
			}
		}
	})
	if !pushed {
		t.Fatal("an outside edit wasn't pushed")
	}
	var got struct {
		Config json.RawMessage `json:"config"`
	}
	if err := c.Call(context.Background(), "config.get", nil, &got); err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(strings.ReplaceAll(string(got.Config), " ", ""), `"lowThreshold":17`) {
		t.Errorf("config.get after the edit: %s", got.Config)
	}
}

// A polled topic runs only while a connection subscribes, pushes only to
// it, and stops when it closes. A hello subscribing to everything doesn't
// subscribe to it.
func TestPolledTopicFollowsItsSubscribers(t *testing.T) {
	t.Parallel()
	var fetches atomic.Int64
	td := startDaemon(t, nil, topics.Source{Name: "probe", Floor: 10 * time.Millisecond, Default: time.Hour,
		Fetch: func(ctx context.Context, requests []json.RawMessage) (any, error) {
			return fetches.Add(1), nil
		}})
	all := make(chan string, 64)
	if _, err := td.connect(t, "cli", true, all); err != nil {
		t.Fatal(err)
	}
	pushes := make(chan string, 64)
	sub, err := td.connect(t, "cli", false, pushes)
	if err != nil {
		t.Fatal(err)
	}
	time.Sleep(50 * time.Millisecond)
	if n := fetches.Load(); n != 0 {
		t.Fatalf("%d fetches with nobody subscribed", n)
	}
	if err := sub.Call(context.Background(), "probe.subscribe", map[string]any{"interval": 10}, nil); err != nil {
		t.Fatal(err)
	}
	for i := 0; i < 2; i++ {
		select {
		case m := <-pushes:
			if m != "probe.state" {
				t.Errorf("push %s", m)
			}
		case <-time.After(testkit.Bound(5 * time.Second)):
			t.Fatal("no state")
		}
	}
	// Other topics' pushes (saved.state at the start) may be there
	for len(all) > 0 {
		if m := <-all; m == "probe.state" {
			t.Errorf("%s pushed to a connection that didn't subscribe", m)
		}
	}
	sub.Close()
	if !testkit.Eventually(func() bool {
		before := fetches.Load()
		time.Sleep(100 * time.Millisecond)
		return fetches.Load() == before
	}) {
		t.Fatal("still fetching after its subscriber closed")
	}
}

func TestDevModeIsSwitchedAndRemembered(t *testing.T) {
	t.Parallel()
	td := newTestDaemon(t)
	// A build that fails: dev on never re-execs the test
	td.goBin = fakeGo(t, "exit 1")
	td.start(t, nil)
	pushes := make(chan string, 16)
	c, err := td.connect(t, "cli", []string{"daemon"}, pushes)
	if err != nil {
		t.Fatal(err)
	}
	ctx := context.Background()
	if err := c.Call(ctx, "dev.rebuild", nil, nil); axerr.KindOf(err) != axerr.Unavailable {
		t.Errorf("a rebuild with dev mode off: %v", err)
	}
	var st DevState
	if err := c.Call(ctx, "dev.set", map[string]bool{"enabled": true}, &st); axerr.KindOf(err) != axerr.Refused {
		t.Fatalf("dev on without a tree: %v", err)
	}
	clone := fakeTree(t)
	if err := c.Call(ctx, "dev.set", map[string]any{"tree": clone, "enabled": true}, &st); err != nil || !st.Enabled || st.Tree != clone || st.Active {
		t.Fatalf("dev.set: %v %+v", err, st)
	}
	if got := loadDevChoice(td.dirs); !got.Enabled || got.Tree != clone {
		t.Errorf("the choice wasn't saved: %+v", got)
	}
	seen := map[string]bool{}
	for len(seen) < 2 {
		select {
		case m := <-pushes:
			seen[m] = true
		case <-time.After(testkit.Bound(5 * time.Second)):
			t.Fatalf("pushes %v", seen)
		}
	}
	if !seen["dev.state"] || !seen["daemon.state"] {
		t.Errorf("pushes %v", seen)
	}
	// The build kicked fails: the install keeps running, told why
	if !testkit.Eventually(func() bool {
		c.Call(ctx, "dev.get", nil, &st)
		return st.LastBuild != nil && !st.LastBuild.OK && !st.Building
	}) {
		t.Errorf("the dev build didn't fail: %+v", st)
	}
	if err := c.Call(ctx, "dev.set", map[string]bool{"enabled": false}, &st); err != nil || st.Enabled {
		t.Fatalf("dev.set off: %v %+v", err, st)
	}
	if got := loadDevChoice(td.dirs); got.Enabled || got.Tree != clone {
		t.Errorf("the choice wasn't saved off: %+v", got)
	}
	if st.Config.LivePath != filepath.Join(td.dirs.Config, "config.json") || st.InstallTree != testkit.RepoRoot() {
		t.Errorf("state %+v", st)
	}
}

func TestWritableFollowsDevMode(t *testing.T) {
	t.Parallel()
	d := &Daemon{}
	d.dev = &devMode{d: d, changed: make(chan struct{}, 1)}
	d.treeMatches = false
	if err := d.writable(); axerr.KindOf(err) != axerr.Incompatible {
		t.Errorf("another schema, dev off: %v", err)
	}
	if env := d.shellEnvNow(); env["AXIOM_INCOMPATIBLE"] == "" {
		t.Error("the shell isn't told it's read-only")
	}
	d.dev.enabled = true
	if err := d.writable(); err != nil {
		t.Errorf("another schema, dev on: %v", err)
	}
	// A dev tree's schema past this build's migration steps: a save would
	// prune the config before the step moving its keys runs
	d.setSchema([]byte(fmt.Sprintf(`{"properties":{"version":{"default":%d}}}`, steps.Current()+1)), "dev")
	if err := d.writable(); axerr.KindOf(err) != axerr.Incompatible {
		t.Errorf("a schema ahead of the steps, dev on: %v", err)
	}
	d.setSchema([]byte(fmt.Sprintf(`{"properties":{"version":{"default":%d}}}`, steps.Current())), "dev")
	if err := d.writable(); err != nil {
		t.Errorf("a schema at the steps' version, dev on: %v", err)
	}
	d.dev.enabled = false
	d.treeMatches = true
	if err := d.writable(); err != nil || d.shellEnvNow() != nil {
		t.Errorf("this binary's schema: %v", err)
	}
}

func TestEmbeddedSchemaMatch(t *testing.T) {
	t.Parallel()
	hash := buildinfo.SchemaHash([]byte(`{"type":"object"}`))
	if !embeddedMatches(hash, hash) {
		t.Error("the embedded schema doesn't match itself")
	}
	if embeddedMatches(hash, buildinfo.SchemaHash([]byte(`{}`))) {
		t.Error("another schema matches")
	}
	if embeddedMatches("", hash) {
		t.Error("a missing embedded schema counts as this binary's")
	}
}

func TestHandoffIsChecked(t *testing.T) {
	t.Parallel()
	dirs := xdg.Resolve(func(k string) string { return map[string]string{"HOME": "/home/u"}[k] })
	for _, tc := range []struct {
		name, raw string
		ok        bool
	}{
		{"none", "", true},
		{"not json", "{", false},
		{"stdio descriptors", `{"lock":0,"configLock":4,"listener":5}`, false},
		{"no listener", `{"lock":3,"configLock":4}`, false},
		{"whole", `{"lock":3,"configLock":4,"listener":5,"shell":42,"tree":"/t","locked":true,"dev":true,"installed":"/usr/bin/axiom"}`, true},
		{"another config folder", `{"lock":3,"configLock":4,"listener":5,"configDir":"/elsewhere/"}`, false},
		{"a fresh exec", `{"lock":3,"fresh":true,"installed":"/usr/bin/axiom","installTree":"/i"}`, true},
		{"a fresh exec without the lock", `{"fresh":true}`, false},
		{"a fresh exec handing a socket over", `{"lock":3,"listener":5,"fresh":true}`, false},
		{"a fresh exec handing the config over", `{"lock":3,"configLock":4,"fresh":true}`, false},
		{"a fresh exec handing a shell over", `{"lock":3,"shell":42,"fresh":true}`, false},
		{"a fresh exec naming a tree", `{"lock":3,"tree":"/t","fresh":true}`, false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			h, err := inherited(func(string) string { return tc.raw }, dirs)
			if (err == nil) != tc.ok {
				t.Fatalf("err %v", err)
			}
			switch tc.name {
			case "whole":
				// An image of before the config folders: both the live one
				if !h.Dev || h.Installed != "/usr/bin/axiom" || h.Shell != 42 || h.Tree != "/t" || !h.Locked || h.ConfigDir != dirs.Config || h.ConfigLockDir != dirs.Config {
					t.Errorf("handoff %+v", h)
				}
			case "a fresh exec":
				if !h.Fresh || h.carried() || h.InstallTree != "/i" || h.ConfigDir != "" {
					t.Errorf("handoff %+v", h)
				}
			}
		})
	}
}

// What reexec hands on comes back whole on the other side
func TestHandoffRoundTrip(t *testing.T) {
	t.Parallel()
	dirs := xdg.Resolve(func(k string) string { return map[string]string{"HOME": "/home/u"}[k] })
	want := handoff{
		Lock: 3, ConfigLock: 4, Listener: 5, Shell: 42, Schema: "abc", Locked: true,
		Tree: "/dev/tree", ConfigDir: devConfigDir(dirs), Dev: true,
		InstallTree: "/install", Installed: "/usr/bin/axiom",
		ShellEntry: "/install/qml", ConfigLockDir: dirs.Config, Started: 1234,
	}
	raw, err := json.Marshal(want)
	if err != nil {
		t.Fatal(err)
	}
	got, err := inherited(func(string) string { return string(raw) }, dirs)
	if err != nil {
		t.Fatal(err)
	}
	if !reflect.DeepEqual(*got, want) {
		t.Errorf("round trip\n got %+v\nwant %+v", *got, want)
	}
}

// The shell adopted across a re-exec restarts when it runs from another
// QML dir than the new image starts it on, reads another config, or read
// another schema
func TestShellRestartAfterReexec(t *testing.T) {
	t.Parallel()
	const live, dev = "/c/axiom/", "/c/axiom/dev/"
	for _, tc := range []struct {
		name    string
		h       *handoff
		restart bool
	}{
		{"no re-exec", nil, false},
		{"a fresh exec", &handoff{Lock: 3, Fresh: true}, false},
		{"the same entry, config and schema", &handoff{Shell: 42, ShellEntry: "/t/qml", ConfigLockDir: live, Schema: "a"}, false},
		{"no schema said", &handoff{Shell: 42, ShellEntry: "/t/qml", ConfigLockDir: live}, false},
		{"another schema", &handoff{Shell: 42, ShellEntry: "/t/qml", ConfigLockDir: live, Schema: "b"}, true},
		{"another tree", &handoff{Shell: 42, ShellEntry: "/other/qml", ConfigLockDir: live, Schema: "a"}, true},
		{"another config", &handoff{Shell: 42, ShellEntry: "/t/qml", ConfigLockDir: dev, Schema: "a"}, true},
		{"an image of before the entry was handed over", &handoff{Shell: 42, ConfigLockDir: live, Schema: "a"}, true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel()
			if got := needsShellRestart(tc.h, "/t/qml", live, "a"); (got != "") != tc.restart {
				t.Errorf("reason %q, want a restart: %v", got, tc.restart)
			}
		})
	}
}

// The tree and config a daemon starts on: a re-exec's image, a fresh
// exec's dev tree, else what run found
func TestStartImage(t *testing.T) {
	t.Parallel()
	dirs := xdg.Resolve(func(k string) string { return map[string]string{"HOME": "/home/u"}[k] })
	live, dev := dirs.Config, devConfigDir(dirs)
	on := devChoice{Enabled: true, Tree: "/clone"}
	for _, tc := range []struct {
		name        string
		h           *handoff
		choice      devChoice
		opts        Options
		want        image
		installTree string
	}{
		{"no handoff", nil, devChoice{}, Options{Tree: "/found"}, image{"/found", live, false}, "/found"},
		{"no handoff, dev on (not running its tree yet)", nil, on, Options{Tree: "/found"}, image{"/found", live, true}, "/found"},
		{"no handoff, --dev", nil, devChoice{}, Options{Tree: "/found", Dev: true}, image{"/found", live, true}, "/found"},
		{"a re-exec names the tree, not run's search", &handoff{Tree: "/t", ConfigDir: live, InstallTree: "/i"}, on, Options{Tree: "/found"}, image{"/t", live, false}, "/i"},
		{"a re-exec when run found none", &handoff{Tree: "/t", ConfigDir: live, InstallTree: "/i"}, devChoice{}, Options{}, image{"/t", live, false}, "/i"},
		{"a re-exec into the dev image", &handoff{Tree: "/clone", ConfigDir: dev, Dev: true, InstallTree: "/i"}, on, Options{Tree: "/found"}, image{"/clone", dev, true}, "/i"},
		{"an image of before the install tree", &handoff{Tree: "/t", ConfigDir: live}, devChoice{}, Options{Tree: "/found"}, image{"/t", live, false}, "/t"},
		{"an image of before the tree", &handoff{ConfigDir: live}, devChoice{}, Options{Tree: "/found"}, image{"/found", live, false}, "/found"},
		{"a fresh exec runs the dev tree", &handoff{Fresh: true, InstallTree: "/i"}, on, Options{Tree: "/found"}, image{"/clone", dev, true}, "/i"},
		{"a fresh exec, the install tree found", &handoff{Fresh: true}, on, Options{Tree: "/found"}, image{"/clone", dev, true}, "/found"},
		{"a fresh exec, dev off meanwhile", &handoff{Fresh: true}, devChoice{Tree: "/clone"}, Options{Tree: "/found"}, image{"/found", live, false}, "/found"},
		{"a fresh exec, no dev tree", &handoff{Fresh: true}, devChoice{Enabled: true}, Options{Tree: "/found"}, image{"/found", live, true}, "/found"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel()
			img, installTree := startImage(tc.h, tc.choice, tc.opts, dirs)
			if img != tc.want || installTree != tc.installTree {
				t.Errorf("got %+v, install tree %q; want %+v, %q", img, installTree, tc.want, tc.installTree)
			}
		})
	}
}

// dev.json is read, changed and written back: a file of before the tree
// (only "enabled") still reads, and keys this binary doesn't know stay
func TestDevChoiceReadModifyWrite(t *testing.T) {
	t.Parallel()
	home := t.TempDir()
	dirs := xdg.Resolve(func(k string) string { return map[string]string{"HOME": home}[k] })
	if got := loadDevChoice(dirs); got != (devChoice{}) {
		t.Errorf("no file: %+v", got)
	}
	if err := os.MkdirAll(dirs.State, 0o700); err != nil {
		t.Fatal(err)
	}
	path := dirs.State + devChoiceFile
	if err := os.WriteFile(path, []byte(`{"enabled": true}`), 0o600); err != nil {
		t.Fatal(err)
	}
	if got := loadDevChoice(dirs); got != (devChoice{Enabled: true}) {
		t.Errorf("an old file: %+v", got)
	}
	if err := os.WriteFile(path, []byte(`{"enabled": true, "future": [1]}`), 0o600); err != nil {
		t.Fatal(err)
	}
	if err := saveDevChoice(dirs, func(c *devChoice) { c.Tree = "/clone" }); err != nil {
		t.Fatal(err)
	}
	if err := saveDevChoice(dirs, func(c *devChoice) { c.Options = true }); err != nil {
		t.Fatal(err)
	}
	if got := loadDevChoice(dirs); got != (devChoice{Enabled: true, Tree: "/clone", Options: true}) {
		t.Errorf("after two changes: %+v", got)
	}
	if err := saveDevChoice(dirs, func(c *devChoice) { c.Enabled, c.Tree = false, "" }); err != nil {
		t.Fatal(err)
	}
	var raw map[string]any
	data, _ := os.ReadFile(path)
	if err := json.Unmarshal(data, &raw); err != nil {
		t.Fatal(err)
	}
	if _, ok := raw["tree"]; ok || raw["enabled"] != false || raw["options"] != true || raw["future"] == nil {
		t.Errorf("written %s", data)
	}
	if err := os.WriteFile(path, []byte(`not json`), 0o600); err != nil {
		t.Fatal(err)
	}
	if got := loadDevChoice(dirs); got != (devChoice{}) {
		t.Errorf("not JSON: %+v", got)
	}
	if err := saveDevChoice(dirs, func(c *devChoice) { c.Enabled = true }); err != nil || loadDevChoice(dirs) != (devChoice{Enabled: true}) {
		t.Errorf("written over a file that isn't JSON: %v %+v", err, loadDevChoice(dirs))
	}
}

// Every polled topic names its request and state types (what rpc-shapes.json carries)
func TestSourcesDeclareTypes(t *testing.T) {
	t.Parallel()
	d := &Daemon{opts: Options{Getenv: func(string) string { return "" }, Log: slog.New(slog.DiscardHandler)}}
	d.sysmon = d.newSysmon()
	for _, src := range d.sources() {
		if src.Request == nil || src.State == nil {
			t.Errorf("topic %s declares no request or state type", src.Name)
		}
	}
}

// With no axiom running, `axiom dev set` and `dev options` save the tree
// and the options for the next start: the tree checked as dev.set checks
// it, on and off left to a running axiom, and a tree dev mode is on for
// kept
func TestSaveDevChoiceOffline(t *testing.T) {
	t.Parallel()
	home := t.TempDir()
	dirs := xdg.Resolve(func(k string) string { return map[string]string{"HOME": home}[k] })
	clone := fakeTree(t)
	resolved, _ := filepath.EvalSymlinks(clone)
	on, empty := true, ""
	if _, _, err := SaveDevChoice(dirs, DevSetParams{Enabled: &on}); axerr.KindOf(err) != axerr.Unavailable {
		t.Errorf("on offline: %v", err)
	}
	notTree := t.TempDir()
	if _, _, err := SaveDevChoice(dirs, DevSetParams{Tree: &notTree}); axerr.KindOf(err) != axerr.NotFound {
		t.Errorf("not a tree: %v", err)
	}
	tree, options, err := SaveDevChoice(dirs, DevSetParams{Tree: &clone})
	if err != nil || tree != resolved || options {
		t.Fatalf("set: %q %v %v", tree, options, err)
	}
	if tree, options, err = SaveDevChoice(dirs, DevSetParams{Options: &on}); err != nil || tree != resolved || !options {
		t.Fatalf("options: %q %v %v", tree, options, err)
	}
	if got := loadDevChoice(dirs); got != (devChoice{Tree: resolved, Options: true}) {
		t.Errorf("saved %+v", got)
	}
	if err := saveDevChoice(dirs, func(c *devChoice) { c.Enabled = true }); err != nil {
		t.Fatal(err)
	}
	if _, _, err := SaveDevChoice(dirs, DevSetParams{Tree: &empty}); axerr.KindOf(err) != axerr.Refused {
		t.Errorf("clearing while on: %v", err)
	}
	if got := loadDevChoice(dirs); got.Tree != resolved {
		t.Errorf("cleared while on: %+v", got)
	}
}
