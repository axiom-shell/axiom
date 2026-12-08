pragma Singleton
import QtQuick

// Stand-in for the shell's OverlayManager in the layout harness: the answers
// MenuOpening (the menu editor) and TargetSettings (`editTarget`,
// `selectedViewIndex`, `selectedView()`) read, all fixed (nothing previewing,
// nothing referencing the menu, saved, no page selected, a lock screen
// edited), but `showingOthers`, which its toggle flips.
QtObject {
  id: root

  property int selectedViewIndex: -1
  readonly property string editTarget: "lockscreen"

  function selectedView() {
    return null;
  }

  function pageLinkAvailable(page) {
    return false;
  }

  function pageLinkIcon(page) {
    return "";
  }

  function pageLinkLabel(page) {
    return "";
  }

  function openedBy(widget) {
    return null;
  }

  readonly property QtObject menus: QtObject {
    property string previewing: ""
    property bool showingOthers: false

    function canPreview(menu) {
      return true;
    }

    function references(id) {
      return [];
    }

    function submenuParentOf(id) {
      return null;
    }

    function isSaved(menu) {
      return true;
    }

    function togglePreviewing() {
    }

    function toggleShowingOthers() {
      root.menus.showingOthers = !root.menus.showingOthers;
    }

    function goToReference(ref) {
    }

    function addBarButton(index, zone) {
    }

    function addKeybind() {
    }
  }
}
