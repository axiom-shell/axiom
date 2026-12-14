#!/usr/bin/env python3
"""Smoke tests for the scripts in scripts/, each run in a scratch $HOME.

  - every shipped theme is complete (qml/config/themes/theme.schema.json's
    required keys, hex colors, semantic names that resolve, pairs that exist)
  - the Neovim module Apply copies compiles and maps the shipped themes
  - check_sizes.py finds sizes written as numbers, skipping hairlines
  - check_style.py: every style rule on a fixture file, its waivers, scope, every-hit-fails and role check
  - check_icons.py finds icon names the bundled font doesn't have
  - only PAM's success unlocks the built-in lock screen
  - the Daily habits script (data/custom-widgets/habits.sh): add, check,
    streaks, undo, remove, bad ids, JSON, overlapping changes
  - new_names.py lists a branch's added names: also defined, moved, components, schema keys,
    similar strings, .js names under tests/, generated paths skipped
  - the ratchet (qml_modules.ratchet and its helpers, in a scratch git repo) and the engine manifest reader
    (manifests.py), on small inputs
  - check_engines.py: each of its thirteen rules on the fixture engine `demo` (demo_engine), the base it reads
  - gen_docs.py's engine page: the fixture engines' manifest page, and an empty manifest's
  - fixtures.py golden: what it writes and refuses, in a fixture root with a stub test runner; record's output
  - each check fails on what it catches: a copy of the tree (fixture_root)
    with one breaking file or edit per rule, and the message it must print

  python3 tests/scripts/test_scripts.py [-v] [TestCase[.test_name]]
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent.parent
SCRIPTS = ROOT / "scripts"
THEMES = ROOT / "qml" / "config" / "themes"
BASES = [f"base0{c}" for c in "0123456789ABCDEF"]
HEX = re.compile(r"^#[0-9a-fA-F]{6}$")


def scratch_env(tmp):
    """Environment with $HOME and XDG dirs under `tmp`."""
    tmp = Path(tmp)
    env = dict(os.environ)
    env.update({
        "HOME": str(tmp / "home"),
        "XDG_CONFIG_HOME": str(tmp / "home" / ".config"),
        "XDG_STATE_HOME": str(tmp / "home" / ".local" / "state"),
        "XDG_DATA_HOME": str(tmp / "home" / ".local" / "share"),
        "XDG_RUNTIME_DIR": str(tmp / "run"),
        "GIT_CONFIG_GLOBAL": str(tmp / "gitconfig"),
        "GIT_CONFIG_NOSYSTEM": "1",
    })
    for key in ("HOME", "XDG_RUNTIME_DIR"):
        Path(env[key]).mkdir(parents=True, exist_ok=True)
    return env


def git(repo, tmp, *args):
    """Run git in `repo` under a scratch environment; its stdout, stripped."""
    done = subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@t", *args], cwd=repo,
                          env=scratch_env(tmp), check=True, capture_output=True, text=True)
    return done.stdout.strip()


def write(root, path, text):
    """Write `text` to `path` under `root`, making its folders."""
    f = Path(root) / path
    f.parent.mkdir(parents=True, exist_ok=True)
    f.write_text(text)


def fixture_root(tmp, *paths):
    """A copy of scripts/ and these repo paths under tmp. A check run from
    the copy checks the copy (each script finds the root from its own path),
    so a test breaks the copy and asserts the check says so."""
    tmp = Path(tmp)
    for p in ("scripts",) + paths:
        src, dst = ROOT / p, tmp / p
        dst.parent.mkdir(parents=True, exist_ok=True)
        if src.is_dir():
            shutil.copytree(src, dst, ignore=shutil.ignore_patterns("__pycache__"))
        else:
            shutil.copy2(src, dst)
    return tmp


def run_check(root, script, *args, files=()):
    """Write `files` ((path, text) pairs) into root, run scripts/<script>
    there; its exit code and output."""
    for path, text in files:
        write(root, path, text)
    done = subprocess.run([sys.executable, str(root / "scripts" / script), *args],
                          cwd=root, capture_output=True, text=True)
    return done.returncode, done.stdout + done.stderr


def edit_json(path, change):
    data = json.loads(path.read_text())
    change(data)
    path.write_text(json.dumps(data, indent=2))


def qml(body="", imports="", head="pragma ComponentBehavior: Bound", purpose="// A fixture."):
    return f"{head}\nimport QtQuick\n{imports}\n{purpose}\nItem {{\n    {body}\n}}\n"


def widget(body):
    return f"pragma ComponentBehavior: Bound\nimport QtQuick\nimport qs.components.surfaces.bar.widgets.base\n// A fixture.\nBarWidget {{\n  {body}\n}}\n"


def planted(path, line):
    """The real file's text with `line` after its root's opening line, and
    the number that line gets."""
    text = (ROOT / path).read_text()
    marker = "BarWidget {\n"
    at = text.index(marker) + len(marker)
    return text[:at] + line + text[at:], text.count("\n", 0, at) + 1


def missed(out, fragments):
    """The fragments no line of a check's output contains."""
    return [f for f in fragments if not any(f in line for line in out.splitlines())]


def theme_problems(theme, names):
    problems = []
    for key in ("name", "variant", "colors", "semantic"):
        if key not in theme:
            problems.append(f"missing {key}")
    if theme.get("variant") not in ("dark", "light"):
        problems.append(f"variant {theme.get('variant')!r}")
    colors = theme.get("colors", {})
    for base in BASES:
        if not HEX.match(colors.get(base, "")):
            problems.append(f"colors.{base} = {colors.get(base)!r}")
    for key, value in theme.get("semantic", {}).items():
        if value not in BASES and not HEX.match(value):
            problems.append(f"semantic.{key} = {value!r}")
    if theme.get("paired") and theme["paired"] not in names:
        problems.append(f"paired theme {theme['paired']!r} doesn't exist")
    return problems


class Themes(unittest.TestCase):
    def test_shipped_themes_are_complete(self):
        files = sorted(THEMES.glob("*.json")) + sorted((THEMES / "generated").glob("*.json"))
        files = [f for f in files if f.name != "theme.schema.json"]
        names = {json.loads(f.read_text()).get("name") for f in files} | {f.stem for f in files}
        schema = json.loads((THEMES / "theme.schema.json").read_text())
        required = schema["properties"]["semantic"]["required"]
        self.assertGreater(len(files), 2)
        for f in files:
            with self.subTest(theme=f.name):
                theme = json.loads(f.read_text())
                self.assertEqual(theme_problems(theme, names), [])
                missing = [k for k in required if k not in theme["semantic"]]
                self.assertEqual(missing, [], "semantic keys missing")

    def test_theme_defaults_are_complete(self):
        defaults = json.loads((ROOT / "qml" / "config" / "json" / "theme-defaults.json").read_text())
        for base in BASES:
            self.assertRegex(defaults["colors"][base], HEX)
        for variant in ("dark", "light"):
            for key, value in defaults["semantic"][variant].items():
                self.assertIn(value, BASES, f"{variant}.{key}")

    def test_template_is_current_and_complete(self):
        result = subprocess.run([sys.executable, str(SCRIPTS / "gen_theme_template.py"), "--check"],
                                capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout)
        template = json.loads((THEMES / "template" / "theme.json").read_text())
        schema = json.loads((THEMES / "theme.schema.json").read_text())
        self.assertEqual([k for k in schema["required"] if k not in template], [])
        self.assertEqual([k for k in schema["properties"]["semantic"]["required"] if k not in template["semantic"]], [])
        for base in BASES:
            self.assertRegex(template["colors"][base], HEX)

    def test_style_fixture_lists_every_theme(self):
        # tests/fixtures/style/themes.json is what tst_StyleTokens sweeps
        # (a QML test can't list a folder)
        listed = json.loads((ROOT / "tests" / "fixtures" / "style" / "themes.json").read_text())
        stems = sorted(f.stem for f in THEMES.glob("*.json") if f.name != "theme.schema.json")
        self.assertEqual(sorted(listed), stems)


class StyleLayer(unittest.TestCase):
    """qml/config/Style.qml is built on the lock screen and in the greeter, so
    it reads nothing beyond the Style import list (docs/dev/ui.md)"""
    ALLOWED = {"ThemeManager", "Theme", "Appearance", "Widget", "StyleTokens", "Tone", "FlowColumns", "StyleInk",
               "StyleTextRole", "Style", "QtObject", "Qt", "Font", "Math", "console", "Date"}

    def test_style_imports(self):
        text = (ROOT / "qml" / "config" / "Style.qml").read_text()
        text = re.sub(r"//[^\n]*", "", text)
        text = re.sub(r'"(?:[^"\\]|\\.)*"', '""', text)
        used = set(re.findall(r"\b([A-Z][A-Za-z0-9]*|console)\b(?=\s*[.{])", text))
        self.assertEqual(sorted(used - self.ALLOWED), [])
        # every *Manager but ThemeManager, the bar's config and the compositor layer stay out
        self.assertNotRegex(text, r"\b(BarStyle|BarsConfig|CompositorManager|(?!ThemeManager\b)\w+Manager)\b")


