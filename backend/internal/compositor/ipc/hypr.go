package ipc

import (
	"bufio"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"path/filepath"
	"strings"
	"time"

	"github.com/axiom-shell/axiom/backend/internal/compositor/render"
	"github.com/axiom-shell/axiom/backend/internal/jsonx"
)

// Hypr is a Hyprland instance's sockets: one request per connection on
// .socket.sock (Hyprland answers and closes), events on .socket2.sock.
type Hypr struct {
	Dir string // $XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE
}

// HyprFromEnv is the Hyprland instance the environment names, or nil.
func HyprFromEnv(getenv func(string) string) *Hypr {
	sig := getenv("HYPRLAND_INSTANCE_SIGNATURE")
	if sig == "" || getenv("XDG_RUNTIME_DIR") == "" {
		return nil
	}
	return &Hypr{Dir: filepath.Join(getenv("XDG_RUNTIME_DIR"), "hypr", sig)}
}

// Request sends one request ("reload", "j/binds", "eval …") and returns the
// reply. Don't batch evals ("[[BATCH]]a;b", HyprReply.batch): their Lua may
// hold ";".
func (h *Hypr) Request(ctx context.Context, command string) (string, error) {
	reply, err := h.request(ctx, command)
	return reply, ctxErr(ctx, err)
}

func (h *Hypr) request(ctx context.Context, command string) (string, error) {
	conn, err := dial(ctx, filepath.Join(h.Dir, ".socket.sock"))
	if err != nil {
		return "", err
	}
	defer conn.Close()
	if _, err := io.WriteString(conn, command); err != nil {
		return "", err
	}
	reply, err := io.ReadAll(conn)
	// A cancel or deadline mid-reply leaves a partial reply: that is ctx's error
	if ctx.Err() != nil {
		return "", ctx.Err()
	}
	if err != nil && len(reply) == 0 {
		return "", err
	}
	return string(reply), nil
}

// SetCursor sets the cursor (a { theme, size } object): Hyprland takes the
// theme by its own name (a hyprcursor theme too) and fills in missing
// names itself.
func (h *Hypr) SetCursor(ctx context.Context, cursor any) (string, error) {
	o, ok := cursor.(*jsonx.Object)
	if !ok {
		o = jsonx.NewObject()
	}
	return h.Request(ctx, "setcursor "+jsonx.ToString(o.Value("theme"))+" "+jsonx.ToString(o.Value("size")))
}

// JSON sends "j/<command>" and parses the reply.
func (h *Hypr) JSON(ctx context.Context, command string) (any, error) {
	reply, err := h.Request(ctx, "j/"+command)
	if err != nil {
		return nil, err
	}
	return jsonx.Unmarshal([]byte(reply))
}

// Outputs lists Hyprland's monitors ("monitors all"), disabled ones too,
// with the description Hyprland gives the shell; not the headless
// FALLBACK it makes while no monitor is on, which no profile names (with
// it counted on, the one left dark would never be turned on again).
func (h *Hypr) Outputs(ctx context.Context) ([]render.Output, error) {
	reply, err := h.Request(ctx, "j/monitors all")
	if err != nil {
		return nil, err
	}
	var all []render.Output
	if err := json.Unmarshal([]byte(reply), &all); err != nil {
		return nil, err
	}
	var out []render.Output
	for _, o := range all {
		if o.Name != "FALLBACK" {
			out = append(out, o)
		}
	}
	return out, nil
}

// Version is Hyprland's version as people read it, with its commit, which
// tells a build from git ("Hyprland 0.55.0 (commit efb5099)").
func (h *Hypr) Version(ctx context.Context) (string, error) {
	reply, err := h.Request(ctx, "j/version")
	if err != nil {
		return "", err
	}
	var v struct{ Version, Commit string }
	if err := json.Unmarshal([]byte(reply), &v); err != nil {
		return "", err
	}
	return fmt.Sprintf("Hyprland %s (commit %s)", v.Version, v.Commit[:min(len(v.Commit), 7)]), nil
}

// Eval runs Lua in Hyprland's config state: "" when it ran, else Hyprland's
// error.
func (h *Hypr) Eval(ctx context.Context, lua string) (string, error) {
	reply, err := h.Request(ctx, "eval "+lua)
	if err != nil {
		return "", err
	}
	if reply = strings.TrimSpace(reply); reply == "ok" {
		return "", nil
	}
	if reply == "" {
		reply = "no reply"
	}
	return reply, nil
}

// Reloads streams Hyprland's config reloads (configreloaded events) and
// submap changes (submap events) until ctx ends or the socket closes.
func (h *Hypr) Reloads(ctx context.Context, out chan<- Reload) error {
	return h.Events(ctx, nil, func(line string) {
		name, data, _ := strings.Cut(line, ">>")
		var r Reload
		switch name {
		case "configreloaded":
		case "submap":
			r = Reload{ModeChanged: true, Mode: data}
		default:
			return
		}
		select {
		case out <- r:
		case <-ctx.Done():
		}
	})
}

// Events reads Hyprland's event socket until ctx ends (nil) or it closes:
// started once connected (nothing is sent; events from here on are read),
// then line with each event ("name>>data"). It returns nil when ctx ends,
// else the read error.
func (h *Hypr) Events(ctx context.Context, started func(), line func(string)) error {
	conn, err := dial(context.Background(), filepath.Join(h.Dir, ".socket2.sock"))
	if err != nil {
		return err
	}
	conn.SetDeadline(time.Time{})
	defer conn.Close()
	// Closing the connection is what ends a read blocked on it
	defer context.AfterFunc(ctx, func() { conn.Close() })()
	// socket2 has no reply to wait for: connected is subscribed
	if started != nil {
		started()
	}
	lines := bufio.NewScanner(conn)
	lines.Buffer(make([]byte, 64*1024), 1024*1024)
	for lines.Scan() {
		line(lines.Text())
		if ctx.Err() != nil {
			return nil
		}
	}
	if ctx.Err() != nil {
		return nil
	}
	return lines.Err()
}
