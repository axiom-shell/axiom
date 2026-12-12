pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.methods

// A row of equal-width tabs (StyledTabButtons), one per label in `tabs`, each
// as wide as the widest needs at the bar's own width (`marked` tabs show an
// unsaved dot, a tab with a `tags` entry a chip). The owner keeps the current
// index: set `currentIndex`, and update it from tabClicked. The current tab's
// highlight is the bar's own, sliding from tab to tab: a highest pill under
// the current tab and a 2 px accent underline under its label, both sliding,
// on a full-width baseline. `scrollable` keeps every label whole instead: the
// tabs take their own widths, packed at the start, in a row that scrolls
// sideways, the current tab kept in view.
Item {
  id: root

  property var tabs: []
  property int currentIndex: 0
  property alias spacing: row.spacing
  property bool scrollable: false
  // Tab indices with unsaved edits: each shows a dot after its label
  property var marked: []
  // Per tab, same order: a short word in a chip after its label ("" none)
  property var tags: []

  signal tabClicked(int index)

  Layout.fillWidth: true
  Layout.fillHeight: false
  Layout.preferredHeight: Widget.height
  implicitWidth: root.scrollable ? Widget.textPx(160) : root._tabWidth * tabRepeater.count + row.spacing * Math.max(0, tabRepeater.count - 1)
  implicitHeight: Widget.height

  // The tab under the underline: its label's width plus a gap each side,
  // centred in its cell (null until the Repeater has built it)
  readonly property var _host: InkHost.find(root.parent)
  readonly property var _current: root.currentIndex >= 0 && root.currentIndex < tabRepeater.count ? tabRepeater.itemAt(root.currentIndex) : null
  readonly property real _markWidth: root._current ? Math.min(root._current.width, root._current.contentItem.implicitWidth + Style.space2 * 2) : 0
  // Each equal tab's width: the widest tab's own
  readonly property real _tabWidth: {
    let widest = 0;
    for (let i = 0; i < tabRepeater.count; i++)
      widest = Math.max(widest, tabRepeater.itemAt(i)?.implicitWidth ?? 0);
    return widest;
  }

  // Off until laid out, so it doesn't grow in from nothing
  property bool _settled: false
  // False once destroyed, for callbacks that outlive it
  property bool _alive: true
  Component.onDestruction: root._alive = false
  Component.onCompleted: Qt.callLater(() => {
    if (!root._alive)
      return;
    root._settled = true;
    root._reveal();
  })

  // Scrolls the strip so the current tab is whole in view
  function _reveal() {
    const tab = root._current;
    if (!root._alive || !root.scrollable || !tab)
      return;
    const left = row.x + tab.x - Style.focusWidth;
    const right = row.x + tab.x + tab.width + Style.focusWidth;
    flick.contentX = Utils.revealOffset(flick.contentX, flick.width, flick.contentWidth, {
      "start": left,
      "end": right
    });
  }
  onCurrentIndexChanged: Qt.callLater(root._reveal)
  onScrollableChanged: Qt.callLater(root._reveal)

  // The baseline under every tab
  Rectangle {
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    height: Style.dividerWidth
    color: root._host ? root._host.inkScope.divider : Style.divider
  }

  Flickable {
    id: flick
    anchors.fill: parent
    contentWidth: root.scrollable ? row.width + 2 * Style.focusWidth : row.width
    contentHeight: height
    interactive: root.scrollable && flick.contentWidth > flick.width
    flickableDirection: Flickable.HorizontalFlick
    boundsBehavior: Flickable.StopAtBounds
    clip: root.scrollable

    // The current tab's pill, in the content: it scrolls with its tab
    Rectangle {
      id: pill
      objectName: "tabPill"
      visible: root._current !== null
      x: root._current ? row.x + root._current.x : 0
      y: row.y
      width: root._current ? root._current.width : 0
      height: row.height
      radius: Style.radiusInner
      color: Style.fillHighest

      Glide on x {
        enabled: root._settled
        duration: Appearance.animNormal
      }
      Glide on width {
        enabled: root._settled
        duration: Appearance.animNormal
      }
    }

    // The current tab's underline, in the content: it scrolls with its tab. x centres on the target width (_markWidth), never the gliding width, so the two glides never chase each other
    Rectangle {
      id: indicator
      visible: root._current !== null
      x: root._current ? row.x + root._current.x + (root._current.width - root._markWidth) / 2 : 0
      y: flick.height - height
      width: root._markWidth
      height: Widget.px(2)
      radius: height / 2
      color: Style.accent

      Glide on x {
        enabled: root._settled
        duration: Appearance.animNormal
      }
      Glide on width {
        enabled: root._settled
        duration: Appearance.animNormal
      }
    }

    RowLayout {
      id: row
      // Scrollable, the tabs sit a focus ring's width inside the Flickable, so
      // the ring of the first and last tab isn't cut
      x: root.scrollable ? Style.focusWidth : 0
      y: root.scrollable ? Style.focusWidth : 0
      width: root.scrollable ? row.implicitWidth : flick.width
      height: root.scrollable ? flick.height - 2 * Style.focusWidth : flick.height
      spacing: Widget.spacing
      uniformCellSizes: !root.scrollable

      Repeater {
        id: tabRepeater
        model: root.tabs

        StyledTabButton {
          required property int index
          required property string modelData
          leftPadding: root.scrollable ? Style.space3 : undefined
          rightPadding: root.scrollable ? Style.space3 : undefined
          Layout.fillWidth: !root.scrollable
          text: modelData
          marked: root.marked.includes(index)
          tag: root.tags[index] ?? ""
          checked: root.currentIndex === index
          onClicked: root.tabClicked(index)
        }
      }
    }
  }
}