class NvimModule(unittest.TestCase):
    """The axiom_theme Lua module Apply copies into a Neovim config"""
    def test_nvim_module_compiles(self):
        luac = shutil.which("luac")
        if not luac:
            self.skipTest("no luac")
        module = ROOT / "data" / "templates" / "nvim" / "axiom_theme.lua"
        result = subprocess.run([luac, "-p", str(module)], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_nvim_module_maps_shipped_themes(self):
        text = (ROOT / "data" / "templates" / "nvim" / "axiom_theme.lua").read_text()
        mapped = set(re.findall(r'^\s*\["([\w-]+)"\] = scheme\(', text, re.M))
        shipped = {p.stem for p in THEMES.glob("*.json")} - {"theme.schema"}
        self.assertEqual(mapped - shipped, set(), "map entries without a theme")
        self.assertEqual(shipped - mapped - {"submarine-sonar", "submarine-sonar-light", "nord-light", "alucard"},
                         set(), "themes without a map entry")


class RpcShapes(unittest.TestCase):
    """scripts/gen_docs.py checks the keys of object-literal params against
    the daemon's shapes (rpc-shapes.json)."""

    SHAPE = {"kind": "object", "fields": [
        {"name": "zones", "shape": {"kind": "array", "elem": {"kind": "string"}}},
        {"name": "opts", "omitempty": True, "shape": {"kind": "object", "type": "x.Opts", "fields": [
            {"name": "on", "shape": {"kind": "bool"}}]}},
        {"name": "extra", "shape": {"kind": "map", "elem": {"kind": "number"}}}]}

    def test_call_sites(self):
        sys.path.insert(0, str(SCRIPTS))
        from gen_docs import qml_call_sites
        qml = "\n".join([
            "function f() {",
            '  BackendManager.call("tz.offsets", {',
            "    zones: list, // a comment, with a comma",
            '    "opts": {on: `${a}, b`}',
            "  }, (e, r) => g(r));",
            "  BackendManager.call(method, params);",
            '  root._send(JsonRpc.request(id, "daemon.hello", {pid: 1}));',
            "}",
        ])
        self.assertEqual([(line, method, src.split("\n")[0]) for line, method, src in qml_call_sites(qml)],
                         [(2, "tz.offsets", "{"), (6, None, "params"), (7, "daemon.hello", "{pid: 1}")])

    def test_helper_sites(self):
        sys.path.insert(0, str(SCRIPTS))
        from gen_docs import qml_helper_sites
        qml = "\n".join([
            '  function copy() { root._send("1", "x.a", {id: 1}); _send("2", "x.b"); _send(n, other, {}) }',
            "  // rpc: x.a, x.b",
            "  // sends one",
            "  function _send(name, method, params) {",
            "  }",
            "  // rpc: x.c",
            "  property var notAFunction: 1",
        ])
        self.assertEqual(qml_helper_sites(qml), [(1, "x.a", "{id: 1}"), (1, "x.b", ""), (6, "(through a helper) x.c", "")])

    def test_helper_lines(self):
        sys.path.insert(0, str(SCRIPTS))
        from gen_docs import qml_helper_lines
        qml = "\n".join([
            "  // rpc: x.a",
            "  function _send(method, params) {",
            "    BackendManager.call(method, params);",
            "  }",
            "  BackendManager.call(method, params);",
            "  // rpc: unchecked (not a helper note)",
            "  function other(method) {",
            "  }",
        ])
        self.assertEqual(qml_helper_lines(qml), {2, 3, 4})

    def test_unreadable_calls_need_a_mark(self):
        sys.path.insert(0, str(SCRIPTS))
        from gen_docs import qml_marked_calls
        qml = "\n".join([
            '  BackendManager.call("a.b", built); // rpc: unchecked (built elsewhere)',
            "  // rpc: unchecked (named at runtime)",
            "  BackendManager.call(method, {});",
            '  BackendManager.call("a.c", other);',
            "  // rpc: unchecked (stale)",
            '  BackendManager.call("a.d", {id: 1});',
            "  const x = 1;",
            '  BackendManager.call("a.e", more); // rpc: unchecked ()',
        ])
        unreadable = [(1, "a.b", "built"), (3, None, "{}"), (4, "a.c", "other"), (8, "a.e", "more")]
        marked, problems = qml_marked_calls(qml, unreadable)
        self.assertEqual(marked, [(1, "a.b", "built", "built elsewhere"), (3, None, "{}", "named at runtime")])
        self.assertEqual([line for line, _ in problems], [4, 8, 5])
        self.assertIn("can't read a.c's params (other)", problems[0][1])
        self.assertIn("marks no call", problems[2][1])

    def test_a_mark_is_no_helper_note(self):
        sys.path.insert(0, str(SCRIPTS))
        from gen_docs import QML_RPC_NOTE
        self.assertIsNone(QML_RPC_NOTE.search("// rpc: unchecked (a reason, with a comma)"))
        self.assertEqual(QML_RPC_NOTE.search("// rpc: a.b, c.d").group(1), "a.b, c.d")

    def test_callback_reads(self):
        sys.path.insert(0, str(SCRIPTS))
        from gen_docs import qml_callback_reads
        qml = "\n".join([
            '  BackendManager.call("a.b", {}, (error, result) => f(result.name, result?.path, other.result.x));',
            '  BackendManager.call("a.c", {}, error => g(error.message));',
            '  BackendManager.call("a.d", {}, done);',
            '  BackendManager.listen("a.state", state => { root.x = state.repo; });',
        ])
        self.assertEqual(qml_callback_reads(qml), [(1, "call", "a.b", "result", ["name", "path"]),
                                                   (4, "listen", "a.state", "state", ["repo"])])

    def test_unknown_keys_fail(self):
        sys.path.insert(0, str(SCRIPTS))
        from gen_docs import shape_key_problems
        self.assertEqual(shape_key_problems("{zones, opts: {on: true}, extra: {any: 1}}", self.SHAPE, "m"), [])
        self.assertEqual(shape_key_problems("{zone: [], opts: {off: 1}}", self.SHAPE, "m"),
                         ["m has no key 'zone' (it takes: extra, opts, zones)",
                          "m.opts has no key 'off' (it takes: on)"])
        # A spread or a computed key can't be checked
        self.assertEqual(shape_key_problems("{...base, nope: 1}", self.SHAPE, "m"), [])
        self.assertEqual(shape_key_problems("{[k]: 1}", self.SHAPE, "m"), [])


class ConfigUsage(unittest.TestCase):
    """scripts/gen_docs.py maps each setting to the reader members and files
    reading it, and fails on one nobody reads."""

    @classmethod
    def setUpClass(cls):
        sys.path.insert(0, str(SCRIPTS))
        from gen_docs import load_readers, Usage, ConfigReference
        cls.readers = load_readers()
        cls.ref = ConfigReference({}, cls.readers, Usage())

    def test_naming_matches_of(self):
        usage = self.ref.usage
        for word in ("StyledText", "Sparkline", "Pressable"):
            self.assertTrue(usage.naming(word), word)
            self.assertEqual(usage.naming(word), usage.of(rf"\b{word}\b"), word)
        own = ("qml/components/reusable/Pressable.qml",)
        self.assertEqual(usage.naming("Pressable", exclude=own), usage.of(r"\bPressable\b", exclude=own))

    def test_reader_member_found(self):
        self.assertEqual(self.ref.members_for("WorkspaceOverlay.showHint"),
                         [("WorkspaceOverlayConfig", "showHint", "exact")])
        self.assertTrue(self.ref.member_users[("WorkspaceOverlayConfig", "showHint")])

    def test_bar_style_is_read_through_the_look(self):
        # A BarStyle key reaches widgets in each bar's look (BarLook.resolve
        # reads it from the merged values); the shadow stays flat on barConfig
        def read(path):
            return self.ref.leaf_line(path, {"type": "string"}, "leaf")
        for path in ("Bars.style.widgetStyle", "Bars.items[].style.tintOpacity"):
            self.assertIn("`barConfig.look`", read(path), path)
            self.assertIn("qml/components/methods/bar/BarLook.qml", read(path), path)
        self.assertIn("`barConfig.shadowColor`", read("Bars.style.shadow.color"))
        self.assertIn("`barConfig.thickness`", read("Bars.items[].thickness"))

    def test_alias_of_a_section(self):
        # `_c: ConfigManager.live.Appearance` stands for that section
        self.assertIn("Appearance.surface.blur.throughWindows",
                      self.readers["Appearance"]["members"]["blurThroughWindows"]["paths"])

    def test_page_and_problems(self):
        # A fixture setting renders one line; the three failures each name their line; a setting
        # written by an `x-compositor` `if:` gate counts as read
        from gen_docs import Usage, ConfigReference, config_usage_page, usage_problems
        usage = Usage()
        usage.files = {"qml/x.qml": "f(DemoConfig.shown, DemoConfig.gone)"}
        usage.markers = []
        member = {"paths": {"Demo.shown"}, "exact": True, "kind": "property", "type": "bool", "comment": ""}
        readers = {"DemoConfig": {"file": "qml/config/DemoConfig.qml", "members": {"shown": member, "idle": dict(member, paths={"Demo.idle"})}}}
        usage.files["qml/config/DemoConfig.qml"] = "property bool shown: _c.shown\nproperty bool idle: _c.idle"
        gated = {"type": "boolean", "x-compositor": {"hyprland": {"if": "gate", "option": "a"}}}
        schema = {"definitions": {}, "properties": {"Demo": {"type": "object", "properties": {
            "shown": {"type": "boolean"}, "orphan": {"type": "boolean"}, "gate": {"type": "boolean"}, "wrote": gated}}}}
        ref = ConfigReference(schema, readers, usage)
        page = config_usage_page(ref, ["Demo"])
        self.assertIn("## Demo\n\n- `Demo.shown` · `DemoConfig.shown` · `qml/x.qml`\n", page)
        self.assertIn("- `Demo.orphan` · no reader member or direct use found", page)
        self.assertNotIn("- `Demo.gate` · no reader member", page)
        self.assertEqual(usage_problems(ref), [
            "a setting with no reader or use (use or delete it): Demo.orphan",
            "a reader member with no user (use or delete it): DemoConfig.idle",
            "a read of a reader member that doesn't exist: qml/x.qml: DemoConfig.gone"])

    def test_used_inside_the_reader(self):
        # The `.x` of its own `_c.x` binding is the key, not a use
        from gen_docs import used_inside
        self.assertFalse(used_inside("R", "x", "property bool x: _c.x"))
        self.assertTrue(used_inside("R", "x", "property bool x: _c.x\nproperty bool y: x && _c.y"))
        self.assertTrue(used_inside("R", "x", "property bool x: _c.x\nfunction f() { return root.x }"))
        self.assertTrue(used_inside("R", "x", "property bool x: _c.x\nfunction f() { return R.x }"))

    def test_spread_reads_a_member(self):
        from gen_docs import Usage
        usage = Usage()
        usage.files = {"a.qml": "[].concat(...R.x.map(f))", "b.qml": "foo.R.y"}
        self.assertEqual(usage.member("R", "x", ""), ["a.qml"])
        self.assertEqual(usage.member("R", "y", ""), [])

    def test_missing_member_fails(self):
        # A read the reader lacks fails; a config path in a string or a
        # block comment isn't a read
        from gen_docs import Usage
        usage = Usage()
        usage.files = {"a.qml": 'f(R.x, R.gone)\n/* R.prose */\nset("R.path", `R.tpl ${R.inTpl}`)'}
        self.assertEqual(usage.missing({"R": {"members": {"x": {}}}}), ["a.qml: R.gone", "a.qml: R.inTpl"])


DEV_MODE, DEV_MODE_AT = planted("qml/components/surfaces/bar/widgets/DevMode/DevMode.qml", "  property color planted: Theme.error\n")
LOCK_KEYS, LOCK_KEYS_AT = planted("qml/components/surfaces/bar/widgets/LockKeys/LockKeys.qml", "  opacity: .4\n")


class CheckStructure(unittest.TestCase):
    """scripts/check_structure.py fails on each rule's breaking file, in a
    copy of the shell: (file written, what the check must say)."""

    FILES = [
        ("qml/components/views/Stray.qml", qml(), "qml/components/views/Stray.qml: a root holds only type folders"),
        ("qml/components/views/Empty/Other.qml", qml(), "qml/components/views/Empty/: a type folder without Empty.qml"),
        ("qml/components/lonely/Lonely.qml", qml(), None),
        ("qml/components/views/Reach/Reach.qml", qml(imports="import qs.components.lonely"),
         "Reach.qml needs qs.components.lonely, which no file reached from shell.qml imports"),
        # (Reach is also no OverlayView type and nothing uses it: the warning below)
        ("qml/services/Direct.qml", qml(), "qml/services/Direct.qml: directly in services/"),
        ("qml/shell/Blur.qml", qml("BlurShape {\n      shown: true\n    }"), "qml/shell/Blur.qml:6: a BlurShape whose `shown:` doesn't read `backed`"),
        ("qml/shell/Handler.qml", qml("IpcHandler {}"), "qml/shell/Handler.qml: an IpcHandler"),
        ("qml/shell/OptCall.qml", qml("function f(x, k) { return x[k]?.() }"), "an optional call on a computed member"),
        ("qml/shell/FromEntries.qml", qml("function f(x) { return Object.fromEntries(x) }"), "Object.fromEntries, flat or flatMap"),
        ("qml/shell/FlatMap.qml", qml("function f(x) { return x.flatMap(y => y) }"), "Object.fromEntries, flat or flatMap"),
        ("qml/shell/Flat.qml", qml("function f(x) { return x.flat() }"), "Object.fromEntries, flat or flatMap"),
        ("qml/shell/IntArg.qml", qml('IpcTarget {\n    target: "brightness"\n    function set(percent: int): void {}\n  }'),
         "qml/shell/IntArg.qml:8: IPC function set's percent is int: take a string"),
        ("qml/shell/OnClash.qml", qml("property bool battery: false\n    readonly property bool onBattery: true"),
         "qml/shell/OnClash.qml:7: property onBattery beside `battery`"),
        ("qml/shell/OnInherited.qml", qml("readonly property bool onWidth: true"), "qml/shell/OnInherited.qml:6: property onWidth beside `width`"),
        ("qml/shell/NoPurpose.qml", qml(purpose=""), "qml/shell/NoPurpose.qml: no purpose comment"),
        ("qml/shell/BlockPurpose.qml", qml(purpose="/** A fixture. */"), "qml/shell/BlockPurpose.qml: a /* */ purpose comment"),
        ("qml/shell/Popout.qml", qml('PopoutAnchor { popoutName: "Ghost" }'), 'popoutName "Ghost" has no qml/components/content/Ghost/Ghost.qml'),
        ("qml/components/content/Stray/Stray.qml", qml(), "qml/components/content/Stray/: not an overlay module"),
        ("qml/components/widgets/Old.qml", qml(), "qml/components/widgets/Old.qml: lives under retired"),
        ("qml/shell/NoPragma.qml", qml(head=""), "qml/shell/NoPragma.qml: doesn't start with pragma"),
        ("qml/shell/BadImport.qml", qml(imports="import qs.nowhere"), "import qs.nowhere — no such directory"),
        ("qml/shell/Swaymsg.qml", qml('property var c: ["swaymsg"]'), "qml/shell/Swaymsg.qml: talks to sway directly"),
        ("qml/shell/NiriCli.qml", qml('property var c: ["niri", "msg"]'), "qml/shell/NiriCli.qml: talks to niri directly"),
        ("qml/shell/Hyprm.qml", qml("property var w: HyprlandManager.windows"), "qml/shell/Hyprm.qml: uses HyprlandManager"),
        ("qml/shell/HState.qml", qml("property var s: HyprState.parse"), "qml/shell/HState.qml: uses a Hyprland helper"),
        ("qml/shell/SState.qml", qml("property var s: SwayState.parse"), "qml/shell/SState.qml: uses a sway helper"),
        ("qml/shell/NState.qml", qml("property var s: NiriState.parse"), "qml/shell/NState.qml: uses a niri helper"),
        ("qml/shell/NotService.qml", qml("property var s: GhostManager.x"), "GhostManager is not a service"),
        ("qml/shell/Typo.qml", qml("property var s: AudioManger.x"), "AudioManger — did you mean AudioManager?"),
        # A helper under methods/<domain>/ is a singleton too
        ("qml/components/methods/demo/DemoFacts.qml", qml(), None),
        ("qml/shell/DemoNear.qml", qml("property var s: DemoFact.x"), "DemoFact — did you mean DemoFacts?"),
        ("qml/config/GhostConfig.qml", qml("readonly property int k: _c.key ?? 1", head="pragma Singleton"),
         "`_c.key ??`: readers use no ?? fallback"),
        ("qml/shell/LiveModel.qml", qml("Repeater { model: SystemManager.processes }"),
         "qml/shell/LiveModel.qml:6: a Repeater model from live values (SystemManager.processes)"),
        ("qml/services/core/Held.qml", qml("OwnerRegistry {}\n    property var rows: []", head="pragma Singleton"), None),
        ("qml/shell/HeldModel.qml", qml("Repeater { model: Held.rows }"),
         "qml/shell/HeldModel.qml:6: a Repeater model from live values (Held.rows)"),
        ("qml/services/core/SomeService.qml",
         qml('property var items: []\n    Component.onCompleted: BackendManager.listen("x", v => root.items = v)', head="pragma Singleton"), None),
        ("qml/shell/PushModel.qml", qml("Repeater { model: SomeService.items }"),
         "qml/shell/PushModel.qml:6: a Repeater model from live values (SomeService.items)"),
        ("qml/shell/PushCount.qml", qml("Repeater { model: SomeService.items.length }"), None),
        ("qml/services/core/KeptService.qml",
         qml('KeptList { id: _kept }\n    readonly property var items: _kept.items\n    Component.onCompleted: BackendManager.listen("y", v => _kept.set(v))', head="pragma Singleton"), None),
        ("qml/shell/KeptModel.qml", qml("Repeater { model: KeptService.items }"), None),
        ("qml/shell/LiveRequest.qml", qml("readonly property var req: ({ top: SystemManager.cpu })\n    onReqChanged: SystemManager.acquire(this, req)"),
         "an acquire() request from live values (req → SystemManager.cpu)"),
        ("qml/shell/Stamp.qml", qml('property string s: Qt.formatDateTime(new Date(), "ddd")'), "qml/shell/Stamp.qml:6: Qt.formatDateTime"),
        ("qml/shell/Toggle.qml", qml("function f() { NotificationManager.toggleDnd() }"),
         "qml/shell/Toggle.qml:6: NotificationManager.toggleDnd: run the action through ActionsManager.run"),
        ("qml/shell/Corner.qml", qml('function f() { ShellManager.runAction("lock", "", "toggle") }'),
         "qml/shell/Corner.qml:6: ShellManager.runAction: run the action through ActionsManager.run"),
        ("qml/components/content/ColorSwatch/ColorSwatch.qml", qml('Component.onCompleted: CommandManager.run(["true"])'),
         "qml/components/content/ColorSwatch/ColorSwatch.qml:6: CommandManager.run on the lock screen"),
        ("qml/components/dupa/Dup.qml", qml(), None),
        ("qml/components/dupb/Dup.qml", qml(), None),
        ("qml/shell/Both.qml", qml("Dup {}", imports="import qs.components.dupa\nimport qs.components.dupb"),
         "qml/shell/Both.qml: Dup is defined in qs.components.dupa and qs.components.dupb"),
        ("qml/components/surfaces/osd/systems/Ghost/Ghost.qml", qml(imports="import qs.services.ui"),
         "qml/components/surfaces/osd/systems/Ghost/Ghost.qml: an OSD system's definition imports qs.services.ui"),
        ("qml/components/surfaces/osd/systems/Spook/Spook.qml", qml(), None),
        ("qml/components/surfaces/osd/systems/Spook/SpookWatch.qml", qml("Spook {}"),
         "SpookWatch.qml: uses Spook of its own OSD system's folder"),
        ("qml/components/surfaces/osd/systems/Spook/schema.yaml", "label: Spook\n", None),
        ("qml/components/surfaces/osd/systems/Spook/Helper.qml", qml(imports="import qs.services.ui"),
         "systems/Spook/Helper.qml: reads services: only an OSD system's <Type>Watch.qml"),
        # The config UI's local pieces (scripts/ui-local-exceptions.json)
        ("qml/components/views/Local/Tint.qml", qml("StateLayer {}"), "views/Local/Tint.qml:6: StateLayer"),
        ("qml/components/views/Local/Space.qml", qml("Keys.onSpacePressed: x()"), "views/Local/Space.qml:6: Keys.onSpacePressed"),
        ("qml/components/views/Local/Well.qml", qml('Surface { tone: "sunken" }'), "views/Local/Well.qml:6: tone-sunken"),
        ("qml/components/views/Local/Cond.qml", qml('Surface { tone: x ? "sunken" : "raised" }'), "views/Local/Cond.qml:6: tone-sunken"),
        ("qml/components/views/Local/Click.qml", qml("onRowClicked: x()"), "views/Local/Click.qml:6: onRowClicked"),
        ("qml/components/views/Local/First.qml", qml("FormRow {\n      first: true\n    }"), "views/Local/First.qml:7: first-literal"),
        ("qml/components/surfaces/onboarding/Tint.qml", qml("StateLayer {}"), "onboarding/Tint.qml:6: StateLayer"),
        ("qml/components/views/Local/Pushed.qml", qml('Binding {\n      property: "text"\n      restoreMode: Binding.RestoreNone\n    }'),
         "views/Local/Pushed.qml:8: restore-text"),
        ("qml/components/content/Local/Loose.qml", qml("RowLayout {\n      SegmentButton {}\n    }"), "content/Local/Loose.qml:7: SegmentButton"),
        ("qml/components/content/Local/InRow.qml", qml("SegmentRow {\n      SegmentButton {}\n    }"), None),
        # The bar widget template (check_structure.bar_widget_template): resolved-color and opacity-fade are
        # planted in copies of real widgets
        ("qml/components/surfaces/bar/widgets/WidgetRoot/WidgetRoot.qml", qml(), "WidgetRoot/WidgetRoot.qml: widget-root"),
        ("qml/components/surfaces/bar/widgets/DevMode/DevMode.qml", DEV_MODE, f"DevMode/DevMode.qml:{DEV_MODE_AT}: resolved-color"),
        ("qml/components/surfaces/bar/widgets/LockKeys/LockKeys.qml", LOCK_KEYS, f"LockKeys/LockKeys.qml:{LOCK_KEYS_AT}: opacity-fade"),
        ("qml/components/surfaces/bar/widgets/BaseOutput/BaseOutput.qml", widget("colors: ({})"), "BaseOutput/BaseOutput.qml:6: base-output"),
        ("qml/components/surfaces/bar/widgets/Button/Helper.qml", qml(), "Button/: folder-files"),
        ("qml/components/surfaces/bar/widgets/BoxRead/BoxRead.qml", widget("id: root\n  text: root.box"), "BoxRead/BoxRead.qml:7: box-read"),
        ("qml/components/surfaces/bar/widgets/ResolvedColor/ResolvedColor.qml", widget("property var c: '#fff'"), "ResolvedColor/ResolvedColor.qml:6: resolved-color"),
        ("qml/components/surfaces/bar/widgets/ResolvedColorB/ResolvedColorB.qml", widget('property var c: "red"'), "ResolvedColorB/ResolvedColorB.qml:6: resolved-color"),
        ("qml/components/surfaces/bar/widgets/ResolvedColorC/ResolvedColorC.qml", widget("property var c: Qt.rgba (1, 0, 0, 1)"), "ResolvedColorC/ResolvedColorC.qml:6: resolved-color"),
        ("qml/components/surfaces/bar/widgets/BaseOutputB/BaseOutputB.qml", widget("onClicked: pulse = 1"), "BaseOutputB/BaseOutputB.qml:6: base-output"),
        ("qml/components/surfaces/bar/widgets/BoxReadB/BoxReadB.qml", widget("text: box"), "BoxReadB/BoxReadB.qml:6: box-read"),
        ("qml/components/surfaces/bar/widgets/StateColorName/StateColorName.qml", widget('stateColorName: "error"'), "StateColorName/StateColorName.qml:6: state-color-name"),
    ]
    # A BarEnrich with only a layerNamespaceOf, whose body is the format argument
    BAR_ENRICH_NAMESPACE = "pragma Singleton\nimport QtQuick\n// A fixture.\nQtObject {{\n  function layerNamespaceOf(barConfig) {{\n    {}\n  }}\n}}\n"
    # The layer service's structure (check_structure.layer_service): a window with no row
    # and the ways to set a layer or namespace, read a layer fact or WlrLayer, or give backsOn a literal
    LAYER_FILES = [
        ("qml/shell/NoRow.qml", qml('PanelWindow {\n      readonly property string layerNamespace: "axiom-norow"\n    }'),
         "qml/shell/NoRow.qml:7: layer-namespace-row: axiom-norow has no LayerStack.layers row"),
        ("qml/shell/OwnLayer.qml", qml('PanelWindow {\n      WlrLayershell.layer: WlrLayer.Top\n    }'),
         "qml/shell/OwnLayer.qml:7: layer-slot-binding: WlrLayershell.layer binds `WlrLayer.Top`"),
        ("qml/shell/OtherSlot.qml", qml('PanelWindow {\n      WlrLayershell.layer: other.layer\n    }'),
         "qml/shell/OtherSlot.qml:7: layer-slot-binding: WlrLayershell.layer binds `other.layer`"),
        ("qml/shell/OwnName.qml", qml('PanelWindow {\n      WlrLayershell.namespace: "axiom-bar"\n    }'),
         'qml/shell/OwnName.qml:7: layer-slot-binding: WlrLayershell.namespace binds `"axiom-bar"`'),
        ("qml/shell/Fact.qml", qml("property bool o: CompositorManager.supports.layerOrder"),
         "qml/shell/Fact.qml:6: layer-slot-binding: reads a layer fact"),
        ("qml/shell/Wlr.qml", qml("property int l: WlrLayer.Top"),
         "qml/shell/Wlr.qml:6: layer-slot-binding: reads WlrLayer"),
        ("qml/shell/Backs.qml", qml("property bool b: BlurManager.backsOn(screen, true)"),
         "qml/shell/Backs.qml:6: layer-slot-binding: backsOn takes a literal layer"),
        ("qml/components/methods/bar/BarEnrich.qml", BAR_ENRICH_NAMESPACE.format('return "axiom-bar-bogus";'),
         "qml/components/methods/bar/BarEnrich.qml: layer-namespace-row: axiom-bar-bogus has no LayerStack.layers row"),
    ]
    # A window on its slot with a namespace that has a row breaks neither rule
    LAYER_GOOD = ("qml/shell/GoodWindow.qml", qml(
        'PanelWindow {\n      id: win\n      readonly property string layerNamespace: "axiom-bar"\n'
        '      WlrLayershell.layer: slot.layer\n      WlrLayershell.namespace: win.layerNamespace\n'
        '      LayerSlot {\n        id: slot\n      }\n    }'))
    # What the check must say about the schema edits below (and Reach)
    EDITS = [
        "qml/components/views/Reach/: not a OverlayView type and not used anywhere",
        "BarWidget type 'Ghost' has no qml/components/surfaces/bar/widgets/Ghost/Ghost.qml",
        "x-libraryGroup 'Nope' isn't one of the schema's x-libraryGroups",
        "x-categories Look & Feel: heading 'Nope' isn't one of the schema's x-categoryHeadings",
        "x-categories Theme integrations: sample 'Nope' has no qml/components/views/Settings/NopeSample.qml",
        "OverlayModule Calculator: has a text field but no x-keyboard",
        "OverlayModule Power: x-lockActions 'ghost' isn't one of",
        "schema x-card 'Ghost' has no qml/components/views/Settings/GhostCard.qml",
        "schema x-intro 'GhostIntro' has no qml/components/views/Settings/GhostIntro.qml",
        "tool page Keybinds isn't in the Overlay.items default",
        "schema gates on supports.ghostCapability, which no compositor backend declares",
        "ui-local-exceptions.json: qml/components/views/Gone.qml no longer breaks StateLayer",
        "ui-local-exceptions.json: qml/components/views/NoReason.qml has no reason",
        "ui-local-exceptions.json: qml/components/views/Unruled.qml names Ghost, not a rule",
        "qml/components/surfaces/osd/systems/Ghost/: an OSD system without GhostWatch.qml",
        "qml/components/surfaces/osd/systems/Ghost/: an OSD system without schema.yaml",
        "DevMode/: color-field ghostColor is a colour field of DevMode that nothing uses",
        "Updates/Updates.qml:",
        "color-field names failedColor, not a colour field of Updates",
        "schema x-categories detail 'Ghost' has no qml/components/views/Ghost/Ghost.qml",
        "Button lists state-color-name, which it no longer breaks",
        "Spacer has no reason",
        "Time names ghost-rule, not a rule",
        "Weather lists fieldsReadIn, which supplies none of its otherwise-unused colour fields",
        # x-popoutModule: (a) names a popoutName the widget opens (Volume's is in its base file), (b) declared when the popout is a module
        "surfaces/bar/widgets/Volume: x-popoutModule.type Caffeine is not a popoutName it opens (AudioMixer)",
        "surfaces/bar/widgets/Todo: its popoutName Todo is an overlay module: declare popoutModule in its schema.yaml",
        # (c) an anchor's fromWidget keys are the widget's, a module widget's anchor has no extraData, a widget without popoutModule has no fromWidget
        "SystemStats/SystemStats.qml: a PopoutAnchor's fromWidget keys (memoryFormat, metrics, units) differ from SystemStats's popoutModule.fromWidget (memoryFormat, metrics)",
        "Weather/Weather.qml: a PopoutAnchor in a widget with popoutModule hands its values by fromWidget, not extraData",
        "base/AudioLevelWidget.qml: a PopoutAnchor has fromWidget, but qml/components/surfaces/bar/widgets/Microphone declares no popoutModule",
    ]

    def test_each_rule_fails(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = fixture_root(tmp, "qml")

            def schema(s):
                defs = s["definitions"]
                defs["BarWidget"]["oneOf"].append({"properties": {"type": {"const": "Ghost"}}, "x-libraryGroup": "Nope"})
                del defs["CalculatorOverlayModule"]["x-keyboard"]
                defs["PowerOverlayModule"]["x-lockActions"] = ["ghost"]
                s["x-categories"][0]["heading"] = "Nope"
                s["x-categories"][1]["sample"] = "Nope"
                s["x-card"], s["x-intro"] = {"file": "Ghost"}, "GhostIntro"
                s["x-categories"].append({"name": "Ghost", "icon": "home", "detail": "Ghost"})
                s["x-showIf"] = {"/$supports.ghostCapability": True}
                items = s["properties"]["Overlay"]["properties"]["items"]
                items["default"] = [v for v in items["default"] if v.get("type") != "Keybinds"]
                fields = defs["DevModeWidget"]["properties"]["properties"]["properties"]
                fields["ghostColor"] = {"x-options": "colors"}
                del defs["UpdatesWidget"]["properties"]["properties"]["properties"]["failedColor"]
                defs["VolumeWidget"]["x-popoutModule"]["type"] = "Caffeine"
                del defs["TodoWidget"]["x-popoutModule"]
                defs["SystemStatsWidget"]["x-popoutModule"]["fromWidget"].remove("units")
                defs["WeatherWidget"]["x-popoutModule"] = {"type": "WeatherForecast"}
                del defs["MicrophoneWidget"]["x-popoutModule"]
            edit_json(root / "qml/config/json/config.schema.json", schema)
            edit_json(root / "scripts/ui-local-exceptions.json", lambda a: a["files"].update({
                "qml/components/views/Gone.qml": {"rules": ["StateLayer"], "reason": "planted"},
                "qml/components/views/NoReason.qml": {"rules": [], "reason": ""},
                "qml/components/views/Unruled.qml": {"rules": ["Ghost"], "reason": "planted"}}))
            edit_json(root / "scripts/bar-widget-exceptions.json", lambda a: a["types"].update({
                "Button": {"reason": "planted", "rules": ["state-color-name"]},
                "Spacer": {"reason": "", "rules": ["base-output"]},
                "Time": {"reason": "planted", "rules": ["ghost-rule"]},
                "Weather": {"reason": "planted", "rules": [], "fieldsReadIn": ["qml/config/BarsConfig.qml"]}}))
            code, out = run_check(root, "check_structure.py", files=[(p, text) for p, text, _ in self.FILES])
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, [m for _, _, m in self.FILES if m] + self.EDITS), [], out)

    def test_layer_service_rules(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = fixture_root(tmp, "qml")
            stack = root / "qml/components/methods/layer/LayerStack.qml"
            text = stack.read_text()
            row = '    {\n      "namespace": "osd",'
            self.assertIn(row, text)
            stack.write_text(text.replace('"namespace": "dock",\n      "order": -7,\n      "layer": "top",',
                                          '"namespace": "dock",\n      "order": -7,', 1)
                             .replace(row, '    {\n      "namespace": "bar",\n      "layer": "top"\n    },\n' + row, 1))
            code, out = run_check(root, "check_structure.py", files=[(p, t) for p, t, _ in self.LAYER_FILES])
            self.assertEqual(code, 1)
            self.assertEqual(missed(out, [m for _, _, m in self.LAYER_FILES] + [
                "LayerStack.qml: layer-namespace-row: namespace bar has two rows",
                "LayerStack.qml: layer-namespace-row: row dock names no layer"]), [], out)
        with tempfile.TemporaryDirectory() as tmp:
            root = fixture_root(tmp, "qml")
            code, out = run_check(root, "check_structure.py", files=[self.LAYER_GOOD])
            self.assertEqual([line for line in out.splitlines() if "layer-" in line], [], out)

    def test_layer_namespace_row_needs_layer_namespace_of(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = fixture_root(tmp, "qml")
            code, out = run_check(root, "check_structure.py", files=[
                ("qml/components/methods/bar/BarEnrich.qml", qml(head="pragma Singleton"))])
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, [
            "qml/components/methods/bar/BarEnrich.qml: layer-namespace-row: BarEnrich.layerNamespaceOf not found"]), [], out)

    # What a fixture of the naming rules copies: the tests the baseline lists
    NAMING_PATHS = ("tests", "tests-layout")

    @staticmethod
    def plain(body, head="pragma ComponentBehavior: Bound\nimport QtQuick"):
        """A fixture file whose members sit at the root's two-space indent."""
        return f"{head}\n// A fixture.\nItem {{\n{body}\n}}\n"

    def test_naming_rules(self):
        with tempfile.TemporaryDirectory() as tmp:
            root, base = fixture_repo(tmp, *self.NAMING_PATHS)
            files = [
                ("qml/shell/Reach.qml", self.plain('  property var claim: null\n  property var _own: null\n  function f() { claim._state = "open"; claim._own = 1; root._other = 2 }\n  property var host: null\n  function g() { const o = {"_k": 1}; return o._k + host?._drawn }\n  Timer {\n    id: _soon\n  }')),
                ("qml/shell/RootId.qml", self.plain("  id: copies")),
                ("qml/shell/RootOk.qml", self.plain("  id: root")),
                ("qml/shell/WorkspaceCell.qml", self.plain("")),
                ("qml/shell/FooPanel.qml", self.plain("")),
                ("qml/shell/Tip.qml", "import Quickshell\n// A fixture.\nPopupWindow {\n}\n"),
                ("qml/shell/Edge.qml", "import Quickshell\n// A fixture.\nPanelWindow {\n}\n"),
                ("qml/shell/GoodPanel.qml", "pragma ComponentBehavior: Bound\nimport QtQuick\n// A fixture.\nPanel {\n}\n"),
                ("qml/components/surfaces/widgets/Keep.qml", self.plain("")),
                ("tests/tst_TypePickr.qml", self.plain("  function test_camelCase() {}\n  function test_snake_case() {}")),
                ("qml/services/core/Tick.qml", self.plain("  Timer {}\n  Timer {}\n  PersistentProperties {}\n  property Timer _t: Timer {}", head="pragma Singleton\nimport QtQuick")),
            ]
            code, out = run_check(root, "check_structure.py", "--base", base, files=files)
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, [
            "qml/shell/Reach.qml: private-reach f:claim._state: not in the baseline",
            "qml/shell/Reach.qml: private-reach g:host._drawn: not in the baseline",
            "qml/shell/Reach.qml: private-reach Reach:id _soon: not in the baseline",
            "qml/shell/Edge.qml: suffix-rules Edge:Window: not in the baseline",
            "qml/shell/Tip.qml: quickshell-use window (PopupWindow):",
            "qml/shell/RootId.qml: root-id RootId:copies: not in the baseline",
            "qml/shell/WorkspaceCell.qml: stem-unique stem:WorkspaceCell: not in the baseline",
            "qml/shell/FooPanel.qml: suffix-rules FooPanel:Panel: not in the baseline",
            "qml/components/surfaces/widgets: folder-case folder:widgets: not in the baseline",
            "tests/tst_TypePickr.qml: test-names file:tst_TypePickr: not in the baseline",
            "tests/tst_TypePickr.qml: test-names test_camelCase: not in the baseline",
            "qml/services/core/Tick.qml: singleton-children Timer: not in the baseline",
            "qml/services/core/Tick.qml: singleton-children Timer#2: not in the baseline",
        ]), [], out)
        for quiet in ("Reach.qml: private-reach f:claim._own", "root._other", "o._k", "Tip.qml: suffix-rules", "RootOk", "GoodPanel", "tst_TypePickr.qml: test-names test_snake_case",
                      "singleton-children PersistentProperties", "singleton-children _t"):
            self.assertEqual([l for l in out.splitlines() if quiet in l], [], quiet + "\n" + out)
        sys.path.insert(0, str(SCRIPTS))
        import check_structure
        lines = out.splitlines()
        for rule, statement in check_structure.RULES.items():
            self.assertEqual(lines.count(f"error    {rule}: {statement}"), 1, rule + "\n" + out)

    def test_quickshell_use(self):
        files = [
            ("qml/components/reusable/PowerChip.qml", qml(imports="import Quickshell.Services.UPower")),
            ("qml/services/system/PowerManager.qml", qml(imports="import Quickshell.Services.UPower")),
            ("qml/shell/Hypr.qml", qml("property var w: Hyprland.workspaces", imports="import Quickshell.Hyprland")),
            ("qml/services/core/FileManager.qml", qml()),
            ("qml/shell/Blue.qml", qml(imports="import Quickshell.Bluetooth")),
            ("qml/shell/Bare.qml", qml(imports="import Quickshell")),
            ("qml/shell/Screens.qml", qml("property var s: Quickshell.screens")),
            ("qml/services/core/Spawner.qml", qml("Process {}")),
            ("qml/shell/SwayUse.qml", qml("property var w: I3.workspaces", imports="import Quickshell.I3")),
            ("qml/shell/GhostMember.qml", qml("property var x: Quickshell.ghostMember")),
            ("qml/components/reusable/TrayUse.qml", qml("property var m: QsMenuOpener {}", imports="import Quickshell.Services.SystemTray")),
            ("qml/shell/HyprType.qml", qml("HyprlandMonitor {}\n    ClippingRectangle {}", imports="import Quickshell.Hyprland\nimport Quickshell.Widgets")),
            ("qml/shell/I3Type.qml", qml("I3Workspace {}\n    SystemClock {}", imports="import Quickshell.I3")),
        ]

        def lists(data):
            grants = data["files"]
            data["anywhere"]["window"] = {"rules": ["window"], "reason": "a fixture"}
            data["anywhere"]["foo"] = {"rules": ["screen-type"], "reason": "a fixture"}
            grants["qml/shell"] = {"rules": ["window"], "reason": "a fixture"}
            grants["qml/config/Paths.qml"]["rules"] += ["socket", "ghost"]
            grants.update({
                "qml/shell/NoReason.qml": {"rules": [], "reason": ""},
                "qml/shell/Gone.qml": {"rules": ["window"], "reason": "a fixture"},
                "qml/services/system/BatteryManager.qml": {"rules": ["upower"], "reason": "a fixture"}})
        with tempfile.TemporaryDirectory() as tmp:
            root, base = fixture_repo(tmp, *self.NAMING_PATHS)
            edit_json(root / "scripts/quickshell-exceptions.json", lists)
            edit_json(root / "scripts/structure-exceptions.json", lambda data: data.update({
                "qml/shell/Hypr.qml": {"rules": ["quickshell-use"], "reason": "a fixture"}}))
            code, out = run_check(root, "check_structure.py", "--base", base, files=files)
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, [
            "qml/components/reusable/PowerChip.qml: quickshell-use upower (import Quickshell.Services.UPower): read it through that service (BatteryManager is upower's home)",
            "qml/services/system/PowerManager.qml: quickshell-use upower (import Quickshell.Services.UPower): system data comes from the daemon, not a Quickshell module: extend BatteryManager over BackendManager",
            "qml/shell/Hypr.qml: quickshell-use hyprland (Hyprland): go through CompositorManager",
            "qml/services/core/FileManager.qml: quickshell-use file-view: fixed, still baselined",
            "qml/shell/Blue.qml: quickshell-use Quickshell.Bluetooth: Bluetooth is the daemon's",
            "qml/shell/Bare.qml: quickshell-use import: imports Quickshell but uses nothing QUICKSHELL_USES knows: drop the import",
            "qml/shell/Screens.qml: quickshell-use screens (Quickshell.screens): only the files scripts/quickshell-exceptions.json lists may (General is screens's home): build on General.outputs",
            "qml/services/core/Spawner.qml: quickshell-use process (",
            "go through CommandManager, FileManager, StateManager or IpcTarget",
            "qml/shell/SwayUse.qml: quickshell-use i3 (",
            "go through CompositorManager",
            "qml/shell/GhostMember.qml: quickshell-use Quickshell.ghostMember:",
            "qml/components/reusable/TrayUse.qml: quickshell-use tray-menu (QsMenuOpener): move it into TrayMenuList",
            "quickshell-exceptions.json: qml/shell/NoReason.qml has no reason",
            "scripts/quickshell-exceptions.json: qml/shell/Gone.qml is not a file",
            "scripts/quickshell-exceptions.json: qml/shell is not a file",
            "scripts/quickshell-exceptions.json: window is not an anywhere type: anywhere holds only clock, diff-model, rounded-clip, screen-type, each listing itself",
            "scripts/quickshell-exceptions.json: foo is not an anywhere type",
            "qml/shell/HyprType.qml: quickshell-use import: imports Quickshell.Hyprland but uses nothing QUICKSHELL_USES knows of it",
            "qml/shell/I3Type.qml: quickshell-use import: imports Quickshell.I3 but uses nothing QUICKSHELL_USES knows of it",
            "scripts/quickshell-exceptions.json: qml/config/Paths.qml no longer uses socket: remove it: the list only shrinks",
            "quickshell-exceptions.json: qml/config/Paths.qml names ghost, not a rule",
            "scripts/quickshell-exceptions.json: qml/services/system/BatteryManager.qml lists upower, a daemon-set use: it can't be granted",
            "structure-exceptions.json: qml/shell/Hypr.qml names quickshell-use, not a rule",
            "error    quickshell-use: a Quickshell API only in the files",
        ]), [], out)
        for quiet in ("PowerChip.qml: quickshell-use upower (import Quickshell.Services.UPower): only the files",
                      "qml/shell/Blue.qml: quickshell-use import", "no longer uses window", "no longer uses ghost",
                      "BatteryManager.qml: quickshell-use upower", "qml/shell/Hypr.qml: quickshell-use import",
                      "qml/shell/SwayUse.qml: quickshell-use import", "qml/shell/Bare.qml: quickshell-use import: imports Quickshell.",
                      "NoReason.qml lists no use", "qml/shell no longer uses window"):
            self.assertEqual([l for l in out.splitlines() if quiet in l], [], quiet + "\n" + out)
        with tempfile.TemporaryDirectory() as tmp:
            root, base = fixture_repo(tmp, *self.NAMING_PATHS, plant=lambda root: [
                p.write_text(p.read_text().replace("ScriptModel", "ListModel")) for p in (root / "qml").rglob("*.qml")])
            edit_json(root / "scripts/quickshell-exceptions.json", lambda data: data["files"].update(
                {"qml/shell/Bar.qml": {"rules": [], "reason": "a fixture"}}))
            _, out = run_check(root, "check_structure.py", "--base", base, files=[("qml/shell/Bar.qml", qml())])
        self.assertEqual(missed(out, [
            "scripts/quickshell-exceptions.json: diff-model is used nowhere: remove it: the list only shrinks",
            "scripts/quickshell-exceptions.json: qml/shell/Bar.qml lists no use: remove it: the list only shrinks"]), [], out)
        with tempfile.TemporaryDirectory() as tmp:
            root, base = fixture_repo(tmp, *self.NAMING_PATHS)
            (root / "scripts/quickshell-exceptions.json").write_text("{")
            _, out = run_check(root, "check_structure.py", "--base", base, files=[])
        self.assertEqual(len([l for l in out.splitlines() if "quickshell-exceptions.json: not JSON" in l]), 1, out)

    def test_naming_baseline_and_new_rules(self):
        def without_root_id(root):
            path = root / "scripts/check_structure.py"
            path.write_text("".join(l for l in path.read_text().splitlines(keepends=True) if not l.startswith('    "root-id": "')))
        entry = {"qml/shell/RootId.qml": {"root-id": ["RootId:copies"]}}
        with tempfile.TemporaryDirectory() as tmp:
            root, base = fixture_repo(tmp, *self.NAMING_PATHS)
            edit_json(root / "scripts/structure-baseline.json", lambda data: data.update(entry))
            code, out = run_check(root, "check_structure.py", "--base", base, files=[("qml/shell/RootId.qml", self.plain("  id: copies"))])
            self.assertEqual(code, 1)
            self.assertIn("qml/shell/RootId.qml: root-id RootId:copies: added to the baseline since", out)
        with tempfile.TemporaryDirectory() as tmp:
            root, base = fixture_repo(tmp, *self.NAMING_PATHS, plant=without_root_id)
            shutil.copy2(ROOT / "scripts/check_structure.py", root / "scripts/check_structure.py")
            edit_json(root / "scripts/structure-baseline.json", lambda data: data.update(entry))
            code, out = run_check(root, "check_structure.py", "--base", base, files=[("qml/shell/RootId.qml", self.plain("  id: copies"))])
            self.assertEqual(code, 0, out)
            self.assertEqual(out, "structure ok\n")
        with tempfile.TemporaryDirectory() as tmp:
            def empty_base(root):
                without_root_id(root)
                (root / "scripts/structure-baseline.json").write_text("{}")
            root, base = fixture_repo(tmp, *self.NAMING_PATHS, plant=empty_base)
            shutil.copy2(ROOT / "scripts/check_structure.py", root / "scripts/check_structure.py")
            code, out = run_check(root, "check_structure.py", "--base", base, "--update-baseline",
                                  files=[("qml/shell/RootId.qml", self.plain("  id: copies")),
                                         ("qml/shell/Reach.qml", self.plain("  id: root\n  Item {\n    id: _soon\n  }"))])
            self.assertEqual(code, 0, out)
            data = json.loads((root / "scripts/structure-baseline.json").read_text())
            self.assertEqual(data["qml/shell/RootId.qml"], {"root-id": ["RootId:copies"]})
            self.assertNotIn("qml/shell/Reach.qml", data)
            self.assertEqual({r for rules in data.values() for r in rules}, {"root-id"})
            self.assertTrue(all(isinstance(syms, list) and all(isinstance(x, str) for x in syms)
                                for rules in data.values() for syms in rules.values()), data)

    def test_naming_exceptions(self):
        with tempfile.TemporaryDirectory() as tmp:
            root, base = fixture_repo(tmp, *self.NAMING_PATHS)
            edit_json(root / "scripts/structure-exceptions.json", lambda data: data.update({
                "qml/shell/FooPanel.qml": {"rules": ["suffix-rules"], "reason": "fixture"},
                "qml/nowhere/*.qml": {"rules": ["root-id"], "reason": "fixture"}}))
            code, out = run_check(root, "check_structure.py", "--base", base, files=[("qml/shell/FooPanel.qml", self.plain(""))])
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, ["scripts/structure-exceptions.json: qml/nowhere/*.qml lists root-id, which no file under it hits"]), [], out)
        self.assertEqual([l for l in out.splitlines() if "FooPanel" in l], [], out)
    def test_capability_keys_come_from_the_backends(self):
        # A gated key declared only by SwayManager's _fxCapabilities passes;
        # a bare string in CompositorManager's supports binding is no key
        sway = "qml/services/compositor/SwayManager.qml"
        facade = "qml/services/compositor/CompositorManager.qml"
        gate = "schema gates on supports.ghostCapability, which no compositor backend declares"
        for path, old, new, fails in (
                (sway, '"windowDim"]', '"windowDim", "ghostCapability"]', False),
                (facade, "    const off =", '    const ghost = "ghostCapability";\n    const off =', True)):
            with tempfile.TemporaryDirectory() as tmp:
                root = fixture_root(tmp, "qml")
                edit_json(root / "qml/config/json/config.schema.json",
                          lambda s: s.update({"x-showIf": {"/$supports.ghostCapability": True}}))
                text = (ROOT / path).read_text()
                self.assertIn(old, text)
                _, out = run_check(root, "check_structure.py", files=[(path, text.replace(old, new, 1))])
            self.assertEqual(gate in out, fails, out)

    def test_live_tree_passes(self):
        # The real widgets break no template rule, so each plant above is what fails
        sys.path.insert(0, str(SCRIPTS))
        import check_structure
        with tempfile.TemporaryDirectory() as tmp:
            root = fixture_root(tmp, "qml")
            _, out = run_check(root, "check_structure.py")
        self.assertEqual([line for line in out.splitlines() if any(f": {rule}" in line for rule in check_structure.WIDGET_RULES) or "bar-widget-exceptions" in line], [], out)

    def test_retired_widget_rule_ids_fail_as_unknown(self):
        # The ids the template rules had before they were named; built here so none is written out
        old = [f"T{n}" for n in range(1, 9)]
        with tempfile.TemporaryDirectory() as tmp:
            root = fixture_root(tmp, "qml")
            edit_json(root / "scripts/bar-widget-exceptions.json", lambda a: a["types"].update({"Button": {"reason": "planted", "rules": old}}))
            code, out = run_check(root, "check_structure.py")
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, [f"bar-widget-exceptions.json: Button names {o}, not a rule" for o in old]), [], out)


