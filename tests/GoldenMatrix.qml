import QtQuick
import qs.components.methods

// The golden check of a matrix test (docs/dev/testing.md): check(all, expected)
// compares every group's cases with the recorded golden, or, while
// scripts/dev/fixtures.py records one, logs them as @@MATRIX lines and skips.
// The golden's name is the test case's name, which fixtures.py ties to
// tst_<name>. tst_BarStyleMatrix, tst_BarMatrix, tst_PlacementMatrix and tst_ChromeMatrix use it; tst_GoldenMatrix tests it.
QtObject {
  id: root

  // The TestCase (or a stand-in with verify, compare, skip and name) the
  // check reports to; its name is the golden's name
  property var testCase: null

  readonly property RepoFiles _files: RepoFiles {}

  // all: group → key → value (strings), as the test computes them; expected:
  // the imported golden's `expected`, or null when none is recorded yet
  function check(all, expected) {
    if (root._files.recording("golden " + root.testCase.name)) {
      for (const group in all)
        for (const key in all[group])
          console.log(`@@MATRIX ${group} ${key}\t${all[group][key]}`);
      root.testCase.skip("recording");
    }
    root.testCase.verify(expected !== null, `${root.testCase.name}: no golden recorded yet`);
    const bad = [];
    for (const group in all) {
      const want = expected[group];
      root.testCase.verify(want !== undefined, `no expected ${group}`);
      const keys = Object.keys(all[group]);
      root.testCase.compare(keys.length, Object.keys(want).length, `${group}: case count`);
      for (const key of keys)
        if (all[group][key] !== want[key])
          bad.push(`${group} ${key}\n  got      ${all[group][key]}\n  expected ${want[key]}`);
    }
    root.testCase.verify(bad.length === 0, `${bad.length} cases differ:\n` + bad.slice(0, 20).join("\n"));
  }
}
