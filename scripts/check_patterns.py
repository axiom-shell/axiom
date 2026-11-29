#!/usr/bin/env python3
"""The pattern check: every QML file under scripts/patterns.json's `$roots` belongs to one pattern or engine, each
pattern's pointers exist, and the family rules hold. Rules: `RULES` below, one statement each; a failing rule's
statement prints under the failures.

A hit is `<file>: <rule> <symbol>`, the symbol `<member>:<token>` (the root member enclosing it, else the file's
name) with a repeat numbered `#2`... A manifest-keyed hit is keyed by scripts/patterns.json, its symbol
`<pattern>.<key>:<value>`. A hit is waived by an entry in scripts/patterns-exceptions.json (a file glob, or a name:
the hit's token; rules and reason; an entry that waives nothing fails).

Every hit is held to scripts/patterns-baseline.json, which only shrinks: a hit not in it fails, a fixed entry left
behind fails, and an entry added since the base fails unless its rule is new there, its file is a member of a pattern
new there, or it moved to another file.

  scripts/check_patterns.py                     every hit; exit 1 on any
  scripts/check_patterns.py --base REF          read the base from REF (default: HEAD^1 in CI, else the merge-base
                                                with origin/main)
  scripts/check_patterns.py --update-baseline   add the hits of a rule the same change adds or of a pattern it first
                                                lists, re-key a moved entry, drop the fixed ones
"""
import argparse
import fnmatch
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import check_engines  # noqa: E402
import gen_docs  # noqa: E402
import manifests  # noqa: E402
import qml_modules  # noqa: E402

ROOT = qml_modules.ROOT
MANIFEST = manifests.PATTERNS.relative_to(ROOT).as_posix()
SELF = "scripts/check_patterns.py"
EXCEPTIONS = ROOT / "scripts" / "patterns-exceptions.json"
BASELINE = "scripts/patterns-baseline.json"
PRESSABLE_FILE = "qml/components/reusable/Pressable.qml"
THRESHOLD_FILE = "qml/config/Widget.qml"
FAMILY_RULES = {"piece-home", "pressable", "drag-threshold"}
PIECE_HOME_FOLDERS = ("qml/components/reusable", "qml/components/content/parts")
# A MouseArea's own handler (depth 1), a `// not Pressable: <why>` line, and a drag test: a pointer delta in a Math.hypot or
# Math.abs compared with an integer, or a `threshold` property set to one
PRESS_HANDLER = re.compile(r"(?<![\w.])on(?:Clicked|Pressed)\s*:")
NOT_PRESSABLE = re.compile(r"\s*// not Pressable:\s*\S")
DRAG_TEST = re.compile(r"Math\.(?:hypot|abs)\(((?:[^()]|\([^()]*\))*)\)\s*(?:<=?|>=?)\s*(\d+)(?![\w.])")
POINTER_DELTA = re.compile(r"mouse|point|press|[sS]tart|\bfrom\.|\bd[xy]\b|drag|delta")
THRESHOLD_PROP = re.compile(r"\bproperty\s+(?:real|int)\s+threshold\s*:\s*(\d+)\s*$", re.M)

RULES = {
    "placed": "a `.qml` file under a `$roots` folder that no pattern lists, or two list alike, and no engine holds; a pattern `members` entry that matches no file or names a folder without its `/`",
    "doc": "a pattern's `doc` that is empty or not a file",
    "edit-points": "an `editPoints` value that is neither an existing repo path, a QML stem under qml/ nor a member of one; a `recipe` or `tests` path that isn't a file",
    "layering": "an import cycle between QML modules (the service folders count as one), or an import of a higher layer (methods, then qs.config, then qs.services, then every other module; qs.config may import qs.services.core)",
    "engine-trace": "EngineTrace used in a pattern member outside qml/services/core/EngineTrace.qml and an engine's owners, adapters and itemPaths",
    "piece-home": "a piece in reusable/ or content/parts/ whose users span fewer than two areas (a Styled piece excepted)",
    "pressable": "a MouseArea with its own onClicked or onPressed, outside Pressable.qml, with no `// not Pressable: <why>` line above it",
    "drag-threshold": "a pointer delta compared with an integer literal, or a `threshold` property set to one, anywhere but qml/config/Widget.qml",
}


def _placed(hits, patterns):
    engines = manifests.engines()[0]
    held = [p for entry in engines.values() for p in manifests.held_paths(entry)]
    for f in qml_modules.qml_files():
        rel = f.relative_to(ROOT).as_posix()
        if not any(manifests.within(rel, r) for r in manifests.roots()) or any(manifests.within(rel, h) for h in held):
            continue
        placed = manifests.pattern_of(rel, patterns)
        if len(placed) != 1:
            hits.add(rel, "placed", f"{f.stem}:{','.join(placed) or 'no pattern'}")
    for name, entry in patterns.items():
        for member in entry["members"]:
            if not qml_modules.expand([member]) or "*" not in member and not member.endswith("/") and (ROOT / member).is_dir():
                hits.add(MANIFEST, "placed", f"{name}.members:{member}")


