import QtQuick
import QtTest
import qs.components.methods.chrome
import "chrome/Rows.js" as Rows

// The chrome engine's contract (ChromeEngine): the rows of tests/chrome/Rows.js.
TestCase {
  id: root
  name: "ChromeEngine"
  when: windowShown

  EngineRows {
    id: rows
    testCase: root
    facade: ChromeEngine
    rows: Rows.rows
  }

  function test_rows_data() {
    return rows.data();
  }

  function test_rows(data) {
    rows.run(data);
  }
}