class CheckI18n(unittest.TestCase):
    """scripts/check_i18n.py fails on a key a language lacks, an unused one,
    a file out of format and a stale template, never on an empty entry;
    --untranslated finds bare UI text and undeclared runtime keys."""

    FILES = [
        ("qml/config/I18n.qml", 'readonly property var _formats: ({\n  "longDate": "dddd"\n})\n'),
        ("qml/config/json/config.schema.json", json.dumps({"properties": {"A": {"title": "Alpha"}}, "definitions": {}})),
        ("qml/components/A.qml", qml('text: I18n.tr("Shown")\n    label: I18n.tr(on ? "Yes" : "No")\n'
                                 '    title: "Bare words"\n    description: I18n.tr(name)')),
        ("qml/config/i18n/xx.json", json.dumps({"_meta": {}, "strings": {"Alpha": "a", "Shown": "", "Yes": "y", "Gone": "g"}}, indent=4)),
    ]

    def test_each_rule_fails(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = fixture_root(tmp)
            code, out = run_check(root, "check_i18n.py", files=self.FILES)
            self.assertEqual(code, 1)
            self.assertEqual(missed(out, ["missing  qml/components/A.qml:6: 'Shown'", "absent   qml/components/A.qml:7: 'No'",
                                          "unused   'Gone'", "format   not in the canonical format",
                                          "qml/config/i18n/template/language.json: stale"]), [], out)
            code, out = run_check(root, "check_i18n.py", "--untranslated")
            self.assertEqual(code, 1)
            self.assertEqual(missed(out, ["qml/components/A.qml:8: title: 'Bare words'",
                                          "qml/components/A.qml:9: dynamic tr() without declared keys"]), [], out)
            run_check(root, "check_i18n.py", "--fill", "--prune")
            code, out = run_check(root, "check_i18n.py")
            self.assertEqual(code, 0, out)

    def test_array_labels_cover_string_enum_items(self):
        schema = {"properties": {"A": {"type": "array", "items": {"type": "string", "enum": ["builtin"]},
                                      "x-enumLabels": {"builtin": "Built-in"}}}}
        sys.path.insert(0, str(SCRIPTS))
        from check_i18n import schema_strings
        out = set()
        schema_strings(schema, out)
        self.assertIn("Built-in", out)
        self.assertNotIn("Builtin", out)


class CheckQmllint(unittest.TestCase):
    """scripts/check_qmllint.py's baseline: a warning past its count fails,
    and so does a baselined one that's gone."""

    def test_against_the_baseline(self):
        sys.path.insert(0, str(SCRIPTS))
        from check_qmllint import against
        found = {"a.qml": {"k: m": 2, "j: n": 1}, "c.qml": {"z: w": 1}}
        lines = {("a.qml", "k: m"): [3, 9], ("a.qml", "j: n"): [4], ("c.qml", "z: w"): [5]}
        baseline = {"a.qml": {"k: m": 1, "j: n": 1}, "b.qml": {"x: y": 1}}
        self.assertEqual(against(found, lines, baseline), (["a.qml:3,9: k: m (1 new)", "c.qml:5: z: w"], ["b.qml: x: y (1 gone)"]))
        self.assertEqual(against(found, lines, found), ([], []))

    def test_umbrella_qmltypes_gets_a_component(self):
        """A copied qmltypes left with no Component (an umbrella module's empty
        `Module {}`, or only opaque stubs) gets a placeholder; one with a real
        Component is kept."""
        sys.path.insert(0, str(SCRIPTS))
        import check_qmllint
        head = "import QtQuick.tooling 1.2\n\n"
        real = "Module {\n    Component {\n        name: \"A\"\n    }\n}\n"
        stub = "Module {\n    Component {\n        name: \"S\"\n        isTypeOpaque: true\n    }\n}\n"
        with tempfile.TemporaryDirectory() as tmp:
            qt = Path(tmp) / "qt"
            for name, body in (("Umbrella", "Module {}\n"), ("Tight", "Module{}\n"), ("Empty", ""),
                              ("Real", real), ("Stub", stub)):
                write(qt / "Quickshell", f"{name}/x.qmltypes", head + body)
            with mock.patch.object(check_qmllint, "QT_QML", str(qt)):
                out = check_qmllint.qt_imports(Path(tmp) / "out")
            got = {n: (out / "Quickshell" / n / "x.qmltypes").read_text() for n in ("Umbrella", "Tight", "Empty", "Real", "Stub")}
        self.assertIn("AxiomQmllintPlaceholder", got["Umbrella"])
        self.assertIn("AxiomQmllintPlaceholder", got["Tight"])
        self.assertIn("AxiomQmllintPlaceholder", got["Empty"])
        self.assertIn("AxiomQmllintPlaceholder", got["Stub"])
        self.assertNotIn("isTypeOpaque", got["Stub"])
        self.assertEqual(got["Real"], head + real)


class Ratchet(unittest.TestCase):
    """qml_modules' baseline compare (`baseline_diff`) and shrink-only ratchet, on small inputs
    and a scratch git repo passed as `root`."""

    PATH = "scripts/engines-baseline.json"
    KNOWN = {"a.qml": {"purity": ["f:Date.now"]}}

    def setUp(self):
        sys.path.insert(0, str(SCRIPTS))
        import qml_modules
        self.qm = qml_modules
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name) / "repo"
        self.root.mkdir()
        git(self.root, self.tmp.name, "init", "-q", "-b", "main")
        write(self.root, "README", "x\n")
        git(self.root, self.tmp.name, "add", "-A")
        git(self.root, self.tmp.name, "commit", "-q", "-m", "without a baseline")
        self.bare = git(self.root, self.tmp.name, "rev-parse", "HEAD")
        write(self.root, self.PATH, json.dumps(self.KNOWN))
        git(self.root, self.tmp.name, "add", "-A")
        git(self.root, self.tmp.name, "commit", "-q", "-m", "baseline")
        self.base = git(self.root, self.tmp.name, "rev-parse", "HEAD")

    def ratchet(self, found, base=None, new_rules=()):
        return self.qm.ratchet(found, self.PATH, base or self.base, set(new_rules), root=self.root)

    def test_baseline_diff(self):
        found = {"a.qml": {"k: m": 2, "j: n": 1}, "c.qml": {"z: w": 1}}
        known = {"a.qml": {"k: m": 1, "j: n": 1}, "b.qml": {"x: y": 1}}
        self.assertEqual(self.qm.baseline_diff(found, known), ([("a.qml", "k: m", 1), ("c.qml", "z: w", 1)], [("b.qml", "x: y", 1)]))
        self.assertEqual(self.qm.baseline_diff(found, found), ([], []))

    def test_numbered(self):
        self.assertEqual(self.qm.numbered(["f:Date.now", "f:Date.now", "g:console", "f:Date.now"]),
                         ["f:Date.now", "f:Date.now#2", "g:console", "f:Date.now#3"])

    def test_new_and_fixed(self):
        self.assertEqual(self.ratchet(self.KNOWN), [])
        out = self.ratchet({"a.qml": {"purity": ["f:Date.now", "f:Date.now#2"]}})
        self.assertEqual(out, ["a.qml: purity f:Date.now#2: not in the baseline (fix it, or add an exception with its reason to engines-exceptions.json)"])
        self.assertEqual(self.ratchet({}), ["a.qml: purity f:Date.now: fixed, still baselined (delete the entry)"])

    def test_unlisted_hook(self):
        write(self.root, self.PATH, json.dumps({**self.KNOWN, "c.qml": {"dag": ["x:y"]}}))
        found = {"b.qml": {"purity": ["g:console"]}, "c.qml": {"dag": ["x:y"]}}
        others = ["a.qml: purity f:Date.now: fixed, still baselined (delete the entry)",
                  f"c.qml: dag x:y: added to the baseline since {self.base} (a baseline only shrinks)"]
        generic = "b.qml: purity g:console: not in the baseline (fix it, or add an exception with its reason to engines-exceptions.json)"

        def hooked(unlisted):
            return self.qm.ratchet(found, self.PATH, self.base, set(), root=self.root, unlisted=unlisted)
        self.assertEqual(hooked(lambda f, r, s: f"{f}: custom {s}"), ["b.qml: custom g:console", *others])
        self.assertEqual(hooked(lambda f, r, s: None), [generic, *others])
        self.assertEqual(hooked(None), [generic, *others])

    def test_new_entry_predicate(self):
        write(self.root, self.PATH, json.dumps({**self.KNOWN, "c.qml": {"dag": ["x:y"]}}))
        found = {**self.KNOWN, "c.qml": {"dag": ["x:y"]}}
        self.assertEqual(self.qm.ratchet(found, self.PATH, self.base, set(), root=self.root),
                         [f"c.qml: dag x:y: added to the baseline since {self.base} (a baseline only shrinks)"])
        self.assertEqual(self.qm.ratchet(found, self.PATH, self.base, set(), root=self.root,
                                         new_entry=lambda f, r, s: (f, r) == ("c.qml", "dag")), [])
        write(self.root, self.PATH, json.dumps(self.KNOWN))
        self.qm.add_to_baseline(found, self.PATH, set(), root=self.root)
        self.assertEqual(json.loads((self.root / self.PATH).read_text()), self.KNOWN)
        self.qm.add_to_baseline(found, self.PATH, set(), root=self.root, new_entry=lambda f, r, s: r == "dag")
        self.assertEqual(json.loads((self.root / self.PATH).read_text()), found)

    def test_malformed_baseline(self):
        write(self.root, self.PATH, json.dumps({"f:Date.now": "tag"}))
        self.assertEqual(self.ratchet({}), [f"{self.PATH}: not a {{file: {{rule: [symbol]}}}} baseline"])

    def test_added_since_the_base(self):
        grown = {"a.qml": {"purity": ["f:Date.now", "g:console"]}, "b.qml": {"dag": ["x:y"]}}
        write(self.root, self.PATH, json.dumps(grown))
        found = {"a.qml": {"purity": ["f:Date.now", "g:console"]}, "b.qml": {"dag": ["x:y"]}}
        added = [f"a.qml: purity g:console: added to the baseline since {self.base} (a baseline only shrinks)",
                 f"b.qml: dag x:y: added to the baseline since {self.base} (a baseline only shrinks)"]
        self.assertEqual(self.ratchet(found), added)
        self.assertEqual(self.ratchet(found, new_rules={"purity", "dag"}), [])
        self.assertEqual(self.ratchet(found, new_rules={"a.qml", "b.qml"}), [])
        self.assertEqual(self.ratchet(found, new_rules={"purity"}), added[1:])

    def test_baseline_absent_at_the_base(self):
        found = {"a.qml": {"purity": ["f:Date.now"]}}
        self.assertEqual(self.ratchet(found, base=self.bare),
                         [f"a.qml: purity f:Date.now: added to the baseline since {self.bare} (a baseline only shrinks)"])
        self.assertEqual(self.ratchet(found, base=self.bare, new_rules={"purity"}), [])

    def test_unreadable_base(self):
        found = {"a.qml": {"purity": ["f:Date.now"]}}
        for base in ("nosuchref", ""):
            out = self.ratchet(found, base=base) if base else self.qm.ratchet(found, self.PATH, base, set(), root=self.root)
            self.assertEqual(len(out), 1, out)
            self.assertTrue(out[0].startswith(f"{self.PATH}: can't read the base {base}:"), out)
        write(self.root, self.PATH, "{}")
        self.assertIn("can't read the base nosuchref", self.ratchet({}, base="nosuchref")[0])

    def test_file_at(self):
        self.assertEqual(json.loads(self.qm.file_at(self.base, self.PATH, root=self.root)), self.KNOWN)
        self.assertIsNone(self.qm.file_at(self.bare, self.PATH, root=self.root))
        for base in ("nosuchref", ""):
            with self.assertRaises(ValueError):
                self.qm.file_at(base, self.PATH, root=self.root)

    def test_add_to_baseline(self):
        found = {"a.qml": {"purity": ["f:Date.now"], "dag": ["new:one"]}, "b.qml": {"apply": ["m:Qt.callLater"]}}
        count = self.qm.add_to_baseline(found, self.PATH, set(), root=self.root)
        self.assertEqual(count, 1)
        self.assertEqual(json.loads((self.root / self.PATH).read_text()), self.KNOWN)
        count = self.qm.add_to_baseline(found, self.PATH, {"apply", "a.qml"}, root=self.root)
        text = (self.root / self.PATH).read_text()
        self.assertEqual(count, 3)
        self.assertEqual(json.loads(text), {"a.qml": {"dag": ["new:one"], "purity": ["f:Date.now"]}, "b.qml": {"apply": ["m:Qt.callLater"]}})
        self.assertTrue(text.endswith("}\n"))
        self.qm.add_to_baseline({}, self.PATH, set(), root=self.root)
        self.assertEqual(json.loads((self.root / self.PATH).read_text()), {})

    def test_files(self):
        known = {"a.qml": {"purity": ["f:Date.now"]}, "b.qml": {"purity": ["g:console"]}}
        write(self.root, self.PATH, json.dumps(known))
        git(self.root, self.tmp.name, "commit", "-q", "-am", "two files")
        base = git(self.root, self.tmp.name, "rev-parse", "HEAD")
        found = {"a.qml": {"purity": ["f:Date.now"]}}
        self.assertEqual(self.ratchet(found, base=base), ["b.qml: purity g:console: fixed, still baselined (delete the entry)"])
        self.assertEqual(self.qm.ratchet(found, self.PATH, base, set(), root=self.root, files={"a.qml"}), [])
        self.assertEqual(self.qm.ratchet({}, self.PATH, base, set(), root=self.root, files={"a.qml"}),
                         ["a.qml: purity f:Date.now: fixed, still baselined (delete the entry)"])

    def test_moves(self):
        moved = {"b.qml": {"purity": ["f:Date.now"]}}
        write(self.root, self.PATH, json.dumps(moved))
        self.assertEqual(self.ratchet(moved), [])
        both = {"a.qml": {"purity": ["f:Date.now"]}, "b.qml": {"purity": ["f:Date.now"]}}
        write(self.root, self.PATH, json.dumps(both))
        self.assertEqual(self.ratchet(both),
                         [f"b.qml: purity f:Date.now: added to the baseline since {self.base} (a baseline only shrinks)"])
        write(self.root, self.PATH, json.dumps({"b.qml": {"purity": ["g:console"]}}))
        self.assertEqual(self.ratchet({"b.qml": {"purity": ["g:console"]}}),
                         [f"b.qml: purity g:console: added to the baseline since {self.base} (a baseline only shrinks)"])

    def test_a_renamed_file_keeps_its_stem_symbols(self):
        old = {"qml/a/Foo.qml": {"timer-name": ["Foo:_t"]}}
        write(self.root, self.PATH, json.dumps(old))
        git(self.root, self.tmp.name, "commit", "-q", "-am", "stem symbol")
        base = git(self.root, self.tmp.name, "rev-parse", "HEAD")
        renamed = {"qml/a/Bar.qml": {"timer-name": ["Bar:_t"]}}
        write(self.root, self.PATH, json.dumps(renamed))
        self.assertEqual(self.ratchet(renamed, base=base), [])
        write(self.root, self.PATH, "{}")
        self.qm.add_to_baseline(renamed, self.PATH, set(), root=self.root, base=base)
        self.assertEqual(json.loads((self.root / self.PATH).read_text()), renamed)

    def test_moves_into_a_file_that_has_it(self):
        two = {"a.qml": {"purity": ["f:Date.now"]}, "b.qml": {"purity": ["f:Date.now"]}}
        write(self.root, self.PATH, json.dumps(two))
        git(self.root, self.tmp.name, "commit", "-q", "-am", "two sites")
        base = git(self.root, self.tmp.name, "rev-parse", "HEAD")
        moved = {"b.qml": {"purity": ["f:Date.now", "f:Date.now#2"]}}
        write(self.root, self.PATH, json.dumps(moved))
        self.assertEqual(self.ratchet(moved, base=base), [])

    def test_add_to_baseline_moves(self):
        found = {"b.qml": {"purity": ["f:Date.now"]}}
        self.qm.add_to_baseline(found, self.PATH, set(), root=self.root)
        self.assertEqual(json.loads((self.root / self.PATH).read_text()), {})
        self.qm.add_to_baseline(found, self.PATH, set(), root=self.root, base=self.base)
        self.assertEqual(json.loads((self.root / self.PATH).read_text()), found)
        write(self.root, self.PATH, "{}")
        self.assertEqual(self.qm.add_to_baseline(found, self.PATH, set(), root=self.root, base=self.base), 1)
        self.assertEqual(json.loads((self.root / self.PATH).read_text()), found)
        write(self.root, self.PATH, json.dumps(self.KNOWN))
        both = {"a.qml": {"purity": ["f:Date.now"]}, "b.qml": {"purity": ["f:Date.now"]}}
        self.qm.add_to_baseline(both, self.PATH, set(), root=self.root, base=self.base)
        self.assertEqual(json.loads((self.root / self.PATH).read_text()), {"a.qml": {"purity": ["f:Date.now"]}})
        with self.assertRaises(ValueError):
            self.qm.add_to_baseline(found, self.PATH, set(), root=self.root, base="nosuchref")

    def test_new_rules(self):
        path = "scripts/check_demo.py"
        write(self.root, path, 'RULES = ["a", "b"]\n')
        git(self.root, self.tmp.name, "add", "-A")
        git(self.root, self.tmp.name, "commit", "-q", "-m", "list")
        listed = git(self.root, self.tmp.name, "rev-parse", "HEAD")
        write(self.root, path, 'RULES = {"c": "the c rule", "d": "the d rule"}\n')
        git(self.root, self.tmp.name, "commit", "-q", "-am", "dict")
        dicted = git(self.root, self.tmp.name, "rev-parse", "HEAD")
        write(self.root, path, 'X = 1\n')
        git(self.root, self.tmp.name, "commit", "-q", "-am", "none")
        none = git(self.root, self.tmp.name, "rev-parse", "HEAD")
        write(self.root, path, 'RULES = ["a"]\nRULES = ["b"]\n')
        git(self.root, self.tmp.name, "commit", "-q", "-am", "twice")
        twice = git(self.root, self.tmp.name, "rev-parse", "HEAD")
        write(self.root, path, 'RULES = [x for x in "ab"]\n')
        git(self.root, self.tmp.name, "commit", "-q", "-am", "computed")
        computed = git(self.root, self.tmp.name, "rev-parse", "HEAD")
        self.assertEqual(self.qm.new_rules(listed, path, {"a", "b", "c"}, root=self.root), {"c"})
        self.assertEqual(self.qm.new_rules(dicted, path, {"c", "d", "e"}, root=self.root), {"e"})
        self.assertEqual(self.qm.new_rules(none, path, {"a", "b"}, root=self.root), {"a", "b"})
        self.assertEqual(self.qm.new_rules(self.base, path, {"a", "b"}, root=self.root), {"a", "b"})
        for base in (twice, computed, "nosuchref"):
            with self.assertRaises(ValueError):
                self.qm.new_rules(base, path, {"a"}, root=self.root)

    def test_cycle_edges(self):
        self.assertEqual(self.qm.cycle_edges({}), [])
        self.assertEqual(self.qm.cycle_edges({"a": ["b"], "b": []}), [])
        self.assertEqual(self.qm.cycle_edges({"a": ["b"], "b": ["a"]}), [("a", "b"), ("b", "a")])
        graph = {"a": ["b", "d"], "b": ["c"], "c": ["a", "e"], "d": ["e"], "e": ["f"], "f": ["e"], "g": ["g"]}
        self.assertEqual(self.qm.cycle_edges(graph),
                         [("a", "b"), ("b", "c"), ("c", "a"), ("e", "f"), ("f", "e"), ("g", "g")])

    def test_expand(self):
        tree = Path(self.tmp.name) / "tree"
        for rel in ("a/x.go", "a/b/y.go", "a/z.txt", "c/check_1.py", "c/d/check_2.py", "c/other.py"):
            write(tree, rel, "x\n")
        self.qm.ROOT, root = tree, self.qm.ROOT
        self.addCleanup(setattr, self.qm, "ROOT", root)
        self.assertEqual(self.qm.expand(["a/x.go", "nope"]), ["a/x.go"])
        self.assertEqual(self.qm.expand(["a", "c/d/"]), ["a/b/y.go", "a/x.go", "a/z.txt", "c/d/check_2.py"])
        self.assertEqual(self.qm.expand(["a"], ".go"), ["a/b/y.go", "a/x.go"])
        self.assertEqual(self.qm.expand(["a/*.go"]), ["a/b/y.go", "a/x.go"])
        self.assertEqual(self.qm.expand(["c/check_*.py", "a/z.txt"]), ["a/z.txt", "c/check_1.py"])
        self.assertEqual(self.qm.expand(["*.go"], ".go"), ["a/b/y.go", "a/x.go"])
        self.assertEqual(self.qm.expand(["nope/*", "a/b/y.go"]), ["a/b/y.go"])

    def test_module_name(self):
        self.assertEqual(self.qm.module_name(Path(".")), "qs")
        self.assertEqual(self.qm.module_name(Path("services")), "qs.services")
        self.assertEqual(self.qm.module_name(Path("components/content/parts")), "qs.components.content.parts")

    def test_new_listed(self):
        path = "scripts/demo.json"
        self.qm.ROOT, root, file_at = self.root, self.qm.ROOT, self.qm.file_at
        self.qm.file_at = lambda base, path: file_at(base, path, root=self.root)
        self.addCleanup(setattr, self.qm, "ROOT", root)
        self.addCleanup(setattr, self.qm, "file_at", file_at)
        for rel in ("d/a.qml", "d/b.txt", "e.qml"):
            write(self.root, rel, "x\n")
        write(self.root, path, "{}")
        git(self.root, self.tmp.name, "add", "-A")
        git(self.root, self.tmp.name, "commit", "-q", "-m", "empty manifest")
        base = git(self.root, self.tmp.name, "rev-parse", "HEAD")

        def read(text=None):
            entries = json.loads(text if text is not None else (self.root / path).read_text())
            return entries, []
        paths = lambda entry: entry["paths"]  # noqa: E731
        write(self.root, path, json.dumps({"old": {"paths": ["e.qml"]}}))
        git(self.root, self.tmp.name, "commit", "-q", "-am", "old")
        old = git(self.root, self.tmp.name, "rev-parse", "HEAD")
        write(self.root, path, json.dumps({"old": {"paths": ["e.qml"]}, "new": {"paths": ["d", "nope"]}}))
        self.assertEqual(self.qm.new_listed(old, path, read, paths), {"d", "nope", "d/a.qml", "d/b.txt"})
        self.assertEqual(self.qm.new_listed(base, path, read, paths), {"e.qml", "d", "nope", "d/a.qml", "d/b.txt"})
        self.assertEqual(self.qm.new_listed(self.bare, path, read, paths), {"e.qml", "d", "nope", "d/a.qml", "d/b.txt"})
        write(self.root, path, json.dumps({"old": {"paths": ["e.qml"]}}))
        self.assertEqual(self.qm.new_listed(old, path, read, paths), set())
        with self.assertRaises(ValueError):
            self.qm.new_listed("nosuchref", path, read, paths)

    def test_waive(self):
        def found():
            return {"qml/Foo.qml": {"short-params": ["outline:o", "other:o"], "spelling": ["x:centre"]},
                    "qml/Bar.qml": {"short-params": ["outline:o", "m:Foo.outline"]}}
        entries = {"Foo.outline": {"rules": ["short-params"]}, "qml/*.qml": {"rules": ["spelling"]},
                   "qml/nowhere/*": {"rules": ["spelling"]}, "gone": {"rules": ["spelling"]}}
        got = found()
        self.assertEqual(self.qm.waive(got, entries, "scripts/x-exceptions.json"), [
            "scripts/x-exceptions.json: gone lists spelling, which no site of it hits",
            "scripts/x-exceptions.json: qml/nowhere/* lists spelling, which no file under it hits"])
        self.assertEqual(got, {"qml/Foo.qml": {"short-params": ["other:o"]}, "qml/Bar.qml": {"short-params": ["outline:o"]}})
        got = found()
        self.assertEqual(self.qm.waive(got, {"o": {"rules": ["short-params"]}}, "x"), [])
        self.assertEqual(got, {"qml/Foo.qml": {"spelling": ["x:centre"]}, "qml/Bar.qml": {"short-params": ["m:Foo.outline"]}})

    def test_rule_statements(self):
        rules = {"purity": "no clocks", "dag": "no cycles", "doc": "headings"}
        errors = ["a.qml: doc x: not in the baseline", "b.qml: purity y: not in the baseline", "c.qml: purity z: again",
                  "scripts/x.json: can't read the base"]
        self.assertEqual(self.qm.rule_statements(errors, rules), ["purity: no clocks", "doc: headings"])
        self.assertEqual(self.qm.rule_statements([], rules), [])

    def test_default_base(self):
        with mock.patch.dict(os.environ, {"GITHUB_ACTIONS": "true"}):
            self.assertEqual(self.qm.default_base(root=self.root), "HEAD^1")
        env = {k: v for k, v in os.environ.items() if k != "GITHUB_ACTIONS"}
        with mock.patch.dict(os.environ, env, clear=True):
            self.assertEqual(self.qm.default_base(root=self.root), "origin/main")
            git(self.root, self.tmp.name, "update-ref", "refs/remotes/origin/main", self.bare)
            self.assertEqual(self.qm.default_base(root=self.root), self.bare)


def demo_entry(**more):
    """A filled manifest entry for the fixture engine `demo`."""
    entry = {"prefix": "DEMO", "facade": "DemoEngine", "folder": "qml/components/methods/demo",
             "files": ["qml/components/methods/DemoRoot.qml"], "helpers": ["DemoHelper"],
             "owners": ["qml/services/DemoOwner.qml"], "adapters": ["qml/components/DemoAdapter.qml"],
             "itemPaths": ["qml/components/DemoItem.qml"], "pluginPaths": ["qml/components/DemoPlugin.qml"],
             "tests": {"rows": "tests/demo/Rows.js", "golden": {"DemoGolden": "tests/demo/golden.json"},
                       "sweep": ["DemoSweep"], "pixel": ["tests-layout/tst_DemoPixels.qml"]},
             "doc": "docs/dev/core/demo-engine.md", "editPoints": {}}
    return {**entry, **more}


def manifest_text(entry=None, **top):
    """A manifest's JSON text: `$flat`, the `top` sections and `entry` as the engine `demo`."""
    return json.dumps({"$flat": {}, **top, **({"demo": entry} if entry else {})})


def demo_engine(root):
    """Write the fixture engines into a copy of the tree: `demo` (demo_entry) with a file at every
    path it holds, and `sink`, which takes the seam `demoFeed` from it, their manifest, the side doc
    both share and the seam's `$seams` row. The
    unbroken fixture passes every rule of check_engines and its rows pass in the runner."""
    sys.path.insert(0, str(SCRIPTS))
    import manifests
    root = Path(root)
    methods = "qml/components/methods"
    rows = [
        {"id": "DEMO-01", "why": "a seed holds", "call": "solve", "input": {"request": {"seed": True}}, "expect": {"rule": "demoSeeded"}},
        {"id": "DEMO-02", "why": "a model lists its items", "call": "model", "input": {"config": {"name": "x"}}, "expect": {"items": ["x"]}},
        {"id": "DEMO-03", "why": "kind a is one wide", "call": "solve", "input": {"request": {"kind": "a"}},
         "expect": {"box": {"width": 1}, "rule": "kindA"}},
        {"id": "DEMO-04", "why": "kind b takes the tuned size", "call": "solve", "input": {"request": {"kind": "b"}},
         "expect": {"box": {"width": 2}, "rule": "kindB"}},
        {"id": "DEMO-05", "why": "a drawn box follows its result", "call": "drawn",
         "input": {"result": {"kind": "a"}, "motion": {"progress": 1}}, "expect": {"box": {"width": 1}, "rule": "kindA"}},
        {"id": "DEMO-06", "why": "a pick answers for its spot", "call": "pick", "input": {"spot": {"kind": "b"}}, "expect": {"rule": "kindB"}},
    ]
    files = {
        f"{methods}/demo/DemoEngine.qml": 'pragma Singleton\nimport QtQuick\n\n// The demo facade.\nQtObject {\n  id: root\n\n  readonly property var api: ({\n'
            '    "model": {"in": ["config"], "out": {"items": "DemoRules.itemsOf"}},\n'
            '    "solve": {"in": ["request", "model", "tuning"], "out": {"box": "DemoRules.boxOf"}},\n'
            '    "drawn": {"in": ["result", "motion"], "out": {"": "DemoRules.boxOf"}},\n'
            '    "pick": {"in": ["spot"], "out": {"": "DemoRules.boxOf"}, "extra": true}\n  })\n\n'
            '  readonly property var tuning: ({"size": 2})\n\n'
            '  function model(input) {\n    const {\n      config\n    } = input;\n    return {"items": DemoRules.itemsOf({config}), "problems": []};\n  }\n\n'
            '  function solve(input) {\n    const {request, model, tuning = root.tuning} = input;\n    return DemoRules.boxOf({request, tuning});\n  }\n\n'
            '  function drawn(input) {\n    const {result, motion} = input;\n    return DemoRules.boxOf({"request": result, "tuning": root.tuning});\n  }\n\n'
            '  function pick(input) {\n    const {spot} = input;\n    return DemoRules.boxOf({"request": spot, "tuning": root.tuning});\n  }\n}\n',
        f"{methods}/demo/DemoRules.qml": 'pragma Singleton\nimport QtQuick\n\n// The demo rules: one cell table and the functions its rows name.\nQtObject {\n  id: root\n\n'
            '  readonly property var rows: [\n    {"id": "kindA", "when": {"kind": "a"}, "then": {"width": 1}, "why": "a is one wide"},\n'
            '    {"id": "kindB", "when": {"kind": "b"}, "then": "wideBox", "why": "b takes the tuned size"}\n  ]\n\n'
            '  readonly property var axes: ({"kind": ["a", "b"]})\n\n'
            '  function itemsOf(input) {\n    const kind = demoKindOf;\n    const style = values.widgetStyle;\n    return [input.config.name];\n  }\n\n'
            '  function boxOf(input) {\n    const {request} = input;\n    if (request.seed) {\n      return demoSeeded(input);\n    }\n'
            '    const row = rows.find(r => r.when.kind === request.kind);\n'
            '    const box = typeof row.then === "string" ? root[row.then](input) : row.then;\n    return {"box": box, "rule": row.id};\n  }\n\n'
            '  function wideBox(input) {\n    const {tuning} = input;\n    return {"width": tuning.size};\n  }\n\n'
            '  function demoSeeded(input) {\n    return {"box": null, "rule": "demoSeeded"};\n  }\n}\n',
        f"{methods}/demo/DemoHelper.qml": qml("property var items: []"),
        f"{methods}/demo/DemoInternal.qml": qml("property var box: null"),
        f"{methods}/DemoRoot.qml": qml("property int n: 1"),
        f"{methods}/sink/SinkEngine.qml": 'pragma Singleton\nimport QtQuick\n\n// The sink facade.\nQtObject {\n  readonly property var api: ({\n'
            '    "model": {"in": ["state"], "out": {"": "SinkEngine.model"}},\n'
            '    "solve": {"in": ["request", "model"], "out": {"": "SinkEngine.solve"}}\n  })\n\n'
            '  function model(input) {\n    const {state} = input;\n    return {};\n  }\n\n'
            '  function solve(input) {\n    const {request, model} = input;\n    return {};\n  }\n}\n',
        "qml/services/DemoOwner.qml": "import QtQuick\n// A fixture.\nItem {\n  function run() { DemoEngine.model({}); DemoEngine.solve({}); }\n}\n",
        "qml/components/DemoAdapter.qml": "import QtQuick\n// A fixture.\nItem {\n  function run() { DemoEngine.solve({}); DemoEngine.drawn({}); }\n"
            "  function settled() { Qt.callLater(run); } // allowed: apply the demo's first turn\n}\n",
        "qml/components/DemoItem.qml": qml("property int n: 1"),
        "qml/components/DemoPlugin.qml": qml("property int n: 1"),
        "tests/demo/Rows.js": ".pragma library\n// The demo rows.\nvar rows = " + json.dumps(rows, indent=2) + ";\n",
        "tests/sink/Rows.js": ".pragma library\n// The sink rows.\nvar rows = " + json.dumps([
            {"id": "DEMOS-01", "why": "a sink models", "call": "model", "input": {"state": {}}, "expect": {}},
            {"id": "DEMOS-02", "why": "a sink solves", "call": "solve", "input": {"request": {}}, "expect": {}}]) + ";\n",
        "tests/tst_DemoEngine.qml": 'import QtQuick\nimport QtTest\nimport qs.components.methods.demo\nimport "demo/Rows.js" as Rows\n\n'
            '// The demo engine\'s contract rows (tests/demo/Rows.js)\nTestCase {\n  id: root\n  name: "DemoEngine"\n\n  EngineRows {\n'
            '    id: rows\n    testCase: root\n    facade: DemoEngine\n    rows: Rows.rows\n  }\n\n'
            '  function test_rows_data() {\n    return rows.data();\n  }\n  function test_rows(data) {\n    rows.run(data);\n  }\n}\n',
        "docs/dev/core/demo-engine.md": "# Demo engine\n\nAny text.\n",
    }
    # the copied tree's real engine folders are no fixture engine's: a folder under methods/ that no entry lists fails `placed`
    for entry in manifests.engines()[0].values():
        if entry["folder"]:
            shutil.rmtree(root / entry["folder"], ignore_errors=True)
    for path, text in files.items():
        write(root, path, text)
    sink = demo_entry(prefix="DEMOS", facade="SinkEngine", folder=f"{methods}/sink", files=[], helpers=[], owners=[],
                      adapters=[], itemPaths=[], pluginPaths=[], tests={"rows": "tests/sink/Rows.js"},
                      fedBy={"model": [{"from": "demo.solve", "seam": "demoFeed"}]})
    demo = demo_entry(intakes={"solve": [{"from": "demo.model", "rule": "demoSeeded", "at": "qml/components/DemoAdapter.qml"}]},
                      tables={"DemoRules.rows": {"kind": "cell"}},
                      editPoints={"case": "DemoRules.rows", "rule": ["DemoRules", "DemoRules.boxOf"], "input": "DemoOwner",
                                  "output": "DemoEngine.api", "consumer": "DemoAdapter", "tuning": "DemoEngine.tuning"},
                      alone=[{"regex": "\\bdemoKindOf\\b", "only": [f"{methods}/demo/DemoRules.qml"], "why": "the kind lookup lives in the rules file"},
                            {"regex": "\\bwidgetStyle\\b|\\blook\\.style\\b", "only": [f"{methods}/demo/DemoRules.qml"], "why": "a style is the rules file's alone"}])
    # the copied tree has the real domain folders (qml/components/methods/layer/ …), so their entries stay
    text = json.loads(manifest_text(demo, **{"$domains": manifests.domains()}))
    text["sink"] = sink
    text["$seams"] = {"demoFeed": {"field": "The demo's box", "shape": "rect", "rate": "rest", "producer": "demo.solve",
                                   "consumers": ["sink.model"], "ruleOwner": "DemoRules"}}
    (root / "scripts" / "engines.json").write_text(json.dumps(text, indent=2) + "\n")
    # the manifest's baseline and exceptions go with it: the copied ones are keyed to the tree's engines
    (root / "scripts" / "engines-baseline.json").write_text("{}\n")
    comment = json.loads((root / "scripts" / "engines-exceptions.json").read_text())["_comment"]
    (root / "scripts" / "engines-exceptions.json").write_text(json.dumps({"_comment": comment}, indent=2) + "\n")
    for entry in manifests.engines(text=json.dumps(text))[0].values():
        for path in manifests.held_paths(entry):
            if path.endswith(".qml") and not (root / path).exists():
                write(root, path, qml())


def fixture_repo(tmp, *paths, plant=None):
    """A git copy of the tree: `qml` and `paths`, `plant(root)` applied when given, committed; (root, the commit)."""
    root = fixture_root(tmp, "qml", *paths)
    if plant:
        plant(root)
    git(root, tmp, "init", "-q", "-b", "main")
    git(root, tmp, "add", "-A")
    git(root, tmp, "commit", "-q", "-m", "base")
    return root, git(root, tmp, "rev-parse", "HEAD")


def demo_repo(tmp, *paths):
    """The fixture engines (demo_engine) in a git copy of the tree: `qml` and `paths`,
    committed; (root, the commit)."""
    return fixture_repo(tmp, *paths, plant=demo_engine)


