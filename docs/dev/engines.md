# Engines

## Purpose
No module under `qml/components/methods/` is an engine today. This page is what an engine is, the roles around it and the rules a new engine follows; `scripts/check_engines.py` checks the rules its docstring lists, and review holds an engine to the rest.
Read it before adding a decision module to `qml/components/methods/`, before writing rule rows for a helper, and before changing `tests/EngineRows.qml`.

## Model
### What an engine is
An **engine** is a pure QML decision module in `qml/components/methods/<engine>/`, entered through one facade `<Name>Engine`. The folder is the facade's stem minus `Engine`, lower-cased: `ExampleEngine` lives in `example/`.

A domain is an engine when it:
- takes inputs from more than one owner;
- answers more than one host;
- has at least two of: a model step over a set, a per-request decision at rest, a reducer over time, a per-frame drawn form (the four stages below).

**Not an engine:** a one-decision rule helper with one consumer (`NotificationLevel`, `WindowOrder`, `Search`, `PomodoroCycle`); a parser of an outside format (`HyprState`, `NiriState`); a domain's pure helpers with no stage (`LayerArrange`, `LayerStack`); a generic utility (`Utils`, `ScreenEdge`, `Tone`); a surface (a prompt, a power menu: hosts of engines). These stay at the `methods/` root or in their domain folder. An engine is also not a service with logic in it, a host calling helpers in sequence, or a folder of helpers sharing a prefix.

`OSDEngine` (`qml/components/methods/OSDEngine.qml`) carries the name but has no `api`; the runner treats it as a helper.

### Roles
| Role | What it is | Lives |
|---|---|---|
| **Facade** | one `pragma Singleton` `<Domain>Engine` of at most 200 lines; members in this order: `api`, `tuning`, the stage functions in stage order (`model`, `solve`, `reduce`, `drawn`), then extras; each stage destructures, calls named internals, returns | `methods/<engine>/<Name>Engine.qml` |
| **Internal file** | stage bodies and rule tables | `methods/<engine>/` |
| **Kit** | pure per-item formulas the engine's own drawing items call per delegate; the manifest's `kits` lists them | `methods/<engine>/` |
| **Feeder** | one owner member that returns the shell values (`env`) or a reducer's `entries`, with a `// reads:` line per config read; it gathers async inputs before the owner runs the engine; the manifest's `feeder` names it | in the owner |
| **Owner** | runs `model` and `reduce` (and `solve` for inputs it gathers and for its own surfaces); keeps lists with `KeptList` and objects with `Utils.keepEqual`; holds a reducer's memory in one `_prev` property; applies `effects` one turn after the run; logs `problems` | an existing `*Manager`, a reader, an editor service, or a per-instance base |
| **Adapter** | the one item per host kind that builds the `request`, calls `solve` and `drawn` in one binding each and maps the result to typed scalar properties; it holds `solve`'s `prev` | the host's folder |
| **Host** | windows, items, focus, IPC targets and animations (`SlideAnimation`, `Glide`); reads adapter properties and owner outputs, applies them, and never calls a facade | `hosts/`, `surfaces/` |
| **Plug-in** | a folder of declarations (and a watcher) found by schema `kinds`; it calls only what its folder and the facade's declared extras offer | `surfaces/<area>/systems/<Type>/`, `bar/widgets/<Type>/`, `content/<Type>/` |

### Stages
Four facade verbs plus two impure steps. Every engine's stages follow this table.

