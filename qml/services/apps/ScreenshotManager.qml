pragma Singleton

import QtQuick
import Quickshell

import qs.components.methods
import qs.config
import qs.services.core
import qs.services.compositor
import qs.services.system
import qs.services.ui

// Screenshots (the `screenshot` keybind action, IPC `screenshot take <kind>`,
// launcher `/screenshot`, the Screenshot card), taken natively: while
// `picking`, shell/Screenshot shows a frozen frame (ScreencopyView, or
// grim's picture where Quickshell can't capture safely: `grimFrames`) on
// each screen, where a region is dragged or a window clicked (`region`), or a
// window clicked (`window`), and crops it at the screen's own resolution.
// `screen` captures the focused monitor at once. The picture is saved in
// `folder` (the Screenshots section: a global setting, not the cards', so
// every entry point saves to the same place), or only to a scratch file
// with `copyOnly`, copied to the clipboard (ClipboardManager.copyFile:
// Quickshell's clipboard is text only; the newest capture's picture stays
// on it whatever order the saves finish in, `_copiedSerial`) and either
// notified (click opens it) or opened in an annotator (satty or swappy; its notification also has an "Edit in …"
// button). Recording (IPC `screenRecord`, the
// `screenRecord` bind, launcher `/record`, or R / the Record switch in an
// open picker) picks its area in the same picker (kind `record`), or takes
// the focused screen at once (`mode: "screen"`, the ScreenRecord card), and
// runs wf-recorder on it until stopped, with the system's sound (through
// pactl: `hasSystemAudio`) or the microphone if asked (`audio`), into
// `recordingFolder`, whose newest recordings `recordings` lists for the
// ScreenRecord cards.
QtObject {
  id: root

  readonly property string _desktopEntry: "axiom-screenshot"
  // The newest capture's path by its notification's key ("screenshot",
  // "recording"): each key holds one notification, so a click opens its own
  property var _paths: ({})

  // The picker is open (or an immediate capture is running)
  property bool picking: false
  // Picking, or waiting for the launcher to close first (or for grim)
  readonly property bool busy: root.picking || root._delay.running || root._grabbing
  // { kind, screen: the screen an immediate `screen` capture takes }
  property var request: null
  // Keep nothing on disk, only copy (saved in Paths.statePath screenshot.json)
  property bool copyOnly: false
  // The sound the ScreenRecord card records with: "none" | "system" |
  // "mic" (saved with copyOnly)
  property string recordAudio: "none"
  // Open the next capture in the annotator (set in the picker)
  property bool annotate: false
  // "satty" | "swappy" | "": what annotating opens
  readonly property string annotator: DependencyManager.found["satty"] ? "satty" : DependencyManager.found["swappy"] ? "swappy" : ""
  // Its name as shown ("Satty")
  readonly property string annotatorName: root.annotator === "" ? "" : root.annotator[0].toUpperCase() + root.annotator.slice(1)
  readonly property bool hasRecorder: DependencyManager.found["wf-recorder"] === true
  // Whether the system's sound can be recorded: pactl (optional) finds the
  // default output's monitor. Undefined until checked (by a ScreenRecord
  // card, which dims System without it)
  readonly property var hasSystemAudio: DependencyManager.found.pactl
  property bool recording: false
  // When the running recording started (ms), 0 when unknown (started
  // before a reload)
  property real recordingSince: 0
  // Seconds recorded so far, ticking only while recording
  property int recordingElapsed: 0
  property string _recordPath: ""
  // "none" | "system" (the default output's monitor) | "mic" (the default
  // input), for the recording being started
  property string _recordAudio: "none"
  // The newest recordings in recordingFolder ([{ path, name, time, size }],
  // newest first), once refreshRecordings has listed it
  readonly property var recordings: root._recordings
  property var _recordings: []
  // Where screenshots are saved: the Screenshots setting, else
  // <Pictures>/Screenshots
  readonly property string folder: Screenshots.folder || root._picturesDir + "/Screenshots"
  // Where recordings are saved and listed from: the setting, else with the
  // screenshots
  readonly property string recordingFolder: Screenshots.recordingFolder || root.folder

  property string _picturesDir: Quickshell.env("HOME") + "/Pictures"
  readonly property string _scratchDir: Paths.runtimePath.replace(/\/$/, "")

  readonly property var _state: StateManager.createStateHandler("screenshot")

  // The picker's frozen frames are grim's pictures, taken just before it
  // opens, not Quickshell's own capture (ScreencopyView): where the
  // compositor has no capture Quickshell does safely (CompositorManager.
  // supports.outputCapture). niri has only wlr-screencopy, and Quickshell's
  // capture through it crashes the shell once a surface then unmaps
  // (a known limit).
  readonly property bool grimFrames: CompositorManager.supports.outputCapture !== true
  // { screen name: picture path } while picking with grimFrames
  readonly property var frames: root._frames
  property var _frames: ({})

  // The kinds take() offers: "window" only where the compositor knows
  // where windows are (CompositorManager.supports.windowGeometry)
  readonly property var kinds: ["region"].concat(CompositorManager.supports.windowGeometry === true ? ["window"] : [], ["screen"])

  // kind: "region" | "window" | "screen" ("window" is "region" where it
  // isn't in `kinds`)
  function take(kind) {
    if (root.busy)
      return;
    root._target = null;
    root._start(kind);
  }

  // A region for another feature (the chat): saved to `path` as a PNG,
  // with no clipboard or notification, then callback(ok), once, when its
  // save (after any queued before it) finishes or is given up after 30 s
  // (a picture landing after that is left at `path`, never called back).
  // Returns false (and never calls back) when a capture is already running.
  function pick(path, callback) {
    if (root.busy)
      return false;
    root._target = {
      "path": path,
      "callback": callback
    };
    CommandManager.runDetached(["mkdir", "-p", FilePaths.parentOf(path)]);
    root._start("region");
    return true;
  }

  // A region to share (the screen-share picker): callback(screenName,
  // rect), rect in that screen's logical pixels from its top left; a
  // cancel calls back with no screen. Returns false (and never calls back)
  // when a capture is already running.
  function pickArea(callback) {
    if (root.busy)
      return false;
    root._target = {
      "area": true,
      "callback": (ok, screenName, rect) => callback(ok ? screenName : "", ok ? rect : null)
    };
    root._start("region");
    return true;
  }

  // Called by the picker with pickArea's region
  function finishArea(screenName, rect) {
    root.picking = false;
    root.request = null;
    root._watchdog.stop();
    const target = root._target;
    root._target = null;
    target?.callback(true, screenName, rect);
  }

  // { path, callback } while pick() runs, { area, callback } while
  // pickArea() does
  property var _target: null
  readonly property bool forCaller: root._target !== null
  readonly property bool forArea: root._target?.area === true

  // Picking's state, shared by every screen's picker (ScreenshotPickState)
  readonly property ScreenshotPickState picker: ScreenshotPickState {
    oneScreen: root.forArea || root.request?.kind === "record"
  }

  // A selection over several screens (global): each screen's picker
  // crops its part from its own frame (`pieceRequest`) and hands it back
  // (pieceDone). Every capture, one screen (finish) or several, ends the
  // same way: its pieces are written as BMP and _stitchPieces queues them
  // for axiom to encode (screenshot.stitch), which then goes on as a
  // single screen's picture does. Never with picker.oneScreen.
  // { stamp, pieces: [{ screen, path, rect (global) }] } while asked
  property var pieceRequest: null
  property var _across: null
  // The running stitch (_stitchPieces' object), until it answers or
  // _stitchWatchdog gives up
  property var _stitch: null
  // Stitches waiting for the running one, oldest first
  property var _queue: []
  // The last capture's serial (capture order, counted by _stitchPieces)
  property int _stitchSerial: 0
  // The serial of the newest capture put on the clipboard, so a save that
  // lands late never covers a newer one
  property int _copiedSerial: 0
  // The names given out in the current second (no extension), so a capture
  // in the same second never overwrites one still saving
  property var _takenNames: []

  // A capture's piece file: the one place it is named
  function _piecePath(screenName, stamp) {
    return `${root._scratchDir}/piece-${screenName}-${stamp}.bmp`;
  }

  function captureAcross(area) {
    const rounded = Qt.rect(Math.round(area.x), Math.round(area.y), Math.round(area.width), Math.round(area.height));
    const stamp = Date.now();
    const pieces = ScreenRegion.covered(rounded, root.picker.screenBoxes()).map(s => ({
          "screen": s.name,
          "path": root._piecePath(s.name, stamp),
          "rect": ScreenRegion.intersect(rounded, s)
        }));
    if (pieces.length === 0) {
      root.cancel();
      return;
    }
    root._across = {
      "stamp": stamp,
      "area": rounded,
      "pieces": pieces,
      "pending": pieces.length,
      "failed": false
    };
    root._watchdog.restart();
    root.pieceRequest = {
      "stamp": stamp,
      "pieces": pieces
    };
  }

  // Called by a picker with its piece (a grabToImage result, or null)
  function pieceDone(stamp, screenName, result) {
    const across = root._across;
    const piece = across?.stamp === stamp ? across.pieces.find(p => p.screen === screenName) : null;
    if (!piece || piece.done)
      return;
    piece.done = true;
    if (!result || !result.saveToFile(piece.path))
      across.failed = true;
    across.pending -= 1;
    if (across.pending > 0)
      return;
    root._across = null;
    root.pieceRequest = null;
    root.picking = false;
    root.request = null;
    root._watchdog.stop();
    if (across.failed) {
      root._dropPieces(across);
      root.fail(I18n.tr("Couldn't save the picture in {0}.", root._scratchDir));
      return;
    }
    root._stitchPieces(across);
  }

  // The end of a capture (across = { pieces, area }, global): takes what its
  // save needs into a stitch, so a later capture changes none of it, and
  // queues it
  function _stitchPieces(across) {
    root._stitchSerial += 1;
    const stitch = {
      "across": across,
      "serial": root._stitchSerial,
      "out": root._outPath(),
      "target": root._target,
      "copyOnly": root.copyOnly,
      "annotate": root.annotate
    };
    root._target = null;
    root.annotate = false;
    root._queue.push(stitch);
    root._next();
  }

  // Sends the oldest queued stitch when none is running
  function _next() {
    if (root._stitch !== null || root._queue.length === 0)
      return;
    const stitch = root._queue.shift();
    root._stitch = stitch;
    root._stitchWatchdog.restart();
    BackendManager.call("screenshot.stitch", {
      "pieces": stitch.across.pieces.map(p => ({
            "path": p.path,
            "x": p.rect.x,
            "y": p.rect.y,
            "width": p.rect.width,
            "height": p.rect.height
          })),
      "area": {
        "x": stitch.across.area.x,
        "y": stitch.across.area.y,
        "width": stitch.across.area.width,
        "height": stitch.across.area.height
      },
      "out": stitch.out
    }, error => {
      root._dropPieces(stitch.across);
      if (error)
        console.warn("[ScreenshotManager] Couldn't stitch the screenshot:", error.message);
      // Given up on meanwhile (reported failed, the queue moved on): the
      // file is kept and goes the usual way, unless it failed or was
      // pick()'s (its caller was told)
      if (root._stitch !== stitch) {
        if (error)
          return;
        console.warn("[ScreenshotManager] A screenshot given up on was saved after all:", stitch.out);
        if (!stitch.target)
          root._saved(stitch, true);
        return;
      }
      root._stitchWatchdog.stop();
      root._stitch = null;
      root._saved(stitch, !error);
      Qt.callLater(root._next);
    });
  }

  function _dropPieces(across) {
    CommandManager.runDetached(["rm", "-f"].concat(across.pieces.map(p => p.path)));
  }

  // audio: the sound a recording started here takes (_audioFor; none by
  // default), so no picker keeps an earlier one's
  function _start(kind, audio) {
    if (!["region", "window", "screen", "record", "recordScreen"].includes(kind)) {
      console.warn(`[ScreenshotManager] Unknown screenshot kind "${kind}" (region, window, screen or record)`);
      return;
    }
    if (kind === "window" && !root.kinds.includes("window"))
      kind = "region";
    root._recordAudio = root._audioFor(audio);
    CommandManager.runDetached(["mkdir", "-p", root.folder, root.recordingFolder, root._scratchDir]);
    root.annotate = false;
    // The screen is taken as it is (an open overlay included), but the
    // launcher closes itself after running a command: let it go first
    root._delay.kind = kind;
    // A whole-screen recording waits for the overlay too (the card that
    // started it closes it), so it isn't in the first frames
    root._delay.interval = SurfaceManager.surfaceOpen("launcher") || (kind === "recordScreen" && SurfaceManager.surfaceOpen("overlay")) ? Appearance.animSlow + 150 : 1;
    root._delay.restart();
  }

  function cancel() {
    root.picking = false;
    root.request = null;
    root._delay.stop();
    root._watchdog.stop();
    root._callBack(false);
  }

  function _callBack(ok) {
    const target = root._target;
    root._target = null;
    target?.callback(ok);
  }

  function setCopyOnly(value) {
    root.copyOnly = value;
    root._saveState();
  }

  function setRecordAudio(value) {
    root.recordAudio = ["system", "mic"].includes(value) ? value : "none";
    root._saveState();
  }

  function _saveState() {
    root._state.save({
      "copyOnly": root.copyOnly,
      "recordAudio": root.recordAudio
    });
  }

  // Called by the picker with the cropped capture (a grabToImage result, or
  // null when grabbing failed): rect is its global logical area, whole
  // pixels. It ends as a one-piece capture through pieceDone (written as one
  // BMP piece, then _stitchPieces)
  function finish(screenName, rect, result) {
    const stamp = Date.now();
    root._across = {
      "stamp": stamp,
      "area": rect,
      "pieces": [
        {
          "screen": screenName,
          "path": root._piecePath(screenName, stamp),
          "rect": rect
        }
      ],
      "pending": 1,
      "failed": false
    };
    root.pieceDone(stamp, screenName, result);
  }

  // Where the picture goes: pick()'s path, else a new file in `folder`
  // (or the scratch folder with copyOnly); a capture in the same second as
  // one before it gets _2, _3, …
  function _outPath() {
    if (root._target)
      return root._target.path;
    const base = Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss"); // allowed: a file name, kept out of the language
    if (root._takenNames[0] !== base)
      root._takenNames = [];
    const name = Utils.freeId(base, root._takenNames, "_");
    root._takenNames.push(name);
    return (root.copyOnly ? root._scratchDir + "/screenshot-" : root.folder + "/") + name + ".png"; // allowed: a file name, kept out of the language
  }

  // A stitch is done (or failed, !ok): pick()'s caller is called back; else
  // it's copied (unless a newer capture already was) and said or annotated
  function _saved(stitch, ok) {
    if (stitch.target) {
      stitch.target.callback(ok);
      return;
    }
    if (!ok) {
      root._sayFailed(null, I18n.tr("Couldn't save the picture in {0}.", FilePaths.parentOf(stitch.out)));
      return;
    }
    root._paths.screenshot = stitch.out;
    const copied = stitch.serial > root._copiedSerial;
    if (copied) {
      root._copiedSerial = stitch.serial;
      ClipboardManager.copyFile(stitch.out, "image/png");
    }
    // The watchdog already reported it failed: kept and copied, not said again
    if (stitch.reported)
      return;
    if (stitch.annotate && root.annotator !== "") {
      root.edit(stitch.out);
      return;
    }
    // A copy-only picture that couldn't go on the clipboard has nothing to say
    if (stitch.copyOnly && !copied)
      return;
    root._sayTaken(stitch.out, stitch.copyOnly, copied);
  }

  // A screenshot taken, where the OSD's Screenshot system (its
  // `screenshot` key) or Screenshots.notify puts it (NotificationManager.announce): its card
  // (lastShot), or a notification (a click opens it; with an annotator an
  // "Edit in …" button, live until the notification closes), or nothing.
  // copied: false only for a save that landed late, behind a newer copy
  function _sayTaken(path, copyOnly, copied) {
    const summary = I18n.tr("Screenshot saved");
    const body = !copied ? I18n.tr("Saved in {0}. Click to open it.", FilePaths.parentOf(path)) : copyOnly ? I18n.tr("Copied to the clipboard.") : I18n.tr("Copied to the clipboard. Click to open it.");
    // One entry: the last screenshot's
    const route = NotificationManager.announce("Screenshot", "screenshot", Screenshots.notify, summary, body, {
      "desktopEntry": root._desktopEntry,
      "key": "screenshot",
      "icon": path,
      "actions": root.annotator === "" ? [] : [
        {
          "id": "edit",
          "label": I18n.tr("Edit in {0}", root.annotatorName)
        }
      ],
      "onAction": id => {
        if (id === "edit")
          root.edit(path);
      }
    });
    if (route !== "osd")
      return;
    root._shotSerial += 1;
    root.lastShot = {
      "path": path,
      "title": summary,
      "folder": copyOnly ? "" : Paths.shortenHome(FilePaths.parentOf(path)),
      "copied": copied,
      "serial": root._shotSerial
    };
  }

  // The last screenshot taken, for the OSD's Screenshot system (its
  // `screenshot` key): { path,
  // title (what happened, translated), folder (where it was saved, ""
  // when only copied), copied (false only for a late save not put on the
  // clipboard), serial }, else null. Set only when the OSD says it
  // (_sayTaken)
  property var lastShot: null
  property int _shotSerial: 0

  // Opens a picture taken (the OSD card's click)
  function open(path) {
    if (path)
      DefaultAppsManager.open(path);
  }

  // Opens a picture in the annotator, which saves over it
  function edit(path) {
    if (root.annotator === "")
      return;
    CommandManager.runDetached(root.annotator === "satty" ? ["satty", "--filename", path, "--output-filename", path] : ["swappy", "-f", path, "-o", path]);
  }

  // Switches an open picker between taking a screenshot and recording (R, or
  // the picker's Screenshot / Record switch); a recording has no save or
  // annotate controls
  function setRecordMode(on) {
    if (!root.picking || root.forCaller || !root.request || root.request.kind === "screen" || (on && !root.hasRecorder))
      return;
    root.annotate = false;
    root.request = Object.assign({}, root.request, {
      "kind": on ? "record" : "region"
    });
  }

  function fail(reason) {
    root.picking = false;
    root.request = null;
    root.annotate = false;
    root._watchdog.stop();
    const target = root._target;
    root._target = null;
    root._sayFailed(target, reason);
  }

  // A screenshot failed: pick()'s caller is called back, else it's said
  function _sayFailed(target, reason) {
    console.warn("[ScreenshotManager]", reason);
    if (target) {
      target.callback(false);
      return;
    }
    NotificationManager.sendNotification("axiom", I18n.tr("Screenshot failed"), reason);
  }

  // Recording: an area picked in the picker (kind `record`), recorded by
  // wf-recorder until stopRecording(). Kept here, not in a card: the overlay
  // destroys the card when it closes (it is gone `keptFor` after).
  // options: { mode: "pick" (the picker, the default) | "screen" (the
  // focused screen, at once, after the overlay or launcher has gone),
  // audio: "none" | "system" | "mic" }
  function startRecording(options) {
    if (root.recording || root.busy || !root.hasRecorder)
      return;
    root._target = null;
    root._start(options?.mode === "screen" ? "recordScreen" : "record", options?.audio);
  }

  // A sound choice that can be recorded: anything else, or the system's
  // without pactl, is none
  function _audioFor(audio) {
    if (audio === "system")
      return root.hasSystemAudio === true ? "system" : "none";
    return audio === "mic" ? "mic" : "none";
  }

  // SIGINT (wf-recorder finishes the file on it) to the wf-recorder axiom
  // runs for the shell (its parent is the one running pkill's sh: `pkill -P
  // "$PPID"`), never another one. One started before a reload (found the same
  // way), or whose answer an axiom re-exec lost, isn't ours to see exit: it's
  // marked stopped at once.
  function stopRecording() {
    CommandManager.run(["sh", "-c", 'pkill -INT -P "$PPID" -x wf-recorder; true']);
    if (!root._recorderRunning)
      root.recording = false;
  }

  function toggleRecording() {
    if (root.recording)
      root.stopRecording();
    else if (root.busy && root.request?.kind === "record")
      root.cancel();
    else
      root.startRecording();
  }

  // Called by the picker with the area to record: global logical pixels
  // (`-g`), or a whole screen by name (`-o`). A region is always on one
  // screen: wf-recorder picks the one output that wholly contains it
  // (detect_output_from_region) and captures only on it, so a region over two
  // fails with "Failed to detect output based on geometry (is your geometry
  // overlapping outputs?)". The picker keeps a recording's selection to the
  // screen where the drag started (picker.oneScreen)
  function record(area, screenName) {
    root.picking = false;
    root.request = null;
    root._watchdog.stop();
    const path = root.recordingFolder + "/Recording_" + Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss") + ".mp4"; // allowed: a file name, kept out of the language
    const target = screenName ? ["-o", screenName] : ["-g", `${Math.round(area.x)},${Math.round(area.y)} ${Math.round(area.width)}x${Math.round(area.height)}`];
    root._recordPath = path;
    const args = target.concat(["-f", path]);
    // The system's sound is the default output's monitor, looked up as it
    // starts (exec, so stopping signals wf-recorder itself)
    let command;
    if (root._recordAudio === "system")
      command = ["sh", "-c", 'exec wf-recorder --audio="$(pactl get-default-sink).monitor" "$@"', "sh"].concat(args);
    else
      command = ["wf-recorder"].concat(root._recordAudio === "mic" ? ["--audio"] : [], args);
    root._recorderRunning = true;
    CommandManager.run(command, (code, stdout, stderr, error) => {
      root._recorderRunning = false;
      // Its answer lost (axiom re-exec'd): it may still be recording, so
      // it's left as one from before a reload (stopping marks it stopped)
      if (error?.kind !== "unavailable")
        root._recorded(stderr);
    });
    root.recording = true;
    root.recordingSince = Date.now();
    root.recordingElapsed = 0;
  }

  property Timer _delay: Timer {
    property string kind: ""
    onTriggered: {
      if (kind === "recordScreen") {
        root.record(null, CompositorManager.focusedOutput);
        return;
      }
      root.request = {
        "kind": kind,
        "screen": CompositorManager.focusedOutput
      };
      if (root.grimFrames) {
        root._grabFrames();
        return;
      }
      root.picking = true;
      root._watchdog.restart();
    }
  }

  // grim's picture of each screen the picker shows (only the captured one
  // for an immediate `screen` shot), at the screen's own scale, then the
  // picker. PPM: quick to write and to read back
  function _grabFrames() {
    const stamp = Date.now();
    const frames = {};
    const args = [];
    General.outputs.filter(s => root.request.kind !== "screen" || s.name === root.request.screen).forEach(s => {
      const path = `${root._scratchDir}/frame-${s.name}-${stamp}.ppm`;
      frames[s.name] = path;
      args.push(s.name, String(s.devicePixelRatio), path);
    });
    root._grabbing = true;
    CommandManager.run(["sh", "-c", 'command -v grim >/dev/null || exit 127; while [ $# -gt 0 ]; do grim -t ppm -s "$2" -o "$1" "$3" || exit 1; shift 3; done', "sh"].concat(args), (code, stdout, stderr) => {
      root._grabbing = false;
      // Cancelled meanwhile
      if (!root.request) {
        root._dropFrames(frames);
        return;
      }
      if (code !== 0) {
        root._dropFrames(frames);
        root.fail(code === 127 ? I18n.tr("Screenshots here need grim.") : I18n.tr("grim couldn't take a picture of the screen: {0}", stderr.trim()));
        return;
      }
      root._frames = frames;
      root.picking = true;
      root._watchdog.restart();
    });
  }
  property bool _grabbing: false

  function _dropFrames(frames) {
    const paths = Object.keys(frames).map(name => frames[name]);
    if (paths.length > 0)
      CommandManager.runDetached(["rm", "-f"].concat(paths));
  }

  // Gone with the picker
  onPickingChanged: {
    if (root.picking) {
      root.picker.start(root.request);
      return;
    }
    // Cancelled while the pickers cropped their pieces
    if (root._across) {
      root._dropPieces(root._across);
      root._across = null;
      root.pieceRequest = null;
    }
    root.picker.clear();
    if (Object.keys(root._frames).length === 0)
      return;
    root._dropFrames(root._frames);
    root._frames = {};
  }

  // Called by a picker when its frame is in. A picker keeps waiting on the
  // user from then on; an immediate capture still has to report back.
  function frameArrived() {
    if (root.request?.kind !== "screen")
      root._watchdog.stop();
  }

  // A picker that never gets its frame (no screencopy support), or an
  // immediate capture that never reports back, gives up rather than
  // blocking every later one
  property Timer _watchdog: Timer {
    interval: 3000
    onTriggered: {
      if (root._across)
        root.fail(I18n.tr("A screen's part of the screenshot never arrived."));
      else if (root.picking)
        root.fail(I18n.tr("The compositor sent no picture of the screen."));
    }
  }

  // A stitch that never answers (axiom hung with the socket open; a dropped
  // connection already fails the call) gives up after 30 s, so the queue
  // moves on (if it lands later the file is kept, and copied only when no
  // newer capture is on the clipboard (`_copiedSerial` against the stitch's
  // `serial`), but not said or annotated: it was reported failed,
  // `reported`); its pieces
  // go (axiom has them open, or never will)
  property Timer _stitchWatchdog: Timer {
    interval: 30000
    onTriggered: {
      const stitch = root._stitch;
      if (!stitch)
        return;
      root._stitch = null;
      stitch.reported = true;
      root._dropPieces(stitch.across);
      console.warn("[ScreenshotManager] The stitch never answered");
      root._saved(stitch, false);
      Qt.callLater(root._next);
    }
  }

  property Timer _recordTick: Timer {
    running: root.recording && root.recordingSince > 0
    interval: 1000
    repeat: true
    onTriggered: root.recordingElapsed = Math.floor((Date.now() - root.recordingSince) / 1000)
  }

  property bool _recorderRunning: false

  // wf-recorder exited: whether it left a file (saved, else it failed)
  function _recorded(errors) {
    root.recording = false;
    root.recordingSince = 0;
    root.recordingElapsed = 0;
    const path = root._recordPath;
    CommandManager.run(["test", "-s", path], code => {
      if (code !== 0) {
        const reason = errors.trim().split("\n").pop() || I18n.tr("wf-recorder stopped without writing a file.");
        console.warn("[ScreenshotManager] Recording failed:", reason);
        NotificationManager.sendNotification("axiom", I18n.tr("Recording failed"), reason);
        return;
      }
      root._paths.recording = path;
      // If a card lists them
      if (root._listed)
        root.refreshRecordings();
      NotificationManager.sendNotification("axiom", I18n.tr("Recording saved"), I18n.tr("Saved in {0}. Click to open it.", FilePaths.parentOf(path)), {
        "desktopEntry": root._desktopEntry,
        "key": "recording"
      });
    }, null, true);
  }

  // Lists the newest recordings in recordingFolder into `recordings`. One
  // find at a time: asked again meanwhile, it lists once more after; the list
  // of a folder since changed is dropped. Once a card has asked (`_listed`),
  // they're listed again whenever a recording is saved or recordingFolder
  // changes
  function refreshRecordings() {
    root._listed = true;
    if (root._listing) {
      root._relist = true;
      return;
    }
    const folder = root.recordingFolder;
    root._listing = true;
    CommandManager.run(["sh", "-c", 'find "$1" -maxdepth 1 -type f -name "Recording_*.mp4" -printf "%T@\t%s\t%p\n" 2>/dev/null | sort -rn | head -n 12', "sh", folder], (code, stdout) => {
      root._listing = false;
      // Of a folder since changed: the list that follows replaces it
      if (folder === root.recordingFolder)
        root._recordings = stdout.split("\n").filter(line => line !== "").map(line => {
          const [time, size, path] = line.split("\t");
          return {
            "path": path,
            "name": path.replace(/^.*\//, ""),
            "time": Math.round(Number(time) * 1000),
            "size": Number(size)
          };
        });
      if (root._relist) {
        root._relist = false;
        Qt.callLater(root.refreshRecordings);
      }
    }, null, true);
  }
  onRecordingFolderChanged: {
    if (!root._listed)
      return;
    root._recordings = [];
    root.refreshRecordings();
  }

  // Moves a recording to the trash, then lists the folder again
  function deleteRecording(path) {
    if (!root._recordings.some(r => r.path === path))
      return;
    root._recordings = root._recordings.filter(r => r.path !== path);
    CommandManager.run(["gio", "trash", "--", path], () => root.refreshRecordings());
  }

  // A card has listed the recordings: they're listed again as one is saved
  // or the folder changes
  property bool _listed: false
  // Asked again while listing
  property bool _relist: false
  // A listing is running
  property bool _listing: false

  Component.onCompleted: {
    const saved = root._state.load({});
    root.copyOnly = saved.copyOnly === true;
    root.recordAudio = ["system", "mic"].includes(saved.recordAudio) ? saved.recordAudio : "none";
    // Pieces left by a stitch a quit or reload cut short (onDestruction doesn't run at a reload); only
    // ones over 5 minutes old, since the scratch folder is shared with any other shell on the session (a
    // nested one, the old one during a reload) whose stitch may still need its pieces, and a stitch gives up after 30 s
    CommandManager.runDetached(["find", root._scratchDir, "-maxdepth", "1", "-name", "piece-*.bmp", "-mmin", "+5", "-delete"]);
    DependencyManager.check(["satty", "swappy", "wf-recorder"].concat(root.grimFrames ? ["grim"] : []));
    // The pictures folder, and a recording axiom runs from before a
    // reload (only stopping it is offered)
    CommandManager.run(["sh", "-c", 'xdg-user-dir PICTURES 2>/dev/null; pgrep -P "$PPID" -x wf-recorder >/dev/null && echo rec; true'], (code, stdout) => {
      const lines = stdout.split("\n").map(line => line.trim()).filter(line => line !== "");
      if (lines[0]?.startsWith("/"))
        root._picturesDir = lines[0];
      root.recording = root.recording || lines.includes("rec");
    }, null, true);
    NotificationManager.registerHandler(_desktopEntry, entry => root.open(root._paths[entry?.key]));
  }

  property IpcTarget _ipc: IpcTarget {
    target: "screenshot"

    function take(kind: string): void {
      root.take(kind);
    }

    function cancel(): void {
      root.cancel();
    }
  }

  // Whether a recording can start; says why not on the OSD (a bind's or
  // `axiom record`'s start, which has no button to grey out)
  function _canRecord() {
    if (root.recording || root.hasRecorder)
      return true;
    ShellManager.refuse("screen_record", I18n.tr("Screen recording"), I18n.tr("Needs wf-recorder"));
    return false;
  }

  property IpcTarget _recordIpc: IpcTarget {
    target: "screenRecord"

    function toggle(): void {
      if (root._canRecord())
        root.toggleRecording();
    }

    function enable(): void {
      if (!root.recording && root._canRecord())
        root.startRecording();
    }

    function disable(): void {
      root.stopRecording();
    }

    function status(): bool {
      return root.recording;
    }
  }
}
