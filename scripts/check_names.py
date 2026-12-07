#!/usr/bin/env python3
"""The naming check: the identifiers declared under qml/, the comment banners there and under tests/ and tests-layout/, and the names scripts/names.json retires. Rules: `RULES`
below, one statement each; a failing rule's statement prints under the failures.

A hit is `<file>: <rule> <symbol>`, the symbol `<member>:<token>` (the root member enclosing it, else the
file's name) with a repeat numbered `#2`... A hit is waived by an entry in scripts/names-exceptions.json
(a file glob, or a name: the hit's token, or `Owner.member`; rules and reason; an entry that waives nothing fails).

Every hit is held to scripts/names-baseline.json, which only shrinks: a hit not in it fails, a fixed entry left
behind fails, and an entry added since the base fails unless its rule is new there, it is a `forward-rename` hit in a file an engine new there forwards through (`adapters`, `itemPaths`) or a file moved there from outside every such path of the base, or it moved to another file.

  scripts/check_names.py                        every hit; exit 1 on any
  scripts/check_names.py --files F...           the hits and baseline entries of these files only
  scripts/check_names.py --base REF             read the base from REF (default: HEAD^1 in CI, else the merge-base
                                                with origin/main)
  scripts/check_names.py --update-baseline      add the hits of a rule the same change adds or the `forward-rename` hits of an engine it lists or of a file moved into its forwarder paths, re-key a moved entry,
                                                drop the fixed ones
"""
import argparse
import os
import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gen_docs  # noqa: E402
import manifests  # noqa: E402
import qml_modules  # noqa: E402

ROOT = qml_modules.ROOT
SELF = "scripts/check_names.py"
BASELINE = "scripts/names-baseline.json"
MANIFEST = manifests.ENGINES.relative_to(ROOT).as_posix()
EXCEPTIONS = ROOT / "scripts" / "names-exceptions.json"
TEST_DIRS = ("tests/", "tests-layout/")  # read for `banner-style` only: test code keeps its own conventions

RULES = {
    "bool-is-prefix": "a bool is the bare state word (`dirty`, `visible`); `is<Noun>` only for a kind test",
    "side-order": "a side's attribute puts the side first (`startJoined`, not `joinedStart`); a coordinate puts it last (`boxStart`)",
    "getter-pairs": "one suffix per noun: Of reads an attribute, For answers a question, On names a screen, At a position",
    "signal-shape": "events are past tense (`closed`), requests are `<verb>Requested`; a `<x>Changed` signal belongs to a property `<x>`",
    "handler-shaped-property": "a property never starts `on[A-Z]`: it reads as a handler",
    "callback-param": "`done` is called once with the answer, `handler` on every event; never `callback`, `cb`, `then` or `fn`",
    "unit-suffix": "ms, px and fractions are unsuffixed (`delay`, `size`); readers convert once, outside qml/config/ nothing divides by 100",
    "collection-suffix": "lists and maps are plural nouns (`items`), never `List`, `Map` or `Set`",
    "short-params": "public parameters are full words; only `i j k n x y` and two-letter words (`id`, `to`) are short",
    "acronym-case": "acronyms are word-cased (`Url`, `Ipc`); the listed exceptions are in scripts/names-exceptions.json",
    "spelling": "American spelling in identifiers (`center`, `color`, `canceled`, `behavior`, `gray`)",
    "retired": "a retired name (scripts/names.json > retired): use its `new`",
    "object-keys": "rects are `{x, y, width, height}`, spans `{start, end}` or `{near, far}`; never `w`, `h`, `lo`, `hi`, `from`, `to` or `extent` keys",
    "forward-rename": "a read-only property that only forwards an output of an input, record or engine owner keeps the output's name",
    "timer-name": "timers are named for what they fire: `…Soon`, `…Tick` or `…Timeout`",
    "banner-style": "one banner style: `// -- Name --`",
    "positional-args": "at most 4 positional parameters; a stage takes one object",
}

# The kinds `is<Noun>` may test: a type of thing, not a state
KIND_TESTS = {"Break", "Color", "Custom", "Day", "Desktop", "DesktopMonitor", "Entry", "Hex", "Input", "Label", "Local",
              "Master", "Mic", "Run", "Screen", "Section", "Slider", "Streams", "Symbol", "Task", "User", "Value"}