class Manifests(unittest.TestCase):
    """scripts/manifests.py reads the engine manifest: `tests_for`, the keys it accepts and refuses,
    and its CLI, from fixture manifest text."""

    def setUp(self):
        sys.path.insert(0, str(SCRIPTS))
        import manifests
        self.m = manifests

    def test_retired(self):
        good = {"retired": {"OldName": {"new": "NewName", "why": "one name"}, "Owner.old": {"new": "Owner.new", "why": "one"}}}
        self.assertEqual(self.m.retired(json.dumps(good)),
                         ({"OldName": {"new": "NewName", "why": "one name"}, "Owner.old": {"new": "Owner.new", "why": "one"}}, []))
        for text, bad in (("{", "not JSON"), ("{}", "no `retired` object"), (json.dumps({"retired": []}), "no `retired` object"),
                          (json.dumps({"retired": {"a-b": {"new": "x", "why": "y"}}}), "a-b is not an identifier"),
                          (json.dumps({"retired": {"A.b.c": {"new": "x", "why": "y"}}}), "A.b.c is not an identifier"),
                          (json.dumps({"retired": {"A": {"new": "x", "why": " "}}}), "A needs an object"),
                          (json.dumps({"retired": {"A": {"new": 1, "why": "y"}}}), "A needs an object"),
                          (json.dumps({"retired": {"A": "B"}}), "A needs an object")):
            out, errors = self.m.retired(text)
            self.assertEqual(out, {}, text)
            self.assertEqual(len(errors), 1, errors)
            self.assertIn(bad, errors[0])

    def test_adapter_paths(self):
        other = demo_entry(prefix="OTHER", adapters=["qml/components/OtherAdapter.qml"], itemPaths=["qml/components/OtherItem.qml"])
        text = manifest_text(demo_entry(), other=other)
        self.assertEqual(self.m.adapter_paths(self.m.engines(text=text)[0]),
                         ["qml/components/OtherAdapter.qml", "qml/components/OtherItem.qml",
                          "qml/components/DemoAdapter.qml", "qml/components/DemoItem.qml"])

    def test_tests_for(self):
        text = manifest_text(demo_entry())
        names = ["DemoEngine", "DemoGolden", "DemoPixels", "DemoSweep"]
        for path in ("qml/components/methods/demo/Inside.qml", "qml/components/methods/DemoRoot.qml",
                     "qml/services/DemoOwner.qml", "qml/components/DemoAdapter.qml", "qml/components/DemoItem.qml",
                     "qml/components/DemoPlugin.qml", "qml/components/methods/demo/DemoHelper.qml", "tests/demo/Rows.js",
                     "tests/demo/Fixtures.js"):
            self.assertEqual(self.m.tests_for([path], text=text, pattern_text="{}"), names, path)
        self.assertEqual(self.m.tests_for(["qml/components/methods/Other.qml", "qml/components/methods/demox/A.qml"], text=text, pattern_text="{}"), [])
        self.assertEqual(self.m.tests_for(["qml/components/methods/Other.qml"], text=manifest_text(), pattern_text="{}"), [])

    def pattern_entry(self, **over):
        return {**self.m.PATTERN_KEYS, **over}

    def test_pattern_tests(self):
        owner = "qml/services/DemoOwner.qml"
        text = json.dumps({"a": self.pattern_entry(prefix="A", members=[owner, "qml/a/"], tests=["tests/tst_AOne.qml", "tests-layout/tst_ATwo.qml"]),
                           "b": self.pattern_entry(prefix="B", members=["qml/b/"], tests=["tests/tst_BOne.qml"])})
        engine = manifest_text(demo_entry())
        engine_names = ["DemoEngine", "DemoGolden", "DemoPixels", "DemoSweep"]
        self.assertEqual(self.m.tests_for(["qml/a/X.qml"], text=engine, pattern_text=text), ["AOne", "ATwo"])
        self.assertEqual(self.m.tests_for(["qml/a/X.qml", "qml/b/Y.qml"], text=engine, pattern_text=text), ["AOne", "ATwo", "BOne"])
        self.assertEqual(self.m.tests_for([owner], text=engine, pattern_text=text), sorted([*engine_names, "AOne", "ATwo"]))
        self.assertEqual(self.m.tests_for(["qml/c/Z.qml"], text=engine, pattern_text=text), [])
        self.assertEqual(self.m.tests_for(["tests/demo/Rows.js"], text=engine, pattern_text=text), engine_names)
        for bad in ("{", json.dumps({"a": self.pattern_entry(prefix="A", members=["qml/a/"], tests="tests/tst_X.qml")})):
            self.assertEqual(self.m.tests_for(["qml/a/X.qml", owner], text=engine, pattern_text=bad), engine_names, bad)

    def test_patterns(self):
        text = json.dumps({"a": self.pattern_entry(prefix="A", members=["x/"], editPoints={"k": "v", "l": ["w"]}), "$roots": ["qml/x"],
                           "$contentRules": {"pressable": "qml/**"}, "injections": {}})
        got = self.m.patterns(text=text)
        self.assertEqual(got, ({"a": self.pattern_entry(prefix="A", members=["x/"], editPoints={"k": "v", "l": ["w"]})}, []))
        self.assertEqual((self.m.roots(text=text), self.m.content_rules(text=text)), (["qml/x"], {"pressable": "qml/**"}))
        self.assertEqual((self.m.patterns(text="{}"), self.m.roots(text="{}"), self.m.content_rules(text="{}")), (({}, []), [], {}))
        self.assertEqual(self.m.patterns(text=json.dumps({"a": {"prefix": "A"}}))[0]["a"], self.pattern_entry(prefix="A"))

    def test_refused_patterns(self):
        gone = self.pattern_entry()
        del gone["doc"]
        cases = [
            ("[]", "not an object"), ("{", "not JSON"),
            ({"$other": []}, "unknown section $other"),
            ({"a": "x"}, "a is not an object"),
            ({"a": self.pattern_entry(phase="x")}, "a: unknown key phase"),
            ({"a": gone}, "a: missing key doc"),
            ({"a": self.pattern_entry(prefix=5)}, "a.prefix is not a string"),
            ({"a": self.pattern_entry(doc=[])}, "a.doc is not a string"),
            ({"a": self.pattern_entry(recipe=None)}, "a.recipe is not a string"),
            ({"a": self.pattern_entry(members="x/")}, "a.members is not a list of strings"),
            ({"a": self.pattern_entry(rules=[1])}, "a.rules is not a list of strings"),
            ({"a": self.pattern_entry(tests={})}, "a.tests is not a list of strings"),
            ({"a": self.pattern_entry(editPoints=[])}, "a.editPoints is not an object of strings or lists of strings"),
            ({"a": self.pattern_entry(editPoints={"k": 1})}, "a.editPoints is not an object of strings or lists of strings"),
            ({"a": self.pattern_entry(editPoints={"k": [1]})}, "a.editPoints is not an object of strings or lists of strings"),
            ({"a": self.pattern_entry(prefix="P"), "b": self.pattern_entry(prefix="P")}, "prefix P is used by a and b"),
            ({"$roots": "qml"}, "$roots is not a list of strings"),
            ({"$roots": [1]}, "$roots is not a list of strings"),
            ({"$contentRules": []}, "$contentRules is not an object of strings"),
            ({"$contentRules": {"pressable": 1}}, "$contentRules is not an object of strings"),
            ({"injections": []}, "injections is not an object"),
        ]
        for data, message in cases:
            errors = self.m.patterns(text=data if isinstance(data, str) else json.dumps(data))[1]
            self.assertEqual([e for e in errors if message in e], errors, (message, errors))
            self.assertEqual(len(errors), 1, (message, errors))
            self.assertTrue(errors[0].startswith("scripts/patterns.json: "), errors)
        two = self.m.patterns(text=json.dumps({"a": self.pattern_entry(prefix="P"), "b": self.pattern_entry(prefix="P"), "c": self.pattern_entry(), "d": self.pattern_entry()}))
        self.assertEqual((list(two[0]), len(two[1])), (["a", "b", "c", "d"], 1))
        bad = self.m.patterns(text=json.dumps({"a": self.pattern_entry(members="x/", editPoints=[]), "b": "x"}))
        self.assertEqual(list(bad[0]), ["a"])
        self.assertEqual((bad[0]["a"]["members"], bad[0]["a"]["editPoints"]), ([], {}))
        self.assertEqual(self.m.patterns(text="{")[0], {})
        self.assertEqual((self.m.roots(text="{"), self.m.content_rules(text="{")), ([], {}))

    def test_pattern_of(self):
        def pats(**members):
            return {n: self.pattern_entry(members=m) for n, m in members.items()}
        got = lambda path, p: self.m.pattern_of(path, p)  # noqa: E731
        p = pats(file=["c/views/base/BaseView.qml"], folder=["c/views/base/"], wide=["c/views/"])
        self.assertEqual(got("c/views/base/BaseView.qml", p), ["file"])
        self.assertEqual(got("c/views/base/Other.qml", p), ["folder"])
        self.assertEqual(got("c/views/Settings/A.qml", p), ["wide"])
        self.assertEqual(got("c/other/A.qml", p), [])
        deep = pats(a=["c/content/"], b=["c/content/parts/"])
        self.assertEqual(got("c/content/parts/X.qml", deep), ["b"])
        self.assertEqual(got("c/content/Y.qml", deep), ["a"])
        self.assertEqual(got("c/content/parts/X.qml", pats(b=["c/content/"], a=["c/content/"])), ["a", "b"])
        glob = pats(g=["backend/internal/daemon/*.go"], h=["backend/"], i=["scripts/check_*.py"])
        self.assertEqual(got("backend/internal/daemon/sub/idle.go", glob), ["g"])
        self.assertEqual(got("backend/internal/daemon/idle.txt", glob), ["h"])
        self.assertEqual(got("scripts/check_a.py", glob), ["i"])
        self.assertEqual(got("scripts/dev/check_a.py", glob), [])
        self.assertEqual(got("c/views/A.qml", pats(f=["c/views"])), [])
        self.assertEqual(got("c/views", pats(f=["c/views"])), ["f"])
        self.assertEqual(got("c/viewsX/A.qml", pats(f=["c/views/"])), [])

    def test_pattern_members_parity(self):
        """`expand` (member -> files) and `pattern_of` (file -> pattern) agree on every member of the real manifest."""
        import qml_modules
        every = qml_modules.expand(["qml", "scripts", "backend"])
        for pattern, entry in self.m.patterns()[0].items():
            for member in entry["members"]:
                only = {"x": self.pattern_entry(members=[member])}
                self.assertEqual(set(qml_modules.expand([member])),
                                 {f for f in every if self.m.pattern_of(f, only) == ["x"]}, (pattern, member))

    def test_golden_and_pixel(self):
        text = manifest_text(demo_entry())
        self.assertEqual(self.m.golden_file("DemoGolden", text=text), "tests/demo/golden.json")
        self.assertIsNone(self.m.golden_file("Nope", text=text))
        self.assertEqual(self.m.pixel_tests(text=text), ["tests-layout/tst_DemoPixels.qml"])
        self.assertEqual(self.m.pixel_tests(text=manifest_text()), [])

    def test_sections(self):
        text = manifest_text(demo_entry(), **{"$domains": {"geo": {"uses": [], "tables": []}}})
        self.assertEqual(list(self.m.engines(text=text)[0]), ["demo"])
        self.assertEqual(self.m.engines(text=text)[1], [])
        self.assertEqual(self.m.flat(text=text), {})
        self.assertEqual(list(self.m.domains(text=text)), ["geo"])
        self.assertEqual(self.m.engines(text=manifest_text())[0], {})
        short = manifest_text(demo_entry(), **{"$domains": {"geo": {"tables": []}}})
        self.assertEqual(self.m.domains(text=short)["geo"]["uses"], [])
        bare = demo_entry()
        del bare["doc"]
        self.assertEqual(self.m.engines(text=manifest_text(bare))[0]["demo"]["doc"], "")
        bad = self.m.engines(text=manifest_text(demo_entry(fedBy=[], intakes={"solve": ["x"], "model": [{"from": "demo.solve"}]})))[0]["demo"]
        self.assertEqual((bad["fedBy"], bad["intakes"]), ({}, {"model": [{"from": "demo.solve"}]}))

    def test_held_paths(self):
        entry = self.m.engines(text=manifest_text(demo_entry()))[0]["demo"]
        self.assertEqual(self.m.held_paths(entry), [
            "qml/components/methods/demo", "qml/components/methods/DemoRoot.qml", "qml/components/methods/demo/DemoHelper.qml",
            "qml/components/DemoItem.qml", "qml/components/DemoPlugin.qml", "qml/components/DemoAdapter.qml",
            "qml/services/DemoOwner.qml", "tests/demo"])

    def test_seams(self):
        row = {"field": "The box", "shape": "rect", "rate": "rest", "producer": "demo.solve", "consumers": ["sink.model"],
               "ruleOwner": "DemoRules"}
        text = manifest_text(demo_entry(), **{"$seams": {"demoFeed": row}})
        self.assertEqual(self.m.engines(text=text)[1], [])
        self.assertEqual(self.m.seams(text=text), {"demoFeed": row})
        self.assertEqual(self.m.seams(text=manifest_text()), {})
        self.assertEqual(self.m.tests_for(["tests/demo/Rows.js"], text=text, pattern_text="{}"), ["DemoEngine", "DemoGolden", "DemoPixels", "DemoSweep"])
        gone = {k: v for k, v in row.items() if k != "ruleOwner"}
        cases = [
            ({"a": gone}, "$seams.a: missing key ruleOwner"),
            ({"a": {**row, "producer": ["demo.solve"]}}, "$seams.a.producer is not <engine>.<stage>"),
            ({"a": {**row, "producer": "demo solve"}}, "$seams.a.producer is not <engine>.<stage>"),
            ({"a": {**row, "consumers": ["sink"]}}, "$seams.a.consumers is not a list of <engine>.<stage>"),
            ({"a": {**row, "consumers": "sink.model"}}, "$seams.a.consumers is not a list of <engine>.<stage>"),
            ({"a": {**row, "rate": 5}}, "$seams.a.rate is not a string"),
            ({"a": {**row, "extra": "x"}}, "$seams.a: unknown key extra"),
            ({"a": "x"}, "$seams.a is not an object"),
            ([], "$seams is not an object"),
        ]
        for seams, message in cases:
            text = manifest_text(demo_entry(), **{"$seams": seams})
            errors = self.m.engines(text=text)[1]
            self.assertEqual([e for e in errors if message in e], errors, (message, errors))
            self.assertEqual(len(errors), 1, (message, errors))
            self.assertNotIn("a", self.m.seams(text=text))

    def test_edit_point_rows(self):
        entry = {"editPoints": {"tuning": "E.tuning", "other": "Z", "case": "R.rows", "rule": ["A", "B"]}}
        self.assertEqual(self.m.edit_point_rows(entry), [("case", "R.rows"), ("rule", "A"), ("rule", "B"),
                                                         ("tuning", "E.tuning"), ("other", "Z")])
        self.assertEqual(self.m.edit_point_rows({"editPoints": {}}), [])
        self.assertEqual(self.m.edit_point_rows({"editPoints": []}), [])

    def test_refused_manifests(self):
        gone = demo_entry()
        del gone["facade"]
        cases = [
            (manifest_text(demo_entry(phase="x")), "demo: unknown key phase"),
            (manifest_text(demo_entry(owners=5)), "demo.owners is not a list of strings"),
            (manifest_text(demo_entry(adapters=[None])), "demo.adapters is not a list of strings"),
            (manifest_text(demo_entry(folder=5)), "demo.folder is not a string"),
            (manifest_text(demo_entry(prefix=["DEMO"])), "demo.prefix is not a string"),
            (manifest_text(demo_entry(tests={"rows": "r.js", "phase": 1})), "demo.tests: unknown key phase"),
            (manifest_text(gone), "demo: missing key facade"),
            (manifest_text(demo_entry(), **{"$flat": {"Helper": {"prefix": "DEMO", "tables": []}}}), "prefix DEMO is used by demo and $flat.Helper"),
            (manifest_text(demo_entry(), **{"$domains": {"geo": {"uses": [], "prefix": "DEMO"}}}), "prefix DEMO is used by demo and $domains.geo"),
            (manifest_text(demo_entry(), **{"$flat": []}), "$flat is not an object"),
            (manifest_text(demo_entry(), **{"$domains": {"geo": {"tables": []}}}), "$domains.geo: missing key uses"),
            (manifest_text(demo_entry(), **{"$flat": {"Helper": {"prefix": "FLAT"}}}), "$flat.Helper: missing key tables"),
            (manifest_text(demo_entry(), **{"$flat": {"Helper": {"tables": []}}}), "$flat.Helper: missing key prefix"),
            (manifest_text(demo_entry(fedBy=[])), "demo.fedBy is not an object"),
            (manifest_text(demo_entry(intakes="x")), "demo.intakes is not an object"),
            (manifest_text(demo_entry(fedBy={"model": "x"})), "demo.fedBy.model is not a list of objects with string from, seam and rule"),
            (manifest_text(demo_entry(intakes={"solve": ["x"]})), "demo.intakes.solve is not a list of objects"),
            (manifest_text(demo_entry(fedBy={"model": [{"from": 5}]})), "demo.fedBy.model is not a list of objects"),
            (manifest_text(demo_entry(fedBy={"model": [{"from": "a.b", "seam": []}]})), "demo.fedBy.model is not a list of objects"),
        ]
        for text, message in cases:
            errors = self.m.engines(text=text)[1]
            self.assertTrue(any(message in e for e in errors), (message, errors))

    def test_bad_json(self):
        self.assertTrue(self.m.engines(text="{")[1][0].startswith("scripts/engines.json: not JSON"))
        self.assertEqual(self.m.engines(text="{")[0], {})
        self.assertEqual(self.m.flat(text="{"), {})
        self.assertEqual(self.m.domains(text="{"), {})
        self.assertEqual(self.m.tests_for(["qml/x.qml"], text="{", pattern_text="{}"), [])

    def test_cli(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = fixture_root(tmp)
            (root / "scripts" / "engines.json").write_text(manifest_text(demo_entry()))
            (root / "scripts" / "patterns.json").write_text("{}")
            code, out = run_check(root, "manifests.py", "--tests-for", "tests/demo/Rows.js", "qml/x.qml")
            self.assertEqual((code, out.split()), (0, ["DemoEngine", "DemoGolden", "DemoPixels", "DemoSweep"]))
            (root / "scripts" / "patterns.json").write_text(json.dumps(
                {"a": self.pattern_entry(prefix="A", members=["qml/a/"], tests=["tests/tst_AOne.qml", "tests-layout/tst_ATwo.qml"])}))
            code, out = run_check(root, "manifests.py", "--tests-for", "qml/a/X.qml")
            self.assertEqual((code, out.split()), (0, ["AOne", "ATwo"]))
            (root / "scripts" / "patterns.json").write_text("{}")
            code, out = run_check(root, "manifests.py", "--tests-for", "qml/x.qml")
            self.assertEqual((code, out), (0, ""))
            code, out = run_check(root, "manifests.py", "--pixel-tests")
            self.assertEqual((code, out), (0, "tests-layout/tst_DemoPixels.qml\n"))
            code, out = run_check(root, "manifests.py", "--other")
            self.assertEqual(code, 2)
            self.assertIn("--tests-for", out)


class CheckEngines(unittest.TestCase):
    """scripts/check_engines.py on a git copy of the tree holding the fixture engines: the unbroken
    demo passes, the base is read on every run, and each rule fails on its breaking edit."""

    def test_each_rule_fails(self):
        with tempfile.TemporaryDirectory() as tmp:
            root, base = demo_repo(tmp)
            self.assertEqual(run_check(root, "check_engines.py", "--base", base), (0, "engines ok\n"))
            code, out = run_check(root, "check_engines.py", "--base", "nosuchref")
            self.assertEqual(code, 1)
            self.assertIn("can't read the base nosuchref", out)
            self.assertNotIn("Traceback", out)

            methods = "qml/components/methods"
            edit_json(root / "scripts/engines.json", self.break_manifest)
            files = [
                (f"{methods}/x/X.qml", qml()),
                (f"{methods}/PurityConfig.qml", qml(imports="import qs.config")),
                (f"{methods}/PurityQuickshell.qml", qml(imports="import Quickshell")),
                (f"{methods}/PurityDemoImport.qml", qml(imports="import qs.components.methods.demo")),
                (f"{methods}/PurityTimer.qml", qml("\n  Timer {}")),
                (f"{methods}/PurityNow.qml", qml("\n  function g() { return Date.now(); }")),
                (f"{methods}/PurityDate.qml", qml("\n  function g() { return new Date(); }\n  function h() { return new Date(5); }")),
                (f"{methods}/PurityRandom.qml", qml("\n  function g() { return Math.random(); }")),
                (f"{methods}/PurityConsole.qml", qml("\n  function g() { console.log(1); }")),
                (f"{methods}/PurityLater.qml", qml("\n  function g() { Qt.callLater(f); }")),
                (f"{methods}/demo/DemoHelper.qml", qml("\n  property var a: DemoInternal.box")),
                (f"{methods}/demo/DemoInternal.qml", qml("\n  property var box: DemoHelper.items")),
                (f"{methods}/demo/DemoTraced.qml", qml("\n  function y() { EngineTrace.record(1); }")),
                ("qml/components/Tracer.qml", qml("\n  function x() { return EngineTrace._store; }")),
                ("qml/services/DemoOwner.qml", qml("\n  function run() { DemoEngine.model({}); DemoEngine.drawn({}); }")),
                ("qml/components/DemoAdapter.qml", "import QtQuick\n// A fixture.\nItem {\n  function run() { DemoEngine.solve({}); DemoEngine.drawn({}); }\n"
                 "  function settled() { Qt.callLater(run); } // allowed: apply the demo's first turn\n"
                 "  function late() { Qt.callLater(run); }\n  function other() { Qt.callLater(run); } // allowed: nothing\n}\n"),
                ("scripts/engines-exceptions.json", json.dumps({
                    "qml/components/methods/PurityRandom.qml": {"rules": ["purity", "dag"], "reason": "fixture"},
                    "qml/nowhere/*.qml": {"rules": ["purity"], "reason": "fixture"}})),
                (f"{methods}/SoloRoot.qml", qml()),
                ("qml/components/SoloEngine.qml", qml()),
                ("qml/components/DemoItem.qml", qml("\n  onPillsChanged: f()\n  function z() { setRequest(1); }")),
            ]
            code, out = run_check(root, "check_engines.py", "--base", base, files=files)
        self.assertEqual(code, 1)
        mine = "qml/components/methods"
        self.assertEqual(missed(out, [
            f"{mine}/x: placed x: not in the baseline",
            "scripts/engines.json: placed ghost.folder:qml/components/methods/ghost: not in the baseline",
            "scripts/engines.json: placed demo.files:qml/components/methods/Gone.qml: not in the baseline",
            "scripts/engines.json: placed demo.helpers:qml/components/methods/demo/Gone.qml: not in the baseline",
            f"{mine}/PurityConfig.qml: purity PurityConfig:qs.config: not in the baseline",
            f"{mine}/PurityQuickshell.qml: purity PurityQuickshell:Quickshell: not in the baseline",
            f"{mine}/PurityDemoImport.qml: purity PurityDemoImport:qs.components.methods.demo: not in the baseline",
            f"{mine}/PurityTimer.qml: purity PurityTimer:Timer: not in the baseline",
            f"{mine}/PurityNow.qml: purity g:Date.now: not in the baseline",
            f"{mine}/PurityDate.qml: purity g:new Date(): not in the baseline",
            "scripts/engines.json: placed ghost.facade:GhostEngine: not in the baseline",
            "scripts/engines.json: placed solo.facade:SoloEngine: not in the baseline",
            "scripts/engines-exceptions.json: qml/components/methods/PurityRandom.qml lists dag, which no file under it hits",
            "scripts/engines-exceptions.json: qml/nowhere/*.qml lists purity, which no file under it hits",
            f"{mine}/PurityConsole.qml: purity g:console: not in the baseline",
            f"{mine}/PurityLater.qml: purity g:Qt.callLater: not in the baseline",
            "scripts/engines.json: dag demo.model:demo.model→demo.solve→demo.model: not in the baseline",
            f"{mine}/demo/DemoHelper.qml: dag DemoHelper:DemoHelper→DemoInternal→DemoHelper: not in the baseline",
            "scripts/engines.json: dag demo.drawn:demo.drawn→sink.solve: not in the baseline",
            "scripts/engines.json: dag sink.model:noSuchSeam: not in the baseline",
            "scripts/engines.json: dag demoFeed:demo.solve→sink.model: not in the baseline",
            "tests/demo/Rows.js: dag demo.solve:noRowRule: not in the baseline",
            "qml/services/DemoOwner.qml: dag run:drawn+model: not in the baseline",
            f"{mine}/demo/DemoTraced.qml: trace y:EngineTrace.record: not in the baseline",
            "qml/components/Tracer.qml: trace x:EngineTrace._store: not in the baseline",
            "qml/components/DemoAdapter.qml: apply late:Qt.callLater: not in the baseline",
            "qml/components/DemoAdapter.qml: apply other:Qt.callLater: not in the baseline",
            "qml/components/DemoItem.qml: apply DemoItem:onPillsChanged: not in the baseline",
            "qml/components/DemoItem.qml: apply z:setRequest: not in the baseline",
        ]), [], out)
        lines = out.splitlines()
        self.assertEqual([l for l in lines if "PurityDemoImport" in l and "dag" in l], [], out)
        self.assertEqual(len([l for l in lines if "PurityDemoImport" in l]), 1, out)
        self.assertEqual([l for l in lines if "PurityRandom.qml: purity" in l], [], out)
        self.assertEqual([l for l in lines if "settled" in l], [], out)
        self.assertEqual([l for l in lines if "h:new Date" in l], [], out)
        sys.path.insert(0, str(SCRIPTS))
        import check_engines
        statement = f"purity: {check_engines.RULES['purity']}"
        self.assertEqual(lines.count(statement), 1, out)
        self.assertGreater(lines.index(statement), max(i for i, l in enumerate(lines) if ": not in the baseline" in l), out)
        for text in check_engines.RULES.values():
            self.assertFalse("lone" in text and "contract" in text or "settled" in text, text)

    @staticmethod
    def break_manifest(data):
        data["demo"]["files"].append("qml/components/methods/Gone.qml")
        data["demo"]["helpers"].append("Gone")
        data["demo"]["fedBy"] = {"model": [{"from": "demo.solve"}]}
        data["demo"]["intakes"]["solve"].append({"from": "demo.model", "rule": "noRowRule", "at": "qml/components/DemoAdapter.qml"})
        data["sink"]["fedBy"] = {"model": [{"from": "demo.model", "seam": "noSuchSeam"}],
                                 "solve": [{"from": "demo.drawn", "seam": "demoFeed"}]}
        data["solo"] = {**demo_entry(), "prefix": "SOLO", "facade": "SoloEngine", "folder": "", "files": ["qml/components/methods/SoloRoot.qml"],
                        "helpers": [], "owners": [], "adapters": [], "itemPaths": [], "pluginPaths": [], "tests": {"rows": "tests/solo/Rows.js"}}
        data["ghost"] = {**data["sink"], "prefix": "DEMOG", "facade": "GhostEngine", "folder": "qml/components/methods/ghost",
                         "fedBy": {}, "tests": {"rows": "tests/ghost/Rows.js"}}

    def test_each_shape_rule_fails(self):
        with tempfile.TemporaryDirectory() as tmp:
            root, base = demo_repo(tmp)
            edit_json(root / "scripts/engines.json", self.break_shapes)
            m = "qml/components/methods"
            padded = ('pragma Singleton\nimport QtQuick\n\n// A broken facade.\nQtObject {\n  id: root\n\n  readonly property var tuning: ({"size": 2})\n\n'
                      '  readonly property var api: ({\n'
                      '    "model": {"in": ["env"], "out": {"items": "DemoRules.itemsOf"}},\n'
                      '    "solve": {"in": ["request", "model", "tuning", "now"], "out": {"box": "DemoRules.boxOf"}},\n'
                      '    "drawn": {"in": ["result", "motion"], "out": {"": "DemoRules.nothing"}},\n'
                      '    "pick": {"in": ["spot", "more"], "out": {"": "DemoRules.boxOf"}, "extra": true},\n'
                      '    "other": {"in": ["spot"], "out": {"": "DemoRules.boxOf"}, "unfed": 5},\n'
                      '    "drawnX": {"in": [["x"]], "out": {"": "DemoRules.boxOf"}, "extra": true}\n  })\n\n'
                      '  function stray(input) {\n    return 1;\n  }\n\n'
                      '  function model(input) {\n    const {env} = input;\n    return {};\n  }\n\n'
                      '  function solve(input) {\n    const {request, model, tuning = root.tuning, now} = input;\n    return {};\n  }\n\n'
                      '  function drawn(input) {\n    return {};\n  }\n\n'
                      '  function pick(input) {\n    const {\n      spot\n    } = input;\n    return {};\n  }\n\n'
                      '  function other(input) {\n    const {\n      spot\n      } = input;\n    return {};\n  }\n\n'
                      '  function drawnX(input) {\n    const {spot} = input;\n    return {};\n  }\n')
            padded += "  // padding\n" * (200 - len(padded.splitlines())) + "}\n"
            body = lambda n: "".join(f"    const v{i} = {i};\n" for i in range(n))
            internal = ('import QtQuick\n\n// A broken internal file.\nQtObject {\n'
                        f'  function long() {{\n{body(59)}  }}\n\n  function atLimit() {{\n{body(58)}  }}\n\n'
                        '  function once() {\n    /* is it open? first? "rule": "oldRule" */\n    const s = "x ? y : z ? w /*";\n'
                        '    return a?.b ?? (c ? d : e);\n  }\n\n  function twice() {\n    return a ? b : c ? d : e;\n  }\n\n'
                        '  /* end */\n\n'
                        '  readonly property var cells: [{"when": {"kind": "a"}, "then": 1, "why": "a cell"}]\n\n'
                        '  readonly property var order: [\n    {"when": "isFirst", "then": 0, "why": "no id"},\n    {"id": "first", "when": "isFirst", "then": 1, "why": "a rule"},\n'
                        '    {"id": "first", "when": "isFirst", "then": 2, "why": "a rule again"},\n'
                        '    {"id": "noWhy", "when": "isFirst", "then": 3},\n'
                        '    {"id": "rest", "when": "isFirst", "then": 4, "why": "the rest"}\n  ]\n\n'
                        '  function isFirst(input) {\n    return true;\n  }\n\n'
                        '  readonly property var ranks: [{"name": "a", "rank": Math.max(1, 2), "why": "a rank"}]\n\n'
                        '  readonly property var idRanks: [{"name": "a", "rank": 1, "why": "a rank"}]\n\n'
                        '  function unnamed() {\n    return {"rule": "noSuchRule"};\n  }\n}\n')
            rules = (root / f"{m}/demo/DemoRules.qml").read_text().replace('["a", "b"]', '["a", "b", "c"]')
            sys.path.insert(0, str(SCRIPTS))
            import check_engines
            rows = check_engines._load_rows(root / "tests/demo/Rows.js")
            kept = [r for r in rows if r["call"] != "pick" and r["id"] != "DEMO-04" and r["call"] != "drawn"]
            kept += [{"id": "DEMO-20", "why": "a call that is no api key", "call": "nope", "input": {}, "expect": {"rule": "kindA"}},
                     {"id": "DEMO-21", "why": "a row with args", "call": "drawn", "args": [{}], "expect": {"rule": "kindA"}}]
            files = [
                (f"{m}/demo/DemoEngine.qml", padded), (f"{m}/demo/DemoInternal.qml", internal), (f"{m}/demo/DemoRules.qml", rules),
                (f"{m}/demo/DemoKit.qml", qml('property int size: 1\n  property var axes: ({"kind": [["a"]]})\n  property var grid: []')),
                (f"{m}/DemoFlat.qml", qml('property var ranks: [{"name": "a", "rank": 1}]')),
                (f"{m}/lone/LoneEngine.qml", 'pragma Singleton\nimport QtQuick\n\n// A facade whose api is no literal.\nQtObject {\n  id: root\n'
                 '  readonly property var api: ({"model": root.x})\n}\n'),
                ("qml/components/DemoReader.qml", "import QtQuick\n// A fixture.\nItem {\n  function read() { DemoRules.rows; DemoEngine.model({}); }\n"
                 "  function draw() { return DemoKit.size; }\n}\n"),
                ("qml/services/DemoOwner.qml", "import QtQuick\n// A fixture.\nItem {\n  function run() { DemoEngine.model({}); DemoEngine.solve({}); }\n"
                 "  function draw() { DemoEngine.drawn({}); }\n}\n"),
                ("qml/components/DemoItem.qml", "import QtQuick\n// A fixture.\nItem {\n  function size() { return DemoKit.size; }\n"
                 "  function kindOf() { return demoKindOf; }\n}\n"),
                ("qml/components/DemoPlugin.qml", "import QtQuick\n// A fixture.\nItem {\n  function hook() { DemoEngine.pick({}); }\n}\n"),
                ("qml/components/DemoStyleName.qml", "import QtQuick\n// A fixture.\nItem {\n  function boxed() { return barConfig.look.style === \"filled\"; }\n}\n"),
                ("qml/components/DemoSavedStyle.qml", "import QtQuick\n// A fixture.\nItem {\n  function boxed() { return values.widgetStyle !== \"plain\"; }\n}\n"),
                ("tests/demo/Rows.js", ".pragma library\n// The demo rows.\nvar rows = " + json.dumps(kept) + ";\n"),
                ("tests/sink/Rows.js", "var rows = [{"),
            ]
            code, out = run_check(root, "check_engines.py", "--base", base, files=files)
        self.assertEqual(code, 1)
        end = ": not in the baseline"
        self.assertEqual(missed(out, [line + end for line in [
            "qml/components/DemoReader.qml: facade-only read:DemoRules", "qml/components/DemoReader.qml: facade-only read:DemoEngine.model",
            "qml/components/DemoReader.qml: facade-only draw:DemoKit", "qml/components/DemoPlugin.qml: facade-only hook:DemoEngine.pick",
            "qml/services/DemoOwner.qml: facade-only draw:DemoEngine.drawn",
            f"{m}/demo/DemoEngine.qml: api api:not first", f"{m}/demo/DemoEngine.qml: api stray:no api entry",
            f"{m}/demo/DemoEngine.qml: api api.pick:in", f"{m}/demo/DemoEngine.qml: api api.other:unfed", f"{m}/demo/DemoEngine.qml: api api.drawn:DemoRules.nothing",
            f"{m}/demo/DemoEngine.qml: shape api.solve:now", f"{m}/demo/DemoEngine.qml: shape api.model:needs config|state",
            f"{m}/demo/DemoEngine.qml: shape api.other:not a stage", f"{m}/demo/DemoEngine.qml: shape drawn:form", f"{m}/demo/DemoEngine.qml: shape other:form",
            f"{m}/demo/DemoEngine.qml: shape DemoEngine:lines", f"{m}/lone/LoneEngine.qml: api api:not literal",
            f"{m}/demo/DemoInternal.qml: shape long:lines", f"{m}/demo/DemoInternal.qml: shape twice:ternary",
            f"{m}/demo/DemoInternal.qml: tables cells:#1 bad row", f"{m}/demo/DemoInternal.qml: tables order:#1 bad row",
            f"{m}/demo/DemoInternal.qml: tables cells:no axes", f"{m}/demo/DemoInternal.qml: tables order:first duplicate",
            f"{m}/demo/DemoInternal.qml: tables order:noWhy no why", f"{m}/demo/DemoInternal.qml: tables order:no catch-all",
            f"{m}/demo/DemoInternal.qml: tables ranks:not literal", f"{m}/demo/DemoInternal.qml: tables unnamed:rule noSuchRule",
            f"{m}/demo/DemoRules.qml: tables rows:kind=c uncovered",
            "scripts/engines.json: tables demo.tables:DemoRules.gone", "scripts/engines.json: tables sink.tables:not an object",
            "scripts/engines.json: tables demo.tables:DemoInternal.idRanks", f"{m}/demo/DemoKit.qml: tables grid:axes not literal",
            f"{m}/demo/DemoEngine.qml: shape api.drawnX:['x']",
            f"{m}/DemoFlat.qml: tables ranks:a no why", "qml/components/DemoItem.qml: alone kindOf:demoKindOf",
            "qml/components/DemoStyleName.qml: alone boxed:look.style", "qml/components/DemoSavedStyle.qml: alone boxed:widgetStyle",
            "tests/demo/Rows.js: contract api.pick:no row", "tests/demo/Rows.js: contract rule.kindB:no row",
            "tests/demo/Rows.js: contract DEMO-20:call nope", "tests/demo/Rows.js: contract DEMO-21:args",
            "tests/sink/Rows.js: contract sink.rows:unreadable",
            "scripts/engines.json: edit-points lone.editPoints:not an object", "scripts/engines.json: alone lone.alone:not a list",
            "scripts/engines.json: edit-points demo.editPoints.consumer:DemoGone",
            "scripts/engines.json: edit-points demo.editPoints.rule:DemoRules.nope",
            "scripts/engines.json: doc lone.doc:docs/dev/core/gone.md"]]), [], out)
        lines = out.splitlines()
        for absent in ("once:", "oldRule", "atLimit:lines", "api api.solve:in", "api api.drawn:in", "dag api:", "api.drawn:no row",
                       "DemoItem.qml: facade-only", "#1 duplicate", "Traceback", "api api.drawnX", "shape pick:form"):
            self.assertEqual([l for l in lines if absent in l], [], out)
        self.assertEqual(len([l for l in lines if "DEMO-21" in l]), 1, out)
        self.assertEqual([l for l in lines if "lone" in l and "contract" in l], [], out)

    def test_unused_only_path_fails(self):
        with tempfile.TemporaryDirectory() as tmp:
            root, base = demo_repo(tmp)
            rules = root / "qml/components/methods/demo/DemoRules.qml"
            rules.write_text(rules.read_text().replace("    const kind = demoKindOf;\n", ""))
            code, out = run_check(root, "check_engines.py", "--base", base)
        self.assertEqual(code, 1)
        unused = [l for l in out.splitlines() if "unused" in l]
        self.assertEqual(len(unused), 1, out)
        self.assertTrue(unused[0].startswith("scripts/engines.json: alone demo.alone:qml/components/methods/demo/DemoRules.qml unused: not in the baseline"), out)

    def test_chrome_alone_entries_fail(self):
        with tempfile.TemporaryDirectory() as tmp:
            root, base = fixture_repo(tmp, "tests", "docs")
            self.assertEqual(run_check(root, "check_engines.py", "--base", base), (0, "engines ok\n"))
            code, out = run_check(root, "check_engines.py", "--base", base, files=[
                ("qml/shell/Holed.qml", qml("Item {}\n    property var h: HoledItem")),
                ("qml/shell/Shadow.qml", qml("OutsideShadow {}")),
                ("qml/shell/Copy.qml", qml("HoledCopy {}")),
                ("qml/services/ui/Clear.qml", qml("property bool b: Appearance.translucent")),
                ("qml/shell/Comment.qml", qml("// HoledCopy {}\n    Item {}"))])
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, [
            "qml/shell/Holed.qml: alone", "qml/shell/Shadow.qml: alone", "qml/shell/Copy.qml: alone",
            "qml/services/ui/Clear.qml: alone"]), [], out)
        self.assertEqual([l for l in out.splitlines() if "Comment.qml" in l], [], out)

    @staticmethod
    def break_shapes(data):
        data["demo"]["kits"] = ["DemoKit"]
        data["demo"]["tables"].update({"DemoRules.gone": {"kind": "cell"}, "DemoInternal.cells": {"kind": "cell"},
                                       "DemoInternal.order": {"kind": "ordered"}, "DemoInternal.ranks": {"kind": "rank"},
                                       "DemoInternal.idRanks": {"kind": "rank", "id": ["a"]}, "DemoKit.grid": {"kind": "cell"}})
        data["demo"]["editPoints"]["consumer"] = "DemoGone"
        data["demo"]["editPoints"]["rule"] = ["DemoRules", "DemoRules.nope"]
        data["$flat"] = {"DemoFlat": {"prefix": "DEMOF", "tables": {"DemoFlat.ranks": {"kind": "rank"}}}}
        data["lone"] = {**data["sink"], "prefix": "DEMOL", "facade": "LoneEngine", "folder": "qml/components/methods/lone", "fedBy": {},
                        "tests": {"rows": "tests/lone/Rows.js"}, "doc": "docs/dev/core/gone.md",
                        "editPoints": [], "alone": {}}
        data["sink"]["tables"] = []


    def test_newly_internal_facade_hits_are_new(self):
        """A `facade-only` hit on a stem that became internal since the base (the helper listing dropped, the entry
        flat, or no manifest at all) is written and taken; one on a stem that was internal at the base is refused,
        and so is a hand-written entry for it."""
        reader = ("qml/components/DemoReader.qml", "import QtQuick\n// A fixture.\nItem {\n  function read() { return DemoInternal.box; }\n}\n")
        hit = "qml/components/DemoReader.qml: facade-only read:DemoInternal"
        baseline = "scripts/engines-baseline.json"
        manifest = "scripts/engines.json"

        def helper_at_base(root):
            demo_engine(root)
            edit_json(root / manifest, lambda d: d["demo"]["helpers"].append("DemoInternal"))

        def flat_at_base(root):
            demo_engine(root)

            def flatten(d):
                files = sorted(f.relative_to(root).as_posix() for f in (root / "qml/components/methods/demo").glob("*.qml"))
                d["demo"].update({"folder": "", "files": [*files, "qml/components/methods/DemoRoot.qml"]})
            edit_json(root / manifest, flatten)

        def no_manifest_at_base(root):
            demo_engine(root)
            (root / manifest).unlink()

        def restore(root):
            demo_engine(root)

        def head_helper(root):
            edit_json(root / manifest, lambda d: d["demo"]["helpers"].remove("DemoInternal"))
        for plant, head in ((demo_engine, None), (helper_at_base, head_helper), (flat_at_base, restore),
                            (no_manifest_at_base, restore)):
            with tempfile.TemporaryDirectory() as tmp:
                root, base = fixture_repo(tmp, plant=plant)
                if head:
                    head(root)
                write(root, *reader)
                code, out = run_check(root, "check_engines.py", "--base", base, "--update-baseline")
                self.assertEqual(code, 0, out)
                data = json.loads((root / baseline).read_text())
                code, out = run_check(root, "check_engines.py", "--base", base)
                if head:
                    self.assertEqual(data[reader[0]], {"facade-only": ["read:DemoInternal"]})
                    self.assertEqual((code, out), (0, "engines ok\n"))
                    continue
                self.assertNotIn(reader[0], data)
                self.assertEqual(code, 1, out)
                self.assertIn(f"{hit}: not in the baseline", out)
        with tempfile.TemporaryDirectory() as tmp:
            root, base = fixture_repo(tmp, plant=demo_engine)
            write(root, *reader)
            (root / baseline).write_text(json.dumps({reader[0]: {"facade-only": ["read:DemoInternal"]}}))
            code, out = run_check(root, "check_engines.py", "--base", base)
            self.assertEqual(code, 1, out)
            self.assertIn(f"{hit}: added to the baseline since {base}", out)


