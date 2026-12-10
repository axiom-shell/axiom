import QtQuick
import qs.config

// Stand-in for the shell's GridEditor in the layout harness: the selection a
// CanvasModule reads and sets, and the resize it plans and applies; here a
// resize plans nothing and applying changes nothing. A test sets `viewShift`,
// `scopeKey` and `nextPlan` (what a carried module's planMove returns, and
// the align and distribute plans); `modulesOf` stands for the modules.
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

  property string host: "overlay"
  property var factory: null
  property int sizeScale: 1
  property var modulesOf: () => null

  function selectAll() {
    calls = calls.concat([["selectAll"]]);
  }

  function duplicateSelection() {
    calls = calls.concat([["duplicateSelection"]]);
  }

  function alignSelection(axis, side) {
    calls = calls.concat([["alignSelection", axis, side]]);
  }

  function distributeSelection(axis) {
    calls = calls.concat([["distributeSelection", axis]]);
  }

  function replaceModule(index, type) {
    calls = calls.concat([["replaceModule", index, type]]);
  }

  function removeSelection() {
    calls = calls.concat([["removeSelection"]]);
  }

  function resizeModule(index, place) {
    calls = calls.concat([["resizeModule", index, place]]);
  }

  function addModule(type, place) {
    calls = calls.concat([["addModule", type, place]]);
  }

  function pasteModules(modules, scale, at) {
    calls = calls.concat([["pasteModules", modules, scale, at]]);
  }

  function defaultSize(type) {
    return [4, 4];
  }

  function canResize(index, w, h) {
    return true;
  }

  function planAlign(axis, side) {
    return nextPlan;
  }

  function planDistribute(axis) {
    return nextPlan;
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
    return !OverlayConfig.isRequired(module(index)?.type ?? "");
  }

  function module(index) {
    return modulesOf()?.[index] ?? null;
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