REQUEST_VERBS = "show|hide|toggle|open|close|save|reset|remove|select"
CALLBACK_PARAMS = {"callback", "cb", "then", "fn"}
SHORT_PARAMS_OK = set("ijknxy") | {"id", "on", "to", "at", "by", "up", "ok"}

GETTER = re.compile(r"([a-z]\w*?)(Of|For|On|At)")
OBJECT_KEY = re.compile(r'[{,]\s*"?(w|h|lo|hi|from|to|extent)"?\s*:')
FORWARD = re.compile(r"\breadonly\s+property\s+(?!alias\b)\S+\s+(\w+)\s*:\s*([A-Za-z_]\w*)\.([a-z_]\w*)\s*;?\s*$", re.M)
TIMER = re.compile(r"\bTimer\s*\{")
BANNER = re.compile(r"^[ \t]*//[ \t]*(?:([=#*~-]{3,}).*|.*[^-](-{3,}))[ \t]*$", re.M)
SIDE_KEY = re.compile(r'"(\w+(?:Start|End))"\s*:\s*(?:true|false)\b')
SIDE_OK = re.compile(r"(?:^_*(?:at|from)|(?:At|From))(?:Start|End)$|^_*can[A-Z]")


def _bool_is_prefix(src, facts):
    return [(at, name) for typ, name, at in src.properties
            if typ == "bool" and re.fullmatch(r"is[A-Z]\w*", name) and name[2:] not in KIND_TESTS]


def _side_order(src, facts):
    return ([(at, name) for typ, name, at in src.properties
             if typ == "bool" and re.fullmatch(r"\w+(?:Start|End)", name)
             and not SIDE_OK.search(name)]
            + [(m.start(), m.group(1)) for m in SIDE_KEY.finditer(src.stripped) if not SIDE_OK.search(m.group(1))])


def _getter_pairs(src, facts):
    return [(at, name) for name, _, at in src.functions
            if (m := GETTER.fullmatch(name.lstrip("_"))) and len(facts["suffixes"][m.group(1)]) > 1]


def _signal_shape(src, facts):
    found = []
    for name, _, at in src.signals:
        noun = name.removesuffix("Changed")
        if name.endswith("Changed") and noun and not any(p == noun for _, p, _ in src.properties):
            found.append((at, name))
        elif re.fullmatch(rf"(?:{REQUEST_VERBS})(?:[A-Z]\w*)?", name) and not re.search(r"[a-z]ed$", name):
            found.append((at, name))
    return found


def _handler_shaped_property(src, facts):
    return [(at, name) for _, name, at in src.properties if re.fullmatch(r"on[A-Z]\w*", name)]


def _callback_param(src, facts):
    return [(at, p) for _, params, at in src.functions for p in params if p in CALLBACK_PARAMS]


def _unit_suffix(src, facts):
    found = [(at, name) for name, at in src.declared() if at is not None and re.search(r"[a-z](?:Ms|Px)$", name)]
    if not src.rel.startswith("qml/config/"):
        ends = {gen_docs.skip_balanced(src.code, m.end() - 1)
                for m in re.finditer(r"\bMath\.(?:round|floor|ceil)\(", src.code)}
        found += [(src.at(m.start()), "/ 100") for m in re.finditer(r"/\s*100\b", src.code)
                  if len(src.code[:m.start()].rstrip()) not in ends]
    return found


def _collection_suffix(src, facts):
    return [(at, name) for typ, name, at in src.properties
            if re.fullmatch(r"\w+Set", name) or re.fullmatch(r"\w+(?:List|Map)", name) and (typ == "var" or typ.startswith("list<"))]


def _short_params(src, facts):
    return [(at, p) for name, params, at in src.functions if not name.startswith("_") for p in params
            if re.fullmatch(r"[A-Za-z]{1,2}", p) and p not in SHORT_PARAMS_OK | CALLBACK_PARAMS]


def _acronym_case(src, facts):
    found = []
    for name, at in src.declared():
        word = name.lstrip("_")
        if "_" in word:
            continue
        for run in re.finditer(r"[A-Z]{3,}", word):
            token = run.group()
            if re.match(r"[a-z]{2}", word[run.end():]):
                token = token[:-1]
            if len(token) >= 3:
                found.append((at, token))
    return found


