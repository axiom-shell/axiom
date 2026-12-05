pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.config
import qs.components.reusable
import qs.components.content.base

// A page's home of entry tiles (the entry-page kit; ToolPane's tabs and empty
// state over TileFlow's columns). One line holds the tabs (`tabModel`,
// `tabIndex`; a coming-soon one in `tabInfo` carries a "Soon" tag) and on its
// right the search (`searchPlaceholder`, `searchText`, `searchEdited`), the
// sort (`sortOptions`, `sortBy`, `sortPicked`), the add button (`addText`,
// `addRequested`; `addRect` is where it is, for a sheet beside it) and help
// (`helpTooltip`, `helpRequested`) and, while `dirty`, Save and Discard
// (`save`, `reset`; on every tab); under it the `filterChips` (`filters` says
// which are on, `filterToggled`) and the count. A tab marked coming soon shows
// its tabs and an EmptyState with its `description`, nothing else of the
// toolbar but Save and Discard. The entries are square tiles, a PreviewTile
// each, in rows of as many columns of at least `minTileWidth` as fit: `preview`
// is made in every tile's box (a page-tone frame) with its `entryId`, and
// `entryAt(id)` gives what the tile shows ({ id, title, description, marked,
// dimmed }; null for one being removed: its tile keeps what it showed until
// `ids` drops it): an entry changing in place updates its tile, never rebuilds
// it. `ids` are the shown entries in order. One ListView of rows builds only
// the rows in view; the rows come from the ids and the column count through a
// string, so equal ids never rebuild them, and it keeps a focus ring's width
// free on every side so an edge tile's ring is whole. `count` is the shown
// count and `total` the count before search and chips narrow them (-1 unknown);
// while `count` is 0 an EmptyState shows instead of the tiles (`emptyIcon`,
// `emptyText`, `emptyHint`, `emptyActionText`, `emptyTriggered`, as
// ToolPane's). A click is `openRequested(id, from)` with the tile's rect; a
// right click opens a menu of `menuItems`, a pick is `menuTriggered(id, item)`.
// `rectOf(id)` and `focusEntry(id)` first scroll the entry's row into view, so
// its tile is built. `scrollKey` keeps where the list was scrolled.
Item {
  id: root

  // -- Public API --
  property var tabModel: []
  property int tabIndex: 0
  // Per tab, same order: [{ comingSoon, description }]
  property var tabInfo: []
  // The search's text: set it to push text in; typing sets it too
  property string searchText: ""
  property string searchPlaceholder: ""
  // [{ group, value, label }]: a chip each, in a row under the line
  property var filterChips: []
  // group -> [values] on, as EntryPageState.filters
  property var filters: ({})
  // [{ value, label, icon }] for the sort, `sortBy` the current value
  property var sortOptions: []
  property string sortBy: ""
  // "" for no add button
  property string addText: ""
  // The add button's rect in the home (empty while it is hidden)
  readonly property rect addRect: {
    // Re-read as the layout moves the button
    void [root.width, root.height, bar.width, bar.height, trailingRow.x, trailingRow.y, addButton.x, addButton.y, addButton.width, addButton.height, addButton.visible];
    if (!addButton.visible)
      return Qt.rect(0, 0, 0, 0);
    const at = addButton.mapToItem(root, 0, 0);
    return Qt.rect(at.x, at.y, addButton.width, addButton.height);
  }
  // "" for no help button
  property string helpTooltip: ""
  // The empty state while `count` is 0, as ToolPane's: its icon, line, hint and action button ("" none)
  property string emptyIcon: ""
  property string emptyText: ""
  property string emptyHint: ""
  property string emptyActionText: ""
  // Unsaved changes on the page: Save and Discard show at the line's end
  property bool dirty: false
  // A Component made in each tile's box with `entryId` (required property)
  property Component preview: null
  // The shown entries' ids, in order
  property var ids: []
  readonly property int count: root.ids.length
  property int total: -1
  // id -> { id, title, description, marked, dimmed }: description is the
  // tile's muted line; null for an id the data no longer has
  property var entryAt: id => null
  // StyledContextMenu items for a tile's right click
  property var menuItems: []
  property string scrollKey: ""
  // Holds the longest meta line ("Bar and module · used on 99") whole in
  // the narrowest tile less its two insets
  property real minTileWidth: Widget.textPx(228)
  property int columns: Math.max(1, Math.floor(root._rowWidth / root.minTileWidth))
  readonly property real tileWidth: Math.floor((root._rowWidth - Style.cardGap * (root.columns - 1)) / root.columns)

  signal tabClicked(int index)
  signal searchEdited
  // group and value of the chip
  signal filterToggled(string group, string value)
  signal sortPicked(string value)
  signal addRequested
  signal helpRequested
  signal save
  signal reset
  // The empty state's action button
  signal emptyTriggered
  // from: [x, y, w, h] px in the home
  signal openRequested(string id, var from)
  signal menuTriggered(string entryId, string itemId)

  // [x, y, w, h] of a tile in the home ([] for an id not shown)
  function rectOf(id) {
    const tile = root._tileOf(id);
    if (!tile)
      return [];
    const at = tile.mapToItem(root, 0, 0);
    return [at.x, at.y, tile.width, tile.height];
  }

  function focusEntry(id) {
    const tile = root._tileOf(id);
    if (!tile)
      return;
    const stop = tile.children.find(child => child.activeFocusOnTab);
    (stop ?? tile).forceActiveFocus(Qt.TabFocusReason);
  }

  // -- Implementation --
  // The rows' width: the list keeps a focus ring's width free on each side
  readonly property real _rowWidth: root.width - 2 * Style.focusWidth
  readonly property bool _soon: root.tabInfo[root.tabIndex]?.comingSoon === true
  // The rows' ids by the column count, through a string
  readonly property string _rowsKey: JSON.stringify([root.ids, root.columns])
  readonly property var _rows: {
    const [ids, columns] = JSON.parse(root._rowsKey);
    const rows = [];
    for (let i = 0; i < ids.length; i += columns)
      rows.push(ids.slice(i, i + columns));
    return rows;
  }

  // The built tile of `id`, its row scrolled into view first
  function _tileOf(id) {
    const row = root._rows.findIndex(ids => ids.includes(id));
    if (row < 0)
      return null;
    list.positionViewAtIndex(row, ListView.Contain);
    list.forceLayout();
    // The delegate's one child is the row of tiles
    return list.itemAtIndex(row)?.children[0].children.find(child => child.modelData === id) ?? null;
  }

  ColumnLayout {
    anchors.fill: parent
    spacing: Style.cardGap

    ToolBar {
      id: bar

      // A nested layout stretches by default
      Layout.fillHeight: false
      searchable: !root._soon
      searchPlaceholder: root.searchPlaceholder
      searchWidth: Widget.textPx(240)
      count: root._soon ? -1 : root.count
      total: root.total
      countWithFilters: true
      // The first line's width: tabs, search, tail, Save and Discard while dirty, and the gaps between (on a coming-soon tab the tabs, Save and Discard)
      wrapAt: (root.tabModel.length > 0 ? tabs.implicitWidth : 0) + (root._soon ? Widget.spacing * 2 : bar.searchWidth + trailingRow.implicitWidth + Widget.spacing * 3) + (root.dirty ? actions.implicitWidth + (root._soon ? 0 : Widget.spacing) : 0)
      onSearchEdited: {
        root.searchText = bar.searchText;
        root.searchEdited();
      }
      Component.onCompleted: bar.searchText = root.searchText
      Connections {
        target: root
        function onSearchTextChanged() {
          if (bar.searchText !== root.searchText)
            bar.searchText = root.searchText;
        }
      }

      leading: [
        StyledTabBar {
          id: tabs
          visible: root.tabModel.length > 0
          Layout.fillWidth: false
          tabs: root.tabModel
          tags: root.tabInfo.map(info => info.comingSoon ? I18n.tr("Soon") : "")
          currentIndex: root.tabIndex
          onTabClicked: index => root.tabClicked(index)
        }
      ]

      trailing: [
        RowLayout {
          id: trailingRow
          visible: !root._soon
          spacing: Widget.spacing

          StyledComboEntry {
            visible: root.sortOptions.length > 0
            options: root.sortOptions
            value: root.sortBy
            onPicked: value => root.sortPicked(value)
          }

          StyledTextButton {
            id: addButton
            visible: root.addText !== ""
            kind: "primary"
            implicitHeight: Widget.height
            iconText: "add"
            text: root.addText
            onClicked: root.addRequested()
          }

          FlatIconButton {
            visible: root.helpTooltip !== ""
            iconText: "help"
            tooltipText: root.helpTooltip
            onClicked: root.helpRequested()
          }
        },
        // Hidden while clean, so it takes no room (no typing box on the home)
        SaveResetActions {
          id: actions
          visible: root.dirty
          dirty: root.dirty
          onSave: root.save()
          onReset: root.reset()
        }
      ]

      filters: [
        Repeater {
          model: root._soon ? [] : root.filterChips

          ToggleChip {
            id: chip

            required property var modelData

            text: chip.modelData.label
            checked: (root.filters[chip.modelData.group] ?? []).includes(chip.modelData.value)
            onToggled: root.filterToggled(chip.modelData.group, chip.modelData.value)
          }
        }
      ]
    }

    Item {
      Layout.fillWidth: true
      Layout.fillHeight: true

      ListView {
        id: list
        anchors.fill: parent
        visible: !root._soon && root.count > 0
        clip: true
        // Each row keeps a focus ring's width free around its tiles
        spacing: Style.cardGap - 2 * Style.focusWidth
        boundsBehavior: Flickable.StopAtBounds
        model: root._rows
        Controls.ScrollIndicator.vertical: StyledScrollIndicator {}

        delegate: Item {
          id: row

          required property var modelData

          width: ListView.view.width
          height: tiles.implicitHeight + 2 * Style.focusWidth

          RowLayout {
            id: tiles

            x: Style.focusWidth
            y: Style.focusWidth
            width: root._rowWidth
            spacing: Style.cardGap

            Repeater {
              model: row.modelData

              PreviewTile {
                id: tile

                required property string modelData
                readonly property var _found: root.entryAt(tile.modelData)
                // As last found, so a tile whose entry is being removed keeps it until `ids` drops it
                property LastFound _held: LastFound {
                  source: tile._found
                }
                readonly property var entry: tile._held.value

                // Square: the preview box is what the width leaves over
                Layout.preferredWidth: root.tileWidth
                Layout.preferredHeight: root.tileWidth
                title: tile.entry.title
                caption: tile.entry.description
                captionLines: 1
                inset: Style.space3
                previewTone: "page"
                previewHeight: root.tileWidth - 2 * tile.inset - Widget.height - tile.captionRoom
                preview: root.preview
                previewProperties: ({
                    "entryId": tile.modelData
                  })
                marked: tile.entry.marked
                dimmed: tile.entry.dimmed
                menus: root.menuItems.length > 0
                onClicked: root.openRequested(tile.modelData, root.rectOf(tile.modelData))
                onMenuRequested: (x, y) => {
                  menu.entryId = tile.modelData;
                  menu.openAt(tile, x, y);
                }
              }
            }

            Item {
              Layout.fillWidth: true
            }
          }
        }

        ScrollMemory {
          flickable: list
          key: root.scrollKey
        }
      }

      PaneEmptyState {
        visible: root._soon || root.count === 0
        icon: root._soon ? "hourglass_empty" : root.emptyIcon
        text: root._soon ? (root.tabInfo[root.tabIndex]?.description ?? "") : root.emptyText
        hint: root._soon ? "" : root.emptyHint
        actionText: root._soon ? "" : root.emptyActionText
        onTriggered: root.emptyTriggered()
      }
    }
  }

  StyledContextMenu {
    id: menu
    objectName: "tileMenu"

    property string entryId: ""

    parent: root
    items: root.menuItems
    onTriggered: itemId => root.menuTriggered(menu.entryId, itemId)
  }
}
