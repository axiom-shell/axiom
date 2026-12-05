import QtQuick

// Stand-in for the shell's GridEditor in the layout harness: the selection a
// CanvasModule reads and sets, and the resize it plans and applies; here a
// resize plans nothing and applying changes nothing.
QtObject {
  // Index of the selected module, -1 for none (or for a group)
  property int selected: -1
  // Indices of a group of modules selected together
  property var group: []

  function isSelected(index) {
    return selected === index || group.includes(index);
  }

  function select(index) {
    selected = index;
  }

  function toggleSelected(index) {
  }

  function planResize(index, place) {
    return null;
  }

  function applyPlan(plan) {
  }
}
