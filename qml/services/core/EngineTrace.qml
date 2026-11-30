pragma Singleton

import QtQuick

// EngineTrace: while tracing is on, keeps the last input and output of each engine stage per id, so a
// decision can be explained afterwards. The store keeps the last record per stage and id and notifies
// nothing, so a record may be made from a binding; reading `tracing` makes a recording binding re-run
// when it toggles, so turning it on fills the trace at once. An adapter calls `forget` when its item
// goes, and `recordsOf(engine, id)` and `idsOf(engine)` read the store. Outside this file and the tests
// only `.record(`, `.forget(` and `.tracing` are used (check_engines › trace); `axiom ipc engines …`
// reads the store and toggles tracing.
QtObject {
  id: root

  // Mutated in place, never reassigned, so a record inside a binding notifies nothing (docs/dev/qml-pitfalls.md:
  // plain objects only, a Map in a singleton's var crashes the GC): {engine: {id: {stage: {input, output}}}}
  property var _store: Object.create(null)
  property bool _tracing: false
  readonly property bool tracing: root._tracing

  // entry: {engine, stage, id, input, output}; the values as given
  function record(entry) {
    if (!root._tracing)
      return;
    const byId = root._store[entry.engine] ?? (root._store[entry.engine] = Object.create(null));
    const byStage = byId[entry.id] ?? (byId[entry.id] = Object.create(null));
    byStage[entry.stage] = {
      "input": entry.input,
      "output": entry.output
    };
  }

  // entry: {engine, id}; works whether or not tracing is on, so an id destroyed while tracing was off
  // never comes back
  function forget(entry) {
    delete root._store[entry.engine]?.[entry.id];
    if (root._store[entry.engine] && Object.keys(root._store[entry.engine]).length === 0)
      delete root._store[entry.engine];
  }

  // -> {stage: {input, output}}, a copy; {} when none. defineProperty: stage names are arbitrary strings, so one named like an Object.prototype member must stay an own key
  function recordsOf(engine, id) {
    const out = {};
    const byStage = root._store[engine]?.[id] ?? {};
    for (const stage of Object.keys(byStage))
      Object.defineProperty(out, stage, {
        "value": {
          "input": byStage[stage].input,
          "output": byStage[stage].output
        },
        "enumerable": true,
        "writable": true,
        "configurable": true
      });
    return out;
  }

  function idsOf(engine) {
    return Object.keys(root._store[engine] ?? {}).sort();
  }

  // A plain setter: no owner argument, unlike a registry's acquire(owner)/release(owner)
  function setTracing(on) {
    root._tracing = on;
  }

  // axiom ipc engines explain <engine> <id> | list <engine> | enable | disable | toggle | status
  property IpcTarget _ipc: IpcTarget {
    target: "engines"

    function explain(engine: string, id: string): string {
      return JSON.stringify(root.recordsOf(engine, id));
    }

    function list(engine: string): string {
      return JSON.stringify(root.idsOf(engine));
    }

    function toggle(): void {
      root.setTracing(!root.tracing);
    }

    function enable(): void {
      root.setTracing(true);
    }

    function disable(): void {
      root.setTracing(false);
    }

    function status(): bool {
      return root.tracing;
    }
  }
}