def _doc(hits, patterns):
    for name, entry in patterns.items():
        doc = entry["doc"]
        if not doc or not (ROOT / doc).is_file():
            hits.add(MANIFEST, "doc", f"{name}.doc:{doc}")


def _edit_points(hits, patterns):
    members = {}
    for f in qml_modules.expand(["qml"], ".qml"):
        members.setdefault(Path(f).stem, set()).update(m["name"] for m in gen_docs.parse_qml(ROOT / f)[1])
    for name, entry in patterns.items():
        for kind, symbol in manifests.edit_point_rows(entry):
            stem, _, member = str(symbol).partition(".")
            found = (ROOT / symbol).exists() if "/" in symbol else stem in members and (not member or member in members[stem])
            if not found:
                hits.add(MANIFEST, "edit-points", f"{name}.editPoints.{kind}:{symbol}")
        if entry["recipe"] and not (ROOT / entry["recipe"]).is_file():
            hits.add(MANIFEST, "edit-points", f"{name}.recipe:{entry['recipe']}")
        for test in entry["tests"]:
            if not (ROOT / test).is_file():
                hits.add(MANIFEST, "edit-points", f"{name}.tests:{test}")


def _layer(module):
    """A module's layer: methods 0, qs.config 1, a service folder 2, every other module 3."""
    if module == "qs.components.methods" or module.startswith("qs.components.methods."):
        return 0
    if module == "qs.config":
        return 1
    return 2 if module == "qs.services" or module.startswith("qs.services.") else 3


def _cycle_unit(module):
    """A module's node in the cycle graph: the service folders are one."""
    return "qs.services" if _layer(module) == 2 else module


def _layering(hits, usage):
    """Cycles (a file's imports on a cycle edge of the cycle-unit graph, one hit per type of the imported module the file names,
    else one for the module) and imports of a higher layer (qs.config may import qs.services.core)."""
    files = [f.relative_to(ROOT).as_posix() for f in qml_modules.qml_files()]
    modules = {f: qml_modules.module_name(Path(f).parent.relative_to("qml")) for f in files}
    stems = {}
    for f, module in modules.items():
        stems.setdefault(module, set()).add(Path(f).stem)
    imports = {}
    for f in files:
        for module in set(check_engines.IMPORT.findall(qml_modules.blank_comments((ROOT / f).read_text()))):
            if (module == "qs" or module.startswith("qs.")) and module != modules[f]:
                imports.setdefault((modules[f], module), []).append(f)
    graph = {}
    for a, b in imports:
        if _cycle_unit(a) != _cycle_unit(b):
            graph.setdefault(_cycle_unit(a), []).append(_cycle_unit(b))
    on_cycle = set(qml_modules.cycle_edges(graph))
    for (a, b), importers in sorted(imports.items()):
        for f in importers:
            if (_cycle_unit(a), _cycle_unit(b)) in on_cycle:
                named = sorted(s for s in stems.get(b, ()) if re.search(rf"\b{re.escape(s)}\b", usage.files[f]))
                for symbol in named or [b]:
                    hits.add(f, "layering", f"cycle:{symbol}")
            if _layer(a) < _layer(b) and (a, b) != ("qs.config", "qs.services.core"):
                hits.add(f, "layering", f"{Path(f).stem}:{b}")


def _engine_trace(hits, patterns):
    engines = manifests.engines()[0]
    held = [*manifests.adapter_paths(engines), *(p for e in engines.values() for p in e["owners"])]
    for f in sorted({m for entry in patterns.values() for m in qml_modules.expand(entry["members"], ".qml")}):
        if f == check_engines.TRACE_FILE or any(manifests.within(f, h) for h in held):
            continue
        text = (ROOT / f).read_text()
        hits.add_at(f, "engine-trace", text, [(m.start(), f"EngineTrace.{m.group(1)}")
                                               for m in check_engines.TRACE.finditer(qml_modules.blank_comments(text))])


def _area(user, piece):
    """The area of a user of a piece: content/<Type> for a content module's file using a content/parts piece, else the
    folder under qml/components, services, config or shell."""
    parts = Path(user).parts[1:]
    if parts[0] != "components":
        return parts[0]
    if parts[1] == "content" and len(parts) > 3 and manifests.within(piece, "qml/components/content/parts"):
        return f"content/{parts[2]}"
    return parts[1]


def _piece_users(piece, direct, seen):
    """The files using a piece (`direct`: each piece's users), a user that is itself a piece replaced by its own users
    (seen: the pieces resolved already)."""
    users = set()
    for user in direct[piece]:
        if user not in direct:
            users.add(user)
        elif user not in seen:
            seen.add(user)
            users |= _piece_users(user, direct, seen)
    return users


def _piece_home(hits, patterns, usage):
    """A piece of reusable/ or content/parts/ (a member of a pattern listing piece-home) used from fewer than two areas."""
    pieces = {f for entry in patterns.values() if "piece-home" in entry["rules"]
              for f in qml_modules.expand(entry["members"], ".qml") if any(manifests.within(f, d) for d in PIECE_HOME_FOLDERS)}
    direct = {p: usage.naming(Path(p).stem, exclude=(p,)) for p in pieces}
    for piece in sorted(pieces):
        if Path(piece).stem.startswith("Styled"):
            continue
        areas = {_area(u, piece) for u in _piece_users(piece, direct, {piece})}
        if len(areas) < 2:
            hits.add(piece, "piece-home", f"{Path(piece).stem}:{next(iter(areas), 'no users')}")