| Verb | Allowed input keys (required in **bold**) | Output (all keys present) | Rate | Caller | Never takes |
|---|---|---|---|---|---|
| **`model`** | **one of `config`/`state`**, `env`, `tuning` | `{<model noun>, problems}` | the whole set per owner key (a screen, an editor draft) when an input changes; at most once per turn (`KeptList` with `oncePerTurn`) | owners | `prev`, `now`, `event`, `request`, `motion` |
| **`solve`** | **`request`**, `model`, `prev`, `env`, `tuning` | `result` with `rule`/`rules` on decided objects, `problems` | per request change, at rest; never per animation frame | adapters (one binding); owners for inputs they gather and for their own surfaces | `now`, `motion`, `event`, `entries`, `state` |
| **`reduce`** | **`prev`**, **`now`**, **`entries` and/or `event`** (`api.reduce.in` names which; `event: null` on a run caused by anything but an event), `state`, `env`, `config`, `tuning` | `{<noun>, effects, next, problems}`, JSON-plain | on each event, each entries change and each change of its `state`, `env` or `config` (synchronously, in the call or notification that brought it), and again at `next`; never per frame | owners | `motion`, `request`, `result` |
| **`drawn`** | **`result`**, **`motion`**, `state` (upstream engine outputs), `tuning` | drawn geometry, snapped to whole pixels where it crosses to another owner | per frame while `motion` or its `state` changes | adapters (one binding) | `prev`, `now`, `event`, `effects`, `next`, `env` |
| `gather` (impure) | readers, services | `{config, env, state}` for the owner's run | on change; async inputs collected first | the owner's feeder | |
| `apply` (impure) | outputs | windows, items, claims, timers, compositor calls, animations | on an output change | hosts, owners | |

**Extras.** A facade may declare extras in `api` (`"extra": true`). An extra with a stage's signature is named `<stage><Noun>` and obeys that stage's row. Any other extra is a pure function of one object, named for its answer. `api` is the one declaration of extras. An extra returns an object carrying `rule`, or `null` for none.

**Verb choice** (decides any new stage): whole set, no memory, no time is `model`; one request at rest, memory only for sticky rules is `solve`; memory and/or time over events or a competing set is `reduce`; per frame is `drawn`.

**The config boundary.**
- Config reaches an engine already normalised by the Go daemon (prune, defaults, validate). The first stage is `model`, never "normalise" or "build".
- `model` takes reader outputs, never `ConfigManager.config`, `live` or the schema; it fills no default, prunes nothing and uses no `??` on a config value.
- Defaults for data outside config come from `ConfigManager.withDefaults(value, definition)` in the feeder.
- `x-inherit`, unit conversion and id lookups stay in the reader. Annotation facts come from `SchemaLayout` through the reader; an engine never walks the schema.
- Editors run the same stages on the draft through `live`, so the owner's keep-equal step is required.

**Merged or split.**
- Per-entry enrichment and the cross-entry set step are one `model`.
- The request is a shape, not a stage. Routing is part of `reduce`.
- Schedule is not a stage: timed outputs carry `next`, and the owner re-runs at it.
- Snap is the last step of `solve` and `drawn`, inside the producing engine.

### Tests
| Kind | Files | Mechanism |
|---|---|---|
| **Contract rows** | `tests/<engine>/Rows.js` for an engine, `tests/flat/<Helper>.js` for a root helper, each run by a `tst_<Name>.qml` through `tests/EngineRows.qml` | each row calls one facade function (or a declared feed) and subset-compares the output |
| **Timeline** | rows with `steps` in the same rows file | each step calls the reducer with the previous output as `prev` |
| **Unit `_data`** | `tests/tst_<Internal>.qml` | QtTest tables for big internal tables |
| **Fixtures** | `tests/<engine>/Fixtures.js` | named builders. A file whose builders only return plain data is `.pragma library` (`tests/osd/*.js`); one whose builders use the importing test's facades and helpers is not (`tests/barstyle/Bars.js`) |
| **Golden** | `tests.golden[<Name>]` of the manifest entry, else `GOLDENS` in `scripts/dev/fixtures.py` | the recorded data of `tst_<Name>`; written by `fixtures.py golden <Name>`, never by hand |

- A helper's existing `_data` tables stay and keep passing. A kept table that pins a rule a rows file names prefixes each tag with the row id (`"DEMO-04 strip below 7 em"`); it becomes rows only when its rule changes. New rule rows for a helper go in `tests/flat/<Helper>.js`, run by an `EngineRows` inside the same `tst_<Helper>.qml`.
- A helper that imports `qs.config`, `qs.services.*` or Quickshell gets no rows file: its decision moves into a pure helper first, or stays pinned by its existing test.
- Rows land in the same change as the code they pin, all green; there are no pending or expected-failure rows.
- A row id's prefix is the `prefix` of the manifest entry its file belongs to (an engine's, or a root helper's own `$flat` entry): an upper-case abbreviation, unique across the manifest (`manifests.engines()` reports a repeat).
- Checks that aren't a facade call (pixel checks, harness items) are not rows.

