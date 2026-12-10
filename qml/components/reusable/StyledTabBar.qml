pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.methods

// A row of equal-width tabs (StyledTabButtons), one per label in `tabs`, each
// as wide as the widest needs at the bar's own width (`marked` tabs show an
// unsaved dot). The owner keeps the current index: set `currentIndex`, and
// update it from tabClicked. The current tab's highlight is the bar's own,
// sliding from tab to tab: a highest pill under the current tab and a 2 px
// accent underline under its label, both sliding, on a full-width baseline.
// `scrollable` keeps every label whole instead: the tabs take their own
// widths, packed at the start, in a row that scrolls sideways, the current tab
// kept in view.
// `tabOptions` groups tabs: a tab with options is a group, drawn as its label
// (click-only: `groupClicked`) over its options, which are the buttons;
// `currentIndex`, `marked` and `tabClicked` then count options in order across
// tabs (a tab without options is one option, so a flat bar's indices are its
// tabs'). The current option's group gets a light tint behind both rows, and
// Left/Right walk the options. A grouped bar is 1.5 rows high (taller when the
// label text needs it), its options a row at the bottom, and scrolls both rows
// as one. The options widen until each group's label fits whole.
Item {
  id: root

  property var tabs: []
  property int currentIndex: 0
  property alias spacing: row.spacing
  property bool scrollable: false
  // Tab indices with unsaved edits: each shows a dot after its label
  property var marked: []
  // Per tab, same order: the labels of its options ([] or missing: the tab is itself an option)
  property var tabOptions: []

  signal tabClicked(int index)
  // A group's label (an index into `tabs`) was clicked
  signal groupClicked(int index)

  Layout.fillWidth: true
  Layout.fillHeight: false
  Layout.preferredHeight: root.implicitHeight
  implicitWidth: root.scrollable ? Widget.textPx(160) : root._tabWidth * tabRepeater.count + row.spacing * Math.max(0, tabRepeater.count - 1)
  implicitHeight: root._grouped ? Math.max(Math.round(Widget.height * 1.5), Widget.height + Math.ceil(root._labelTextHeight)) : Widget.height

  // One pass over the tabs: the option labels in order (the buttons), each
  // group ({ tab, label, first, last }, options as indices) and each option's
  // group (-1: none)
  readonly property var _walk: {
    const labels = [];
    const groups = [];
    const groupOf = [];
    for (let t = 0; t < root.tabs.length; t++) {
      const options = root.tabOptions[t] ?? [];
      if (options.length === 0) {
        labels.push(root.tabs[t]);
        groupOf.push(-1);
        continue;
      }
      groups.push({
        "tab": t,
        "label": root.tabs[t],
        "first": labels.length,
        "last": labels.length + options.length - 1
      });
      for (const option of options) {
        labels.push(option);
        groupOf.push(groups.length - 1);
      }
    }
    return {
      "labels": labels,
      "groups": groups,
      "groupOf": groupOf
    };
  }
  readonly property bool _grouped: root._walk.groups.length > 0
  // The current option's group cell (null: none, or an option without a group)
  readonly property var _currentCell: {
    void groupRepeater.count;
    const g = root._walk.groupOf[root.currentIndex] ?? -1;
    return g >= 0 ? groupRepeater.itemAt(g) : null;
  }
  // The tallest group label's height (0 until the labels are built)
  readonly property real _labelTextHeight: {
    void groupRepeater.count;
    let tallest = 0;
    for (let g = 0; g < groupRepeater.count; g++) {
      tallest = Math.max(tallest, groupRepeater.itemAt(g)?.implicitHeight ?? 0);
    }
    return tallest;
  }
  // What each option of group g needs so the group's label fits whole above them
  function _share(g) {
    const group = root._walk.groups[g];
    const n = group.last - group.first + 1;
    return Math.ceil(((groupRepeater.itemAt(g)?.implicitWidth ?? 0) - row.spacing * (n - 1)) / n);
  }
  // The label row's height: what the bottom row of options leaves above it
  readonly property real _labelRowHeight: row.y + row.height - Widget.height

  // The tab under the underline: its label's width plus a gap each side,
  // centred in its cell (null until the Repeater has built it)
  readonly property var _host: InkHost.find(root.parent)
  readonly property var _current: root.currentIndex >= 0 && root.currentIndex < tabRepeater.count ? tabRepeater.itemAt(root.currentIndex) : null
  readonly property real _markWidth: root._current ? Math.min(root._current.width, root._current.contentItem.implicitWidth + Style.space2 * 2) : 0
  // Each equal tab's width: the widest tab's own or a group's share, in whole pixels (a fractional one is rounded down by the layout and elides its label)
  readonly property real _tabWidth: {
    let widest = 0;
    for (let i = 0; i < tabRepeater.count; i++)
      widest = Math.max(widest, tabRepeater.itemAt(i)?.implicitWidth ?? 0);
    for (let g = 0; g < groupRepeater.count; g++)
      widest = Math.max(widest, root._share(g));
    return Math.ceil(widest);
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
  // Left/Right on a grouped bar: the neighbouring option (across groups, none past the ends) is selected and takes the focus
  function _step(from, by, event) {
    const to = from + by;
    event.accepted = root._grouped && to >= 0 && to < tabRepeater.count;
    if (!event.accepted)
      return;
    root.tabClicked(to);
    Qt.callLater(root._focusOption, to);
  }
  function _focusOption(index) {
    if (root._alive)
      tabRepeater.itemAt(index)?.forceActiveFocus(Qt.TabFocusReason);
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

    // The current option's group tint, behind both rows and the pill. It rests on its colour and only moves, never from nothing
    Rectangle {
      id: tint
      objectName: "tabTint"
      visible: root._currentCell !== null
      x: root._currentCell ? root._currentCell.x : 0
      width: root._currentCell ? root._currentCell.width : 0
      height: flick.height
      radius: Style.radiusInner
      color: Style.fillRaised

      Glide on x {
        enabled: root._settled
        duration: Appearance.animNormal
      }
      Glide on width {
        enabled: root._settled
        duration: Appearance.animNormal
      }
    }

    // The group labels over their options, in the content: they scroll with them
    Repeater {
      id: groupRepeater
      model: root._walk.groups

      Item {
        id: cell

        required property var modelData
        // The group's first and last option buttons (null until built)
        readonly property var _first: {
          void tabRepeater.count;
          return tabRepeater.itemAt(cell.modelData.first);
        }
        readonly property var _last: {
          void tabRepeater.count;
          return tabRepeater.itemAt(cell.modelData.last);
        }
        readonly property bool _marked: root.marked.some(i => i >= cell.modelData.first && i <= cell.modelData.last)

        x: cell._first ? row.x + cell._first.x : 0
        y: 0
        width: cell._first && cell._last ? cell._last.x + cell._last.width - cell._first.x : 0
        implicitWidth: groupLabel.implicitWidth
        implicitHeight: groupLabel.implicitHeight
        height: root._labelRowHeight

        Pressable {
          tabStop: false
          onClicked: root.groupClicked(cell.modelData.tab)
        }

        StyledTabLabel {
          id: groupLabel
          anchors.verticalCenter: parent.verticalCenter
          width: cell.width
          text: cell.modelData.label
          role: "caption"
          textColor: Style.toneOn(root._host ? root._host.inkScope : null, "muted")
          marked: cell._marked
        }
      }
    }

    // The current tab's pill, in the content: it scrolls with its tab
    Rectangle {
      id: pill
      objectName: "tabPill"
      visible: root._current !== null
      x: root._current ? row.x + root._current.x : 0
      y: root._grouped && root._current ? row.y + root._current.y : row.y
      width: root._current ? root._current.width : 0
      height: root._grouped && root._current ? root._current.height : row.height
      radius: Style.radiusInner
      color: Style.fillHighest

      Glide on y {
        enabled: root._settled && root._grouped
        duration: Appearance.animNormal
      }
      Glide on height {
        enabled: root._settled && root._grouped
        duration: Appearance.animNormal
      }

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
        model: root._walk.labels

        StyledTabButton {
          required property int index
          required property string modelData
          // An option without a group, in a grouped bar, takes the bar's full height; the rest sit on the bottom row
          Layout.fillHeight: !root._grouped || root._walk.groupOf[index] < 0
          Layout.preferredHeight: root._grouped ? Widget.height : -1
          // Scrollable, an option is as wide as its group's label needs
          Layout.minimumWidth: {
            void groupRepeater.count;
            const g = root._walk.groupOf[index];
            return root.scrollable && g >= 0 ? root._share(g) : 0;
          }
          Layout.alignment: Qt.AlignBottom
          leftPadding: root.scrollable ? Style.space3 : undefined
          rightPadding: root.scrollable ? Style.space3 : undefined
          Layout.fillWidth: !root.scrollable
          text: modelData
          marked: root.marked.includes(index)
          checked: root.currentIndex === index
          onClicked: root.tabClicked(index)
          Keys.onLeftPressed: event => root._step(index, -1, event)
          Keys.onRightPressed: event => root._step(index, 1, event)
        }
      }
    }
  }
}
