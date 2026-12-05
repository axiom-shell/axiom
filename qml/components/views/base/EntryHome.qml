pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.config
import qs.components.reusable
import qs.components.content.parts

// A page's home of entry tiles (the entry-page kit; ToolPane's tabs and empty
// state over TileFlow's columns): a tab row (`tabModel`, `tabIndex`), a
// `toolbar` slot (a ToolBar) and the entries, a PreviewTile each, in rows of
// as many columns of at least `minTileWidth` as fit. `ids` are the shown
// entries in order and `entryAt(id)` what a tile shows ({ id, title, icon,
// description, tag, marked, dimmed }): an entry changing in place updates its
// tile, never rebuilds it. One ListView of rows builds only the rows in view;
// the rows come from the ids and the column count through a string, so equal
// ids never rebuild them. `count` is the shown count and `total` the count
// before search and chips narrow them (-1 unknown); while `count` is 0 the
// `empty` slot (an EmptyState) shows instead of the tiles. A tab marked
// coming soon in `tabInfo` shows an EmptyState with its `description` and no
// toolbar. A click is `openRequested(id, from)` with the tile's rect; a right
// click opens a menu of `menuItems`, a pick is `menuTriggered(id, item)`.
// `rectOf(id)` and `focusEntry(id)` first scroll the entry's row into view, so
// its tile is built. `scrollKey` keeps where the list was scrolled.
Item {
  id: root

  // -- Public API --
  property var tabModel: []
  property int tabIndex: 0
  // Per tab, same order: [{ comingSoon, description }]
  property var tabInfo: []
  // A ToolBar
  property alias toolbar: toolbarHolder.data
  // An EmptyState, shown while `count === 0`
  property alias empty: emptyHolder.data
  // The shown entries' ids, in order
  property var ids: []
  readonly property int count: root.ids.length
  property int total: -1
  // id -> { id, title, icon, description, tag, marked, dimmed }
  property var entryAt: id => ({})
  // StyledContextMenu items for a tile's right click
  property var menuItems: []
  property string scrollKey: ""
  property real minTileWidth: Appearance.fontSize * 14
  property int columns: Math.max(1, Math.floor(root.width / root.minTileWidth))
  readonly property real tileWidth: Math.floor((root.width - Widget.spacing * (root.columns - 1)) / root.columns)

  signal tabClicked(int index)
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
    return list.itemAtIndex(row)?.children.find(child => child.modelData === id) ?? null;
  }

  ColumnLayout {
    anchors.fill: parent
    spacing: Widget.spacing

    StyledTabBar {
      visible: root.tabModel.length > 0
      scrollable: true
      tabs: root.tabModel
      currentIndex: root.tabIndex
      onTabClicked: index => root.tabClicked(index)
    }

    ColumnLayout {
      id: toolbarHolder
      Layout.fillWidth: true
      Layout.fillHeight: false
      // Never by its children's visibility (they would read hidden forever)
      visible: children.length > 0 && !root._soon
      spacing: 0
    }

    Item {
      Layout.fillWidth: true
      Layout.fillHeight: true

      ListView {
        id: list
        anchors.fill: parent
        visible: !root._soon && root.count > 0
        clip: true
        spacing: Widget.spacing
        boundsBehavior: Flickable.StopAtBounds
        model: root._rows
        ScrollIndicator.vertical: StyledScrollIndicator {}

        delegate: RowLayout {
          id: row

          required property var modelData

          width: ListView.view.width
          spacing: Widget.spacing

          Repeater {
            model: row.modelData

            PreviewTile {
              id: tile

              required property string modelData
              readonly property var entry: root.entryAt(tile.modelData)

              Layout.preferredWidth: root.tileWidth
              Layout.fillHeight: true
              title: tile.entry.title
              icon: tile.entry.icon
              description: tile.entry.description
              tag: tile.entry.tag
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

        ScrollMemory {
          flickable: list
          key: root.scrollKey
        }
      }

      ColumnLayout {
        id: emptyHolder
        anchors.fill: parent
        visible: !root._soon && root.count === 0
      }

      EmptyState {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Math.max(Style.space4, Math.round(parent.height / 3) - Style.iconXl)
        width: Math.min(parent.width, implicitWidth)
        visible: root._soon
        icon: "hourglass_empty"
        text: root.tabInfo[root.tabIndex]?.description ?? ""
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