def _pressable(hits):
    """A MouseArea with its own onClicked or onPressed and no `// not Pressable: <why>` line above it, outside Pressable.qml."""
    glob = manifests.content_rules()["pressable"]
    for f in qml_modules.qml_files():
        rel = f.relative_to(ROOT).as_posix()
        if not fnmatch.fnmatch(rel, glob) or rel == PRESSABLE_FILE:
            continue
        text = f.read_text()
        code = qml_modules.blank_comments(text)
        lines = text.split("\n")
        found = []
        for m in re.finditer(r"\bMouseArea\s*\{", code):
            depth = 0
            for t in re.finditer(r"[{}]|" + PRESS_HANDLER.pattern, qml_modules.blank_strings(code[m.start():])):
                depth += (t.group() == "{") - (t.group() == "}")
                if depth == 1 and t.group() not in "{}":
                    above = [l for l in lines[:code.count("\n", 0, m.start())] if l.strip()]
                    if not (above and NOT_PRESSABLE.match(above[-1])):
                        found.append((m.start(), "MouseArea"))
                    break
                if not depth:
                    break
        hits.add_at(rel, "pressable", text, found)


def _drag_threshold(hits):
    """A pointer delta compared with an integer, or a threshold property set to one, outside Widget.qml."""
    glob = manifests.content_rules()["drag-threshold"]
    for f in qml_modules.qml_files():
        rel = f.relative_to(ROOT).as_posix()
        if not fnmatch.fnmatch(rel, glob) or rel == THRESHOLD_FILE:
            continue
        text = f.read_text()
        code = qml_modules.blank_comments(text)
        found = [(m.start(), m.group(2)) for m in DRAG_TEST.finditer(code) if POINTER_DELTA.search(m.group(1))]
        found += [(m.start(1), m.group(1)) for m in THRESHOLD_PROP.finditer(code)]
        hits.add_at(rel, "drag-threshold", text, found)


def _manifest_errors(patterns):
    """The manifest's own errors past the reader's: a rule id that isn't a family rule, a prefix the engine manifest uses."""
    errors = [f"{MANIFEST}: {name}.rules names {rule}, not a family rule"
              for name, entry in patterns.items() for rule in entry["rules"] if rule not in FAMILY_RULES]
    errors += [f"{MANIFEST}: $contentRules names {rule}, not a family rule"
               for rule in manifests.content_rules() if rule not in FAMILY_RULES]
    claimed = {e.get("prefix"): name for section in (manifests.engines()[0], manifests.flat(), manifests.domains())
               for name, e in section.items() if e.get("prefix")}
    errors += [f"{MANIFEST}: prefix {entry['prefix']} is used by {name} and scripts/engines.json {claimed[entry['prefix']]}"
               for name, entry in patterns.items() if entry["prefix"] in claimed]
    return errors


def survey():
    """({file: {rule: [symbol]}} past the exceptions, errors): every hit of every rule."""
    patterns, errors = manifests.patterns()
    hits = qml_modules.Hits()
    _placed(hits, patterns)
    _doc(hits, patterns)
    _edit_points(hits, patterns)
    usage = gen_docs.Usage()
    _layering(hits, usage)
    _engine_trace(hits, patterns)
    _piece_home(hits, patterns, usage)
    _pressable(hits)
    _drag_threshold(hits)
    found = hits.found()
    exceptions, more = qml_modules.load_exceptions(EXCEPTIONS, set(RULES))
    return found, errors + _manifest_errors(patterns) + more + qml_modules.waive(found, exceptions, "scripts/patterns-exceptions.json")


def _new_rules(base):
    """The rule ids absent from the base's RULES and the files of each pattern absent from the base's manifest;
    ValueError when the base can't be read."""
    return (qml_modules.new_rules(base, SELF, RULES)
            | qml_modules.new_listed(base, MANIFEST, manifests.patterns, lambda entry: entry["members"]))


def check(base):
    new_rules = _new_rules(base)
    found, errors = survey()
    return errors + qml_modules.ratchet(found, BASELINE, base, new_rules)


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--base", default=None)
    parser.add_argument("--update-baseline", action="store_true")
    args = parser.parse_args()
    base = args.base or qml_modules.default_base()
    try:
        if args.update_baseline:
            new_rules = _new_rules(base)
            found, errors = survey()
            if not errors:
                print(f"{qml_modules.add_to_baseline(found, BASELINE, new_rules, base=base)} entries in {BASELINE}")
                return
        else:
            errors = check(base)
    except ValueError as e:
        errors = [str(e)]
    if errors:
        print("\n".join(errors))
        for line in qml_modules.rule_statements(errors, RULES):
            print(line)
        print(f"\n{len(errors)} pattern check failure(s)")
        sys.exit(1)
    print("patterns ok")


if __name__ == "__main__":
    main()
