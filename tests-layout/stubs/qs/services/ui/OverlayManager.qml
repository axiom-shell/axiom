pragma Singleton
import QtQuick

// Stand-in for the shell's OverlayManager in the layout harness: the answers
// MenuOpening (the menu editor) and TargetSettings (`editTarget`,
// `selectedViewIndex`, `selectedView()`) read, all fixed (nothing previewing,
// nothing referencing the menu, saved, no page selected, a lock screen
// edited), but `showingOthers`, which its toggle flips, and the page links
// `availableLinks` lists (a link's label and summary are "label of <page>" and "fact of <page>"). The clipboard, the
// entries a module moves to and the menu fields written are a test's to read
// (`calls`: [name, ...args]), as the page link followed.
QtObject {
  id: root

  property int selectedViewIndex: -1
  property var copiedModules: []
  property int copiedScale: 1
  property string editEntryId: ""
  property var localViews: []
  property var calls: []
  readonly property string editTarget: "lockscreen"

  function addModulesTo(entryId, modules, scale) {
    calls = calls.concat([["addModulesTo", entryId, modules, scale]]);
    return true;
  }

  function selectedView() {
    return null;
  }

  // The page links pageLinkAvailable answers true for (none: a test sets it)
  property var availableLinks: []

  function pageLinkAvailable(page) {
    return availableLinks.includes(page);
  }

  function pageLinkSummary(link) {
    return "fact of " + link;
  }

  function followPageLink(link) {
    calls = calls.concat([["followPageLink", link]]);
  }

  function pageLinkIcon(page) {
    return "";
  }

  function pageLinkLabel(page) {
    return "label of " + page;
  }

  function openedBy(widget) {
    return null;
  }

  readonly property QtObject menus: QtObject {
    property string previewing: ""
    property bool showingOthers: false
    property var localMenus: []

    function menuLabel(menu, index) {
      return menu.name;
    }

    function updateMenuField(key, value) {
      root.calls = root.calls.concat([["updateMenuField", key, value]]);
    }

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
