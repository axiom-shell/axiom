pragma ComponentBehavior: Bound
import QtQuick

// The first-placed gate a bar's hosts share: `settled` turns true one turn
// after `ready` first holds (what the host waits for, its place in the solve
// result, is there) and stays true. A host gates its Glides on it, so a new
// bar or widget doesn't fly in from 0 when its first layout comes after its
// creation. A method, not a closure: the call is dropped if the host is gone
// by then (a bar rebuilt).
QtObject {
  id: root

  property bool ready: false
  readonly property bool settled: _settled

  property bool _settled: false
  onReadyChanged: if (root.ready && !root._settled)
    Qt.callLater(root._settle) // allowed: settle first layout
  Component.onCompleted: if (root.ready)
    Qt.callLater(root._settle) // allowed: settle first layout
  function _settle() {
    root._settled = true;
  }
}
