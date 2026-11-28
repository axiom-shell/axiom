# Editing an engine

An engine is a facade, its internal files and its rules tables under `qml/components/methods/`, listed in `scripts/engines.json`. Every edit to one is a kind in [engines](../dev/core/engines.md) › Editing an engine, with one edit point, a contract row written first and, for some kinds, a facade comment to update. At the end you have the edit at its edit point, the row that pins it, and a facade comment that still describes the engine as it is. A new engine, a seam change and the other kinds routed to `/orchestrate` are not this recipe.

**Copy from:** the engine's own files: its rows file (`tests.rows` in its manifest entry) for a row, its rules table for a table row.
**Background:** [engines](../dev/core/engines.md) › Editing an engine, › Readability, › The row format

## Files
1. The edit point the kind names (the rules table, the stage's internal file, the facade's `api` or `tuning`, the feeder, the host).
2. The engine's rows file (`tests.rows`), the contract row for the edit.
3. The engine's facade's purpose comment (role, stages with why the split, known gaps) and its area doc's Engines and patterns paragraph (the manifest `doc`), when the kind's Comment column names them.

## Steps
1. Find the kind in [engines](../dev/core/engines.md) › Editing an engine. A kind whose route there isn't `/engine-change` stops here: report its route and change nothing. The five `/orchestrate` kinds (seam change, new intake rule, moving a stage run to another owner, moving a rule between engines, new stage or extra) go to `/orchestrate` with an architect; a plug-in goes to its kind's recipe, a helper to `/methods-helper`, an exception to an architect.
2. Find the edit point on the engine's section of `docs/dev/generated/engine-manifest.md` › Edit points (built from its manifest entry's `editPoints`), then in its `scripts/engines.json` entry: `tables`, `feeder`, `adapters`, `itemPaths`. A rules table's rows are in the table's own file.
3. For an edit that adds a case, a rule or an output, write its contract row first, in the engine's `tests.rows` file, with a new id (`<prefix>-<nn>`, never a removed one's) whose `expect` names the rule id it pins. A rule removal removes the rule's rows instead; the other kinds add no row.
4. Make the edit at the one edit point. A cell case is one row per new cell, and a new axis value goes in `axes` with its rows. A file split moves whole functions, by stage or by rule family, into a file the entry holds (under its `folder`, or added to its `files`).
5. Run `scripts/run_tests.sh <Facade>` and `python3 scripts/check_engines.py`.
6. Update what the kind's Comment column names in the facade's purpose comment and the area doc's paragraph (none for a case or an enum value); a known gap the edit closes is struck from the comment.

## Kinds
Every edit to an engine is one kind below: where it goes, who does it, what the facade comment or area doc update, and the check that catches drift.

| Kind | Edit point (code; manifest key) | Route | Comment updated | Check that catches drift |
|---|---|---|---|---|
| case | a row in the rules table (`tables`; `editPoints.case`) | `/engine-change` | none | `tables` (one row per cell), `contract` (rule pinned) |
| rule | a function named for the rule, or a table, in its stage's internal file, called by name from the stage (`editPoints.rule`) | `/engine-change` | none | `contract`, `tables` (rule literal) |
| input | the feeder (`// reads:`) or the owner's `state`; `api.<stage>.in` (`feeder`; `editPoints.input`) | `/engine-change` | none | `api` (`in` = the destructure line) |
| output | the stage's return with its `rule`; `api.<stage>.out` with its producer (`editPoints.output`) | `/engine-change` | none | `api` (the producer exists) |
| renaming a non-seam output field | the stage's return, `api.<stage>.out`, its readers in the engine's adapters | `/engine-change` | none | `api` |
| consumer | the host (`editPoints.consumer`) | `/engine-change` | none | `facade-only` |
| adapter or drawing item | the item (`adapters`, `itemPaths`) | `/engine-change` | none | `facade-only` |
| tuning value | `<Facade>.tuning` (`editPoints.tuning`) | `/engine-change` (a product value's row states the user's answer in its `why`) | none | the engine's rows (`scripts/run_tests.sh <Facade>`); review (Readability › Named numbers) |
| enum value | the cell table's `axes` | `/engine-change` (with the rows completeness then needs) | none | `tables` (uncovered cell) |
| plug-in | its folder (`pluginPaths`) | its kind's recipe (`/bar-widget`, `/osd-system`, …) | the plug-in's area doc | `facade-only` (plug-in extras) |
| seam change or intake rule | both engines' `api`, `fedBy`/`intakes`, the `$seams` row | `/orchestrate` with an architect | role, of both engines | `dag`, `contract` on both sides |
| moving a stage run to another owner | `owners`; both owners | `/orchestrate` with an architect | none | `facade-only` |
| moving a rule between engines | the old row removed, the new added with a new id | `/orchestrate` with an architect | role, of both engines | `contract` |
| new stage or extra | the facade's `api` and function | `/orchestrate` with an architect | stages | `shape`, `api` |
| file split | split by stage or by rule family | `/engine-change` | stages (why the split) | `shape` (lines) |
| helper | the file; `helpers` | `/methods-helper` | stages | `placed`, `purity`, `dag` |
| exception | a `scripts/engines-exceptions.json` entry with its reason | architect only | none | an exception that waives nothing fails |
| kit change | the kit file and its `itemPaths` users (`kits`) | `/engine-change` | none | `facade-only` |
| rule rename | never: a new id, the old removed with its rows | — | — | `contract` |
| rule removal | the table row or function and its rows, in one change | `/engine-change` | none | `contract` |

A facade opens with `api`, then `tuning`, the stages in order, the extras; an internal file opens with its tables.

## Watch out for
- A rule id is never renamed: add a new one and remove the old with its rows.
- A removed rule removes its rows in the same change.
- A row id is never reused: a new rule or case takes the next `<prefix>-<nn>`, and a removed one's id stays retired. An edit that adds a case, a rule or an output adds its row in the same change, written first.
- A row for a product answer states the user's answer in its `why`.
- An engine's edit points are read on its section of `docs/dev/generated/engine-manifest.md` › Edit points, built from the entry's `editPoints`: that page is generated, so an edit goes to the manifest or the table.
- Exactly one table row per cell: `check_engines` › `tables` fails an uncovered cell and a cell with two rows.
- A number in a decision is a `tuning` field or a table cell, never a literal in a function.

## Check it
- `scripts/run_tests.sh <Facade>`
- `python3 scripts/check_engines.py`
- `scripts/dev/verify.sh`
