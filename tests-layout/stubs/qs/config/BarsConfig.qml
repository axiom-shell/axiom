pragma Singleton
import QtQuick

// Stand-in for qs.config BarsConfig in the layout harness: no saved or live
// bars.
QtObject {
  readonly property var savedBars: []
  readonly property var liveBars: []

  function expandBars(bars) {
    return bars;
  }

  function enrichEnv() {
    return ({});
  }
}
