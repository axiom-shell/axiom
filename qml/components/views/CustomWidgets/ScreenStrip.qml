pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.apps
import qs.components.reusable
import qs.components.methods

// Custom widgets page, Module tab: the layers being edited. SegmentTabs of
// "Base" and a tab per screen (the first whose condition holds is drawn over
// the base; the selected screen's tab carries a caret and opens the host's
// popdown), then "+" as its last segment (never a tab), which adds a blank
// screen and selects it at once. One line that scrolls sideways in its own
// space, the selected screen's chip kept in view: in its host's row it is the only part that shrinks.
Flickable {
  id: root

  // The selected definition's screens
  property var views: []

  // The selected screen's tab was clicked: the host opens its popdown
  signal openRequested

  readonly property var editor: CustomWidgetsManager.editor
  // The selected screen's tab (null on the base): the popdown's anchor
  readonly property Item currentTab: tabs.current > 0 ? Array.from(tabs.children).find(c => (c as SegmentButton) !== null && c.active) ?? null : null

  implicitHeight: tabs.implicitHeight
  contentWidth: tabs.implicitWidth
  contentHeight: tabs.implicitHeight
  flickableDirection: Flickable.HorizontalFlick
  boundsBehavior: Flickable.StopAtBounds
  clip: true
  Layout.fillWidth: true
  Layout.minimumWidth: 0
  Layout.preferredWidth: root.contentWidth
  Layout.maximumWidth: root.contentWidth

  // Scrolls the strip so the selected screen's chip is whole in view (the popdown hangs under it)
  function _reveal() {
    const tab = root.currentTab;
    if (!tab)
      return;
    const start = tab.mapToItem(root.contentItem, 0, 0).x;
    root.contentX = Utils.revealOffset(root.contentX, root.width, root.contentWidth, {
      "start": start,
      "end": start + tab.width
    });
  }
  onCurrentTabChanged: Qt.callLater(root._reveal)
  onWidthChanged: Qt.callLater(root._reveal)
  onContentWidthChanged: Qt.callLater(root._reveal)

  // The Flow places a new or moved chip after the index changes
  Connections {
    target: root.currentTab

    function onXChanged() {
      Qt.callLater(root._reveal);
    }
  }

  // Tab 0 is the base, tab n + 1 is screen n; the "+" follows the last tab
  SegmentTabs {
    id: tabs
    iconAfter: true
    count: root.views.length + 1
    current: root.editor.viewIndex + 1
    labelAt: i => i === 0 ? I18n.tr("Base") : (root.views[i - 1]?.name || root.views[i - 1]?.id || "")
    iconAt: i => i > 0 && i === tabs.current ? "arrow_drop_down" : ""
    tipAt: i => i > 0 && i === tabs.current ? I18n.tr("Edit this screen") : ""
    onPicked: i => i > 0 && i === tabs.current ? root.openRequested() : root.editor.selectView(i - 1)

    // A blank screen over the base, named "Screen n", its Name focused: it is
    // shown by a Go to action until its condition is set
    SegmentButton {
      iconText: "add"
      tooltipText: I18n.tr("Add a screen")
      available: root.editor.selected !== null
      onClicked: {
        root.editor.addView(I18n.tr("Screen {0}", root.views.length + 1));
        root.editor.focusScreenName = true;
      }
    }
  }
}
