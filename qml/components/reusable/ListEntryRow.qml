pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.methods

// One entry of an editor's list (bars, overlay pages, edge menus): an
// icon (or, with `image`, a picture: an app's icon) and a name, filled with the accent while selected, then
// `badges`, the unsaved-edits dot, an `issue` mark and the row's actions
// (RowActions, as children), which are dimmed at rest and show fully while the row is hovered, focused
// or selected. `leading` is a slot before the icon (a switch, keycaps) and a
// `subtitle` follows the name on its line. The standard actions come after
// the row's own: Duplicate while `canDuplicate` (`duplicated`) and Remove
// while `canRemove` (`removeRequested`, the same as the Delete key), each a
// RowAction.
// A tap is `clicked`; with `dragArea.dragLayer` and `payload` set, the row
// can also be carried. It takes keyboard focus (one Tab stop for the whole
// list: Tab goes through the row's leading controls and actions, then out of the list): Up and
// Down move to the previous and next row, Enter is `clicked`, Delete
// `removeRequested` and Escape, while the row is selected and the page set `escapeClears`, `escapePressed`
// (the page runs the remove, with its own blocked rule, and clears its
// selection).
// Order: leading, icon, name, subtitle, badges, unsaved dot, issue mark,
// actions, standard actions; a row with neither `canDuplicate` nor `canRemove`
// builds no standard action (one Loader). An elided label shows in a tooltip;
// with no `icon` or `image`, no slot is kept for one.
// Its actions keep their room while dimmed, so the badges beside them are never
// covered.
Rectangle {
  id: root

  property string icon
  // A picture shown instead of the glyph (an app's icon)
  property url image: ""
  property string label
  property bool selected: false
  // A disabled entry: its name is dimmed
  property bool dimmed: false
  // Unsaved edits
  property bool changed: false
  // A line after the name (at most a quarter of the row); empty shows none
  property string subtitle: ""
  property int subtitleLines: 1
  // "" | "error" | "warning" | "info": an IssueIcon before the actions,
  // saying `issueTip` on hover
  property string issue: ""
  property string issueTip: ""
  // The name struck through (a switched-off entry that still counts)
  property bool strikeout: false
  // The page clears its selection on Escape (it connects escapePressed); otherwise Escape reaches the host (an overlay closes)
  property bool escapeClears: false
  property alias leading: leadingRow.data
  property alias badges: badgeRow.data
  default property alias actions: actionRow.data
  property alias dragArea: area

  // The standard actions
  property bool canDuplicate: false
  property string duplicateTooltip: I18n.tr("Duplicate")
  property bool canRemove: false
  property string removeTooltip: I18n.tr("Remove")

  // A HoverHandler, not the drag area's containsMouse, so the row stays
  // hovered while the pointer is on one of its actions
  readonly property bool hovered: hover.hovered
  // What its text and icons inherit: the accent's ink while selected, else the host's
  readonly property var _outer: InkHost.find(root.parent)
  readonly property var inkScope: root.selected ? Style.inkAccent : (root._outer ? root._outer.inkScope : null)
  readonly property string tone: root.selected ? "accent" : (root._outer && root._outer.tone ? root._outer.tone : "surface")
  readonly property real drawnZoom: TextRender.zoomAt(root.parent)
  // The colour of text and icons on the row
  readonly property color ink: root.selected ? Style.inkAccent.text : root.dimmed ? Style.textFaint : Style.text
  // The colour of a sub-line on the row
  readonly property color inkMuted: root.selected ? Style.inkAccent.muted : Style.textMuted
  // Whether the row's actions show: hovered, focused or selected, or one of
  // them focused
  readonly property bool revealed: root.hovered || root.selected || root.activeFocus || root._actionFocused

  readonly property bool _actionFocused: actionRow.children.concat((standard.item as Item)?.children ?? []).some(child => child.activeFocus)

  // Marks a row for the Up/Down walk along the focus chain
  readonly property bool _listRow: true

  signal clicked
  signal removeRequested
  signal duplicated
  signal escapePressed

  // The row at the end of `item`'s ancestry that is a list row, or null
  function _rowOf(item) {
    for (let it = item; it; it = it.parent)
      if (it._listRow === true)
        return it;
    return null;
  }

  // True when `item` sits inside a list header (ListSection marks it)
  function _inHeader(item) {
    for (let it = item; it; it = it.parent)
      if (it._listHeader === true)
        return true;
    return false;
  }

  // The next list row from this one along the focus chain (`forward`), the
  // actions inside rows and the controls of a section header skipped; null at
  // anything else that is not a row
  function _neighbour(forward) {
    let it = root;
    for (let i = 0; i < 200; i++) {
      it = it.nextItemInFocusChain(forward);
      if (!it || it === root)
        return null;
      const owner = root._rowOf(it);
      if (owner === root)
        continue;
      if (owner === null && root._inHeader(it))
        continue;
      return owner;
    }
    return null;
  }

  // Focus moves out of the list: to the first item past its rows, forward or
  // back, never the next row
  function _leave(forward) {
    let it = root;
    for (let i = 0; i < 400; i++) {
      it = it.nextItemInFocusChain(forward);
      if (!it || it === root)
        return;
      if (root._rowOf(it) === null) {
        it.forceActiveFocus(forward ? Qt.TabFocusReason : Qt.BacktabFocusReason);
        return;
      }
    }
  }

  // Tab (`forward`) or Shift+Tab pressed on `from` (this row, or one of its
  // actions or leading controls): the next or previous stop of this row (its
  // leading controls, then its actions), else out
  function _tabFrom(from, forward) {
    const actions = leadingRow.children.concat(actionRow.children, (standard.item as Item)?.children ?? []).filter(child => child.visible && child.enabled && child.activeFocusOnTab);
    const at = actions.indexOf(from);
    const next = forward ? actions[at + 1] : at > 0 ? actions[at - 1] : (at === 0 ? root : undefined);
    if (next) {
      next.forceActiveFocus(forward ? Qt.TabFocusReason : Qt.BacktabFocusReason);
      return;
    }
    root._leave(forward);
  }

  activeFocusOnTab: true
  Keys.onTabPressed: root._tabFrom(root, true)
  Keys.onBacktabPressed: root._tabFrom(root, false)
  Keys.onPressed: event => {
    if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
      const next = root._neighbour(event.key === Qt.Key_Down);
      if (next)
        next.forceActiveFocus(Qt.TabFocusReason);
      event.accepted = next !== null;
    } else if (event.key === Qt.Key_Escape && root.selected && root.escapeClears) {
      root.escapePressed();
      event.accepted = true;
    } else if (root.activeFocus && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
      root.clicked();
      event.accepted = true;
    } else if (root.activeFocus && event.key === Qt.Key_Delete) {
      root.removeRequested();
      event.accepted = true;
    }
  }

  Layout.fillWidth: true
  Layout.preferredHeight: Style.listRowHeight
  color: root.selected ? Style.accent : Tone.cleared(Style.accent) // style-exempt: the selected fill at no alpha, so deselecting doesn't fade through black
  radius: Style.radius

  ColorGlide on color {
    duration: Appearance.animNormal
  }

  StateLayer {
    hovered: root.hovered
    dragged: area.dragged
    onAccent: root.selected
  }

  HoverHandler {
    id: hover
  }

  FocusRing {
    shown: root.activeFocus
  }

  DragArea {
    id: area
    anchors.fill: parent
    dragEnabled: area.dragLayer !== null
    onTapped: root.clicked()
  }

  RowLayout {
    anchors.fill: parent
    anchors.leftMargin: Widget.padding
    anchors.rightMargin: Widget.padding / 2
    spacing: Widget.spacing

    RowLayout {
      id: leadingRow
      visible: children.length > 0
      spacing: Widget.spacing
    }

    Image {
      visible: root.image.toString() !== ""
      source: root.image
      sourceSize: Qt.size(Widget.iconButton * 2, Widget.iconButton * 2)
      asynchronous: true
      Layout.preferredWidth: Style.iconSm * 1.5
      Layout.preferredHeight: Style.iconSm * 1.5
    }

    StyledIcon {
      visible: root.image.toString() === "" && root.icon !== ""
      text: root.icon
      textColor: root.selected ? Style.inkAccent.icon : root.dimmed ? Style.textFaint : Style.textAccent
      Layout.preferredWidth: Style.iconSm * 1.5
    }

    StyledLabel {
      id: name

      text: root.label
      role: "label"
      overflow: "line"
      textColor: root.ink
      font.strikeout: root.strikeout
      Layout.fillWidth: true
    }

    // Built only while there is a subtitle, so a row without one pays nothing
    Loader {
      active: root.subtitle !== ""
      visible: active
      Layout.maximumWidth: root.width * 0.25
      sourceComponent: StyledLabel {
        text: root.subtitle
        role: "caption"
        overflow: root.subtitleLines > 1 ? "wrap" : "line"
        maxLines: root.subtitleLines
        textColor: root.inkMuted
      }
    }

    RowLayout {
      id: badgeRow
      spacing: Widget.spacing
    }

    UnsavedDot {
      shown: root.changed
      tone: root.selected ? "accent" : ""
    }

    // Built only while there is an issue
    Loader {
      active: root.issue !== ""
      visible: active
      sourceComponent: IssueIcon {
        id: issueIcon

        level: root.issue
        tip: root.issueTip
        size: "sm"
        textColor: root.selected ? Style.inkAccent.text : Style.toneColor(issueIcon.tone)
      }
    }

    RowLayout {
      id: actionRow
      spacing: Widget.spacing
    }

    // After the caller's actions (they land in actionRow, after what it
    // declares); built only when a standard action is asked for
    Loader {
      id: standard
      active: root.canDuplicate || root.canRemove
      visible: active
      sourceComponent: RowLayout {
        spacing: Widget.spacing

        RowAction {
          objectName: "standardDuplicate"
          visible: root.canDuplicate
          row: root
          iconText: "content_copy"
          tooltipText: root.duplicateTooltip
          onClicked: root.duplicated()
        }

        RowAction {
          objectName: "standardRemove"
          visible: root.canRemove
          row: root
          danger: true
          iconText: "close"
          tooltipText: root.removeTooltip
          onClicked: root.removeRequested()
        }
      }
    }
  }

  // The full name of an elided label
  TruncationTip {
    target: name
    text: root.label
    hovered: hover.hovered
  }
}