class CheckNames(unittest.TestCase):
    """scripts/check_names.py on a git copy of the tree: each identifier rule fails on its fixture file with its
    statement printed once, a names-exceptions.json entry silences what it names, and a stale one fails."""

    @staticmethod
    def named(body):
        return f"import QtQuick\n// A fixture.\nItem {{\n{body}\n}}\n"

    def test_each_rule_fails(self):
        with tempfile.TemporaryDirectory() as tmp:
            root, base = demo_repo(tmp)
            c = "qml/components"
            files = [
                (f"{c}/NameBool.qml", self.named("  property bool isVisibleNow: true\n  property bool isColor: true")),
                (f"{c}/NameSide.qml", self.named('  property bool joinStart: true\n  property bool atStart: true\n  property bool canStart: true\n  readonly property var fillet: ({"filletStart": true, "filletOpen": true, "atStart": false})')),
                (f"{c}/NameGetter.qml", self.named("  function iconFor(name) { return 1; }\n  function iconOf(name) { return 2; }\n  function shapeOf(name) { return 3; }\n"
                                                    "  function _screenAt(i) { return 4; }\n  function screenOf(i) { return 5; }")),
                (f"{c}/NameSignal.qml", self.named("  property int selection: 0\n  signal togglePowerMenu()\n  signal showRequested()\n"
                                                   "  signal closed()\n  signal saveRefused()\n  signal selectionChanged(var value)\n  signal stateChanged(var value)")),
                (f"{c}/NameHandler.qml", self.named('  property string onAdd: "card"')),
                (f"{c}/NameCallback.qml", self.named("  function fetch(url, callback) { return url; }")),
                (f"{c}/NameUnit.qml", self.named("  property int delayMs: 5\n  property real part: width / 100\n  property real kilo: width / 1000\n  property real r: Math.round(width * 100) / 100")),
                (f"{c}/NameCollection.qml", self.named("  property var idList: []\n  property int itemLength: 0\n  property bool showList: false\n  property var items: []")),
                (f"{c}/NameShort.qml", self.named("  function outline(o, w, h) { return o; }\n  function px(n) { return n; }\n  function find(id) { return id; }\n  function _inner(o) { return o; }\n  function at(i, j) { return i; }")),
                (f"{c}/NameAcronym.qml", self.named("  property string authURL: \"\"\n  property real OSDTile: 0\n  property string authUrl: \"\"")),
                (f"{c}/NameSpelling.qml", self.named("  property real centreX: 0\n  property real accentRest: 0\n  signal picked(colourName: string)")),
                (f"{c}/NameRetired.qml", self.named("  property var opts: null\n  property var other: thing.ctx\n  property var folded: SectionFolds.isOpen(a, b)\n  property var okay: ctx\n  property var d: schema.definitions.Bar")),
                (f"{c}/methods/NameKeys.qml", self.named('  function span(first, second) { return {"lo": first, hi: second, "start": first, extent: 1, end: second}; }\n  function four(first, second, third, fourth) { return first; }')),
                (f"{c}/methods/demo/NameArgs.qml", self.named("  function five(first, second, third, fourth, fifth) { return first; }\n  function _five(first, second, third, fourth, fifth) { return first; }")),
                (f"{c}/DemoAdapter.qml", self.named("  readonly property real pillClearance: placement.attachClearance\n  readonly property real demoSolved: DemoEngine.solved\n  readonly property real demoRan: DemoOwner.ran\n"
                                                      "  property real heldClearance: placement.attachClearance\n  readonly property real attachClearance: placement.attachClearance\n"
                                                      "  readonly property real sum: placement.a + 1\n  readonly property real scale: 1.0\n  readonly property int textFormat: Text.AutoText\n"
                                                      "  default property alias content: inner.data\n  Item { id: inner }\n"
                                                      "  readonly property real corner: Appearance.borderRadius\n  readonly property var focused: ToplevelManager.activeToplevel\n"
                                                      "  readonly property bool pointerHovered: area.hovered\n  MouseArea { id: area }")),
                (f"{c}/NameTimer.qml", self.named("  property Timer _timer: Timer {}\n  property Timer doneTimeout: Timer {}\n  Timer { id: closeDelay }\n  Timer { id: openSoon }\n  Timer { id: pollTick }")),
                (f"{c}/NameTimerRoot.qml", "import QtQuick\n// A fixture.\nTimer {\n  id: root\n}\n"),
                ("tests/demo/Banner.js", "// A fixture.\n// ---- Hit ----\n// -- Quiet --\n"),
                (f"{c}/NameBanner.qml", "import QtQuick\n// A fixture.\n// ==== Public ====\n// -- Public --\nItem {\n  // ---- x\n  // ~~~ x\n  // a === b\n  // (\"~~~~\")\n}\n"),
            ]
            code, out = run_check(root, "check_names.py", "--base", base, files=files)
        self.assertEqual(code, 1)
        n = f"{c}/Name"
        self.assertEqual(missed(out, [
            f"{n}Bool.qml: bool-is-prefix isVisibleNow:isVisibleNow",
            f"{n}Side.qml: side-order joinStart:joinStart",
            f"{n}Side.qml: side-order fillet:filletStart",
            f"{n}Getter.qml: getter-pairs iconFor:iconFor",
            f"{n}Getter.qml: getter-pairs iconOf:iconOf",
            f"{n}Getter.qml: getter-pairs _screenAt:_screenAt",
            f"{n}Signal.qml: signal-shape togglePowerMenu:togglePowerMenu",
            f"{n}Signal.qml: signal-shape stateChanged:stateChanged",
            f"{n}Handler.qml: handler-shaped-property onAdd:onAdd",
            f"{n}Callback.qml: callback-param fetch:callback",
            f"{n}Unit.qml: unit-suffix delayMs:delayMs",
            f"{n}Unit.qml: unit-suffix part:/ 100",
            f"{n}Collection.qml: collection-suffix idList:idList",
            f"{n}Short.qml: short-params outline:o",
            f"{n}Short.qml: short-params outline:w",
            f"{n}Short.qml: short-params outline:h",
            f"{n}Acronym.qml: acronym-case authURL:URL",
            f"{n}Spelling.qml: spelling centreX:centreX",
            f"{n}Spelling.qml: spelling picked:colourName",
            f"{n}Retired.qml: retired opts:opts",
            f"{n}Retired.qml: retired other:ctx",
            f"{n}Retired.qml: retired folded:SectionFolds.isOpen",
            f"{c}/methods/NameKeys.qml: object-keys span:lo",
            f"{c}/methods/NameKeys.qml: object-keys span:hi",
            f"{c}/methods/NameKeys.qml: object-keys span:extent",
            f"{c}/methods/demo/NameArgs.qml: positional-args five:five",
            f"{c}/DemoAdapter.qml: forward-rename pillClearance:pillClearance",
            f"{c}/DemoAdapter.qml: forward-rename demoSolved:demoSolved",
            f"{c}/DemoAdapter.qml: forward-rename demoRan:demoRan",
            "tests/demo/Banner.js: banner-style Banner:----",
            f"{n}Timer.qml: timer-name _timer:_timer",
            f"{n}Timer.qml: timer-name NameTimer:closeDelay",
            f"{n}Banner.qml: banner-style NameBanner:====",
            f"{n}Banner.qml: banner-style NameBanner:----",
            f"{n}Banner.qml: banner-style NameBanner:~~~",
        ]), [], out)
        lines = out.splitlines()
        self.assertEqual([l for l in lines if "DemoAdapter.qml: forward-rename" in l and any(q in l for q in ("scale", "textFormat", "heldClearance", "attachClearance", "sum", "content", "corner", "focused", "pointerHovered"))], [], out)
        self.assertEqual([l.split(": not in")[0] for l in lines if "Banner.js" in l], ["tests/demo/Banner.js: banner-style Banner:----"], out)
        for quiet in ("isColor", "filletOpen", "shapeOf", "showRequested", "closed", "selectionChanged", "kilo", "items",
                      "px", "at:", "OSDTile", "authUrl", "okay", "atStart", "canStart", "saveRefused", "r:/ 100", "itemLength",
                      "showList", "find:", "_inner:", "accentRest", "d:Bar", "span:start", "span:end", "four:", "attachClearance",
                      "sum:", "doneTimeout", "openSoon", "pollTick", "Public --", "_five", "NameTimerRoot", "a === b", "~~~~"):
            self.assertEqual([l for l in lines if f"/Name" in l and quiet in l], [], quiet + "\n" + out)
        sys.path.insert(0, str(SCRIPTS))
        import check_names
        self.assertEqual(list(check_names.DETECTIONS), list(check_names.RULES))
        for rule, statement in check_names.RULES.items():
            self.assertEqual(lines.count(f"{rule}: {statement}"), 1, rule + "\n" + out)
        self.assertGreater(lines.index(f"retired: {check_names.RULES['retired']}"), max(i for i, l in enumerate(lines) if "/Name" in l), out)

    def test_type_key_site_is_its_file(self):
        with tempfile.TemporaryDirectory() as tmp:
            root, base = fixture_repo(tmp)
            code, out = run_check(root, "check_names.py", "--base", base, files=[
                ("qml/components/StyledContainer.qml", self.named("")),
                ("qml/components/UsesIt.qml", self.named("  StyledContainer {}"))])
        self.assertEqual(code, 1)
        self.assertIn("qml/components/StyledContainer.qml: retired StyledContainer:StyledContainer", out)
        self.assertNotIn("UsesIt.qml: retired", out)

    def test_exceptions(self):
        with tempfile.TemporaryDirectory() as tmp:
            root, base = fixture_repo(tmp)
            edit_json(root / "scripts/names-exceptions.json", lambda data: data.update({
                "centreX": {"rules": ["spelling"], "reason": "fixture"},
                "Foo.outline": {"rules": ["short-params"], "reason": "fixture"},
                "neverUsed": {"rules": ["spelling"], "reason": "fixture"},
                "qml/nowhere/*.qml": {"rules": ["retired"], "reason": "fixture"}}))
            c = "qml/components"
            code, out = run_check(root, "check_names.py", "--base", base, files=[
                (f"{c}/NameSpelling.qml", CheckNames.named("  property real centreX: 0\n  property real colourY: 0")),
                (f"{c}/Foo.qml", CheckNames.named("  function outline(o, w, h) { return o; }\n  function other(o) { return o; }"))])
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, [
            f"{c}/NameSpelling.qml: spelling colourY:colourY",
            f"{c}/Foo.qml: short-params other:o",
            "scripts/names-exceptions.json: neverUsed lists spelling, which no site of it hits",
            "scripts/names-exceptions.json: qml/nowhere/*.qml lists retired, which no file under it hits"]), [], out)
        self.assertEqual([l for l in out.splitlines() if "centreX" in l or "Foo.qml: short-params outline" in l or ": acronym-case OSD" in l
                          or "shell/Bar.qml: retired" in l], [], out)

    @staticmethod
    def baselined(root):
        """`Old.qml` with a `spelling` hit, listed in the baseline."""
        write(root, "qml/components/Old.qml", CheckNames.named("  property real centreX: 0"))
        edit_json(root / "scripts/names-baseline.json", lambda data: data.update(
            {"qml/components/Old.qml": {"spelling": ["centreX:centreX"]}}))

    def test_baseline(self):
        with tempfile.TemporaryDirectory() as tmp:
            root, base = fixture_repo(tmp, plant=self.baselined)
            code, out = run_check(root, "check_names.py", "--base", base)
            self.assertEqual((code, out), (0, "names ok\n"))
            code, out = run_check(root, "check_names.py", "--base", base, files=[
                ("qml/components/New.qml", self.named("  property real colourY: 0"))])
            self.assertEqual(code, 1)
            self.assertEqual(missed(out, ["qml/components/New.qml: spelling colourY:colourY: not in the baseline"]), [], out)
            (root / "qml/components/New.qml").unlink()
            code, out = run_check(root, "check_names.py", "--base", base, files=[
                ("qml/components/Old.qml", self.named("  property real centerX: 0"))])
            self.assertEqual(code, 1)
            self.assertIn("qml/components/Old.qml: spelling centreX:centreX: fixed, still baselined", out)
            write(root, "qml/components/Old.qml", self.named("  property real centreX: 0"))
            edit_json(root / "scripts/names-baseline.json", lambda data: data.update(
                {"qml/components/Other.qml": {"spelling": ["centreY:centreY"]}}))
            code, out = run_check(root, "check_names.py", "--base", base, files=[
                ("qml/components/Other.qml", self.named("  property real centreY: 0"))])
            self.assertEqual(code, 1)
            self.assertIn("qml/components/Other.qml: spelling centreY:centreY: added to the baseline since", out)

    def test_new_rule_entries_and_update(self):
        def without_spelling(root):
            self.baselined(root)
            path = root / "scripts/check_names.py"
            path.write_text("".join(l for l in path.read_text().splitlines(keepends=True) if not l.startswith('    "spelling": "')))
        with tempfile.TemporaryDirectory() as tmp:
            root, base = fixture_repo(tmp, plant=without_spelling)
            shutil.copy2(ROOT / "scripts/check_names.py", root / "scripts/check_names.py")
            write(root, "qml/components/Other.qml", self.named("  property real centreY: 0"))
            code, out = run_check(root, "check_names.py", "--base", base, "--update-baseline")
            self.assertEqual(code, 0, out)
            data = json.loads((root / "scripts/names-baseline.json").read_text())
            self.assertEqual(data["qml/components/Other.qml"], {"spelling": ["centreY:centreY"]})
            self.assertTrue(all(isinstance(syms, list) and all(isinstance(x, str) for x in syms)
                                for rules in data.values() for syms in rules.values()), data)
            code, out = run_check(root, "check_names.py", "--base", base)
            self.assertEqual((code, out), (0, "names ok\n"))

    def test_a_new_engines_forwards_are_new(self):
        adapter = "qml/components/DemoAdapter.qml"
        forwards = self.named("  readonly property real near: shape.reachNear\n  property real centreY: 0")

        def add_demo(root):
            edit_json(root / "scripts/engines.json", lambda d: d.update({"demo": demo_entry()}))
        for planted in (False, True):
            with tempfile.TemporaryDirectory() as tmp:
                root, base = fixture_repo(tmp, plant=add_demo if planted else None)
                if not planted:
                    add_demo(root)
                write(root, adapter, forwards)
                code, out = run_check(root, "check_names.py", "--base", base, "--update-baseline")
                self.assertEqual(code, 0, out)
                data = json.loads((root / "scripts/names-baseline.json").read_text())
                if planted:
                    self.assertNotIn(adapter, data)
                    edit_json(root / "scripts/names-baseline.json", lambda d: d.update({adapter: {"forward-rename": ["near:near"]}}))
                    code, out = run_check(root, "check_names.py", "--base", base)
                    self.assertEqual(code, 1, out)
                    self.assertIn(f"{adapter}: forward-rename near:near: added to the baseline since {base}", out)
                    continue
                self.assertEqual(data[adapter], {"forward-rename": ["near:near"]})
                code, out = run_check(root, "check_names.py", "--base", base)
                self.assertEqual(code, 1, out)
                lines = [l for l in out.splitlines() if "DemoAdapter.qml" in l]
                self.assertEqual(len(lines), 1, out)
                self.assertIn("spelling centreY:centreY: not in the baseline", lines[0])

    def test_a_file_moved_into_a_forwarder_is_new(self):
        outside, adapter, item = "qml/components/Outside.qml", "qml/components/DemoAdapter.qml", "qml/components/DemoItem.qml"
        forwards = self.named("  readonly property real near: shape.reachNear")
        for source, moved in ((outside, True), (adapter, True), (item, False)):
            def plant(root):
                edit_json(root / "scripts/engines.json", lambda d: d.update({"demo": demo_entry()}))
                if moved:
                    write(root, source, forwards)
            with tempfile.TemporaryDirectory() as tmp:
                root, base = fixture_repo(tmp, plant=plant)
                if moved:
                    git(root, tmp, "mv", source, item)
                else:
                    write(root, item, forwards)
                code, out = run_check(root, "check_names.py", "--base", base, "--update-baseline")
                self.assertEqual(code, 0, out)
                data = json.loads((root / "scripts/names-baseline.json").read_text())
                code, out = run_check(root, "check_names.py", "--base", base)
                if source == outside:
                    self.assertEqual(data[item], {"forward-rename": ["near:near"]})
                    self.assertEqual((code, out), (0, "names ok\n"))
                    continue
                self.assertNotIn(item, data)
                self.assertEqual(code, 1, out)
                self.assertIn(f"{item}: forward-rename near:near: not in the baseline", out)

    def test_files_reports_only_the_named_files(self):
        with tempfile.TemporaryDirectory() as tmp:
            root, base = fixture_repo(tmp, plant=self.baselined)
            edit_json(root / "scripts/names-exceptions.json", lambda data: data.update(
                {"neverUsed": {"rules": ["spelling"], "reason": "fixture"}}))
            write(root, "qml/components/Old.qml", self.named("  property real centerX: 0"))
            code, out = run_check(root, "check_names.py", "--base", base, "--files", "qml/components/New.qml", files=[
                ("qml/components/New.qml", self.named("  property real colourY: 0"))])
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, ["qml/components/New.qml: spelling colourY:colourY"]), [], out)
        self.assertNotIn("Old.qml", out)
        self.assertEqual([l for l in out.splitlines() if l.startswith("scripts/names-exceptions.json")], [], out)

    def test_moved_names_have_no_site(self):
        sys.path.insert(0, str(SCRIPTS))
        import check_names
        moved = {"StyledContainer", "IconConfig", "PopoutConfig", "EdgeMenusConfig", "EdgeMenuManager", "EdgeMenuEditor",
                 "EdgeMenuBody", "EdgeMenuSync", "StyledRectButton"}
        self.assertEqual(check_names.retired_sites() & moved, set())
        self.assertNotIn("Bar", check_names.retired_sites())

    @staticmethod
    def misnamed_scripts(scripts):
        """The files under `scripts` that break its naming: a `.py` named `generate_*`, a `.sh` not snake_case,
        a `.json` directly in it not kebab-case."""
        bad = [p for p in scripts.rglob("*.py") if p.name.startswith("generate_")]
        bad += [p for p in scripts.rglob("*.sh") if not re.fullmatch(r"[a-z0-9_]+\.sh", p.name)]
        bad += [p for p in scripts.glob("*.json") if not re.fullmatch(r"[a-z0-9-]+\.json", p.name)]
        return sorted(str(p.relative_to(scripts)) for p in bad)

    def test_scripts_folder_names(self):
        self.assertEqual(self.misnamed_scripts(SCRIPTS), [])
        with tempfile.TemporaryDirectory() as tmp:
            scripts = Path(tmp) / "scripts"
            (scripts / "dev").mkdir(parents=True)
            for name in ("generate_x.py", "dev/a-b.sh", "My_Exceptions.json", "ok_name.sh", "ok-name.json"):
                (scripts / name).write_text("")
            self.assertEqual(self.misnamed_scripts(scripts), ["My_Exceptions.json", "dev/a-b.sh", "generate_x.py"])


