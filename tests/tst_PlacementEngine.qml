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

  // A request without content has no box: each path of the box is null, each of the scene's is answered
  function test_solve_without_content() {
    const input = Fixtures.userBar4Solve();
    input.request = Object.assign({}, input.request, {
      "content": null
    });
    const result = PlacementEngine.solve(input);
    compare(result.box, null);
    compare(result.rules.box, null);
    compare(result.attach.mode, null);
    compare(result.room.rule, "roomIgnoresContent");
    verify(result.room.along > 0 && result.room.across > 0, "room along and across");
    compare(result.frameLine, input.model.edges.left.frameLine);
    compare(result.screen.name, input.env.screen.name);
  }
}
