# Adding an engine

A new engine is a cross-system change: run it under `/orchestrate` with an architect. This recipe is the order of its pieces. At the end you have the facade with its stages, the rules tables, the rows that pin them, the owner and adapter that call it, the manifest entry and its role comment. Editing an existing engine is [engine-change](engine-change.md).

**Copy from:** [engines](../dev/core/engines.md) › The facade (the facade), › The runner (the test file), `tests/tst_EngineRows.qml` (row wiring), `backend/internal/idle/plan.go` (`SettingsFrom` `:41` → `Plan` `:121`, the Go shape of a pure plan)
**Background:** [engines](../dev/core/engines.md) › What an engine is, › Stages, › The manifest

## Files
1. `qml/components/methods/<engine>/`: the facade `<Name>Engine.qml` and the internal files.
2. The manifest entry in `scripts/engines.json`, added in the change that creates the facade.
3. The feeder in the owner (with its `// reads:` line).
4. The owner (`KeptList` for lists, one `_prev`).
5. The adapter.
6. `tests/<engine>/Rows.js`.
7. `tests/<engine>/Fixtures.js`.
8. `tests/tst_<Facade>.qml`, through `EngineRows`.
9. The facade's purpose comment and the area doc's paragraph (the rule under Steps).

## Steps
1. Write the facade: `api` first, then `tuning`, the stages in order, the extras; each stage function in the one form `check_engines` › `shape` reads.
2. Write the internal files, opening with their tables; each rules table is listed in `tables` with its kind.
3. Write the rows (`Rows.js`, `Fixtures.js`) and the test file (`tst_<Facade>.qml`).
4. Add the manifest entry, and a `$seams` row per seam it has (`docs/dev/core/engines.md` › The manifest).
5. Write the feeder and the owner, then the adapter.
6. An engine's role, stages (why the split) and known gaps go in its facade's purpose comment, plus one paragraph under its area doc's Engines and patterns; its manifest `doc` is that area doc.
7. Run `scripts/run_tests.sh <Facade>`, `python3 scripts/check_engines.py` and `scripts/dev/verify.sh`.

## Facade skeleton
One `pragma Singleton` with one destructure form everywhere: `function <verb>(input) { const {…} = input; … }`. Parameter destructuring is not used, so `api.<verb>.in` is read against one line shape. Members in order: `api` first, then `tuning`, the stages, the extras.

```qml
// Where an example thing sits, and how its ends meet what is there
pragma Singleton
import QtQuick
import qs.components.methods

QtObject {
  id: root

  // The API: each stage's input keys and, per output path, the function or table that produces it
  readonly property var api: ({
      "solve": {"in": ["request", "model", "prev", "env", "tuning"], "out": {"room": "ExampleRules.roomOf", "ends.*": "ExampleRules.endRows", "box": "ExampleRules.boxOf"}},
      "pointAt": {"in": ["spot"], "out": {"": "ExampleRules.pointAt"}, "extra": true}
    })
  // floorBorders: the smallest fillet, in border widths
  readonly property var tuning: ({"floorBorders": 2})

  function solve(input) {
    const {request, model, prev, env, tuning = root.tuning} = input;
    // Room first, from the anchor alone
    const room = ExampleRules.roomOf({model, anchor: request.anchor, tuning});
    const ends = ExampleRules.endsOf({model, request, room, env, tuning});
    return {"room": room, "ends": ends, "box": ExampleRules.boxOf({room, request}), "problems": []};
  }
}
```

## Test skeleton
QML has no singleton lookup by string, so each test hands the runner its facade. `tests/EngineRows.qml` is a plain `QtObject` beside `tests/Shared.qml`; it holds no domain code, and one runner serves engine facades and helpers alike.

```qml
// tests/tst_ExampleEngine.qml
import QtQuick
import QtTest
import qs.components.methods.example
import "example/Rows.js" as Rows
import "example/Fixtures.js" as Fixtures

// The example engine's contract rows (tests/example/Rows.js)
TestCase {
  id: root
  name: "ExampleEngine"

  EngineRows {
    id: rows
    testCase: root
    facade: ExampleEngine
    fixtures: Fixtures
    rows: Rows.rows
  }

  function test_rows_data() {
    return rows.data();
  }
  function test_rows(data) {
    rows.run(data);
  }
}
```

## Watch out for
- A stage is called only from the files its role allows: `model` and `reduce` from owners, `solve` from owners and adapters, `drawn` from adapters.
- The engine is listed only when its facade exists.
- A rule id is never renamed or reused.

## Check it
- `scripts/run_tests.sh <Facade>`
- `python3 scripts/check_engines.py`
- `scripts/dev/verify.sh`
