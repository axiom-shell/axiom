// Package command runs the commands the shell asks for (CommandManager's
// run and runDetached: `exec.run`, `exec.spawn`; its watched commands:
// `exec.watch`, watch.go), with the shell's environment and no
// descriptor but stdio. A run is waited on and its
// output returned; a spawn is detached for good, so what it starts (an
// app from the launcher, a bar button's command) outlives the daemon and
// is never left a zombie in it across a re-exec; a run's command is
// handed to the next image across one (Children).
//
// A refresh runs a poll now and only republishes a running stream's last
// line; a restart also stops a stream's process and starts a new one at
// once, skipping and resetting the restart backoff, publishing no exit for
// the killed one.
package command

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"io"
	"os"
	"os/exec"
	"strings"
	"syscall"
	"time"

	"github.com/axiom-shell/axiom/backend/internal/axerr"
)

// What a run keeps of its output: more is read and dropped, so the
// command never blocks on a full pipe, and the reply stays well under
// the protocol's 16 MiB message
const (
	maxStdout = 4 << 20
	maxStderr = 256 << 10
)

// pipeWait is how long a run that exited waits for its output to close:
// a background child it left holding stdout (`daemon &`) would keep the
// reply waiting for as long as it lives
const pipeWait = 2 * time.Second

// Result is a finished run.
type Result struct {
	ExitCode int    `json:"exitCode"` // -1: killed by a signal
	Stdout   string `json:"stdout"`
	Stderr   string `json:"stderr"`
}

// Err is nil for a run that exited 0, else an *ExitError.
func (r Result) Err() error {
	if r.ExitCode == 0 {
		return nil
	}
	return &ExitError{Code: r.ExitCode}
}

// ExitError is a run that didn't exit 0, its code read as exec.ExitError's.
type ExitError struct{ Code int }

func (e *ExitError) Error() string { return fmt.Sprintf("exit status %d", e.Code) }

// ExitCode is the run's exit code (-1: killed by a signal).
func (e *ExitError) ExitCode() int { return e.Code }

// Options are what every command runs with.
type Options struct {
	// Env is the environment (nil: the daemon's own)
	Env []string
	// Children, when not nil, holds what runs, for a re-exec to hand on
	Children *Children
	// Output is a file Spawn appends the program's stdout and stderr to
	// (made 0600, never through a link): without a shell. Empty: /dev/null
	Output string
	// Stop kills the command's group once ctx ends (the daemon's own
	// commands, each with a time limit) rather than letting it run on
	Stop bool
}

// Run runs argv and waits for it. Input, when not nil, is written to its
// stdin, which is then closed: how secrets reach a command (never argv,
// never logged); without it stdin is /dev/null. No timeout: a run may
// wait on the user (a terminal, a polkit prompt). When ctx ends first
// (the shell's connection closed, a re-exec) Run returns unavailable and
// the command runs on, reaped when it exits (by the next image, after a
// re-exec: Children), unless o.Stop kills it.
func Run(ctx context.Context, o Options, argv []string, input *string) (Result, error) {
	if len(argv) == 0 {
		return Result{}, axerr.New(axerr.BadRequest, "an empty command")
	}
	cmd := exec.Command(argv[0], argv[1:]...)
	cmd.Env = o.Env
	// A group of its own: signals meant for the daemon (a terminal's ^C)
	// don't reach it
	cmd.SysProcAttr = &syscall.SysProcAttr{Setpgid: true}
	if input != nil {
		cmd.Stdin = strings.NewReader(*input)
	}
	stdout, stderr := &Capped{Max: maxStdout}, &Capped{Max: maxStderr}
	wait, err := start(cmd, o.Children, false, stdout, stderr)
	if err != nil {
		return Result{}, startError(argv[0], err)
	}
	done := make(chan struct{})
	// Ends when the command does, whether or not anyone still waits
	go func() {
		wait()
		close(done)
	}()
	select {
	case <-ctx.Done():
		if o.Stop {
			syscall.Kill(-cmd.Process.Pid, syscall.SIGKILL)
			<-done
		}
		return Result{}, axerr.Wrap(axerr.Unavailable, ctx.Err(), "%s was still running", argv[0])
	case <-done:
	}
	return Result{ExitCode: cmd.ProcessState.ExitCode(), Stdout: stdout.String(), Stderr: stderr.String()}, nil
}

// Spawn starts argv detached and returns once it's started: through
// setsid -f, which forks it into a session of its own and exits, so it's
// never this process's child (no zombie after a re-exec, nothing tying
// it to the daemon's life) and keeps the signal handling it's given. Its
// stdio is /dev/null (or Options.Output); it starts in cwd (a desktop entry's Path=; empty:
// the daemon's).
func Spawn(ctx context.Context, o Options, argv []string, cwd string) error {
	if len(argv) == 0 {
		return axerr.New(axerr.BadRequest, "an empty command")
	}
	// setsid -f can't report a program that doesn't start: look first
	if _, err := exec.LookPath(argv[0]); err != nil {
		return startError(argv[0], err)
	}
	cmd := exec.CommandContext(ctx, "setsid", append([]string{"-f", "--"}, argv...)...)
	cmd.Env = o.Env
	cmd.Dir = cwd
	if o.Output != "" {
		out, err := os.OpenFile(o.Output, os.O_WRONLY|os.O_CREATE|os.O_APPEND|syscall.O_NOFOLLOW|syscall.O_CLOEXEC, 0o600)
		if err != nil {
			return axerr.Wrap(axerr.Unavailable, err, "opening %s for %s's output", o.Output, argv[0])
		}
		defer out.Close()
		cmd.Stdout, cmd.Stderr = out, out
	}
	// No pipes: the program inherits setsid's stdio, and a pipe would
	// keep this waiting for as long as the program lives
	if err := cmd.Run(); err != nil {
		return axerr.Wrap(axerr.Unavailable, err, "starting %s", argv[0])
	}
	return nil
}

// start starts cmd with its stdout and stderr copied to the writers
// through pipes of its own, listed in children while it runs for a
// re-exec to hand on (Children.track). wait waits for it.
func start(cmd *exec.Cmd, children *Children, stream bool, stdout, stderr io.Writer) (wait func(), err error) {
	var reads []*os.File
	closeAll := func() {
		for _, r := range reads {
			r.Close()
		}
	}
	ends := []*io.Writer{&cmd.Stdout, &cmd.Stderr}
	for i := range ends {
		r, pw, err := os.Pipe()
		if err != nil {
			closeAll()
			return nil, err
		}
		defer pw.Close() // the child has its copy
		reads = append(reads, r)
		*ends[i] = pw
	}
	if err := cmd.Start(); err != nil {
		closeAll()
		return nil, err
	}
	if children == nil {
		children = &Children{} // nobody hands it on
	}
	return children.track(Child{PID: cmd.Process.Pid, Stream: stream, files: reads}, func() { cmd.Wait() }, stdout, stderr), nil
}

func startError(name string, err error) error {
	if errors.Is(err, exec.ErrNotFound) {
		return axerr.Wrap(axerr.NotFound, err, "%s isn't installed", name)
	}
	return axerr.Wrap(axerr.Unavailable, err, "starting %s", name)
}

// Capped keeps the first Max bytes written to it and drops the rest.
type Capped struct {
	buf bytes.Buffer
	Max int
}

func (c *Capped) Write(p []byte) (int, error) {
	if room := c.Max - c.buf.Len(); room > 0 {
		c.buf.Write(p[:min(len(p), room)])
	}
	return len(p), nil
}

func (c *Capped) String() string { return c.buf.String() }
