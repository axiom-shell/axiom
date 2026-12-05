#!/usr/bin/env python3
"""The one reader of the manifests: scripts/engines.json, scripts/patterns.json and scripts/names.json.

Every check and tool reads a manifest through these functions, each taking
`text` (a manifest's JSON text; None = the tree's file) so a test or a base
revision's copy goes through the same parse and validation.

  scripts/manifests.py --tests-for PATH...   the tests of the engines and patterns holding
                                             these paths, one name per line
  scripts/manifests.py --pixel-tests         the pixel test paths, one per line

engines.json lists only engines whose facade exists and only the domain folders
that exist: an engine enters when its facade is built, a domain folder when it
is created, and an entry describes the files as they are (no lifecycle key).
An engine's `files` are its files outside `folder`, and an engine is aligned
when `files` is empty and it has no baseline entry. `$flat` holds one entry per
root helper that has rows or rules tables, `{prefix, tables}`; `$domains` one
per folder under methods/ that is not an engine, `{uses, tables}` and a
`prefix` where the folder has rows. A prefix is unique across engines, `$flat`
and `$domains`. `$seams` holds one row per field or flow that crosses between
two listed engines, keyed by a lowerCamel id: `{field, shape, rate, producer,
consumers, ruleOwner}`, `producer` and each consumer naming a stage as
`<engine>.<stage>`. `--tests-for` prints the tests (the facade's test, its
`sweep`, `golden` and `pixel` names) of every engine that holds one of the
paths (its folder, `files`, `helpers`, `itemPaths`, `pluginPaths`, `adapters`,
`owners` or rows folder) and the `tests` of every pattern in scripts/patterns.json
one of the paths is a member of; scripts/dev/verify.sh runs it on the changed
files.
"""
import copy
import fnmatch
import json
import posixpath
import re
import sys

from qml_modules import ROOT

ENGINES = ROOT / "scripts" / "engines.json"
NAMES = ROOT / "scripts" / "names.json"
PATTERNS = ROOT / "scripts" / "patterns.json"

REQUIRED_KEYS = {"prefix": "", "facade": "", "files": [], "owners": [], "adapters": [], "tests": {}, "doc": "",
                 "editPoints": {}}
OPTIONAL_KEYS = {"folder": "", "helpers": [], "kits": [], "uses": [], "fedBy": {}, "intakes": {}, "itemPaths": [],
                 "pluginPaths": [], "feeder": "", "tables": {}, "alone": []}
TESTS_KEYS = {"rows": "", "golden": {}, "timeline": "", "sweep": [], "pixel": []}
FLAT_KEYS = {"prefix", "tables"}
DOMAIN_KEYS = {"uses", "tables", "prefix"}
SEAM_KEYS = {"field", "shape", "rate", "producer", "consumers", "ruleOwner"}
PATTERN_KEYS = {"prefix": "", "members": [], "doc": "", "recipe": "", "rules": [], "editPoints": {}, "tests": []}
PATTERN_SECTIONS = {"$roots", "$contentRules", "injections"}


def _load(text, file):
    """`file`'s JSON (read when `text` is None) -> (data, errors): `({}, [error])` when it can't be read or parsed."""
    rel = file.relative_to(ROOT).as_posix()
    if text is None:
        try:
            text = file.read_text()
        except OSError as e:
            return {}, [f"{rel}: can't read: {e}"]
    try:
        return json.loads(text), []
    except ValueError as e:
        return {}, [f"{rel}: not JSON: {e}"]


