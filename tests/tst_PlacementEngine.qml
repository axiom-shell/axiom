import QtQuick
import QtTest
import qs.components.methods.bar
import qs.components.methods.placement
import "bar/Fixtures.js" as BarFixtures
import "placement/Fixtures.js" as Fixtures
import "placement/Rows.js" as Rows

// The placement engine's contract (PlacementEngine): the rows of tests/placement/Rows.js.
TestCase {
  id: root
  name: "PlacementEngine"
  when: windowShown

  EngineRows {
    id: rows
    testCase: root
    facade: PlacementEngine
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