### The manifest
`scripts/engines.json` is the one place tooling learns an engine. It lists only engines whose facade exists and only the domain folders that exist: an engine enters when its facade is built, a domain folder when it is created. There is no lifecycle key; an entry describes the files as they are. `scripts/manifests.py` is its only reader.

### The engine graph
Nodes are `<engine>.<stage>`. The edges are:
- the signature edges every engine has: `model` to `solve`, `solve` to `drawn`;
- each `fedBy` entry: data a stage reads from another engine, naming its seam;
- an `api` entry's `feeds`: an extra whose events a stage consumes inside one engine;
- each `intakes` entry: a named back edge an owner or adapter builds. A cross-engine one names its seam; one whose `from` is its own engine names none.

The rendered graph is `docs/dev/generated/engine-manifest.md` › Graph: every edge of the listed engines in three groups, REST (edges into a stage other than `drawn`), INTAKE (the `intakes` entries, each with its rule and seam) and DRAWN (edges into a `drawn` stage). The forward graph is acyclic, so a loop at rest is either broken by a declared intake or fails the `dag` rule of `scripts/check_engines.py`.

## Invariants
### Principles
In priority order; each rules out a shape that made decisions hard to follow.
- **Readable resolution.** Every decided output carries the id of the rule that decided it; every rule is a table row with an `id` and a `why`, or a function named for the rule; every stage takes one object and destructures it on its first line; every facade declares its `api` in code. A reader goes from an output to its rule id, to the row or function (one grep), to the input fields it reads.
- **One quantity, one derivation.** A value is computed in one place and read from there.
- **Decide at rest; drawn values are outputs only; data flows one way at each rate.** No output feeds back into the stage that made it.
- **Total rule tables, no fallthrough.** Every case has a row; none is decided by elimination.
- **Whole answer per call; a separate step applies it.** A decision returns everything the caller needs; applying it is another step.
- **One space, one grid, one snap.** Geometry is decided in one coordinate space and snapped once.
- **Time is data; one clock per moving item.** `now`, `progress` and gliding values are numbers in; `Date.now()`, Timers and animations live only in owners and hosts; timed outputs say `next`.
- **Order is data.** "Newer wins" is a field, never the order of calls.
- **Hosts apply; tests call what owners and adapters call.** A host holds no decision.
- **Declarations over hooks.** A fact a plug-in states is a field, not a function the engine calls.
- **Identity-stable results, bounded per-frame work.** Owners keep results identity-stable; per-frame stages allocate little.

