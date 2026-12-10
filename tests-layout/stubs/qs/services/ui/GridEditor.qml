import QtQuick

// Stand-in for the shell's GridEditor in the layout harness: the selection a
// CanvasModule reads and sets, and the resize it plans and applies; here a
// resize plans nothing and applying changes nothing. A test sets `viewShift`,
// `scopeKey` and `nextPlan` (what a carried module's planMove returns).
QtObject {
  // Index of the selected module, -1 for none (or for a group)
  property int selected: -1
  // Indices of a group of modules selected together
  property var group: []

  // The canvas's pan ({ x, y } units) and zoom, as placeView sets them
  property var viewPan: ({
      "x": 0,
      "y": 0
    })
  property real viewZoom: 1
  property var viewShift: ({
      "x": 0,
      "y": 0
    })
  property string scopeKey: ""
  property var nextPlan: null
  // What the canvas asked of it: [name, ...args]
  property var calls: []

  function selectAll() {
    calls = calls.concat([["selectAll"]]);
  }

  function duplicateSelection() {
    calls = calls.concat([["duplicateSelection"]]);
  }

  function placeView(pan, zoom) {
    viewPan = pan;
    viewZoom = zoom;
  }

  function isSelected(index) {
    return selected === index || group.includes(index);
  }

  function select(index) {
    selected = index;
  }

  function toggleSelected(index) {
  }

  // The selection as indices: the group, the one selected, or []
  function selection() {
    return group.length > 0 ? group : selected >= 0 ? [selected] : [];
  }

  function clearSelection() {
    group = [];
    selected = -1;
  }

  function selectGroup(indices) {
  }

  // Frame the guides snap to: none without places
  function guideFrame(places, exclude) {
    return null;
  }

  readonly property bool canUndo: false
  readonly property bool canRedo: false

  function undo() {
  }

  function redo() {
  }

  function canRemove(index) {
    return true;
  }

  function module(index) {
    return null;
  }

  function planMove(index, x, y) {
    return nextPlan;
  }

  function planResize(index, place) {
    return null;
  }

  function applyPlan(plan) {
  }
}