class CheckPatterns(unittest.TestCase):
    """scripts/check_patterns.py on a git copy of the tree (the real manifest's paths copied, its committed baseline
    with it): each manifest rule fails on what a case plants, a patterns-exceptions.json entry silences what it names,
    and the baseline only shrinks."""

    PATHS = ("docs/dev", "docs/recipes", "tests", "tests-layout", "backend/internal/daemon", "backend/internal/rpc", ".claude/skills")
    FOO = "qml/services/ui/FooManager.qml"

    def run_patterns(self, plant=None, files=()):
        """The check run on a fixture (`plant(root)` after the commit); (exit code, output, the base commit)."""
        with tempfile.TemporaryDirectory() as tmp:
            root, base = fixture_repo(tmp, *self.PATHS)
            if plant:
                plant(root)
            code, out = run_check(root, "check_patterns.py", "--base", base, files=files)
            return code, out, base

    def test_live_tree_passes(self):
        code, out, _ = self.run_patterns()
        self.assertEqual((code, out), (0, "patterns ok\n"))

    def test_placed(self):
        def plant(root):
            write(root, "qml/shell/Dup.qml", qml())
            edit_json(root / "scripts/patterns.json", lambda d: (d["reader"]["members"].append("qml/shell/Dup.qml"),
                                                d["form"]["members"].append("qml/shell/Dup.qml"),
                                                d["topic-service"]["members"].append("qml/services/ui/Nope.qml"),
                                                d["reader"]["members"].append("qml/config")))
        code, out, _ = self.run_patterns(plant=plant, files=[(self.FOO, qml())])
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, [
            f"{self.FOO}: placed FooManager:no pattern",
            "qml/shell/Dup.qml: placed Dup:form,reader",
            "scripts/patterns.json: placed topic-service.members:qml/services/ui/Nope.qml",
            "scripts/patterns.json: placed reader.members:qml/config",
            "placed: a `.qml` file under a `$roots` folder"]), [], out)
        self.assertNotIn("qml/shell.qml: placed", out)

    def test_layering(self):
        with tempfile.TemporaryDirectory() as tmp:
            root, base = fixture_repo(tmp, *self.PATHS)
            cfg = [("qml/config/X.qml", "import QtQuick\nimport qs.services.ui\n// A fixture.\nQtObject {}\n")]
            code, out = run_check(root, "check_patterns.py", "--base", base, files=cfg)
            self.assertEqual(code, 1)
            self.assertEqual([l for l in out.splitlines() if "layering" in l and l.startswith("qml/")],
                             ["qml/config/X.qml: layering X:qs.services.ui: not in the baseline (fix it, or add an exception with its reason to patterns-exceptions.json)",
                              "qml/config/X.qml: layering cycle:qs.services.ui: not in the baseline (fix it, or add an exception with its reason to patterns-exceptions.json)"], out)
            (root / "qml/config/X.qml").unlink()
            code, out = run_check(root, "check_patterns.py", "--base", base, files=[
                ("qml/config/X.qml", qml("property var c: ConfigManager.config", "import qs.services.core")),
                ("qml/services/apps/Y.qml", qml("property int n: 1", "import qs.services.session"))])
            self.assertNotIn("layering", out)
            for path in ("qml/config/X.qml", "qml/services/apps/Y.qml"):
                (root / path).unlink()
            cycle = [("qml/components/xa/A.qml", qml("B {}", "import qs.components.xb")),
                     ("qml/components/xb/B.qml", qml("A {}", "import qs.components.xa")),
                     ("qml/components/xa/C.qml", qml("property int n: 1", "import qs.components.xb"))]
            code, out = run_check(root, "check_patterns.py", "--base", base, files=cycle)
            self.assertEqual(code, 1)
            self.assertEqual(missed(out, ["qml/components/xa/A.qml: layering cycle:B: ", "qml/components/xb/B.qml: layering cycle:A: ",
                                          "qml/components/xa/C.qml: layering cycle:qs.components.xb: "]), [], out)
            self.assertNotIn("A.qml: layering cycle:qs", out)

    def test_layering_move(self):
        with tempfile.TemporaryDirectory() as tmp:
            def plant(root):
                write(root, "qml/components/xa/A.qml", qml("B {}", "import qs.components.xb"))
                write(root, "qml/components/xb/B.qml", qml("A {}", "import qs.components.xa"))
                edit_json(root / "scripts/patterns-baseline.json", lambda d: d.update({
                    "qml/components/xa/A.qml": {"layering": ["cycle:B"]}, "qml/components/xb/B.qml": {"layering": ["cycle:A"]}}))
            root, base = fixture_repo(tmp, *self.PATHS, plant=plant)
            git(root, tmp, "mv", "qml/components/xb", "qml/components/xc")
            write(root, "qml/components/xa/A.qml", qml("B {}", "import qs.components.xc"))
            write(root, "qml/components/xc/B.qml", qml("A {}", "import qs.components.xa"))
            code, out = run_check(root, "check_patterns.py", "--base", base, "--update-baseline")
            self.assertEqual(code, 0, out)
            code, out = run_check(root, "check_patterns.py", "--base", base)
            data = json.loads((root / "scripts/patterns-baseline.json").read_text())
        self.assertEqual((code, out), (0, "patterns ok\n"))
        self.assertEqual(data["qml/components/xc/B.qml"], {"layering": ["cycle:A"]})
        self.assertEqual(data["qml/components/xa/A.qml"], {"layering": ["cycle:B"]})
        self.assertNotIn("qml/components/xb/B.qml", data)

    def test_engine_trace(self):
        owned, traced = "qml/services/ui/OwnedManager.qml", "qml/services/ui/TracedManager.qml"

        def plant(root):
            edit_json(root / "scripts/patterns.json", lambda d: d["topic-service"]["members"].extend([owned, traced]))
            edit_json(root / "scripts/engines.json", lambda d: d.update(demo=demo_entry(owners=[owned])))
        code, out, _ = self.run_patterns(plant=plant, files=[(path, qml("Component.onCompleted: EngineTrace.record(1)")) for path in (owned, traced)])
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, [f"{traced}: engine-trace TracedManager:EngineTrace.record"]), [], out)
        self.assertNotIn(owned, out)

    def test_piece_home(self):
        def users(*pieces):
            return [(f"{folder}/{name}User.qml", f"import QtQuick\n// A fixture.\nItem {{\n  {name} {{}}\n}}\n")
                    for name, folders in pieces for folder in folders]
        piece = qml()
        views, content = "qml/components/views/X", "qml/components/content/A"
        files = [(f"qml/components/{kind}.qml", piece) for kind in (
            "reusable/OnePiece", "reusable/TwoPiece", "reusable/StyledThing", "content/parts/FixRow", "content/parts/FixRows")]
        files += users(("OnePiece", [views]), ("TwoPiece", [views, content]), ("StyledThing", [views]), ("FixRow", [content]))
        files += [("qml/components/content/B/B.qml", "import QtQuick\n// A fixture.\nItem {\n  FixRows {}\n}\n"),
                  ("qml/components/content/C/C.qml", "import QtQuick\n// A fixture.\nItem {\n  FixRows {}\n}\n")]
        code, out, _ = self.run_patterns(files=files)
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, ["qml/components/reusable/OnePiece.qml: piece-home OnePiece:views",
                                      "qml/components/content/parts/FixRow.qml: piece-home FixRow:content/A",
                                      "piece-home: a piece in reusable/"]), [], out)
        for name in ("TwoPiece", "StyledThing", "FixRows"):
            self.assertNotIn(f"piece-home {name}", out)

        def plant(root):
            edit_json(root / "scripts/patterns-exceptions.json", lambda d: d.update({
                "qml/components/reusable/OnePiece.*": {"rules": ["piece-home"], "reason": "fixture"},
                "qml/components/reusable/Nowhere*": {"rules": ["piece-home"], "reason": "fixture"}}))
        code, out, _ = self.run_patterns(plant=plant, files=files)
        self.assertEqual(missed(out, ["scripts/patterns-exceptions.json: qml/components/reusable/Nowhere* lists piece-home, which no file under it hits"]), [], out)
        self.assertNotIn("piece-home OnePiece", out)

    def test_pressable(self):
        def area(inside, above=""):
            return f"import QtQuick\n// A fixture.\nItem {{\n{above}  MouseArea {{\n{inside}  }}\n}}\n"
        files = [("qml/components/x/Button.qml", area("    onClicked: go()\n")),
                 ("qml/components/x/Tagged.qml", area("    onClicked: go()\n", "  // not Pressable: drag surface\n\n")),
                 ("qml/components/x/Bare.qml", area("    onClicked: go()\n", "  // not Pressable:\n")),
                 ("qml/components/x/Nested.qml", area("    Item {\n      onPressed: go()\n    }\n")),
                 ("qml/components/x/Press.qml", "import QtQuick\n// A fixture.\nItem {\n  Pressable {\n    onClicked: go()\n  }\n}\n"),
                 ("qml/services/ui/Outside.qml", area("    onClicked: go()\n"))]
        code, out, _ = self.run_patterns(files=files)
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, ["qml/components/x/Button.qml: pressable Button:MouseArea",
                                      "qml/components/x/Bare.qml: pressable Bare:MouseArea",
                                      "pressable: a MouseArea with its own onClicked"]), [], out)
        for name in ("Tagged", "Nested", "Press", "Outside"):
            self.assertNotIn(f"{name}.qml: pressable", out)

    def test_drag_threshold(self):
        def view(body):
            return f"import QtQuick\n// A fixture.\nItem {{\n{body}}}\n"
        def plant(root):
            widget = root / "qml/config/Widget.qml"
            widget.write_text(widget.read_text().rstrip()[:-1] + "  property real threshold: 6\n}\n")
        files = [("qml/components/views/X/Drag.qml", view("  function press(mouse) {\n    if (Math.abs(dx) > 6)\n      return;\n  }\n")),
                 ("qml/components/views/X/Hyp.qml", view("  function press(mouse) {\n    return Math.hypot(mouse.x - start.x, mouse.y - start.y) <= 4;\n  }\n")),
                 ("qml/components/views/X/Named.qml", view("  function press(mouse) {\n    if (Math.abs(dx) > Widget.dragThreshold)\n      return;\n  }\n")),
                 ("qml/components/views/X/Other.qml", view("  function fits(a) {\n    return Math.abs(a.width - 1) < 1;\n  }\n")),
                 ("qml/components/views/X/Prop.qml", view("  property real threshold: 6\n"))]
        code, out, _ = self.run_patterns(plant=plant, files=files)
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, ["qml/components/views/X/Drag.qml: drag-threshold press:6",
                                      "qml/components/views/X/Hyp.qml: drag-threshold press:4",
                                      "qml/components/views/X/Prop.qml: drag-threshold threshold:6",
                                      "drag-threshold: a pointer delta compared"]), [], out)
        for name in ("Named", "Other"):
            self.assertNotIn(f"{name}.qml: drag-threshold", out)
        self.assertNotIn("Widget.qml: drag-threshold", out)

    def test_doc(self):
        code, out, _ = self.run_patterns(plant=lambda root: edit_json(
            root / "scripts/patterns.json", lambda d: d["topic-service"].update(doc="docs/dev/nowhere.md")))
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, ["scripts/patterns.json: doc topic-service.doc:docs/dev/nowhere.md"]), [], out)
        self.assertEqual(out.count("placed"), 0, out)

    def test_edit_points(self):
        def plant(root):
            for stem, member in (("a", "onlyInFirst"), ("b", "onlyInSecond")):
                write(root, f"qml/components/x{stem}/Same.qml", f"import QtQuick\n// A fixture.\nItem {{\n  property int {member}: 1\n}}\n")
            def change(d):
                d["topic-service"]["editPoints"].update(good="Same.onlyInSecond", bad="Same.nothing", gone="Nobody", path="docs/recipes/nope.md")
                d["registry"].update(recipe=".claude/skills/nope/SKILL.md", tests=["tests/nope.qml"])
                d["editor"]["rules"].append("acquire-shape")
                d["go-seam"]["prefix"] = "LY"
            edit_json(root / "scripts/patterns.json", change)
        code, out, _ = self.run_patterns(plant=plant)
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, [
            "scripts/patterns.json: edit-points topic-service.editPoints.bad:Same.nothing",
            "scripts/patterns.json: edit-points topic-service.editPoints.gone:Nobody",
            "scripts/patterns.json: edit-points topic-service.editPoints.path:docs/recipes/nope.md",
            "scripts/patterns.json: edit-points registry.recipe:.claude/skills/nope/SKILL.md",
            "scripts/patterns.json: edit-points registry.tests:tests/nope.qml",
            "scripts/patterns.json: editor.rules names acquire-shape, not a family rule",
            "scripts/patterns.json: prefix LY is used by go-seam and scripts/engines.json layer"]), [], out)
        self.assertNotIn("editPoints.good", out)

    def test_exceptions(self):
        def plant(root):
            edit_json(root / "scripts/patterns-exceptions.json", lambda d: d.update({
                "qml/services/ui/Foo*.qml": {"rules": ["placed"], "reason": "fixture"},
                "qml/nowhere/*.qml": {"rules": ["placed"], "reason": "fixture"}}))
        code, out, _ = self.run_patterns(plant=plant, files=[(self.FOO, qml())])
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, ["scripts/patterns-exceptions.json: qml/nowhere/*.qml lists placed, which no file under it hits"]), [], out)
        self.assertNotIn("FooManager", out)

    def test_baseline_only_shrinks(self):
        def plant(root):
            edit_json(root / "scripts/patterns-baseline.json", lambda d: d.update(
                {"qml/shell/Dup.qml": {"placed": ["Dup:form,reader"]}}))
            write(root, "qml/shell/Dup.qml", qml())
            edit_json(root / "scripts/patterns.json", lambda d: (d["reader"]["members"].append("qml/shell/Dup.qml"),
                                                d["form"]["members"].append("qml/shell/Dup.qml")))
        code, out, base = self.run_patterns(plant=plant)
        self.assertEqual(code, 1)
        self.assertIn(f"qml/shell/Dup.qml: placed Dup:form,reader: added to the baseline since {base}", out)

    def test_new_pattern_entries(self):
        def plant(root):
            edit_json(root / "scripts/patterns-baseline.json", lambda d: d.update(
                {"qml/shell/Dup.qml": {"placed": ["Dup:fresh,reader"]}}))
            write(root, "qml/shell/Dup.qml", qml())
            def change(d):
                d["fresh"] = dict(d["reader"], prefix="FR", members=["qml/shell/Dup.qml"])
                d["reader"]["members"].append("qml/shell/Dup.qml")
            edit_json(root / "scripts/patterns.json", change)
        with tempfile.TemporaryDirectory() as tmp:
            root, _ = fixture_repo(tmp, *self.PATHS)
            edit_json(root / "scripts/patterns.json", lambda d: d.pop("go-seam"))
            git(root, tmp, "commit", "-qam", "without go-seam")
            base = git(root, tmp, "rev-parse", "HEAD")
            shutil.copy2(ROOT / "scripts/patterns.json", root / "scripts/patterns.json")
            plant(root)
            code, out = run_check(root, "check_patterns.py", "--base", base)
            edit_json(root / "scripts/patterns-baseline.json", lambda d: d.pop("qml/shell/Dup.qml"))
            code2, _ = run_check(root, "check_patterns.py", "--base", base, "--update-baseline")
            data = json.loads((root / "scripts/patterns-baseline.json").read_text())
        self.assertEqual((code, out), (0, "patterns ok\n"))
        self.assertEqual(code2, 0)
        self.assertEqual(data["qml/shell/Dup.qml"], {"placed": ["Dup:fresh,reader"]})

    def test_update_baseline(self):
        foo = [(self.FOO, qml())]
        with tempfile.TemporaryDirectory() as tmp:
            root, _ = fixture_repo(tmp, *self.PATHS)
            script = root / "scripts/check_patterns.py"
            script.write_text("".join(l for l in script.read_text().splitlines(keepends=True) if not l.startswith('    "doc": "')))
            git(root, tmp, "commit", "-qam", "without doc")
            base = git(root, tmp, "rev-parse", "HEAD")
            shutil.copy2(ROOT / "scripts/check_patterns.py", script)
            edit_json(root / "scripts/patterns-baseline.json", lambda d: d.update({"qml/services/ui/Ghost.qml": {"placed": ["Ghost:no pattern"]}}))
            edit_json(root / "scripts/patterns.json", lambda d: d["topic-service"].update(doc="docs/dev/nowhere.md"))
            code, out = run_check(root, "check_patterns.py", "--base", base, "--update-baseline", files=foo)
            data = json.loads((root / "scripts/patterns-baseline.json").read_text())
            (root / self.FOO).unlink()
            code2, out2 = run_check(root, "check_patterns.py", "--base", base)
        self.assertEqual(code, 0, out)
        self.assertEqual((code2, out2), (0, "patterns ok\n"))
        self.assertEqual(data["scripts/patterns.json"], {"doc": ["topic-service.doc:docs/dev/nowhere.md"]})
        self.assertNotIn(self.FOO, data)
        self.assertNotIn("qml/services/ui/Ghost.qml", data)
        self.assertTrue(all(isinstance(s, list) and all(isinstance(x, str) for x in s) for r in data.values() for s in r.values()), data)