def _spelling(src, facts):
    return [(at, name) for name, at in src.declared() if re.search(
        r"(?:^_*|(?<=_)|(?<=[a-z0-9])(?=[A-Z]))(?:[Cc]entre|[Cc]olour|[Cc]ancelled|[Bb]ehaviour|[Gg]rey)", name)]


def _retired(src, facts):
    """A retired plain name declared (the file stem included: a type key's site is its `.qml` file) or read as a
    lowercase `.key`; a dotted one as `Owner.member`, or the `function member` of `Owner.qml`."""
    plain = [k for k in facts["retired"] if "." not in k]
    found = [(at, name) for name, at in src.declared() if name in plain]
    found += [(src.at(m.start()), m.group(1)) for m in re.finditer(r"\.(\w+)\b", src.code) if m.group(1) in plain and m.group(1)[0].islower()]
    for key in facts["retired"]:
        owner, dot, member = key.partition(".")
        if dot:
            found += [(src.at(m.start()), key) for m in re.finditer(rf"\b{owner}\.{member}\b", src.code)]
            if src.stem == owner:
                found += [(at, key) for name, _, at in src.functions if name == member]
    return found


def _object_keys(src, facts):
    if not manifests.within(src.rel, qml_modules.METHODS):
        return []
    return [(m.start(1), m.group(1)) for m in OBJECT_KEY.finditer(src.stripped)]


def _forward_rename(src, facts):
    if not any(manifests.within(src.rel, p) for p in facts["forwarders"]):
        return []
    own = set(qml_modules.ID.findall(src.code))
    return [(src.at(m.start()), m.group(1)) for m in FORWARD.finditer(src.code)
            if m.group(1) != m.group(3) and m.group(2) not in own
            and (not m.group(2)[0].isupper() or m.group(2) in facts["owners"])]


def _timer_name(src, facts):
    names = [(at, name) for typ, name, at in src.properties if typ == "Timer"]
    for m in TIMER.finditer(src.code):
        body = src.code[m.end():gen_docs.skip_balanced(src.code, m.end() - 1)]
        if (declared := qml_modules.ID.search(body)) and declared.group(1) != "root":
            names.append((src.at(m.start()), declared.group(1)))
    return [(at, name) for at, name in names if not re.search(r"(?:Soon|Tick|Timeout)$", name)]


def _banner_style(src, facts):
    found = []
    for m in BANNER.finditer(src.text):
        line = src.text.count("\n", 0, m.start())
        found.append((src.starts[line], m.group(1) or m.group(2)))
    return found


def _positional_args(src, facts):
    if not manifests.within(src.rel, qml_modules.METHODS):
        return []
    return [(at, name) for name, params, at in src.functions if len(params) > 4 and not name.startswith("_")]


DETECTIONS = {
    "bool-is-prefix": _bool_is_prefix, "side-order": _side_order, "getter-pairs": _getter_pairs,
    "signal-shape": _signal_shape, "handler-shaped-property": _handler_shaped_property,
    "callback-param": _callback_param, "unit-suffix": _unit_suffix, "collection-suffix": _collection_suffix,
    "short-params": _short_params, "acronym-case": _acronym_case, "spelling": _spelling, "retired": _retired,
    "object-keys": _object_keys, "forward-rename": _forward_rename, "timer-name": _timer_name,
    "banner-style": _banner_style, "positional-args": _positional_args,
}