def _parsed(text):
    """A manifest's text -> (data, errors): the parsed object (engines, `$flat`, `$domains`, `$seams`) and
    every error found in it (bad JSON, an unknown or missing key, a prefix used twice, a `fedBy` or `intakes`
    that isn't `{stage: [object]}` with string `from`, `seam` and `rule`, a string key that isn't a string or a list key that
    isn't a list of strings, a `$seams` row with a missing or unknown key, a non-string value or a `producer` or `consumers`
    entry that isn't `<engine>.<stage>`)."""
    name = "scripts/engines.json"
    data, errors = _load(text, ENGINES)
    if errors:
        return data, errors
    if not isinstance(data, dict):
        return {}, [f"{name}: not an object"]
    errors, owners = [], {}

    def claim_prefix(owner, entry):
        if entry.get("prefix"):
            if entry["prefix"] in owners:
                errors.append(f"{name}: prefix {entry['prefix']} is used by {owners[entry['prefix']]} and {owner}")
            owners.setdefault(entry["prefix"], owner)

    def check_keys(owner, entry, allowed, what="key"):
        if not isinstance(entry, dict):
            errors.append(f"{name}: {owner} is not an object")
            return False
        for key in entry:
            if key not in allowed:
                errors.append(f"{name}: {owner}: unknown {what} {key}")
        return True

    out = {}
    for engine, entry in data.items():
        if engine in ("$flat", "$domains", "$seams"):
            continue
        if not check_keys(engine, entry, set(REQUIRED_KEYS) | set(OPTIONAL_KEYS)):
            continue
        for key in REQUIRED_KEYS:
            if key not in entry:
                errors.append(f"{name}: {engine}: missing key {key}")
        if isinstance(entry.get("tests"), dict):
            check_keys(f"{engine}.tests", entry["tests"], set(TESTS_KEYS))
            if "rows" not in entry["tests"]:
                errors.append(f"{name}: {engine}: missing key tests.rows")
        tests = entry["tests"] if isinstance(entry.get("tests"), dict) else {}
        entry = {**copy.deepcopy({**REQUIRED_KEYS, **OPTIONAL_KEYS}), **entry}
        entry["tests"] = {**copy.deepcopy(TESTS_KEYS), **tests}
        for key in ("fedBy", "intakes"):
            if not isinstance(entry[key], dict):
                errors.append(f"{name}: {engine}.{key} is not an object")
                entry[key] = {}
            bad = [s for s, items in entry[key].items() if not isinstance(items, list) or not all(
                isinstance(it, dict) and all(isinstance(it.get(k, ""), str) for k in ("from", "seam", "rule")) for it in items)]
            errors += [f"{name}: {engine}.{key}.{s} is not a list of objects with string from, seam and rule" for s in bad]
            entry[key] = {s: v for s, v in entry[key].items() if s not in bad}
        for key in ("prefix", "facade", "doc", "folder", "feeder"):
            if not isinstance(entry[key], str):
                errors.append(f"{name}: {engine}.{key} is not a string")
                entry[key] = ""
        for key in ("files", "owners", "adapters", "helpers", "kits", "uses", "itemPaths", "pluginPaths"):
            if not isinstance(entry[key], list) or not all(isinstance(p, str) for p in entry[key]):
                errors.append(f"{name}: {engine}.{key} is not a list of strings")
                entry[key] = []
        out[engine] = entry
        claim_prefix(engine, entry)
    sections = {}
    for section, allowed in (("$flat", FLAT_KEYS), ("$domains", DOMAIN_KEYS)):
        sections[section] = data.get(section, {})
        if not isinstance(sections[section], dict):
            errors.append(f"{name}: {section} is not an object")
            sections[section] = {}
        for helper, entry in sections[section].items():
            if check_keys(f"{section}.{helper}", entry, allowed):
                for key in sorted(allowed - ({"prefix"} if section == "$domains" else set())):
                    if key not in entry:
                        errors.append(f"{name}: {section}.{helper}: missing key {key}")
                        entry[key] = copy.deepcopy({**REQUIRED_KEYS, **OPTIONAL_KEYS}[key])
                claim_prefix(f"{section}.{helper}", entry)
    seams = data.get("$seams", {})
    if not isinstance(seams, dict):
        errors.append(f"{name}: $seams is not an object")
        seams = {}
    for seam, row in list(seams.items()):
        before = len(errors)
        if not check_keys(f"$seams.{seam}", row, SEAM_KEYS):
            del seams[seam]
            continue
        errors += [f"{name}: $seams.{seam}: missing key {key}" for key in sorted(SEAM_KEYS - set(row))]
        for key in ("field", "shape", "rate", "ruleOwner"):
            if key in row and not isinstance(row[key], str):
                errors.append(f"{name}: $seams.{seam}.{key} is not a string")
        for key in ("producer", "consumers"):
            many = key == "consumers"
            cells = row.get(key) if many else [row.get(key)]
            if key in row and not (isinstance(cells, list) and all(isinstance(c, str) and re.fullmatch(r"\w+\.\w+", c) for c in cells)):
                errors.append(f"{name}: $seams.{seam}.{key} is not {'a list of ' if many else ''}<engine>.<stage>")
        if len(errors) > before:
            del seams[seam]
    return {"engines": out, **sections, "$seams": seams}, errors


def engines(text=None):
    """{name: entry} of the listed engines (optional keys filled with their empty value) and the errors."""
    data, errors = _parsed(text)
    return data.get("engines", {}), errors


def flat(text=None):
    """`$flat`: {helper: {prefix, tables}}."""
    return _parsed(text)[0].get("$flat", {})


