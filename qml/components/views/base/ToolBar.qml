pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.reusable

// A tool page's toolbar (ToolPane's `toolbar` slot): `leading` controls, a
// search field that fills the row (or, with `searchWidth`, takes that width at
// the row's right), `trailing` controls and a `count`. Under `wrapAt` the
// trailing controls and the count move to a second line (at its right with a
// `searchWidth`), the search never narrower than 160 px of text. `filters` is
// a second row of its own, taking no room while nothing in it shows; with
// `countWithFilters` the count sits at that row's end instead of the first
// line's tail. With `searchCentered` a fixed-width search sits at the first
// line's middle, whatever the leading and trailing controls.
ColumnLayout {
  id: root

  property alias leading: leadingRow.data
  // A search field, always present while set (so its width never jumps)
  property bool searchable: false
  property alias searchText: search.text
  // The search's text input, for a host to give the keys to
  readonly property Item searchInput: search.input
  property string searchPlaceholder: ""
  // The search's width in px (0: it fills the row); above 0 it and the tail
  // sit at the row's right, and a wrapped tail at the second line's right
  property real searchWidth: 0
  // A fixed-width search sits mid-row, not at the right (the tail still ends the row)
  property bool searchCentered: false
  property alias trailing: trailingRow.data
  // A caption at the end (the shown count); hidden below 0
  property int count: -1
  // How many there are before the search and chips narrow them (-1 when not
  // known): while `count` is under it, the caption reads "count of total"
  property int total: -1
  // A plain slot (the active filter chips, in a page that has them)
  property alias filters: filtersRow.data
  // The count at the end of the `filters` row, not the first line's tail
  property bool countWithFilters: false
  // Narrower than this, `trailing` and `count` go to a second line
  property real wrapAt: Widget.textPx(480)

  readonly property bool wrapped: root.width < root.wrapAt
  signal searchEdited

  Layout.fillWidth: true
  spacing: 0

  RowLayout {
    id: firstLine
    Layout.fillWidth: true
    spacing: Widget.spacing

    RowLayout {
      id: leadingRow
      visible: children.length > 0
      spacing: Widget.spacing
    }

    // Pushes a fixed-width search and the tail to the right; centred, it is
    // only as wide as puts the search at the line's middle
    Item {
      visible: root.searchable && root.searchWidth > 0
      Layout.fillWidth: !root.searchCentered
      Layout.preferredWidth: root.searchCentered ? Math.max(0, (firstLine.width - root.searchWidth) / 2 - (leadingRow.visible ? leadingRow.width + firstLine.spacing : 0) - firstLine.spacing) : -1
    }

    StyledTextEntry {
      id: search
      visible: root.searchable
      Layout.fillWidth: root.searchWidth <= 0
      Layout.preferredWidth: root.searchWidth > 0 ? root.searchWidth : -1
      Layout.minimumWidth: Widget.textPx(160)
      Layout.preferredHeight: Widget.height
      placeholderText: root.searchPlaceholder
      clearable: true
      escapeClears: true
      onTextEdited: root.searchEdited()
    }

    // Centred, this pushes the tail to the right
    Item {
      visible: root.searchCentered && root.searchable && root.searchWidth > 0
      Layout.fillWidth: true
    }

    // Leading alone fills the row when there is no search
    Item {
      visible: !root.searchable
      Layout.fillWidth: true
    }

    // The tail goes to the second line while wrapped
    RowLayout {
      id: tail
      parent: root.wrapped ? secondLine : firstLine
      Layout.fillWidth: root.wrapped
      spacing: Widget.spacing

      // Wrapped beside a fixed-width search, the tail keeps to the line's right,
      // as on one line
      Item {
        visible: root.wrapped && root.searchWidth > 0
        Layout.fillWidth: true
      }

      RowLayout {
        id: trailingRow
        visible: children.length > 0
        spacing: Widget.spacing
      }

      // Else, wrapped, the trailing controls at the left and the count at the right
      Item {
        visible: root.wrapped && root.searchWidth <= 0
        Layout.fillWidth: true
      }

      StyledText {
        id: countText
        parent: root.countWithFilters ? filtersLine : tail
        visible: root.count >= 0
        role: "caption"
        tone: "muted"
        text: root.total >= 0 && root.count < root.total ? I18n.tr("{0} of {1}", root.count, root.total) : String(root.count)
      }
    }
  }

  RowLayout {
    id: secondLine
    Layout.fillWidth: true
    Layout.topMargin: root.wrapped && (trailingRow.visible || (!root.countWithFilters && root.count >= 0)) ? Widget.spacing : 0
    spacing: Widget.spacing
  }

  // Always shown (a row of no visible child is no height); the margin is
  // only there while something shows
  RowLayout {
    id: filtersLine
    Layout.fillWidth: true
    Layout.topMargin: filtersRow.visibleChildren.length > 0 || (root.countWithFilters && root.count >= 0) ? Widget.spacing : 0
    spacing: Widget.spacing

    RowLayout {
      id: filtersRow
      spacing: Widget.spacing
    }

    Item {
      Layout.fillWidth: true
    }
  }
}