### Data words
- **Stage inputs** carry only these keys: `config`, `env`, `state`, `prev`, `event`, `entries`, `tuning`, `request`, `now`, `motion`, `result`, `model`. Domain values nest under `env` (shell values at config or theme rate, including `supports` and `borderWidth`) or `state` (live values, including other engines' outputs). No flat domain key on a stage input.
- **Strings that name things** end in `Name`: a screen, edge or output that crosses as a string is `screenName`, `edgeName`, `outputName`. The host-side `ScreenEdge` int never appears in engine data. **Platform enums** (layer, keyboard-focus and exclusion-mode values) never enter an engine input or output; the window maps the engine's string when it applies.
- **`entries`** is the set a reducer runs over: an array of `{id, …}`.
- **`event`** is `{kind, …}`; its time is the `now` argument, never a field. The run at a reducer's `next` is `event: {kind: "due"}`.
- **`now`** and **`next`** are milliseconds on one clock (the owner's `Date.now()`). `next` is the absolute time the output next changes with no new input, and **`0` means never** (`OSDParts.partsDue` is the precedent). A reducer returns `0` or a value greater than `now`.
- **`motion`** is `{progress, gliding, parent}`: `progress` is 0–1 of the host's one slide (`SlideAnimation`); `gliding` maps an item key to the current values of the host's `Glide` animations whose targets are rest outputs (absent key: at rest); `parent` is the parent surface's `motion`, or `null`.
- **`effects`** is `[{kind, …}]`: one-shot actions, the only deferred actions an owner applies.
- **`problems`** is `[{code, key, detail}]`: never thrown, never logged by the engine.
- **`tuning`** is the facade's decided product constants (a readonly `tuning` property). A stage destructures it with the facade's as default (`const {request, model, prev, tuning = root.tuning} = input;`), so owners pass nothing and tests pass a replacement. Units are milliseconds, logical pixels and unsuffixed fractions; any other unit is suffixed in the name.
- **Output nouns** are per engine (`scene`, `result`, `outcomes`, `changes`, `board`, …). A forwarded output keeps its name on every hop.

### The facade
One `pragma Singleton` with one destructure form everywhere: `function <verb>(input) { const {…} = input; … }`. Parameter destructuring is not used, so `api.<verb>.in` is read against one line shape. Members in order: `api` first, then `tuning`, the stages, the extras.

A producer's name never reuses a member name another file uses for a different quantity. No comment, `why` or row in the repo cites a plan, step or ticket id: a product value's comment says what the value is.

### Timing and flow
- **Rates.** Rates are the stage table's. `solve` results don't depend on each other, except a child on its parent (`request.parent`) and the members of one set-solved request.
- **Drawn-rate transport is by binding.** A drawn output another adapter or item reads is read through a property binding: never `Qt.callLater`, never an `on…Changed` handler that pushes it on. Membership (which publisher feeds which consumer) changes at rest; values travel by binding.
- **Three deferrals, each marked.** Around an engine (its owner and adapters), `Qt.callLater` is used only to apply reducer `effects` and window, claim or compositor changes (and log `problems`), to coalesce a burst of an owner's changes (`KeptList` with `oncePerTurn`), and for a first-frame animation gate (a `Glide` enabled one turn after creation). In an adapter, each carries `// allowed: apply <what>` or `// allowed: settle <what>`.
- **No output is an input of the same stage.** `prev` is what the owner or adapter stored after the last run. A host animation's current value (`motion.gliding`) is an input: its target is a rest output, its value is the host's `Glide`, never an engine's `drawn` output.
- **Rest in, drawn out.** `state` carries rest values; a zone never follows a claim outcome.
- **Owner-solves for scene inputs.** An input the model needs that only items can measure reaches the owner through one registry as a rest value, and the owner runs every stage that consumes it in one pass.
- **One clock per moving item.** A surface's slide is its host's `SlideAnimation` (`motion.progress`); every other moving item is its host's own `Glide` on a rest target, read as `motion.gliding[<key>]`. A retarget mid-glide is the `Glide`'s. Copies and publishers read the same numbers; none runs a second animation.
- **Known vs estimated is an input flag** (`origin.known`), never mixed silently.
- **No reader carries a service's result.** A reader's shell fact that a service decides is a declared `// set by: <Service>` property that service alone writes; an engine feeder reads the owning service, never the reader's copy.
- **Reducers answer in the call; one assignment per run.** An owner runs `reduce` synchronously inside the call that adds an entry or delivers an event (the whole set each time). A run reads `prev` from the owner's `_prev` at its start and stores its whole output into `_prev` in one assignment, as its last write; every public output is a readonly binding on `_prev`; effects are queued at that assignment in run order. A call arriving while the notifications of that assignment run reads `_prev` from its own run and assigns in turn.
- **Loops at rest are broken only by named intake rules.** Where an engine's output reaches an upstream stage's input through a host or owner, a named rule reads only the field it names, and its contract row shows a fixed point in one step. A back edge with no such rule is a design error.

### Reactivity and budgets
- No memo in `methods/`; memo lives in owners, keyed by identity.
- Owners keep lists with `KeptList` and objects with `Utils.deepEqual` or `Utils.keepEqual` before assignment.
- Adapters expose typed scalars; a pair of related facts comes from one result object (QML pitfalls). Arrays are consumed by count.
- Budgets (a mean per run): `drawn` at most 0.1 ms per run; `solve` at most 1 ms; `model` at most 2 ms per screen; `reduce` at most 1 ms for 32 entries.

### Readability
- **Rule granularity.** `rule` sits on the smallest output object one rule decides. An object whose fields come from different rules carries `rules: {field: id}`. A boolean or number decided per id is `{value, rule}`.
- **The `api` trace map.** `api.<stage>.out` maps every output path to the function or table that produces it (`"ends.*.line": "ExampleRules.lineOf"`). Every derived quantity is produced by one function named for it, so "why is this value 52?" is one read of the facade: the producer, then its inputs. `api.<stage>.in` equals the stage's destructure line, and the `api` keys equal the facade's functions.
- **Three table kinds**, each one grammar. **Cell**: rows `{id, when: {axis: value or [values]}, then, why}`, the axes and their value sets declared beside the rows, no wildcards, exactly one row per cell. **Ordered**: rows `{id, when: "<predicate function>", then, why}`, first match wins, the array order is the order, every row reachable, the last row a catch-all with its own id. **Rank**: rows `{name, rank, why}`, lowest first, read by `rankOf(name)`. `then` is a literal outcome or the name of a function in the same file; the output's `rule` is the row's `id`. Tables, `axes` and `api` are literals (strings, numbers, booleans, arrays, objects), so a script can read them.
- **Rule ids** are lowerCamel sentences, never renamed (add a new id and remove the old with its rows). `why` sits only on rows, `rule` only on outputs. A function-named rule returns `rule` equal to its own name.
- **Object inputs.** Stages and extras take one object, destructured on the first line.
- **Named numbers.** A number in a decision is a `tuning` field or a table cell.
- **Geometry out, strings last.** Outputs are rects, arcs and spans; a path string an item needs is built from that geometry in the same stage and returned beside it.

### Code in inputs
- Plug-in definitions pass as `state.systems`; the engine reads declarations by field and calls a hook through one internal call site per hook, and a hook needs a reason line.
- Capability functions in `env` are allowed when deterministic and memoised by their owner; tests pass a stand-in.
- Never: closures in `state`, `request` or `prev`; platform enums; Items in any engine input (a registry of publishers holds Items; only the values read through it reach `drawn`).

### Errors and logging
Engines never throw or log. An inconsistent input gives a safe result plus `problems`; the owner logs `console.warn("[<Facade>] <code> <key>: <detail>")` once per `(code, key)` until it clears. Each `code` has a contract row.

### The runner
A row calls exactly what one owner or adapter calls. A test that sequences calls with logic between them is a missing facade function. The one allowed sequence is a **declared feed**: an extra whose `api` entry says `"feeds": "<stage>"` returns `events`, and the owner hands each event unchanged to that stage. A feed is read from `api`; the runner does the same.

## Engines and patterns
The engines are listed in `docs/dev/generated/engine-manifest.md` (built from `scripts/engines.json`; with none listed it says so). An engine's role, stages (why the split) and known gaps go in its facade's purpose comment, plus one paragraph under its area doc's Engines and patterns; its manifest `doc` is that area doc.

`EngineTrace` (`qml/services/core/EngineTrace.qml`) records the last input and output of each stage per id while tracing is on, so an adapter can explain a decision; `axiom ipc engines explain <engine> <id>` reads it.

Each other topic of an engine has one home:
- the seam register (one row per field or flow between two engines): `$seams` in `scripts/engines.json`;
- the contract-row format, its compare and the runner: the purpose and member comments of `tests/EngineRows.qml`;
- the manifest's keys and what reads them: the docstring of `scripts/manifests.py`;
- the checks and the baseline: the docstring of `scripts/check_engines.py`;
- the facade and test skeletons, and where an engine's doc goes: `docs/recipes/new-engine.md`;
- the kinds of edit to an engine and the route of each: `docs/recipes/engine-change.md`.

## Testing
`scripts/run_tests.sh <Facade>` runs an engine's rows; the checks run in `scripts/dev/verify.sh`. How to run tests and read their log: [testing](testing.md) › The checks.