def domains(text=None):
    """`$domains`: {folder: {uses, tables, prefix?}}."""
    return _parsed(text)[0].get("$domains", {})


def _parsed_patterns(text):
    """`patterns.json`'s text -> ({"patterns", "$roots", "$contentRules"}, errors): every pattern filled to
    PATTERN_KEYS' shape (a mistyped key reset to its empty value, the entry kept) and every error found (bad JSON,
    not an object, a `$` key outside PATTERN_SECTIONS, a pattern that isn't an object (dropped), an unknown or
    missing key, a mistyped key, a prefix used twice, a `$roots` or `$contentRules` of the wrong shape, `injections`
    that isn't an object; `injections` is accepted and unread)."""
    name = "scripts/patterns.json"
    data, errors = _load(text, PATTERNS)
    out = {"patterns": {}, "$roots": [], "$contentRules": {}}
    if errors:
        return out, errors
    if not isinstance(data, dict):
        return out, [f"{name}: not an object"]
    owners = {}
    for pattern, entry in data.items():
        if pattern in PATTERN_SECTIONS:
            continue
        if pattern.startswith("$"):
            errors.append(f"{name}: unknown section {pattern}")
            continue
        if not isinstance(entry, dict):
            errors.append(f"{name}: {pattern} is not an object")
            continue
        errors += [f"{name}: {pattern}: unknown key {key}" for key in entry if key not in PATTERN_KEYS]
        errors += [f"{name}: {pattern}: missing key {key}" for key in PATTERN_KEYS if key not in entry]
        entry = {**copy.deepcopy(PATTERN_KEYS), **{k: v for k, v in entry.items() if k in PATTERN_KEYS}}
        for key in ("prefix", "doc", "recipe"):
            if not isinstance(entry[key], str):
                errors.append(f"{name}: {pattern}.{key} is not a string")
                entry[key] = ""
        for key in ("members", "rules", "tests"):
            if not isinstance(entry[key], list) or not all(isinstance(p, str) for p in entry[key]):
                errors.append(f"{name}: {pattern}.{key} is not a list of strings")
                entry[key] = []
        if not isinstance(entry["editPoints"], dict) or not all(
                isinstance(v, str) or isinstance(v, list) and all(isinstance(i, str) for i in v) for v in entry["editPoints"].values()):
            errors.append(f"{name}: {pattern}.editPoints is not an object of strings or lists of strings")
            entry["editPoints"] = {}
        if entry["prefix"]:
            if entry["prefix"] in owners:
                errors.append(f"{name}: prefix {entry['prefix']} is used by {owners[entry['prefix']]} and {pattern}")
            owners.setdefault(entry["prefix"], pattern)
        out["patterns"][pattern] = entry
    if "$roots" in data:
        if isinstance(data["$roots"], list) and all(isinstance(r, str) for r in data["$roots"]):
            out["$roots"] = data["$roots"]
        else:
            errors.append(f"{name}: $roots is not a list of strings")
    if "$contentRules" in data:
        rules = data["$contentRules"]
        if isinstance(rules, dict) and all(isinstance(k, str) and isinstance(v, str) for k, v in rules.items()):
            out["$contentRules"] = rules
        else:
            errors.append(f"{name}: $contentRules is not an object of strings")
    if "injections" in data and not isinstance(data["injections"], dict):
        errors.append(f"{name}: injections is not an object")
    return out, errors


def patterns(text=None):
    """{name: entry} of the listed patterns (every key filled, PATTERN_KEYS) and the errors."""
    data, errors = _parsed_patterns(text)
    return data["patterns"], errors


def roots(text=None):
    """`$roots` of `patterns.json`: the folders every QML file of which belongs to a pattern or an engine."""
    return _parsed_patterns(text)[0]["$roots"]


def content_rules(text=None):
    """`$contentRules` of `patterns.json`: {family rule: fnmatch glob of the files it covers}."""
    return _parsed_patterns(text)[0]["$contentRules"]


def retired(text=None):
    """`names.json`'s `retired`: ({old: {"new", "why"}}, errors). Errors: bad JSON, a top level without
    `retired`, an entry that isn't an object with a string `new` and a non-empty `why`, a key that isn't
    an identifier or `Owner.member`."""
    name = "scripts/names.json"
    data, errors = _load(text, NAMES)
    if errors:
        return data, errors
    if not isinstance(data, dict) or not isinstance(data.get("retired"), dict):
        return {}, [f"{name}: no `retired` object"]
    out, errors = {}, []
    for old, entry in data["retired"].items():
        if not re.fullmatch(r"[A-Za-z_]\w*(\.[A-Za-z_]\w*)?", old):
            errors.append(f"{name}: {old} is not an identifier or Owner.member")
        elif not (isinstance(entry, dict) and isinstance(entry.get("new"), str)
                  and isinstance(entry.get("why"), str) and entry["why"].strip()):
            errors.append(f"{name}: {old} needs an object with a string `new` and a `why`")
        else:
            out[old] = {"new": entry["new"], "why": entry["why"]}
    return out, errors