def survey(only=None, files=None):
    """({file: {rule: [symbol]}} past the exceptions, errors): every hit of the rules in `only` (default all),
    in `files` (repo-relative paths; default all). The facts a rule reads across files cover the whole tree;
    with `files` the exceptions that waive nothing aren't reported (that is a whole-tree fact)."""
    retired, errors = manifests.retired()
    sources = [qml_modules.Source(f.relative_to(ROOT).as_posix(), f.read_text()) for f in qml_modules.qml_files() if f.is_file()]
    sources += [qml_modules.Source(f.relative_to(ROOT).as_posix(), f.read_text()) for d in TEST_DIRS
                for f in sorted((ROOT / d).rglob("*")) if f.suffix in (".qml", ".js") and f.is_file()]
    suffixes = {}
    for src in sources:
        if src.rel.startswith(TEST_DIRS):
            continue
        for name, _, _ in src.functions:
            if m := GETTER.fullmatch(name.lstrip("_")):
                suffixes.setdefault(m.group(1), set()).add(m.group(2))
    forwarders = manifests.adapter_paths(manifests.engines()[0])
    engines = manifests.engines()[0].values()
    owners = {e["facade"] for e in engines} | {Path(o).stem for e in engines for o in e["owners"]}
    facts = {"retired": retired, "suffixes": suffixes, "forwarders": forwarders, "owners": owners}
    hits = qml_modules.Hits()
    for src in sources:
        if files is not None and src.rel not in files:
            continue
        for rule, detect in DETECTIONS.items():
            if (only is None or rule in only) and (rule == "banner-style" or not src.rel.startswith(TEST_DIRS)):
                found = detect(src, facts)
                hits.add_at(src.rel, rule, src.text, [(at, token) for at, token in found if at is not None])
                for at, token in found:
                    if at is None:
                        hits.add(src.rel, rule, f"{src.stem}:{token}")
    found = hits.found()
    exceptions, more = qml_modules.load_exceptions(EXCEPTIONS, set(RULES))
    stale = qml_modules.waive(found, exceptions, "scripts/names-exceptions.json")
    return found, errors + more + (stale if files is None else [])


def retired_sites():
    """The `names.json` retired keys with a site under qml/ that no exception waives."""
    found, _ = survey(only=("retired",))
    return {re.sub(r"#\d+$", "", symbol.rpartition(":")[2])
            for rules in found.values() for symbol in rules.get("retired", ())}


def _newly_forwarding(base):
    """The files an engine absent from the base's manifest forwards through (its `adapters` and `itemPaths`, expanded), and
    the forwarder files a rename pair against the base moved in from outside every forwarder path the base lists."""
    newly = qml_modules.new_listed(base, MANIFEST, manifests.engines, lambda entry: manifests.adapter_paths({"": entry}))
    text = qml_modules.file_at(base, MANIFEST)
    if text is None:
        return newly
    held = manifests.adapter_paths(manifests.engines(text=text)[0])
    pairs = subprocess.run(["git", "diff", "-M", "--name-status", base, "--"], cwd=ROOT, capture_output=True, text=True)
    if pairs.returncode:
        raise ValueError(f"can't list the renames since {base}: {pairs.stderr.strip()}")
    moved = {line.split("\t")[2] for line in pairs.stdout.splitlines()
             if line.startswith("R") and not any(manifests.within(line.split("\t")[1], p) for p in held)}
    return newly | moved & set(qml_modules.expand(manifests.adapter_paths(manifests.engines()[0]), ".qml"))


def _new_entry(newly):
    """The ratchet's `new_entry` predicate: a `forward-rename` finding that `newly` holds."""
    return lambda file, rule, symbol: rule == "forward-rename" and file in newly


def check(base, files=None):
    new_rules = qml_modules.new_rules(base, SELF, RULES)
    newly = _newly_forwarding(base)
    found, errors = survey(files=files)
    return errors + qml_modules.ratchet(found, BASELINE, base, new_rules, files=files,
                                        new_entry=_new_entry(newly))


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--base", default=None)
    parser.add_argument("--update-baseline", action="store_true")
    parser.add_argument("--files", nargs="+", default=None)
    args = parser.parse_args()
    base = args.base or qml_modules.default_base()
    files = None if args.files is None else {Path(os.path.relpath(f, ROOT) if Path(f).is_absolute() else f).as_posix() for f in args.files}
    try:
        if args.update_baseline:
            new_rules = qml_modules.new_rules(base, SELF, RULES)
            newly = _newly_forwarding(base)
            found, errors = survey()
            if not errors:
                count = qml_modules.add_to_baseline(found, BASELINE, new_rules, base=base,
                                                    new_entry=_new_entry(newly))
                print(f"{count} entries in {BASELINE}")
                return
        else:
            errors = check(base, files)
    except ValueError as e:
        errors = [str(e)]
    if errors:
        print("\n".join(errors))
        for line in qml_modules.rule_statements(errors, RULES):
            print(line)
        print(f"\n{len(errors)} naming check failure(s)")
        sys.exit(1)
    print("names ok")


if __name__ == "__main__":
    main()