class GenDocsEngines(unittest.TestCase):
    """scripts/gen_docs.py renders the engine page from the manifest: the fixture engines' manifest page and an
    empty manifest's."""

    def generated(self, root, call="engine_pages"):
        """gen_docs.<call>() run in a child Python on the fixture copy: its JSON."""
        code = f"import json, sys; sys.path.insert(0, 'scripts'); import gen_docs; print(json.dumps(gen_docs.{call}()))"
        done = subprocess.run([sys.executable, "-c", code], cwd=root, capture_output=True, text=True, check=True)
        return json.loads(done.stdout)

    def test_no_engine(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = fixture_root(tmp)
            write(root, "scripts/engines.json", manifest_text())
            pages = self.generated(root)
            self.assertEqual(set(pages), {"docs/dev/generated/engine-manifest.md"})
            text = pages["docs/dev/generated/engine-manifest.md"]
            self.assertTrue(text.startswith("<!-- Generated by scripts/gen_docs.py"))
            self.assertIn("No engine is listed in `scripts/engines.json`.", text)
            self.assertIn("No seam is listed in `scripts/engines.json` `$seams`.", text)
            self.assertNotIn("## Graph", text)

    def test_fixture_engines(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = fixture_root(tmp)
            demo_engine(root)
            edit_json(root / "scripts/engines.json", lambda data: data["$flat"].update(
                {"DemoFlat": {"prefix": "DEMOF", "tables": {"DemoFlat.ranks": {"kind": "rank"}}}}))
            write(root, "qml/components/methods/DemoFlat.qml", qml('property var ranks: [{"name": "a", "rank": 1, "why": "a rank"}]'))
            pages = self.generated(root)
            out = "docs/dev/generated"
            self.assertEqual(set(pages), {f"{out}/engine-manifest.md"})
            text = pages[f"{out}/engine-manifest.md"]
            for part in ("`DemoEngine`", "### demo", "where a case goes: `DemoRules.rows`",
                         "where a tuning value goes: `DemoEngine.tuning`", "- `DemoRules.rows`: cell table of `demo`",
                         "- `DemoFlat.ranks`: rank table of `$flat.DemoFlat`"):
                self.assertIn(part, text)
            self.assertTrue(any(line.startswith("| `demo` |") for line in text.splitlines()))
            self.assertIn("## Seams", text)
            self.assertTrue(any(line.startswith("| `demoFeed` |") for line in text.splitlines()), text)
            self.assertIn("\n".join(["REST", "  demo.model ──> demo.solve", "  demo.solve ──> sink.model (demoFeed)",
                                     "  sink.model ──> sink.solve", "INTAKE", "  demo.model ⇢ demo.solve  demoSeeded",
                                     "DRAWN", "  demo.solve ──> demo.drawn"]), text)

    def test_files_and_pieces(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = fixture_root(tmp)
            write(root, "backend/internal/ghost/doc.go", "// Package ghost haunts things. More.\npackage ghost\n")
            write(root, "backend/internal/bare/bare.go", "package bare\n")
            write(root, "scripts/ghost.py", '"""Ghost script boos. More."""\n')
            write(root, "scripts/bare.py", "x = 1\n")
            write(root, "qml/shell.qml", "Item {\n}\n")
            write(root, "qml/greeter.qml", "Item {\n}\n")
            write(root, "scripts/ghost.sh", "#!/usr/bin/env bash\n# Ghost shell boos. More.\nset -e\n")
            write(root, "qml/components/reusable/GhostPiece.qml", "// Ghost piece one. Ghost piece two.\nItem {\n}\n")
            write(root, "qml/components/reusable/BarePiece.qml", "Item {\n}\n")
            files = self.generated(root, "files_page")
            for line in ("- `backend/internal/ghost/`: Package ghost haunts things.", "- `backend/internal/bare/`: (no purpose comment)",
                         "- `scripts/ghost.py`: Ghost script boos.", "- `scripts/ghost.sh`: Ghost shell boos.",
                         "- `scripts/bare.py`: (no purpose comment)"):
                self.assertIn(line, files.splitlines())
            pieces = self.generated(root, "shared_ui_pieces_page")
            intro, _, folders = pieces.partition("\n## ")
            self.assertIn("Pieces shared from other folders (bar bases, popout hosts, settings cards, `methods/` helpers) are in `files.md`", intro)
            reusable = folders.split("\n## ")[0]
            self.assertIn("- `GhostPiece.qml`: Ghost piece one. Ghost piece two.", reusable.splitlines())
            self.assertIn("- `BarePiece.qml`: (no purpose comment)", reusable.splitlines())


class CheckPackages(unittest.TestCase):
    """scripts/check_packages.py fails when install.sh, Packages.qml and the
    PKGBUILDs drift: (file, text replaced, its replacement, the message)."""

    EDITS = [
        ("install.sh", '"grim|grim|grim"', '"grim|grim|grimm"', "grim on fedora is 'grimm', Packages.qml says 'grim'"),
        ("install.sh", '"git|git|git"', '"git|git|git"\n  "ghost|ghost|ghost"\n  "odd|odd"', "no key 'ghost' (install.sh installs it)"),
        ("install.sh", None, None, "PACKAGES row 'odd|odd' isn't key|arch|fedora"),
        ("install.sh", '"Package update checks|checkupdates|"', '"Package update checks|checkupdates|"\n  "Haunting|phantom|"', "feature 'Haunting' uses 'phantom', which isn't in PACKAGES"),
        ("install.sh", "REQUIRED=(git ", "REQUIRED=(specter git ", "'specter' isn't in PACKAGES"),
        ("install.sh", '  "pactl|libpulse|pulseaudio-utils"\n', "", "no PACKAGES row for 'pactl' (Packages.qml has it)"),
        ("packaging/aur/axiom-shell/PKGBUILD", "depends=('quickshell", "depends=('extra' 'quickshell",
         "axiom-shell/PKGBUILD: depends ['curl', 'extra', 'quickshell'] aren't"),
        ("packaging/aur/axiom-shell-git/PKGBUILD", "'wlsunset: night light (niri)'", "'phantom: boo'",
         "axiom-shell-git/PKGBUILD: optdepends phantom, which no install.sh feature or compositor installs"),
        ("packaging/aur/axiom-shell-git/PKGBUILD", None, None, "axiom-shell-git/PKGBUILD: no optdepends for wlsunset"),
    ]

    def test_each_rule_fails(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = fixture_root(tmp, "install.sh", "qml/components/methods/Packages.qml", "packaging/aur")
            for path, old, new, _ in self.EDITS:
                if old:
                    text = (root / path).read_text()
                    self.assertIn(old, text)
                    (root / path).write_text(text.replace(old, new, 1))
            code, out = run_check(root, "check_packages.py")
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, [m for *_, m in self.EDITS]), [], out)


class CheckShaders(unittest.TestCase):
    """scripts/check_shaders.py fails when a shader's .qsb is stale or
    missing, or a .qsb or stamp has no source, in each of its folders."""

    SHADERS = ["qml/components/surfaces/wallpaper/shaders", "qml/components/hosts/chrome/shaders"]

    def test_clean(self):
        with tempfile.TemporaryDirectory() as tmp:
            code, out = run_check(fixture_root(tmp, *self.SHADERS), "check_shaders.py")
        self.assertEqual(code, 0, out)

    def test_composite_folder_is_checked(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = fixture_root(tmp, *self.SHADERS)
            frag = root / self.SHADERS[1] / "chrome-composite.frag"
            frag.write_text(frag.read_text() + "// edited\n")
            code, out = run_check(root, "check_shaders.py")
        self.assertEqual(code, 1)
        self.assertIn("chrome-composite.frag: changed since its .qsb was built", out)

    def test_each_rule_fails(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = fixture_root(tmp, *self.SHADERS)
            shaders = root / self.SHADERS[0]
            (shaders / "fade.frag").write_text((shaders / "fade.frag").read_text() + "// edited\n")
            (shaders / "wipe.frag.qsb").unlink()
            (shaders / "ghost.frag.qsb").write_bytes(b"x")
            (shaders / "stamps.txt").write_text((shaders / "stamps.txt").read_text() + "00  gone.frag\n")
            code, out = run_check(root, "check_shaders.py")
        self.assertEqual(code, 1)
        for message in ("fade.frag: changed since its .qsb was built", "wipe.frag: no wipe.frag.qsb",
                        "ghost.frag.qsb: no source ghost.frag", "a stamp for gone.frag"):
            self.assertIn(message, out)


class CheckIcons(unittest.TestCase):
    """scripts/check_icons.py finds icon names the font doesn't have, where
    a literal can be shown, and leaves other strings alone."""

    def test_finds_unknown_names(self):
        sys.path.insert(0, str(SCRIPTS))
        import check_icons
        qml = "\n".join([
            "Item {",
            '  icon: "wifi"',
            '  connectedIcon: on ? "shield_lock" : "shieldd_lock"',
            '  icon: ["ticker", "stacked"].includes(style) ? "bogus_one" : ""',
            '  icon: mode === "not_shown" ? "wifi" : "\uf001"',
            '  glyph: "nope_glyph" // not an icon: a test',
            "  StyledIcon {",
            '    text: "bogus_text"',
            "    Item {",
            '      text: "plain_text"',
            "    }",
            "  }",
            '  readonly property var _actionIcons: ({',
            '      "lock": "lock",',
            '      "x": "bogus_map"',
            "    })",
            '  text: "not_an_icon_context"',
            "}",
        ])
        with tempfile.TemporaryDirectory() as tmp:
            (Path(tmp) / "qml/components").mkdir(parents=True)
            (Path(tmp) / "qml/components/A.qml").write_text(qml)
            old_root, check_icons.ROOT, check_icons.errors = check_icons.ROOT, Path(tmp), []
            try:
                check_icons.check_qml({"wifi", "shield_lock", "lock"})
            finally:
                check_icons.ROOT = old_root
        self.assertEqual(check_icons.errors, [
            "error    qml/components/A.qml:3: no icon named 'shieldd_lock'",
            "error    qml/components/A.qml:4: no icon named 'bogus_one'",
            "error    qml/components/A.qml:8: no icon named 'bogus_text'",
            "error    qml/components/A.qml:15: no icon named 'bogus_map'",
        ])

    def test_the_tree_passes(self):
        done = subprocess.run([sys.executable, str(SCRIPTS / "check_icons.py")], capture_output=True, text=True)
        self.assertEqual(done.returncode, 0, done.stdout)


class CheckSizes(unittest.TestCase):
    """scripts/check_sizes.py finds sizes written as numbers outside the bars."""

    def test_finds_literal_sizes(self):
        sys.path.insert(0, str(SCRIPTS))
        from check_sizes import find_literals
        qml = "\n".join([
            "Item {",
            "  implicitWidth: 380",
            "  spacing: 2",
            "  border.width: 4",
            "  property int listMargin: 6",
            "  troughHeight: Widget.px(6)",
            "  height: Widget.height",
            "  Layout.preferredHeight: 24",
            "  opacity: 50",
            "  textSize: Appearance.fontSize - 2",
            "  iconSize: Appearance.fontSize * 2",
            "  pixelSize: Appearance.fontSizeBy(-2)",
            "  readonly property int pad: 18",
            "  readonly property real inset: 6",
            "  readonly property real endInset: Widget.px(6)",
            "}",
        ])
        self.assertEqual([(n, name) for n, name, _ in find_literals(qml)],
                         [(2, "implicitWidth"), (5, "listMargin"), (8, "Layout.preferredHeight"),
                          (10, "fontSize"), (13, "pad"), (14, "inset")])

    def test_finds_literals_in_expressions(self):
        sys.path.insert(0, str(SCRIPTS))
        from check_sizes import find_literals
        qml = "\n".join([
            "Item {",
            "  implicitHeight: Widget.height - 4",
            "  anchors.margins: -48",
            "  width: wide ? 8 : Widget.px(4)",
            "  radius: (root.height - 6) / 2",
            "  textSize: Appearance.fontSize * (stacked ? 4 : 3)",
            "  height: Math.max(1, root.width / Math.max(1, Math.min(count, 3)))",
            "  implicitHeight: root.grid.span(8) + Widget.px(12)",
            "  width: parent.width * 0.5 - 1",
            "  sourceSize: Qt.size(128, 128)",
            "  borderWidth: selected ? 3 : 2",
            "}",
        ])
        self.assertEqual([(n, value) for n, _, value in find_literals(qml)],
                         [(2, "4"), (3, "48"), (4, "8"), (5, "6")])


class CheckStyle(unittest.TestCase):
    """scripts/check_style.py: each rule on a fixture file, the waivers, the scope, every hit failing and the role check."""
    HEAD = "pragma ComponentBehavior: Bound\nimport QtQuick\nimport qs.config\n// A fixture.\n"
    UI = "qml/components/reusable/X.qml"
    STYLED = {"qml/components/reusable/StyledText.qml": HEAD + "Text {\n}\n",
              "qml/components/reusable/StyledLabel.qml": HEAD + "StyledText {\n}\n"}

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        (self.root / "scripts").mkdir()
        for name in ("check_style.py", "qml_modules.py"):
            shutil.copy(SCRIPTS / name, self.root / "scripts" / name)

    def put(self, files):
        for path, text in files.items():
            (self.root / path).parent.mkdir(parents=True, exist_ok=True)
            (self.root / path).write_text(text)

    def hits(self, body, path=None, extra=None):
        """The rule of every hit `--files` prints for a fixture file whose root block holds `body`."""
        path = path or self.UI
        files = {path: self.HEAD + "Item {\n" + body + "\n}\n"}
        files.update(extra or {})
        self.put(files)
        code, out = run_check(self.root, "check_style.py", "--files", path)
        self.assertEqual(code, 1 if out.strip() else 0, out)
        return [line.split(": ")[1].split(" ")[0] for line in out.splitlines() if line.startswith(path + ":")]

    def rule(self, body, rule, **kw):
        return self.hits(body, **kw).count(rule)

    def test_theme_read(self):
        self.assertEqual(self.rule("  color: Theme.accent", "theme-read"), 1)
        self.assertEqual(self.rule("  property var x: [Theme.baseColorNames, Theme.roles, Theme.name]", "theme-read"), 0)
        self.assertEqual(self.rule("  property string x: CursorThemeManager.xcursorTheme.startsWith('a')", "theme-read"), 0)
        self.assertEqual(self.rule("  property var x: [Theme.a, Theme.b]", "theme-read"), 2)

    def test_raw_color(self):
        for text in ("Qt.alpha(Style.text, 0.5)", "Qt.rgba(0, 0, 0, 1)", "Qt.lighter(Style.text)", '"#ff0000"', '"black"'):
            self.assertEqual(self.rule(f"  property var x: {text}", "raw-color"), 1, text)
        self.assertEqual(self.rule('  property var x: "transparent"', "raw-color"), 0)

    def test_fractional_opacity(self):
        self.assertEqual(self.rule("  opacity: 0.5", "fractional-opacity"), 1)
        self.assertEqual(self.rule("  inkOpacity: x ? 0.6 : 1", "fractional-opacity"), 1)
        self.assertEqual(self.rule("  property real fillOpacity: .45", "fractional-opacity"), 1)
        self.assertEqual(self.rule("  opacity: x ? 0 : 1", "fractional-opacity"), 0)
        self.assertEqual(self.rule('  NumberAnimation { property: "opacity"; to: 0.35 }', "fractional-opacity"), 1)
        self.assertEqual(self.rule("  NumberAnimation on opacity { from: 0; to: 1 }", "fractional-opacity"), 0)

    def test_text_size(self):
        self.assertEqual(self.rule("  textSize: Appearance.fontSizeBy(2)", "text-size"), 1)
        self.assertEqual(self.rule("  textSize: Appearance.fontSize", "text-size"), 1)
        self.assertEqual(self.rule("  textSize: 14", "text-size"), 1)
        self.assertEqual(self.rule("  textSize: Style.iconSm", "text-size"), 0)
        self.assertEqual(self.rule("  font.pixelSize: Appearance.fontSizeLarge", "text-size"), 1)
        self.assertEqual(self.rule("  fontSizeMode: Text.Fit", "text-size"), 1)
        self.assertEqual(self.rule("  fontSizeMode: Text.Fit\n  minimumPixelSize: Style.typeMicro", "text-size"), 0)
        self.assertEqual(self.rule("  textSize: Math.max(Style.typeMicro, box * 0.5) // fitted: the box", "text-size"), 0)
        self.assertEqual(self.rule("  textSize: box * 0.5 // fitted: the box", "text-size"), 1)
        self.assertEqual(self.rule("  textSize: Math.max(Style.typeMicro, Tone.x(box)) // fitted: the box", "text-size"), 0)
        self.assertEqual(self.rule("  textSize: Math.max(Style.typeMicro, Tone.x(box)) // fitted: the box", "color-function"), 1)

    def test_font_weight(self):
        self.assertEqual(self.rule("  font.bold: true", "font-weight"), 1)
        self.assertEqual(self.rule("  font.weight: x ? Style.weightMedium : Style.weightNormal", "font-weight"), 0)
        self.assertEqual(self.rule("  font.weight: x ? Style.weightMedium : Font.Bold", "font-weight"), 1)
        self.assertEqual(self.rule("  font.weight: Style.roleLabel.weight", "font-weight"), 0)
        self.assertEqual(self.rule("  font.bold: true", "font-weight", path="qml/components/surfaces/bar/widgets/base/X.qml"), 1)
        self.assertEqual(self.rule("  font.bold: true", "font-weight", path="qml/components/surfaces/bar/widgets/Clock/X.qml"), 0)

    def test_color_function(self):
        self.assertEqual(self.rule("  property var x: Tone.mix(a, b, 0.5)", "color-function"), 1)
        self.assertEqual(self.rule("  property var x: Utils.contrast(a, b)", "color-function"), 1)
        self.assertEqual(self.rule("  property var x: Style.inkOf('raised').text", "color-function"), 0)
        service = "qml/services/core/X.qml"
        self.assertEqual(self.rule('  property var x: ({ "c": String(WindowLookConfig.activeBorder) })', "color-function", path=service), 1)
        self.assertEqual(self.rule("  property var x: String(ThemeManager.wallpaper)", "color-function", path=service), 0)

    def test_color_property(self):
        self.assertEqual(self.rule("  color: x ? Style.accent : Style.textMuted", "color-property"), 0)
        self.assertEqual(self.rule("  color: x ? Style.accent : Theme.foreground", "color-property"), 1)
        self.assertEqual(self.rule("  color: c && Style.accent", "color-property"), 0)
        self.assertEqual(self.rule("  color: Theme.a ?? Style.accent", "color-property"), 1)
        self.assertEqual(self.rule("  color: Theme.a ? Style.accent : Style.text", "color-property"), 0)
        self.assertEqual(self.rule("  color: chip.ink.text\n  Item { id: chip }", "color-property"), 0)
        self.assertEqual(self.rule("  color: changedEntry.ink\n  Item { id: changedEntry }", "color-property"), 0)
        self.assertEqual(self.rule("  color: other.ink", "color-property"), 1)
        self.assertEqual(self.rule("  color: WorkspaceOverlayConfig.color", "color-property"), 0)
        self.assertEqual(self.rule("  textColor: MenusConfig.colorsOf(root.menu).fill", "color-property"), 0)
        self.assertEqual(self.rule('  border.color: "transparent"', "color-property"), 0)
        self.assertEqual(self.rule("  iconColor: Style.edgeFill(Style.accent, true)", "color-property"), 0)
        self.assertEqual(self.rule("  iconColor: Style.edgeFill(Theme.accent, true)", "color-property"), 1)

    def test_clip_color(self):
        self.assertEqual(self.rule("  ClippingRectangle {\n    radius: 4\n  }", "clip-color"), 1)
        self.assertEqual(self.rule('  ClippingRectangle {\n    color: "transparent"\n  }', "clip-color"), 0)

    def test_palette_part(self):
        self.assertEqual(self.rule("  ScrollIndicator {\n  }", "palette-part"), 1)
        self.assertEqual(self.rule("  ScrollIndicator {\n    contentItem: Item {}\n  }", "palette-part"), 0)
        self.assertEqual(self.rule("  TextField {\n  }", "palette-part"), 1)
        self.assertEqual(self.rule("  TextField {\n    selectionColor: Style.accent\n  }", "palette-part"), 0)
        self.assertEqual(self.rule("  Popup {\n  }", "palette-part"), 1)

    def test_canvas_revision(self):
        body = "  Canvas {\n    onPaint: { var c = Style.text; }\n  }"
        self.assertEqual(self.rule(body, "canvas-revision"), 1)
        self.assertEqual(self.rule(body + "\n  property int k: Style.revision", "canvas-revision"), 0)
        self.assertEqual(self.rule("  Canvas {\n    property color lineColor: 'red'\n    onLineColorChanged: requestPaint()\n"
                                   "    onPaint: { var c = root.lineColor; }\n  }", "canvas-revision"), 0)

    def test_redeclared_property(self):
        extra = {"qml/components/reusable/Base.qml": self.HEAD + "Item {\n  property int count: 0\n  signal picked\n}\n",
                 "qml/components/reusable/Mid.qml": self.HEAD + "Base {\n}\n"}
        self.put(extra)
        self.put({self.UI: self.HEAD + "Mid {\n  property string count: ''\n  signal picked\n}\n"})
        code, out = run_check(self.root, "check_style.py", "--files", self.UI)
        self.assertEqual(out.count("redeclared-property"), 2, out)
        self.put({self.UI: self.HEAD + "Item {\n  component Inner: Mid {\n    property int count: 1\n  }\n}\n"})
        code, out = run_check(self.root, "check_style.py", "--files", self.UI)
        self.assertEqual(out.count("redeclared-property"), 1, out)
        # two blocks opened on one line, and a block named in a comment
        self.put({self.UI: self.HEAD + "Item {\n  Item { Base { property int count: 1 } }\n  /* Base { property int count: 1 } */\n}\n"})
        code, out = run_check(self.root, "check_style.py", "--files", self.UI)
        self.assertEqual(out.count("redeclared-property"), 1, out)

    def test_global_text_role(self):
        surface = {"qml/components/reusable/Surface.qml": self.HEAD + "Rectangle {\n  property string tone: 'surface'\n}\n"}
        self.assertEqual(self.rule('  Surface {\n    tone: "highest"\n    StyledText { textColor: Style.text }\n  }', "global-text-role",
                                   extra={**surface, **self.STYLED}), 1)
        self.assertEqual(self.rule('  Surface {\n    tone: "accentContainer"\n    StyledText {\n      tone: "error"\n    }\n  }', "global-text-role",
                                   extra={**surface, **self.STYLED}), 1)
        self.assertEqual(self.rule('  Surface {\n    tone: "accent"\n    Item { border.color: Style.focusRing }\n  }', "global-text-role",
                                   extra={**surface, **self.STYLED}), 1)
        self.assertEqual(self.rule('  Surface {\n    tone: "highest"\n    StyledText { text: x }\n    StyledText {\n      tone: "muted"\n    }\n'
                                   '    Item { color: Style.accentContainer }\n    Item { color: Style.accentWash }\n  }', "global-text-role",
                                   extra={**surface, **self.STYLED}), 0)
        self.assertEqual(self.rule('  Surface {\n    tone: "highest"\n    Surface {\n      tone: "surface"\n      Item { color: Style.text }\n    }\n  }',
                                   "global-text-role", extra=surface), 0)

    def test_bold_styled_text(self):
        self.assertEqual(self.rule("  StyledLabel { font.bold: true }", "bold-styled-text", extra=self.STYLED), 1)
        self.assertEqual(self.rule("  component X: StyledText {\n    font.bold: true\n  }", "bold-styled-text", extra=self.STYLED), 1)
        self.assertEqual(self.rule("  StyledText { font { bold: true } }", "bold-styled-text", extra=self.STYLED), 1)
        self.assertEqual(self.rule("  Text { font.bold: true }", "bold-styled-text", extra=self.STYLED), 0)
        self.assertEqual(self.rule("  FontMetrics { font.bold: true }", "bold-styled-text", extra=self.STYLED), 0)
        self.assertEqual(self.rule("  StyledLabel { font.bold: true }", "bold-styled-text", extra=self.STYLED, path="qml/components/surfaces/bar/widgets/Clock/X.qml"), 1)

    def test_styled_text_overflow(self):
        self.assertEqual(self.rule("  StyledLabel { wrapMode: Text.WordWrap }", "styled-text-overflow", extra=self.STYLED), 1)
        self.assertEqual(self.rule("  StyledLabel { elide: Text.ElideRight; maximumLineCount: 2 }", "styled-text-overflow", extra=self.STYLED), 2)
        self.assertEqual(self.rule("  TextMetrics { elide: Text.ElideRight }", "styled-text-overflow", extra=self.STYLED), 0)
        self.assertEqual(self.rule("  StyledLabel { elide: Text.ElideMiddle } // style-exempt: middle", "styled-text-overflow", extra=self.STYLED), 0)
        self.assertEqual(self.rule('  StyledLabel { overflow: "wrap" }', "styled-text-overflow", extra=self.STYLED), 0)

    def test_dead_elide(self):
        row = "  RowLayout {\n    StyledLabel { %s }\n  }"
        self.assertEqual(self.rule(row % "elide: Text.ElideRight", "dead-elide", extra=self.STYLED), 1)
        self.assertEqual(self.rule(row % 'overflow: "line"', "dead-elide", extra=self.STYLED), 1)
        self.assertEqual(self.rule(row % "elide: Text.ElideRight; Layout.fillWidth: true", "dead-elide", extra=self.STYLED), 0)
        self.assertEqual(self.rule(row % "elide: Text.ElideRight; Layout.maximumWidth: 100", "dead-elide", extra=self.STYLED), 0)
        self.assertEqual(self.rule("  ColumnLayout {\n    StyledLabel { elide: Text.ElideRight }\n  }", "dead-elide", extra=self.STYLED), 0)

    def test_text_render_type(self):
        line = "renderType: TextRender.typeFor(TextRender.zoomAt(parent), false, 0)"
        self.assertEqual(self.rule("  Text {\n  }", "text-render-type"), 1)
        self.assertEqual(self.rule(f"  Text {{\n    {line}\n  }}", "text-render-type"), 0)
        self.assertEqual(self.rule("  Text {\n    renderType: Text.NativeRendering\n  }", "text-render-type"), 2)
        self.assertEqual(self.rule("  Text {\n  }", "text-render-type", path="qml/components/surfaces/bar/widgets/Clock/X.qml"), 1)
        # an inline definition counts once, its uses not at all
        self.assertEqual(self.rule("  component D: Text {\n  }\n  D {}\n  D {}", "text-render-type"), 1)
        # StyledText's own root states it from its zoom walk
        self.put({"qml/components/reusable/StyledText.qml":
                  self.HEAD + "Text {\n  renderType: TextRender.typeFor(root._drawnZoom, false, 0)\n}\n"})
        code, out = run_check(self.root, "check_style.py", "--files", "qml/components/reusable/StyledText.qml")
        self.assertNotIn("text-render-type", out)

    def test_layer_over_content(self):
        self.assertEqual(self.rule("  layer.enabled: true", "layer-over-content"), 1)
        self.assertEqual(self.rule("  layer.enabled: false", "layer-over-content"), 0)
        self.assertEqual(self.rule("  layer.effect: MultiEffect {\n  }", "layer-over-content"), 1)
        self.assertEqual(self.rule("  layer.effect: MultiEffect { // style-exempt: no text\n  }", "layer-over-content"), 0)

    def test_transparent_glide(self):
        glide = "  ColorGlide on color {}"
        self.assertEqual(self.rule('  color: root.on ? Style.accent : "transparent"\n' + glide, "transparent-glide"), 1)
        self.assertEqual(self.rule('  border.color: root.on ? Style.accent : "transparent"\n  ColorGlide on border.color {}', "transparent-glide"), 1)
        self.assertEqual(self.rule('  color: root.on ? Style.accent : "transparent"\n  Behavior on color {\n    ColorAnimation {\n    }\n  }', "transparent-glide"), 1)
        self.assertEqual(self.rule('  color: root.on ? Style.accent : "transparent"\n  ColorAnimation on color {\n  }', "transparent-glide"), 1)
        self.assertEqual(self.rule('  color: "transparent"\n' + glide, "transparent-glide"), 1)
        self.assertEqual(self.rule('  color: root.on ? Style.accent : Qt.alpha(Style.accent, 0) // style-exempt: rests on its hue\n' + glide, "transparent-glide"), 0)
        self.assertEqual(self.rule('  color: root.on ? Style.accent : "transparent"', "transparent-glide"), 0)
        self.assertEqual(self.rule('  color: root.on ? Style.accent : "transparent"\n  Glide on width {}', "transparent-glide"), 0)
        self.assertEqual(self.rule('  color: "transparent"\n  border.color: Style.accent\n  ColorGlide on border.color {}', "transparent-glide"), 0)
        self.assertEqual(self.rule('  color: root.on ? "transparent" : Style.accent\n' + glide, "transparent-glide"), 1)

    def test_widget_radius(self):
        self.assertEqual(self.rule("  radius: Widget.radius", "widget-radius"), 1)
        self.assertEqual(self.rule("  radius: Widget.radius / 2", "widget-radius"), 1)
        self.assertEqual(self.rule("  radius: Style.radius", "widget-radius"), 0)
        self.assertEqual(self.rule("  // Widget.radius in a comment", "widget-radius"), 0)
        self.assertEqual(self.rule("  radius: Widget.radius", "widget-radius", path="qml/config/X.qml"), 0)

    def test_trough_read(self):
        self.assertEqual(self.rule("  color: Style.trough", "trough-read"), 1)
        self.assertEqual(self.rule("  color: Style.trough", "trough-read", path="qml/components/content/X/X.qml"), 1)
        for piece in ("StyledVolumeBar", "StyledSlider", "LevelMeter", "SegmentMeter", "PercentageCircle"):
            self.assertEqual(self.rule("  color: Style.trough", "trough-read", path=f"qml/components/reusable/{piece}.qml"), 0, piece)
        self.assertEqual(self.rule("  // Style.trough in a comment", "trough-read"), 0)
        self.assertEqual(self.rule("  color: Style.trough // style-exempt: a band, not a meter", "trough-read"), 0)
        self.assertEqual(self.rule("  color: Style.trough", "trough-read", path="qml/config/X.qml"), 0)

    def test_unhosted_scale(self):
        self.assertEqual(self.rule("  scale: 0.92", "unhosted-scale"), 1)
        self.assertEqual(self.rule("  scale: 1", "unhosted-scale"), 0)
        self.assertEqual(self.rule("  scale: root.zoom\n  readonly property real contentZoom: scale", "unhosted-scale"), 0)
        self.assertEqual(self.rule("  readonly property real contentZoom: scale\n  scale: root.zoom", "unhosted-scale"), 0)
        self.assertEqual(self.rule("  readonly property real contentZoom: scale\n  Item {\n    scale: 0.5\n  }", "unhosted-scale"), 0)
        self.assertEqual(self.rule("  property var x: ({ a: 1, scale: 2, b: 3 })", "unhosted-scale"), 0)
        self.assertEqual(self.rule("  scale: 0.5 // style-exempt: no text", "unhosted-scale"), 0)
        self.assertEqual(self.rule("  transform: Scale { xScale: s }", "unhosted-scale"), 1)
        self.assertEqual(self.rule("  property real contentZoom: 1\n  transform: Scale { xScale: s }", "unhosted-scale"), 0)
        self.assertEqual(self.rule('  NumberAnimation { property: "scale" }', "unhosted-scale"), 1)
        self.assertEqual(self.rule('  NumberAnimation { properties: "x,scale" }', "unhosted-scale"), 1)
        self.assertEqual(self.rule('  NumberAnimation { property: "opacity" }', "unhosted-scale"), 0)

    def test_waivers(self):
        self.assertEqual(self.rule('  property var x: "black" // style-exempt: mask', "raw-color"), 0)
        # a file's exception waives its rule
        self.put({"scripts/style-exceptions.json": json.dumps({self.UI: {"rules": ["theme-read"], "reason": "a fixture"}}),
                  self.UI: self.HEAD + "Item {\n  property var x: Theme.accent\n}\n"})
        self.assertEqual(run_check(self.root, "check_style.py")[0], 0)

    def test_a_file_level_trough_read_exception_is_accepted(self):
        self.put({"scripts/style-exceptions.json": json.dumps({self.UI: {"rules": ["trough-read"], "reason": "a fixture"}}),
                  self.UI: self.HEAD + "Item {\n  color: Style.trough\n}\n"})
        code, out = run_check(self.root, "check_style.py")
        self.assertEqual(code, 0, out)

    def test_retired_rule_ids_fail_as_unknown(self):
        # The ids the rules had before they were named; built here so none is written out
        old = [f"R{n}" for n in range(1, 22)]
        self.put({"scripts/style-exceptions.json": json.dumps({self.UI: {"rules": old, "reason": "planted"}}),
                  self.UI: self.HEAD + "Item {\n}\n"})
        code, out = run_check(self.root, "check_style.py")
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, [f"style-exceptions.json: {self.UI} names {o}, not a rule" for o in old]), [], out)

    def test_a_malformed_exception_is_an_error_not_a_traceback(self):
        self.put({"scripts/style-exceptions.json": json.dumps({self.UI: "theme-read"}),
                  self.UI: self.HEAD + "Item {\n}\n"})
        code, out = run_check(self.root, "check_style.py")
        self.assertNotEqual(code, 0)
        self.assertIn("is not an object", out)
        self.assertNotIn("Traceback", out)

    def test_scope(self):
        for path in ("qml/config/Style.qml", "qml/components/methods/X.qml", "qml/components/reusable/Surface.qml",
                     "qml/components/surfaces/bar/widgets/Clock/X.qml", "qml/components/surfaces/bar/widgets/base/X.qml"):
            self.assertEqual(self.rule("  property var x: Theme.accent", "theme-read", path=path), 0, path)
        self.assertEqual(self.rule("  property var x: Theme.a", "theme-read", path="qml/services/core/Y.qml"), 1)
        self.assertEqual(self.rule("  font.bold: true", "bold-styled-text", path="qml/config/Style.qml"), 0)
        # only theme-read, raw-color and color-function reach a service
        self.assertEqual(self.rule("  color: Theme.accent", "color-property", path="qml/services/core/Y.qml"), 0)

    def test_files(self):
        self.put({self.UI: self.HEAD + "Item {\n  property var x: Theme.accent\n}\n",
                  "qml/components/reusable/Y.qml": self.HEAD + "Item {\n  property var x: Theme.accent\n}\n"})
        code, out = run_check(self.root, "check_style.py", "--files", self.UI)
        self.assertEqual(code, 1)
        self.assertIn(f"{self.UI}:6: theme-read", out)
        self.assertNotIn("Y.qml", out)

    def check(self, *args):
        return run_check(self.root, "check_style.py", *args)

    def test_any_hit_fails(self):
        self.put({self.UI: self.HEAD + 'Item {\n  property var x: "#ff0000"\n}\n'})
        code, out = self.check()
        self.assertEqual(code, 1)
        self.assertIn(f"{self.UI}:6: raw-color", out)

    def test_counting_unit(self):
        text = self.HEAD + ("Item {\n  property var a: [Theme.a, Theme.b]\n  // property var b: Theme.c\n"
                            "  /* property var c: Theme.d */\n  property var d: Theme.e // style-exempt: a test\n"
                            "  property var e: \"// Theme.f\"\n}\n")
        self.put({self.UI: text})
        code, out = self.check()
        self.assertEqual(code, 1)
        # a comment's match and a waived line's count nothing; a match inside a string literal stays
        self.assertEqual(out.count(": theme-read "), 3, out)

    def test_unused_role_fails(self):
        self.put({"qml/config/Style.qml": self.HEAD + "Item {\n  readonly property color unusedRole: \"red\"\n}\n"})
        code, out = self.check()
        self.assertEqual(code, 1)
        self.assertIn("Style.qml: unused role unusedRole", out)
        self.assertEqual(self.check("--roles")[0], 1)

    def test_role_read_by_piece_counts(self):
        self.put({"qml/config/Style.qml": self.HEAD + "Item {\n  readonly property color fillRole: \"red\"\n}\n",
                  "qml/components/reusable/Surface.qml": self.HEAD + "Item {\n  color: Style.fillRole\n}\n"})
        self.assertEqual(self.check("--roles"), (0, ""))

    def test_role_read_through_a_switch_counts(self):
        style = self.HEAD + ("Item {\n  readonly property color successText: root.x\n"
                             "  function toneColor(name) {\n    switch (name) {\n    case \"success\":\n"
                             "      return root.successText;\n    }\n  }\n}\n")
        self.put({"qml/config/Style.qml": style,
                  "qml/components/reusable/Y.qml": self.HEAD + "Item {\n  property var c: Style.toneColor(\"x\")\n}\n"})
        code, out = self.check("--roles")
        self.assertEqual(code, 0, out)

    def test_private_member_ignored(self):
        self.put({"qml/config/Style.qml": self.HEAD + "Item {\n  readonly property var _roles: ({})\n"
                                                      "  function _derive(a) { return a; }\n}\n"})
        self.assertEqual(self.check("--roles"), (0, ""))

    def test_stale_waivers(self):
        self.put({self.UI: self.HEAD + "Item {\n  width: 3 // style-exempt: nothing here\n}\n"})
        code, out = self.check()
        self.assertEqual(code, 1)
        self.assertIn("stale waiver", out)
        # an exception whose file is gone, or whose rule no file under it hits
        self.put({self.UI: self.HEAD + "Item {\n}\n", "scripts/style-exceptions.json": json.dumps(
            {self.UI: {"rules": ["theme-read"], "reason": "x"}, "qml/components/reusable/Gone.qml": {"rules": ["theme-read"], "reason": "x"}})})
        code, out = self.check()
        self.assertEqual(code, 1)
        self.assertIn("Gone.qml matches no file", out)
        self.assertIn("lists theme-read, which no file", out)

    def test_scope_covers_inventory(self):
        """The scanned UI files are the UI set, walked here independently of the script's walker: every .qml under
        qml/components but methods/, under qml/shell/, plus shell.qml and greeter.qml, less the style layer pieces
        and the bar widget type folders (those are check_structure's)."""
        sys.path.insert(0, str(SCRIPTS))
        import check_style
        qml_root = ROOT / "qml"
        expected = set()
        for path in sorted((qml_root / "components").rglob("*.qml")) + sorted((qml_root / "shell").rglob("*.qml")) \
                + [qml_root / "shell.qml", qml_root / "greeter.qml"]:
            rel = path.relative_to(ROOT).as_posix()
            if rel.startswith("qml/components/methods/"):
                continue
            if rel.startswith("qml/components/reusable/") and path.stem in check_style.STYLE_LAYER_PIECES:
                continue
            m = re.match(r"qml/components/surfaces/bar/widgets/([^/]+)/", rel)
            if m and m.group(1) != "base":
                continue
            expected.add(rel)
        scanned = {rel for rel in (f.relative_to(ROOT).as_posix() for f in check_style.all_files())
                   if (rel.startswith(("qml/components/", "qml/shell/")) or rel in ("qml/shell.qml", "qml/greeter.qml"))
                   and check_style.scope_of(rel) - check_style.EVERYWHERE}
        self.assertEqual(sorted(expected - scanned), [])
        self.assertEqual(sorted(scanned - expected), [])


class CheckDocs(unittest.TestCase):
    """scripts/check_docs.py fails on each rule's breaking doc; a retired
    name that is also a schema definition only with a member that isn't a
    setting."""

    def test_retired_definition_name(self):
        sys.path.insert(0, str(SCRIPTS))
        from check_docs import retired_name
        configs = {"Bar.background", "Bars.items"}
        retired = {"PopoutConfig": {"new": "PopoutsConfig", "why": "x"}, "Bar": {"new": "BarsConfig", "why": "x"}}
        self.assertEqual(retired_name("PopoutConfig.openDelay", configs, retired), "PopoutConfig")
        self.assertIsNone(retired_name("Bar", configs, retired))
        self.assertIsNone(retired_name('Bar.background: "solid"', configs, retired))
        self.assertEqual(retired_name("Bar.enrichBarConfig", configs, retired), "Bar")
        self.assertEqual(retired_name("Bar.lookOf(bar)", configs, retired), "Bar")
        self.assertIsNone(retired_name("BarsConfig.lookOf", configs, retired))
        self.assertIsNone(retired_name("PopoutConfig.openDelay", configs, {}))

    def test_retired_list_and_sites(self):
        """A key of names.json > retired fails with its `new`; one with an unwaived site under qml/ passes."""
        with tempfile.TemporaryDirectory() as tmp:
            root = fixture_root(tmp, "docs", "qml", "CLAUDE.md", "AGENTS.md", "README.md", "CONTRIBUTING.md")
            edit_json(root / "scripts/names.json", lambda d: d["retired"].update({
                "ghostGone": {"new": "ghostNow", "why": "fixture"}, "ghostKept": {"new": "ghostNew", "why": "fixture"}}))
            code, out = run_check(root, "check_docs.py", files=[
                ("qml/components/reusable/GhostSite.qml", qml("property int ghostKept: 0")),
                ("docs/dev/ghost.md", "`ghostGone.x`\n`ghostKept.x`\n")])
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, ["docs/dev/ghost.md:1: `ghostGone.x`: ghostGone was renamed to ghostNow"]), [], out)
        self.assertNotIn("ghostKept", out)

    FILES = [
        ("docs/dev/ghost.md", "[a](nowhere.md)\n`services/core/GhostlyManager.qml`\n`AudioManager.noSuchMember`\n"
                              "`IconConfig.x`\n"),
        ("qml/components/methods/demo/DemoFacts.qml", qml()),
        ("docs/dev/demo.md", "`DemoFacts.noSuchMember`\n"),
        (".claude/templates/ghost.md", "`.claude/templates/gone.md`\n"),
    ]

    def test_each_rule_fails(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = fixture_root(tmp, "docs", "qml", "CLAUDE.md", "AGENTS.md", "README.md", "CONTRIBUTING.md")
            code, out = run_check(root, "check_docs.py", files=self.FILES)
        self.assertEqual(code, 1)
        self.assertEqual(missed(out, [
            "docs/dev/ghost.md:1: link to missing nowhere.md",
            "docs/dev/ghost.md:2: `services/core/GhostlyManager.qml` doesn't exist",
            "docs/dev/ghost.md:3: `AudioManager.noSuchMember`: AudioManager has no member noSuchMember",
            "docs/dev/ghost.md:4: `IconConfig.x`: IconConfig was renamed to IconsConfig",
            "docs/dev/demo.md:1: `DemoFacts.noSuchMember`: DemoFacts has no member noSuchMember",
            ".claude/templates/ghost.md:1: `.claude/templates/gone.md` doesn't exist",
        ]), [], out)


def block_end(text, open_at):
    """The index of the brace closing the one at open_at."""
    depth = 0
    for i in range(open_at, len(text)):
        depth += {"{": 1, "}": -1}.get(text[i], 0)
        if depth == 0:
            return i
    return len(text)


def handler_at(text, pos):
    """The function or on-handler whose body holds pos, and where it starts
    ("a binding", -1 for none): a function's braces, or a handler's own
    line and the braces opened on it."""
    found, start = "a binding", -1
    for m in re.finditer(r"function\s+(\w+)[^{]*\{|\b(on\w+)\s*:[^\n{]*(\{)?", text):
        body = m.end() - 1 if m.group(1) or m.group(3) else None
        stop = block_end(text, body) if body is not None else text.find("\n", m.end())
        if m.start() < pos <= stop and m.start() > start:
            found, start = m.group(1) or m.group(2), m.start()
    return found, start


def unlock_problems(files):
    """What lets the built-in lock screen unlock other than PAM's success,
    in `files` ({repo path: QML text}): a `locked = false` anywhere but
    qml/shell/Lockscreen.qml's onAuthenticationSucceeded (or its onSecureChanged
    once the compositor has ended the lock), a session lock not bound to
    its state, authenticationSucceeded emitted for anything but
    PamResult.Success, or the lockscreen IPC target taking more than lock."""
    problems = []
    for path, text in files.items():
        for m in re.finditer(r"\blocked\s*=\s*false", text):
            fn, start = handler_at(text, m.start())
            # The compositor's end: only as the statement of that one guard
            guarded = re.search(r"if \(!sessionLock\.locked && lockState\.locked\)\s*lockState\.$", text[start : m.start()])
            allowed = fn == "onAuthenticationSucceeded" or (fn == "onSecureChanged" and guarded)
            if path != "qml/shell/Lockscreen.qml" or not allowed:
                problems.append(f"{path}: unlocks in {fn}")
        for m in re.finditer(r"\bauthenticationSucceeded\(\)", text):
            case = re.findall(r"case\s+([\w.]+):", text[: m.start()])
            if path != "qml/services/session/AuthManager.qml" or not case or case[-1] != "PamResult.Success":
                problems.append(f"{path}: authenticationSucceeded after {case[-1] if case else 'no case'}")
        for m in re.finditer(r"IpcTarget\s*\{", text):
            block = text[m.end() : block_end(text, m.end() - 1)]
            if re.search(r'target:\s*"lockscreen"', block):
                functions = re.findall(r"function\s+(\w+)", block)
                if functions != ["lock"]:
                    problems.append(f"{path}: the lockscreen IPC target takes {functions}")
    lock = files.get("qml/shell/Lockscreen.qml", "")
    m = re.search(r"WlSessionLock\s*\{", lock)
    if not m or not re.search(r"^\s*locked:\s*lockState\.locked\s*$", lock[m.end() : block_end(lock, m.end() - 1)], re.M):
        problems.append("qml/shell/Lockscreen.qml: the session lock isn't bound to lockState.locked alone")
    return problems


class OnlyPamUnlocks(unittest.TestCase):
    """The built-in lock screen unlocks only on PAM's success, never by
    IPC (docs/dev/surfaces.md › Invariants). PAM itself can't run here, so
    the shell's QML is read: each way around it is tried on a copy and
    must be caught."""

    @classmethod
    def setUpClass(cls):
        tracked = subprocess.run(["git", "ls-files", "-z", "*.qml"], cwd=ROOT, capture_output=True, text=True, check=True)
        cls.files = {p: (ROOT / p).read_text() for p in tracked.stdout.split("\0") if p and not p.startswith("tests/")}

    def test_the_shell_unlocks_only_on_pam_success(self):
        self.assertEqual(unlock_problems(self.files), [])

    def broken(self, path, old, new):
        files = dict(self.files)
        self.assertIn(old, files.get(path, old))
        files[path] = files.get(path, old).replace(old, new, 1)
        return unlock_problems(files)

    def test_each_way_around_it_is_caught(self):
        lock, auth, ipc = "qml/shell/Lockscreen.qml", "qml/services/session/AuthManager.qml", "qml/services/session/LockManager.qml"
        for path, old, new in [
            # An IPC unlock
            (ipc, "function lock(): void {", "function unlock(): void {}\n    function lock(): void {"),
            # A failed attempt, a PAM error or a message that unlocks
            (auth, "case PamResult.Failed:", "case PamResult.Failed:\n        root.authenticationSucceeded();"),
            (auth, "onError: error => {", "onError: error => {\n      root.authenticationSucceeded();"),
            (lock, "function onLockRequested() {", "function onLockRequested() {\n      lockState.locked = false;"),
            # A handler of its own after PAM's, or the compositor's end unguarded
            (lock, "  WlSessionLock {", "  Timer {\n    onTriggered: lockState.locked = false\n  }\n\n  WlSessionLock {"),
            (lock, "if (!sessionLock.locked && lockState.locked)", "if (lockState.locked)"),
            (lock, "if (!sessionLock.locked && lockState.locked)", "if (!sessionLock.locked || true)"),
            (lock, "lockState.locked)\n        lockState.locked = false;", "lockState.locked) {}\n        lockState.locked = false;"),
            # Any other file unlocking, or the lock bound to something else
            ("qml/components/Unlock.qml", "", "Item { function go() { sessionLock.locked = false; } }"),
            (lock, "locked: lockState.locked\n", "locked: lockState.locked && !AuthManager.isAuthenticating\n"),
        ]:
            with self.subTest(path=path, new=new):
                self.assertNotEqual(self.broken(path, old, new), [])


class GreeterShim(unittest.TestCase):
    """greeter_install.sh, root's way into `axiom greeter-install` (its
    tests are Go's, backend/internal/greeterinstall): it hands its arguments
    on to the binary installed beside it, else /usr/bin/axiom, never one
    named by the environment."""

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.copy = self.tmp / "usr/share/axiom-greeter"
        (self.copy / "data/greeter").mkdir(parents=True)
        self.shim = self.copy / "data/greeter/greeter_install.sh"
        shutil.copy(ROOT / "data/greeter/greeter_install.sh", self.shim)
        self.env = scratch_env(self.tmp)
        # What the environment could name: never run
        planted = self.tmp / "planted"
        planted.write_text("#!/bin/sh\necho planted\n")
        planted.chmod(0o755)
        self.env.update({"AXIOM_BIN": str(planted), "PATH": f"{self.tmp}:{self.env['PATH']}"})
        # A real /usr/bin/axiom (a packaged one) acts only on a scratch root
        self.env["AXIOM_GREETER_ROOT"] = str(self.tmp / "root")
        (self.tmp / "axiom").symlink_to(planted)

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def run_shim(self, *args):
        return subprocess.run(["sh", str(self.shim), *args], env=self.env, capture_output=True, text=True, timeout=30)

    def test_runs_the_binary_beside_it(self):
        binary = self.copy / "bin/axiom"
        binary.parent.mkdir()
        binary.write_text('#!/bin/sh\nfor a; do printf "[%s]" "$a"; done\n')
        binary.chmod(0o755)
        result = self.run_shim("update", "/r", "me", "", "local", "tags", "/b")
        self.assertEqual(result.stdout, "[greeter-install][update][/r][me][][local][tags][/b]")

    def test_falls_back_to_the_packaged_binary(self):
        result = self.run_shim("uninstall", "/r", "me")
        self.assertNotIn("planted", result.stdout)
        if not Path("/usr/bin/axiom").exists():
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("/usr/bin/axiom", result.stderr)

    def test_marks_a_helper_that_installs_the_binary(self):
        """The status's `binaries` reads this line (greeterinstall.binariesMarker)."""
        self.assertRegex(self.shim.read_text(), r"(?m)^# \(This helper installs the axiom binary too")


class GreeterSession(unittest.TestCase):
    """greeter-session.sh picking the greeter's compositor: sway, else
    Hyprland (also when sway can't start), else agreety. Run with a PATH of
    stand-ins only, so the real compositors are never found."""

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.bin = self.tmp / "bin"
        self.bin.mkdir()
        self.calls = self.tmp / "calls"
        for tool in ["dirname", "readlink", "rm"]:
            (self.bin / tool).symlink_to(shutil.which(tool))

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def fake(self, name, code=0):
        program = self.bin / name
        program.write_text(f'#!/bin/sh\necho "{name} $*" >>"{self.calls}"\nexit {code}\n')
        program.chmod(0o755)

    def run_session(self):
        env = {"PATH": str(self.bin), "XDG_RUNTIME_DIR": str(self.tmp)}
        subprocess.run(["/bin/sh", str(ROOT / "data/greeter/greeter-session.sh")], env=env,
                       capture_output=True, text=True, timeout=10)
        return [line.split()[0] for line in self.calls.read_text().splitlines()] if self.calls.exists() else []

    def test_sway_first(self):
        self.fake("sway")
        self.fake("start-hyprland")
        self.fake("agreety")
        self.assertEqual(self.run_session(), ["sway"])
        self.assertIn("sway.conf", self.calls.read_text())

    def test_hyprland_when_sway_cant_start(self):
        self.fake("sway", 1)
        self.fake("start-hyprland")
        self.fake("agreety")
        self.assertEqual(self.run_session(), ["sway", "start-hyprland"])

    def test_hyprland_without_sway(self):
        self.fake("start-hyprland")
        self.fake("agreety")
        self.assertEqual(self.run_session(), ["start-hyprland"])

    def test_agreety_when_nothing_starts(self):
        self.fake("sway", 1)
        self.fake("agreety")
        self.assertEqual(self.run_session(), ["sway", "agreety"])

    def test_shell_runs_axiom_greeter_then_its_safe_mode(self):
        self.fake("axiom", 1)
        self.fake("hyprctl")
        env = {"PATH": str(self.bin), "XDG_RUNTIME_DIR": str(self.tmp)}
        subprocess.run(["/bin/sh", str(ROOT / "data/greeter/greeter-session.sh"), "shell"], env=env,
                       capture_output=True, text=True, timeout=10)
        calls = self.calls.read_text().splitlines()
        tree = str(ROOT)
        self.assertEqual(calls[:2], [f"axiom greeter --tree {tree}", f"axiom greeter --tree {tree} --safe"])
        self.assertTrue((self.tmp / "axiom-greeter-failed").exists())

    def test_agreety_when_the_greeter_failed_twice(self):
        # The greeter's `shell` leaves the marker, then sway exits cleanly
        marker = self.tmp / "axiom-greeter-failed"
        program = self.bin / "sway"
        program.write_text(f'#!/bin/sh\necho "sway $*" >>"{self.calls}"\n: >"{marker}"\nexit 0\n')
        program.chmod(0o755)
        self.fake("start-hyprland")
        self.fake("agreety")
        self.assertEqual(self.run_session(), ["sway", "agreety"])


class HabitsScript(unittest.TestCase):
    """data/custom-widgets/habits.sh, the Daily habits widget's script, run
    on a state folder of its own."""

    SCRIPT = ROOT / "data" / "custom-widgets" / "habits.sh"

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.env = dict(os.environ, XDG_STATE_HOME=str(self.tmp))
        self.tsv = self.tmp / "axiom" / "habits.tsv"

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def run_script(self, *args):
        return subprocess.run(["bash", str(self.SCRIPT), *args], env=self.env,
                              capture_output=True, text=True, timeout=30)

    def show(self):
        result = self.run_script("show")
        self.assertEqual(result.returncode, 0, result.stderr)
        return json.loads(result.stdout)

    def test_starts_empty_with_only_add(self):
        out = self.show()
        self.assertEqual((out["state"], out["text"], out["items"]), ("empty", "0/0", []))
        self.assertEqual(out["actions"], {"add": {}})

    def test_add_check_and_the_screens(self):
        self.assertEqual(self.run_script("do", "add", "  Read\ta \"book\"  ").returncode, 0)
        self.run_script("do", "add", "Walk")
        out = self.show()
        self.assertEqual((out["state"], out["text"]), ("open", "0/2"))
        self.assertEqual([i["text"] for i in out["items"]], ['Read a "book"', "Walk"])
        self.assertEqual(out["actions"], {"add": {}, "check": {}, "remove": {}, "undo": {}})
        self.run_script("do", "check", "1")
        out = self.show()
        self.assertEqual((out["state"], out["text"]), ("open", "1/2"))
        self.assertEqual(out["items"][0]["state"], "done")
        self.assertEqual(out["items"][0]["subtext"], "1 day")
        self.run_script("do", "check", "2")
        self.run_script("do", "check", "2")
        self.assertEqual(self.show()["state"], "done")

    def test_a_streak_counts_days_in_a_row(self):
        self.run_script("do", "add", "Read")
        yesterday = subprocess.run(["date", "-d", "yesterday", "+%F"], capture_output=True, text=True).stdout.strip()
        self.tsv.write_text(f"1\tRead\t{yesterday}\t4\n")
        self.assertEqual(self.show()["items"][0]["subtext"], "4 days")
        self.run_script("do", "check", "1")
        self.assertEqual(self.show()["items"][0]["subtext"], "5 days")
        self.tsv.write_text("1\tRead\t2000-01-01\t9\n")
        self.assertEqual(self.show()["items"][0]["subtext"], "0 days")
        self.run_script("do", "check", "1")
        self.assertEqual(self.show()["items"][0]["subtext"], "1 day")

    def test_undo_and_remove(self):
        self.run_script("do", "add", "Read")
        self.run_script("do", "add", "Walk")
        self.run_script("do", "remove", "1")
        self.assertEqual([i["text"] for i in self.show()["items"]], ["Walk"])
        self.assertEqual(self.run_script("do", "undo").returncode, 0)
        self.assertEqual([i["text"] for i in self.show()["items"]], ["Read", "Walk"])
        self.assertNotIn("undo", self.show()["actions"])
        self.assertEqual(self.run_script("do", "undo").returncode, 2)

    def test_bad_input_exits_2_with_a_line_on_stderr(self):
        self.run_script("do", "add", "Read")
        for args in (("check", "9"), ("check", "x"), ("remove", "9"), ("add", "  "), ("fly", ""), ("add",)):
            result = self.run_script("do", *args)
            self.assertEqual(result.returncode, 2, args)
            self.assertTrue(result.stderr.strip().startswith("habits:"), args)
        self.assertEqual(len(self.show()["items"]), 1)

    def test_overlapping_adds_keep_every_habit(self):
        procs = [subprocess.Popen(["bash", str(self.SCRIPT), "do", "add", f"h{n}"], env=self.env) for n in range(8)]
        for proc in procs:
            self.assertEqual(proc.wait(timeout=30), 0)
        self.assertEqual(sorted(i["id"] for i in self.show()["items"]), [str(n) for n in range(1, 9)])
        self.assertFalse((self.tmp / "axiom" / "habits.tsv.lock").exists())

    def test_remove_is_listed_only_with_habits(self):
        self.assertNotIn("remove", self.show()["actions"])
        self.run_script("do", "add", "Read")
        self.assertIn("remove", self.show()["actions"])

    def test_last_line_without_newline(self):
        self.tsv.parent.mkdir(parents=True)
        self.tsv.write_text("1\tread\t-\t0\n2\tgym\t-\t0")
        self.assertEqual(len(self.show()["items"]), 2)
        self.assertEqual(self.run_script("do", "check", "1").returncode, 0)
        self.assertIn("2\tgym", self.tsv.read_text())
        self.assertEqual(self.run_script("do", "add", "c").returncode, 0)
        text = self.tsv.read_text()
        self.assertTrue(text.endswith("\n"))
        self.assertEqual([line.split("\t")[0] for line in text.splitlines()], ["1", "2", "3"])

    def test_state_dir_a_file_exits_2(self):
        (self.tmp / "axiom").write_text("")
        result = subprocess.run(["bash", str(self.SCRIPT), "do", "add", "a"], env=self.env,
                                capture_output=True, text=True, timeout=5)
        self.assertEqual(result.returncode, 2)
        self.assertTrue(result.stderr.startswith("habits:"))

    def test_read_only_state_dir_exits_2(self):
        if os.geteuid() == 0:
            self.skipTest("root ignores directory modes")
        state = self.tmp / "axiom"
        state.mkdir()
        state.chmod(0o555)
        self.addCleanup(lambda: state.exists() and state.chmod(0o755))
        result = subprocess.run(["bash", str(self.SCRIPT), "do", "add", "a"], env=self.env,
                                capture_output=True, text=True, timeout=15)
        self.assertEqual(result.returncode, 2)
        self.assertTrue(result.stderr.startswith("habits:"))


class DemoScript(unittest.TestCase):
    """data/custom-widgets/demo.sh, the templates' script, run on a state
    folder of its own."""

    SCRIPT = ROOT / "data" / "custom-widgets" / "demo.sh"

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.env = dict(os.environ, XDG_STATE_HOME=str(self.tmp))

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def run_script(self, *args):
        return subprocess.run(["bash", str(self.SCRIPT), *args], env=self.env,
                              capture_output=True, text=True, timeout=30)

    def show(self, template):
        result = self.run_script(template, "show")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(result.stdout.endswith("\n") and not result.stdout.endswith("\n\n"))
        return json.loads(result.stdout)

    def test_toggle_round_trip(self):
        self.assertEqual(self.show("toggle"), {"text": "Focus mode", "state": "off"})
        self.assertEqual(self.run_script("toggle", "on").returncode, 0)
        self.assertEqual(self.show("toggle")["state"], "on")
        self.run_script("toggle", "off")
        self.assertEqual(self.show("toggle")["state"], "off")

    def test_slider_set_truncates_clamps_and_rejects(self):
        self.assertEqual(self.show("slider")["value"], 50)
        for given, want in (("37.9", 37), ("150", 100), ("-5", 0), ("007", 7), (".5", 0), ("99999999999999", 100)):
            self.assertEqual(self.run_script("slider", "set", given).returncode, 0, given)
            self.assertEqual(self.show("slider")["value"], want, given)
        for bad in ("abc", "", "1e3", "5%"):
            result = self.run_script("slider", "set", bad)
            self.assertEqual(result.returncode, 2, bad)
            self.assertTrue(result.stderr.startswith("demo: "), bad)
        self.assertEqual(self.show("slider")["value"], 100, "a rejected value changes nothing")

    def test_list_prints_the_mounts(self):
        out = self.show("list")
        self.assertIsInstance(out["items"], list)
        self.assertEqual(out["text"].split()[0], str(len(out["items"])))
        for item in out["items"]:
            self.assertTrue(item["id"].startswith("/"))
            self.assertIn(item["state"], ("ok", "full"))
            self.assertEqual(item["unit"], "%", "the used share reads as a percentage")
            self.assertEqual(item["state"] == "full", item["value"] >= 90)

    def test_media_walks_the_tracks(self):
        first = self.show("media")
        self.assertEqual((first["state"], first["icon"]), ("playing", "pause"))
        self.run_script("media", "toggle")
        paused = self.show("media")
        self.assertEqual((paused["state"], paused["icon"], paused["text"]), ("paused", "play_arrow", first["text"]))
        self.run_script("media", "toggle")
        self.run_script("media", "next")
        self.assertNotEqual(self.show("media")["text"], first["text"])
        self.run_script("media", "next")
        stopped = self.show("media")
        self.assertEqual(stopped["state"], "stopped", "next past the last track stops")
        self.run_script("media", "toggle")
        self.assertEqual(self.show("media")["state"], "playing", "toggle from stopped plays")
        for _ in range(3):
            self.run_script("media", "next")
        self.assertEqual(self.show("media")["state"], "stopped")
        self.run_script("media", "prev")
        self.assertEqual(self.show("media")["state"], "playing", "prev from stopped plays the last track")

    def test_status_break_and_fix(self):
        ok = self.show("status")
        self.assertEqual((ok["state"], ok["text"]), ("ok", "All good"))
        self.run_script("status", "break")
        result = self.run_script("status", "show")
        self.assertEqual(result.returncode, 0, "a failing demo still exits 0")
        self.assertTrue(json.loads(result.stdout)["error"])
        self.run_script("status", "fix")
        self.assertEqual(self.show("status")["state"], "ok")

    def test_bad_input_exits_2_with_demo_on_stderr(self):
        for args in (("nope", "show"), ("toggle", "nope"), ("toggle",), ()):
            result = self.run_script(*args)
            self.assertEqual(result.returncode, 2, args)
            self.assertTrue(result.stderr.startswith("demo: "), args)
            self.assertEqual(result.stdout, "")

    def test_every_template_command_is_a_verb_the_script_takes(self):
        source = (ROOT / "qml" / "components" / "methods" / "CustomWidgetData.qml").read_text()
        calls = re.findall(r'_demo\("(\w+)", "(\w+)"\)(?: \+ " \{value\}")?', source)
        self.assertGreaterEqual(len(calls), 12)
        for template, verb in calls:
            args = [template, verb] + (["42"] if verb == "set" else [])
            result = self.run_script(*args)
            self.assertEqual(result.returncode, 0, "%s %s: %s" % (template, verb, result.stderr))


class NewNames(unittest.TestCase):
    """scripts/dev/new_names.py lists the names a branch adds, in a scratch git repo."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.repo = Path(self.tmp.name)
        write(self.repo, "qml/A.qml", "Item {\n  property int oldName: 1\n  function shared() {}\n"
                                      "  Text { text: I18n.tr(\"Shrunk to {0}% on {1}\") }\n}\n")
        write(self.repo, "qml/config/schema/s.yaml", "A:\n  type: object\n")
        write(self.repo, "docs/dev/generated/g.py", "def keepme():\n")
        git(self.repo, self.tmp.name, "init", "-q", "-b", "main")
        git(self.repo, self.tmp.name, "add", "-A")
        git(self.repo, self.tmp.name, "commit", "-q", "-m", "base")

    def run_names(self):
        out = subprocess.run([sys.executable, str(SCRIPTS / "dev" / "new_names.py"), "--json"],
                             cwd=self.repo, capture_output=True, text=True, check=True).stdout
        return json.loads(out)

    def find(self, rows, kind, name):
        hits = [r for r in rows if r["kind"] == kind and r["name"] == name]
        self.assertEqual(len(hits), 1, (kind, name, rows))
        return hits[0]

    def test_rows(self):
        write(self.repo, "qml/A.qml", "Item {\n  property int newName: 1\n  function shared() {}\n"
                                      "  Text { text: I18n.tr(\"Shrunk to {0}% on {1}\") }\n}\n")
        write(self.repo, "qml/B.qml", "Item {\n  function shared() {}\n  Text { text: I18n.tr(\"shrunk to  {0} % on {1}\") }\n}\n")
        write(self.repo, "qml/config/schema/s.yaml", "A:\n  type: object\n  newKey:\n    type: string\n    default: x\n    x-scope: machine\n")
        write(self.repo, "docs/dev/generated/g.py", "def keepme():\n\ndef skipped():\n")
        rows = self.run_names()
        self.assertEqual(self.find(rows, "function", "shared")["also"], ["qml/A.qml:3"])
        self.assertTrue(self.find(rows, "property", "newName")["moved"] is False)
        self.assertEqual(self.find(rows, "component", "B")["file"], "qml/B.qml")
        self.assertTrue(any(r["also"] for r in rows if r["kind"] == "string" and r["file"] == "qml/B.qml"))
        self.assertEqual([r["name"] for r in rows if r["file"].endswith(".yaml")], ["newKey"])
        self.assertFalse([r for r in rows if r["file"].startswith("docs/dev/generated/")])

    def test_retired_names(self):
        write(self.repo, "scripts/names.json", json.dumps({"retired": {"joinGap": {"new": "mergeGap", "why": "one name"},
                                                                       "SectionFolds.isOpen": {"new": "SectionFolds.isFoldOpen", "why": "x"}}}))
        write(self.repo, "qml/A.qml", "Item {\n  property int joinGap: 1\n  property int other: 1\n}\n")
        write(self.repo, "qml/SectionFolds.qml", "Item {\n  function isOpen() {}\n}\n")
        rows = self.run_names()
        self.assertEqual(self.find(rows, "function", "isOpen")["retired"], "SectionFolds.isFoldOpen")
        self.assertTrue(all("retired" in r for r in rows), rows)
        self.assertEqual(self.find(rows, "property", "joinGap")["retired"], "mergeGap")
        self.assertIsNone(self.find(rows, "property", "other")["retired"])
        out = subprocess.run([sys.executable, str(SCRIPTS / "dev" / "new_names.py")],
                             cwd=self.repo, capture_output=True, text=True).stdout
        self.assertIn("joinGap is retired: use mergeGap", out)

    def test_retired_names_are_qml_only(self):
        write(self.repo, "scripts/names.json", json.dumps({"retired": {"joinGap": {"new": "mergeGap", "why": "one name"},
                                                                       "opts": {"new": "options", "why": "x"}}}))
        write(self.repo, "qml/A.qml", "Item {\n  property int joinGap: 1\n}\n")
        write(self.repo, "backend/x.go", "package x\n\nfunc opts() {}\n")
        rows = self.run_names()
        self.assertEqual(self.find(rows, "property", "joinGap")["retired"], "mergeGap")
        self.assertIsNone(self.find(rows, "func", "opts")["retired"])

    def test_rename_is_moved(self):
        write(self.repo, "qml/A.qml", "Item {\n  property string oldName: \"\"\n}\n")
        self.assertTrue(self.find(self.run_names(), "property", "oldName")["moved"])

    def test_text_summary(self):
        write(self.repo, "qml/B.qml", "Item {}\n")
        out = subprocess.run([sys.executable, str(SCRIPTS / "dev" / "new_names.py")],
                             cwd=self.repo, capture_output=True, text=True).stdout
        self.assertIn("  component B  qml/B.qml:1", out)
        self.assertTrue(out.rstrip().endswith("1 names, 0 also defined elsewhere"))

    def test_js_under_tests(self):
        write(self.repo, "tests/x/Rows.js", "var rows = [];\nfunction builder() {\n  var inner = 1;\n  return inner;\n}\n")
        rows = self.run_names()
        self.find(rows, "var", "rows")
        self.find(rows, "function", "builder")
        self.assertFalse([r for r in rows if r["name"] == "inner"])

    def test_js_outside_tests_unscanned(self):
        write(self.repo, "qml/x/A.js", "var a = 1;\nfunction f() {}\n")
        write(self.repo, "data/x.js", "var a = 1;\nfunction f() {}\n")
        self.assertFalse([r for r in self.run_names() if r["file"].endswith(".js")])


class RunTests(unittest.TestCase):
    """scripts/run_tests.sh owns tests/.recording, over a stub qmltestrunner that prints what it finds."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = fixture_root(self.tmp.name, "qml", "tests-layout")
        write(self.root, "tests/tst_X.qml", "")
        self.marker = self.root / "tests/.recording"
        write(self.root, "bin/qmltestrunner",
              '#!/bin/bash\nif [[ -e "$MARKER" ]]; then echo "seen $(cat "$MARKER")"; else echo none; fi\n'
              'exit "${STUB_STATUS:-0}"\n')
        (self.root / "bin/qmltestrunner").chmod(0o755)

    def run_script(self, recording=None, status=0, names=("X",)):
        env = {**os.environ, "QT_BIN": str(self.root / "bin"), "MARKER": str(self.marker), "STUB_STATUS": str(status)}
        env.pop("AXIOM_RECORDING", None)
        if recording is not None:
            env["AXIOM_RECORDING"] = recording
        proc = subprocess.run([str(self.root / "scripts/run_tests.sh"), *names], cwd=self.root, env=env,
                              capture_output=True, text=True)
        return proc.returncode, proc.stdout + proc.stderr

    def test_a_stale_marker_is_removed_without_the_variable(self):
        write(self.root, "tests/.recording", "golden X\n")
        code, out = self.run_script()
        self.assertEqual(code, 0, out)
        self.assertIn("none", out)
        self.assertFalse(self.marker.exists())

    def test_the_marker_holds_the_variable_during_the_run(self):
        code, out = self.run_script("fixture")
        self.assertEqual(code, 0, out)
        self.assertIn("seen fixture", out)
        self.assertFalse(self.marker.exists())

    def test_the_marker_is_gone_after_a_failed_run(self):
        code, out = self.run_script("fixture", status=1)
        self.assertNotEqual(code, 0, out)
        self.assertFalse(self.marker.exists())

    def test_pixel_runs_under_xvfb(self):
        write(self.root, "scripts/engines.json", manifest_text(demo_entry()))
        write(self.root, "tests-layout/tst_DemoPixels.qml", "")
        write(self.root, "tests-layout/tst_Other.qml", "")
        write(self.root, "bin/qmltestrunner",
              '#!/bin/bash\necho "ran $(basename "${@: -1}") scale=${QT_SCALE_FACTOR:-1}"\n')
        write(self.root, "bin/xvfb-run", '#!/bin/bash\nwhile [ "$1" != -s ]; do shift; done\nshift 2\necho tagged\nexec "$@"\n')
        for stub in ("qmltestrunner", "xvfb-run"):
            (self.root / "bin" / stub).chmod(0o755)
        env = {**os.environ, "PATH": f"{self.root / 'bin'}:{os.environ['PATH']}"}
        env.pop("GITHUB_ACTIONS", None)
        for names, expected in ((("DemoPixels",), ["tagged", "ran tst_DemoPixels.qml scale=1", "tagged",
                                                   "ran tst_DemoPixels.qml scale=1.25"]),
                                (("Other",), ["ran tst_Other.qml scale=1"])):
            done = subprocess.run([str(self.root / "scripts/run_tests.sh"), *names], cwd=self.root,
                                  env={**env, "QT_BIN": str(self.root / "bin")}, capture_output=True, text=True)
            self.assertEqual(done.stdout.split("\n")[:-1], expected, done.stdout + done.stderr)


class FixturesGolden(unittest.TestCase):
    """scripts/dev/fixtures.py golden and record, in a fixture root whose run_tests.sh is a stub."""

    NAME = "BarStyleMatrix"
    PATH = "tests/bar/Matrix.js"
    DATA = {"b": {"two": "2", "one": "1"}, "a": {"key": "x"}}

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = fixture_root(self.tmp.name)
        write(self.root, "tests/.keep", "")
        write(self.root, "scripts/run_tests.sh",
              '#!/bin/bash\nroot="$(cd "$(dirname "$0")/.." && pwd)"\n'
              'echo "${AXIOM_RECORDING:-none}" >> "$root/marker-seen"\n'
              'cat "$root/log.txt"\nexit "$(cat "$root/status" 2>/dev/null || echo 0)"\n')
        (self.root / "scripts/run_tests.sh").chmod(0o755)
        self.fixtures = self.load()

    def load(self):
        import importlib.util
        spec = importlib.util.spec_from_file_location("fixtures_under_test", self.root / "scripts/dev/fixtures.py")
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        return module

    def log(self, data):
        write(self.root, "log.txt", "".join(f"@@MATRIX {g} {k}\t{v}\n" for g, keys in data.items() for k, v in keys.items()))

    def run_fixtures(self, *args):
        done = subprocess.run([sys.executable, str(self.root / "scripts/dev/fixtures.py"), *args],
                              cwd=self.root, capture_output=True, text=True)
        self.err = done.stderr
        return done.returncode, done.stdout + done.stderr

    def golden(self, *extra):
        return self.run_fixtures("golden", self.NAME, *extra)

    def seed(self, data):
        write(self.root, self.PATH, "// hand header\nvar expected = " + json.dumps(data) + ";\n")

    def allow(self, entries):
        write(self.root, "allow.json", json.dumps(entries))
        return ("--allow", str(self.root / "allow.json"))

    def marker_seen(self):
        return (self.root / "marker-seen").read_text().split()

    def test_unchanged_data_rewrites_only_the_header(self):
        self.seed(self.DATA)
        self.log(self.DATA)
        code, out = self.golden()
        self.assertEqual(code, 0, out)
        self.assertIn("data unchanged", out)
        self.assertEqual((self.root / self.PATH).read_text(), self.fixtures.golden_text(self.NAME, self.DATA))
        self.assertEqual(self.marker_seen(), ["golden", self.NAME])

    def test_changed_key_without_allow_writes_nothing(self):
        self.seed(self.DATA)
        before = (self.root / self.PATH).read_bytes()
        self.log({**self.DATA, "a": {"key": "y"}})
        code, out = self.golden()
        self.assertEqual(code, 1, out)
        self.assertIn("a key: changed, not in --allow", self.err)
        self.assertIn("nothing written", self.err)
        self.assertEqual((self.root / self.PATH).read_bytes(), before)

    def test_allowed_changed_key_is_written(self):
        self.seed(self.DATA)
        self.log({**self.DATA, "a": {"key": "y"}})
        code, out = self.golden(*self.allow({"a key": {"rule": "rule-1", "reason": "meant"}}))
        self.assertEqual(code, 0, out)
        self.assertIn("1 changed", out)
        self.assertEqual(self.fixtures.golden_data((self.root / self.PATH).read_text())["a"]["key"], "y")

    def test_allowed_key_that_did_not_change_is_refused(self):
        self.seed(self.DATA)
        before = (self.root / self.PATH).read_bytes()
        self.log(self.DATA)
        code, out = self.golden(*self.allow({"a key": {"rule": "rule-1", "reason": "meant"}}))
        self.assertEqual(code, 1, out)
        self.assertIn("in --allow but unchanged", self.err)
        self.assertEqual((self.root / self.PATH).read_bytes(), before)

    def test_first_recording_needs_no_allow(self):
        self.log(self.DATA)
        code, out = self.golden()
        self.assertEqual(code, 0, out)
        self.assertEqual((self.root / self.PATH).read_text(), self.fixtures.golden_text(self.NAME, self.DATA))

    def test_unreadable_file_runs_nothing(self):
        write(self.root, self.PATH, "var expected = {;\n")
        self.log(self.DATA)
        code, out = self.golden()
        self.assertEqual(code, 1, out)
        self.assertIn(f"can't read {self.PATH}'s data", out)
        self.assertEqual((self.root / self.PATH).read_text(), "var expected = {;\n")
        self.assertFalse((self.root / "marker-seen").exists())

    def test_added_key_needs_allow(self):
        self.seed(self.DATA)
        before = (self.root / self.PATH).read_bytes()
        self.log({**self.DATA, "a": {"key": "x", "new": "n"}})
        code, out = self.golden()
        self.assertEqual(code, 1, out)
        self.assertIn("a new: added, not in --allow", self.err)
        self.assertEqual((self.root / self.PATH).read_bytes(), before)
        code, out = self.golden(*self.allow({"a new": {"rule": "rule-1", "reason": "meant"}}))
        self.assertEqual(code, 0, out)
        self.assertIn("1 added", out)
        self.assertEqual(self.fixtures.golden_data((self.root / self.PATH).read_text())["a"]["new"], "n")

    def test_removed_key_needs_allow(self):
        self.seed({**self.DATA, "a": {"key": "x", "kept": "k"}})
        before = (self.root / self.PATH).read_bytes()
        self.log({**self.DATA, "a": {"kept": "k"}})
        code, out = self.golden()
        self.assertEqual(code, 1, out)
        self.assertIn("a key: removed, not in --allow", self.err)
        self.assertEqual((self.root / self.PATH).read_bytes(), before)
        code, out = self.golden(*self.allow({"a key": {"rule": "rule-1", "reason": "meant"}}))
        self.assertEqual(code, 0, out)
        self.assertIn("1 removed", out)
        self.assertNotIn("key", self.fixtures.golden_data((self.root / self.PATH).read_text())["a"])

    def test_key_recorded_twice_is_refused(self):
        write(self.root, "log.txt", "@@MATRIX a key\tx\n@@MATRIX a key\ty\n")
        code, out = self.golden()
        self.assertEqual(code, 1, out)
        self.assertIn("a key: recorded twice", self.err)
        self.assertFalse((self.root / self.PATH).exists())

    def test_no_recorded_cases_is_refused(self):
        write(self.root, "log.txt", "no matrix lines\n")
        code, out = self.golden()
        self.assertEqual(code, 1, out)
        self.assertIn("no cases were recorded", self.err)
        self.assertFalse((self.root / self.PATH).exists())

    def test_bad_allow_file_is_refused(self):
        self.log(self.DATA)
        write(self.root, "allow.json", "[]")
        code, out = self.golden("--allow", str(self.root / "allow.json"))
        self.assertEqual(code, 2, out)
        self.assertIn("not a JSON object", self.err)
        self.assertFalse((self.root / "marker-seen").exists())

    def test_allow_on_a_first_recording_is_refused(self):
        self.log(self.DATA)
        code, out = self.golden(*self.allow({"a key": {"rule": "rule-1", "reason": "meant"}}))
        self.assertEqual(code, 1, out)
        self.assertIn("a key: in --allow but unchanged", self.err)
        self.assertFalse((self.root / self.PATH).exists())

    def test_data_that_is_not_groups_of_keys_runs_nothing(self):
        self.log(self.DATA)
        for data in ("[]", '{"a": 1}'):
            write(self.root, self.PATH, f"var expected = {data};\n")
            code, out = self.golden()
            self.assertEqual(code, 1, out)
            self.assertIn(f"can't read {self.PATH}'s data", self.err)
            self.assertFalse((self.root / "marker-seen").exists())

    def test_a_name_in_both_homes_is_refused(self):
        fixtures = self.root / "scripts/dev/fixtures.py"
        text, n = re.subn(r"^GOLDENS = \{", f'GOLDENS = {{"{self.NAME}": "{self.PATH}", ', fixtures.read_text(), flags=re.M)
        self.assertEqual(n, 1)
        fixtures.write_text(text)
        write(self.root, "scripts/engines.json",
              manifest_text(demo_entry(tests={"rows": "tests/demo/Rows.js", "golden": {self.NAME: "tests/demo/golden.json"},
                                              "sweep": [], "pixel": []})))
        code, out = self.golden()
        self.assertEqual(code, 2, out)
        self.assertIn("keep one", out)

    def test_record_output_is_unchanged(self):
        rec = {"suite": "Suite", "test": "tst", "function": "fn", "label": "", "tag": "",
               "case": '{"op": "run", "args": [1]}', "expected": "[1]"}
        write(self.root, "log.txt", "@@FIXTURE " + json.dumps(rec).encode("utf-16-be").hex() + "\n")
        code, out = self.run_fixtures("record")
        self.assertEqual(code, 0, out)
        self.assertIn("recorded 1 cases (1 calls)", out)
        shared = self.root / "tests/fixtures/shared/Suite/tst"
        self.assertEqual((shared / "fn.0.json").read_text(), '{\n  "op": "run",\n  "args": [\n    1\n  ]\n}\n')
        self.assertEqual((shared / "fn.0.expected.json").read_text(), "[1]")
        self.assertEqual((self.root / "tests/fixtures/shared/index.json").read_text(),
                         self.fixtures.dump({"_comment": json.loads(
                             (self.root / "tests/fixtures/shared/index.json").read_text())["_comment"],
                             "cases": ["Suite/tst/fn.0"]}))
        self.assertEqual(self.marker_seen(), ["fixture"])
        self.assertFalse((self.root / "tests/.recording").exists())


if __name__ == "__main__":
    unittest.main()
