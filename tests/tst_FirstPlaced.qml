import QtQuick
import QtTest

// FirstPlaced (surfaces/bar, loaded from its file as tst_KeptList loads
// KeptList): settled turns true one turn after ready first holds, not before
TestCase {
  id: root

  name: "FirstPlaced"

  function make(props) {
    const component = Qt.createComponent(Qt.resolvedUrl("../qml/components/surfaces/bar/FirstPlaced.qml"));
    compare(component.status, Component.Ready, component.errorString());
    const gate = createTemporaryObject(component, root, props);
    verify(gate);
    return gate;
  }

  function test_waits_while_not_ready() {
    const gate = make({
      "ready": false
    });
    wait(0);
    wait(0);
    compare(gate.settled, false);
  }

  function test_settles_one_turn_after_ready() {
    const gate = make({
      "ready": false
    });
    wait(0);
    gate.ready = true;
    compare(gate.settled, false);
    wait(0);
    compare(gate.settled, true);
  }

  function test_ready_at_creation_settles_after_one_turn() {
    const gate = make({
      "ready": true
    });
    compare(gate.settled, false);
    wait(0);
    compare(gate.settled, true);
  }
}