def seams(text=None):
    """`$seams`: {seam: {field, shape, rate, producer, consumers, ruleOwner}}."""
    return _parsed(text)[0].get("$seams", {})


def within(path, held):
    held = held.rstrip("/")
    return bool(held) and (path == held or path.startswith(held + "/"))


def pattern_of(path, patterns):
    """The names of the pattern(s) of `patterns()` placing the repo-relative file `path`: an exact file member beats
    every folder (ends `/`, matched by `within`) or glob (holds `*`, matched by `fnmatch`); among those the longest text
    before the first `*` (a folder's whole text) wins; a tie gives every tied pattern, sorted; none gives []."""
    ranks = {}
    for name, entry in patterns.items():
        for member in entry["members"]:
            if "*" in member:
                rank = (0, len(member.partition("*")[0])) if fnmatch.fnmatch(path, member) else None
            elif member.endswith("/"):
                rank = (0, len(member)) if within(path, member) else None
            else:
                rank = (1, 0) if path == member else None
            if rank:
                ranks.setdefault(rank, set()).add(name)
    return sorted(ranks[max(ranks)]) if ranks else []


def adapter_paths(engines):
    """The adapters and itemPaths of these engines, in order: the files whose properties forward an engine's outputs."""
    return [p for e in engines.values() for p in (*e["adapters"], *e["itemPaths"])]


def held_paths(entry):
    """The repo-relative paths (files or folders) a filled engine entry holds, empties dropped."""
    folder = entry["folder"]
    paths = [folder, *entry["files"], *(f"{folder}/{h}.qml" for h in entry["helpers"] if folder), *entry["itemPaths"],
             *entry["pluginPaths"], *entry["adapters"], *entry["owners"], posixpath.dirname(entry["tests"]["rows"])]
    return [p for p in paths if p]


def edit_point_rows(entry):
    """The `(kind, symbol)` rows of a filled engine entry's `editPoints`: the kinds case, rule, input,
    output, consumer and tuning in that order, then any other key in sorted order; a list value gives
    one row per item, in its order."""
    points, kinds = entry["editPoints"], ["case", "rule", "input", "output", "consumer", "tuning"]
    if not isinstance(points, dict):
        return []
    keys = [*(k for k in kinds if k in points), *sorted(k for k in points if k not in kinds)]
    return [(k, symbol) for k in keys for symbol in (points[k] if isinstance(points[k], list) else [points[k]])]


def tests_for(paths, text=None, pattern_text=None):
    """The test names (sorted, unique) of every engine holding one of `paths` (its facade, sweep and golden
    names and the pixel tests of its pixel list) and of the `tests` of every pattern one of `paths` is a
    member of."""
    names = set()
    test_paths = []
    for entry in engines(text)[0].values():
        if any(within(p, h) for h in held_paths(entry) for p in paths):
            tests = entry["tests"]
            names.update([entry["facade"], *tests["sweep"], *tests["golden"]])
            test_paths += tests["pixel"]
    listed = patterns(pattern_text)[0]
    for path in paths:
        for pattern in pattern_of(path, listed):
            test_paths += listed[pattern]["tests"]
    names.update(posixpath.basename(p).removesuffix(".qml").removeprefix("tst_") for p in test_paths)
    names.discard("")
    return sorted(names)


def golden_file(name, text=None):
    """The golden file `tests.golden[name]` of a listed engine, or None."""
    for entry in engines(text)[0].values():
        if name in entry["tests"]["golden"]:
            return entry["tests"]["golden"][name]
    return None


def pixel_tests(text=None):
    """Every listed engine's pixel test paths, in one list."""
    return [p for e in engines(text)[0].values() for p in e["tests"]["pixel"]]


def main():
    args = sys.argv[1:]
    if args == ["--pixel-tests"]:
        found = pixel_tests()
    elif args[:1] == ["--tests-for"]:
        found = tests_for(args[1:])
    else:
        print(__doc__.strip(), file=sys.stderr)
        sys.exit(2)
    for item in found:
        print(item)


if __name__ == "__main__":
    main()
