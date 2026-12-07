import QtQuick

// Stand-in for Quickshell's ScriptModel in the layout harness: a ListModel
// rebuilt from `values` (a row each, its value under `value`); with
// `objectProp`, rows whose key stays are kept (moved, not rebuilt) and updated in place, as Quickshell's
ListModel {
  id: root

  property var values: []
  property string objectProp: ""

  onValuesChanged: {
    if (root.objectProp === "") {
      root.clear();
      for (const v of root.values)
        root.append({
          "value": v
        });
      return;
    }
    const key = v => v[root.objectProp];
    const wanted = root.values.map(key);
    for (let i = root.count - 1; i >= 0; i--)
      if (!wanted.includes(key(root.get(i).value)))
        root.remove(i);
    for (let i = 0; i < root.values.length; i++) {
      const v = root.values[i];
      let at = -1;
      for (let j = i; j < root.count && at < 0; j++)
        if (key(root.get(j).value) === wanted[i])
          at = j;
      if (at < 0)
        root.insert(i, {
          "value": v
        });
      else {
        if (at > i)
          root.move(at, i, 1);
        if (JSON.stringify(root.get(i).value) !== JSON.stringify(v))
          root.set(i, {
            "value": v
          });
      }
    }
  }
}
