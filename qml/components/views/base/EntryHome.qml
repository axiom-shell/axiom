pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.components.reusable
import qs.components.content.base

// A page's home of entry tiles (the entry-page kit; ToolPane's tabs and empty
// state over TileFlow's columns). One line holds, from the start, the room
// for the page's tab bar and on its right the search (`searchPlaceholder`,
// `searchText`, `searchEdited`), the sort (`sortOptions`, `sortBy`,
// `sortPicked`), the add button (`addText`, `addRequested`; `addRect` is
// where it is, for a sheet beside it) and help (`helpTooltip`,
// `helpRequested`) and, while `dirty`, Save and Discard (`save`, `reset`);
// `leadSize` reserves the line's start for the page's own tab bar (EntryPage
// draws it over `leadRect`, with `leadTop` above the line for its taller half); under it the `filterChips` (`filters` says which
// are on, `filterToggled`) and the count. The entries are square tiles, a
// PreviewTile each (a section with `look` "card": short card tiles, the
// entry's `icon`, title and caption, no preview), in rows of as many columns
// of at least `minTileWidth` as fit: `preview`
// is made in every tile's box (a page-tone frame) with its `entryId`, and
// `entryAt(id)` gives what the tile shows ({ id, title, description, section,
// origin, hidden, marked, dimmed, icon, tag, outward, menuItems }; null for one being removed: its
// tile keeps what it showed until `ids` drops it; in sections such an id has
// none, so its tile goes at once): an entry changing in place
// updates its tile, never rebuilds it. `ids` are the shown entries in order.
// `sections` ([{ id, title, open, reorderable, hideable, look, emptyText, actions }]; [] is one unnamed
// section) groups them: each entry's `section` names its section, which has a
// ListSection row (title, count) folding by click (`sectionToggled(id,
// open)` asks for the state, the page keeps it) and, while open, its tiles;
// its `actions` ([{ id, icon, tooltip, menuItems }]) are buttons at the row's
// right end, a click `sectionTriggered(sectionId, actionId)` (with `menuItems`,
// the home's menu opens under the button and its pick is
// `sectionTriggered(sectionId, itemId)`). Under the pointer a tile shows a grip
// (a card tile that drags: a hint, the whole tile drags) and, in a `hideable`
// section, an eye (`hiddenToggled(id, hidden)` asks for the wanted state;
// `hideTooltip`/`showTooltip` are its words). A section with no shown ids keeps
// its row while nothing is narrowed (`count` equals `total`), its `emptyText`
// under its title, none while a search or chip narrows. A tile's caption joins "Built-in" (an
// `origin` of "builtin"), the description and "Hidden" (`hidden`, which also
// dims the tile), empty parts dropped. One ListView builds only the
// sections in view (a section's tiles all at once, one wrapping block); the rows
// come from the ids, their sections and the sections through a string, each
// keyed by its place (a
// ScriptModel, which updates a kept row in place), so a fold, a search or a drop keeps every row it leaves and
// the rows around a change glide (MotionListView); a tile keeps its delegate while its id stays in its section and glides to its new place, across rows too (a drop, a search); it keeps a focus ring's
// width free on every side so an edge tile's ring is whole. `count` is the shown count and `total` the count before search and
// chips narrow them (-1 unknown);
// while `count` is 0 an EmptyState shows instead of the tiles (`emptyIcon`,
// `emptyText`, `emptyHint`, `emptyActionText`, `emptyTriggered`, as
// ToolPane's). A click is `openRequested(id, from)` with the tile's rect; a
// right click opens a menu of the entry's `menuItems` (else the home's
// `menuItems`; none when empty: the click is left alone), a pick is
// `menuTriggered(id, item)`. While `reorderable` (and its section's
// `reorderable`) a tile drags within its section and a drop is
// `moveRequested(id, toIndex)` (the place among the section's shown ids it
// goes before; the page moves it); a drag past the list's edge or onto another
// section does nothing, and there is no auto-scroll.
// `footer` is pinned under the list (not in the scroll: it takes no room while
// nothing in it shows). `searchWidth` is the search's width and `searchCentered`
// puts it at the first line's middle. Arrow keys on a tile move to the
// neighbouring tile (reading order across sections, the nearest column up and
// down, no wrap; with the home itself holding the keys, to the first tile) and
// a typed character anywhere on the home goes to the search.
// `rectOf(id)` and `focusEntry(id)` first scroll the entry's row into view, so
// its tile is built. `scrollKey` keeps where the list was scrolled.
Item {
  id: root

  // -- Public API --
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
  // The page's tab bar's size (the page draws it, EntryPage): an empty slot
  // that wide and `Widget.height` high starts the first line, with room above
  // the line for the bar's taller half (`Qt.size(0, 0)`: no bar)
  property size leadSize: Qt.size(0, 0)
  // The room above the slot for the bar's taller half (ComingSoonHome in
  // EntryPage derives it the same)
  readonly property real leadTop: Math.max(0, root.leadSize.height - Widget.height)
  // The slot's rect in the home, for the page to draw its bar over (empty
  // while no bar)
  readonly property rect leadRect: {
    // Re-read as the layout moves the slot
    void [root.width, root.height, root.leadSize, bar.x, bar.y, bar.width, bar.height, leadSlot.parent.x, leadSlot.parent.y, leadSlot.x, leadSlot.y, leadSlot.width, leadSlot.height, leadSlot.visible];
    if (!leadSlot.visible)
      return Qt.rect(0, 0, 0, 0);
    const at = leadSlot.mapToItem(root, 0, 0);
    return Qt.rect(at.x, at.y, leadSlot.width, leadSlot.height);
  }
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
  // Pinned content under the tiles, outside the scroll
  property alias footer: footerColumn.data
  // The search's width (px)
  property real searchWidth: Widget.textPx(240)
  // The search sits at the first line's middle, not at its right
  property bool searchCentered: false
  // The shown entries' ids, in order
  property var ids: []
  readonly property int count: root.ids.length
  property int total: -1
  // [{ id, title, open, reorderable, hideable, look, emptyText, actions }]: the sections in
  // order ([] one unnamed section); `open` is the fold, `hideable` shows an eye on its tiles, `look` ("preview", the
  // default, or "card": short card tiles) the look of its tiles, `emptyText` (optional)
  // the line under the title while the section is empty, `actions` ([{ id,
  // icon, tooltip, menuItems }], optional) the buttons at the row's right end
  property var sections: []
  // id -> { id, title, description, section, origin ("mine" or "builtin"),
  // hidden, marked, dimmed, icon, outward, menuItems }: description is the tile's muted line,
  // section an id of `sections`, `icon` (optional) a card tile's icon (a preview tile's, before its title), `tag` (optional) a badge on the tile, `outward` (optional) an arrow_outward icon after a card's title (it leaves the page), `menuItems` optional; null for an id the data
  // no longer has
  property var entryAt: id => null
  // StyledContextMenu items for a tile's right click, for an entry with no
  // `menuItems` of its own
  property var menuItems: []
  property string scrollKey: ""
  // Tiles drag to reorder within their section (the section's `reorderable` too)
  property bool reorderable: false
  // The eye's tooltips: hide the entry, show it again
  property string hideTooltip: ""
  property string showTooltip: ""
  // Holds the longest meta line ("Bar and module · used on 99") whole in
  // the narrowest tile less its two insets
  property real minTileWidth: Widget.textPx(228)
  property int columns: Math.max(1, Math.floor(root._rowWidth / root.minTileWidth))
  readonly property real tileWidth: Math.floor((root._rowWidth - Style.cardGap * (root.columns - 1)) / root.columns)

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
  // The section row's fold clicked: its id and the wanted state
  signal sectionToggled(string id, bool open)
  // A tile's eye clicked: its id and the wanted state
  signal hiddenToggled(string id, bool hidden)
  // A section's action ran: its id and the action's, or the picked item's, id
  signal sectionTriggered(string sectionId, string itemId)
  // A tile dropped within its section: its id and the place among the
  // section's shown ids it goes before (the count: last)
  signal moveRequested(string id, int toIndex)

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

  // The id of the tile an arrow key moves to from tile `id` ("" at the ends): Left and Right the
  // previous and next in reading order across rows and sections, Up and Down the nearest column in the row above or below
  function _neighbour(id, key) {
    const lines = [];
    for (const row of root._rows)
      if (row.kind === "tiles")
        for (let i = 0; i < row.ids.length; i += root.columns)
          lines.push(row.ids.slice(i, i + root.columns));
    const at = lines.findIndex(line => line.includes(id));
    if (at < 0)
      return "";
    const col = lines[at].indexOf(id);
    switch (key) {
    case Qt.Key_Left:
      return lines[at][col - 1] ?? lines[at - 1]?.[lines[at - 1].length - 1] ?? "";
    case Qt.Key_Right:
      return lines[at][col + 1] ?? lines[at + 1]?.[0] ?? "";
    case Qt.Key_Up:
      return lines[at - 1]?.[Math.min(col, lines[at - 1].length - 1)] ?? "";
    case Qt.Key_Down:
      return lines[at + 1]?.[Math.min(col, lines[at + 1].length - 1)] ?? "";
    }
    return "";
  }

  // -- Implementation --
  readonly property var _arrowKeys: [Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down]
  // The rows' width: the list keeps a focus ring's width free on each side
  readonly property real _rowWidth: root.width - 2 * Style.focusWidth
  // A search or chip narrows the entries (`count` differs from `total`; -1 total: unknown, narrowed)
  readonly property bool _narrowed: root.count !== root.total
  // The rows' ids, their sections and the sections, through a string
  readonly property string _rowsKey: JSON.stringify([root.ids, root.ids.map(id => root.entryAt(id)?.section ?? ""), root.sections, root.total])
  // Per section in order: its row ({ kind: "section", section, count }:
  // the section's id; none for no sections) then, while it is open, its tiles
  // ({ kind: "tiles", section, look, ids }, all the section's tiles in one row); each row's `key` is its place (kind, section): a row whose tiles or count change keeps its delegate and updates in place
  readonly property var _rows: {
    const [ids, owners, sections] = JSON.parse(root._rowsKey);
    const rows = [];
    for (const section of sections.length > 0 ? sections : [
      {
        "id": "",
        "open": true
      }
    ]) {
      const mine = sections.length > 0 ? ids.filter((id, i) => owners[i] === section.id) : ids;
      if (mine.length === 0 && root._narrowed)
        continue;
      if (sections.length > 0)
        rows.push({
          "kind": "section",
          "section": section.id,
          "count": mine.length
        });
      if (section.open && mine.length > 0)
        rows.push({
          "kind": "tiles",
          "section": section.id,
          "look": section.look ?? "preview",
          "ids": mine
        });
    }
    for (const row of rows)
      row.key = JSON.stringify([row.kind, row.section]);
    return rows;
  }

  // The bar's search took an edit (typed, or by type-anywhere)
  function _searchEdited() {
    root.searchText = bar.searchText;
    root.searchEdited();
  }

  // Text with no control character, from a key without Ctrl, Alt or Meta (Escape, Return, Tab and Backspace carry control characters)
  function _isTyped(event) {
    return event.text !== "" && !/[\x00-\x1f\x7f]/.test(event.text) && (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) === 0;
  }

  Keys.onPressed: event => {
    // Typed text goes to the search
    if (root._isTyped(event)) {
      bar.searchText += event.text;
      bar.searchInput.forceActiveFocus();
      root._searchEdited();
      event.accepted = true;
      return;
    }
    // An arrow with the home itself holding the keys (just opened) starts at the first tile
    if (root.activeFocus && root._arrowKeys.includes(event.key)) {
      const first = root._rows.find(row => row.kind === "tiles")?.ids[0];
      if (first !== undefined) {
        root.focusEntry(first);
        event.accepted = true;
      }
    }
  }

  // The built tile of `id`, scrolled into view first (the tile, not its whole block) (null in a folded section)
  function _tileOf(id) {
    const row = root._rows.findIndex(r => r.kind === "tiles" && r.ids.includes(id));
    if (row < 0)
      return null;
    // An unbuilt block is built first; a built one keeps the scroll (Contain
    // puts a block taller than the view at its top)
    if (!list.itemAtIndex(row)) {
      list.positionViewAtIndex(row, ListView.Contain);
      list.forceLayout();
    }
    const delegate = list.itemAtIndex(row) as RowDelegate;
    const tile = delegate?.tileBlock?.repeater.itemAt(root._rows[row].ids.indexOf(id)) ?? null;
    if (tile) {
      // As NoteEditor._scrollToVisible: the tile, not its whole block, in view
      const top = tile.mapToItem(list.contentItem, 0, 0).y;
      const bottom = top + tile.height;
      if (top < list.contentY)
        list.contentY = top;
      else if (bottom > list.contentY + list.height)
        list.contentY = bottom - list.height;
    }
    return tile;
  }

  // A row of the list: a section's row or the block of its tiles
  component RowDelegate: Item {
    id: row

    required property var modelData
    readonly property bool isSection: row.modelData.kind === "section"
    // The section the row is of (read live: a fold changes it, not the row's key)
    readonly property var section: root.sections.find(s => s.id === row.modelData.section) ?? ({})
    // The block of tiles, once built (null on a section row)
    readonly property TileBlock tileBlock: row.isSection ? null : body.item as TileBlock

    width: ListView.view.width
    height: ((body.item as Item)?.implicitHeight ?? 0) + 2 * Style.focusWidth

    Loader {
      id: body

      x: Style.focusWidth
      y: Style.focusWidth
      width: root._rowWidth
      sourceComponent: row.isSection ? sectionRowComponent : tileBlockComponent
    }

    Component {
      id: sectionRowComponent

      ListSection {
        title: row.section.title
        count: row.modelData.count
        hint: row.modelData.count === 0 ? (row.section.emptyText ?? "") : ""
        collapsible: true
        open: row.section.open
        onToggled: root.sectionToggled(row.section.id, !row.section.open)
        trailing: Repeater {
          model: row.section.actions ?? []

          FlatIconButton {
            id: sectionAction

            required property var modelData

            size: Widget.height
            iconText: sectionAction.modelData.icon
            tooltipText: sectionAction.modelData.tooltip ?? ""
            onClicked: {
              if (!sectionAction.modelData.menuItems) {
                root.sectionTriggered(row.section.id, sectionAction.modelData.id);
                return;
              }
              menu.entryId = "";
              menu.sectionId = row.section.id;
              menu.items = sectionAction.modelData.menuItems;
              menu.openAt(sectionAction, 0, sectionAction.height);
            }
          }
        }
      }
    }

    Component {
      id: tileBlockComponent

      TileBlock {
        ids: row.modelData.ids
        targetKind: row.modelData.section
        look: row.modelData.look
      }
    }
  }

  // A wrapping block of tiles, `ids` in order
  component TileBlock: FlowDropTarget {
    id: tiles

    required property var ids
    // The tiles' look: "preview" or "card" (its section's)
    required property string look

    dragLayer: carrier
    repeater: tileRepeater
    implicitHeight: tileLayout.implicitHeight

    // A tile whose place changes (a drop, a search) glides there, across rows too, as the rows do
    Flow {
      id: tileLayout

      width: tiles.width
      spacing: Style.cardGap
      move: Transition {
        enabled: Appearance.animations

        NumberAnimation {
          properties: "x,y"
          duration: Appearance.animNormal
          easing.type: Appearance.easing
        }
      }

      Repeater {
        id: tileRepeater

        // Keyed by id: a tile whose id stays in the section keeps its delegate
        model: ScriptModel {
          values: tiles.ids
        }

        PreviewTile {
          id: tile

          required property string modelData
          readonly property var _found: root.entryAt(tile.modelData)
          // As last found, so a tile whose entry is being removed keeps it until `ids` drops it
          property LastFound _held: LastFound {
            source: tile._found
          }
          readonly property var entry: tile._held.value
          readonly property var _menuItems: tile.entry.menuItems ?? root.menuItems
          readonly property bool _hidden: tile.entry.hidden === true
          readonly property bool _card: tiles.look === "card"
          // Built-in, description and Hidden, empty parts dropped
          readonly property string _caption: [tile.entry.origin === "builtin" ? I18n.tr("Built-in") : "", tile.entry.description, tile._hidden ? I18n.tr("Hidden") : ""].filter(part => part !== "").reduce((joined, part) => joined === "" ? part : I18n.tr("{0} · {1}", joined, part), "")

          // A preview tile is square (the preview box is what the width leaves over), a card as tall as its content
          width: root.tileWidth
          height: tile._card ? tile.implicitHeight : root.tileWidth
          title: tile.entry.title
          icon: tile._card ? (tile.entry.icon ?? "") : ""
          titleIcon: tile._card ? "" : (tile.entry.icon ?? "")
          description: tile._card ? tile._caption : ""
          caption: tile._card ? "" : tile._caption
          tag: tile.entry.tag ?? ""
          outward: tile.entry.outward ?? false
          captionLines: 1
          inset: Style.space3
          previewTone: "page"
          previewHeight: tile._card ? 0 : root.tileWidth - 2 * tile.inset - Widget.height - tile.captionRoom
          preview: tile._card ? null : root.preview
          previewProperties: ({
              "entryId": tile.modelData
            })
          marked: tile.entry.marked
          pressed: area.enabled && area.pressed
          dimmed: tile.entry.dimmed || tile._hidden
          menus: tile._menuItems.length > 0
          // The carried tile fades (as EntryListRow)
          opacity: carrier.dragging?.id === tile.modelData ? Style.opacityDisabled : 1
          onClicked: root.openRequested(tile.modelData, root.rectOf(tile.modelData))
          // Arrow keys move between tiles (here, not at the list, whose own Up and Down would take them first)
          Keys.onPressed: event => {
            if (!root._arrowKeys.includes(event.key))
              return;
            const to = root._neighbour(tile.modelData, event.key);
            if (to !== "")
              root.focusEntry(to);
            event.accepted = true;
          }
          onMenuRequested: (x, y) => {
            menu.entryId = tile.modelData;
            menu.sectionId = "";
            menu.items = tile._menuItems;
            menu.openAt(tile, x, y);
          }

          // Takes the left press only while the tile can move; else the tile's Pressable does
          DragArea {
            id: area
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            enabled: root.reorderable && (root.sections.length === 0 || root.sections.find(s => s.id === tile.entry.section)?.reorderable === true)
            dragLayer: carrier
            payload: ({
                "kind": "tile",
                "section": tile.entry.section ?? "",
                "id": tile.modelData,
                "label": tile.entry.title
              })
            onTapped: root.openRequested(tile.modelData, root.rectOf(tile.modelData))
          }

          readonly property bool _hideable: root.sections.find(s => s.id === tile.entry.section)?.hideable === true

          HoverHandler {
            id: tileHover
          }

          // Shown under the pointer: the grip (a hint, the whole tile drags) and the eye
          RowLayout {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: Style.space1
            spacing: Widget.spacing / 2
            visible: tileHover.hovered || eye.activeFocus

            StyledIcon {
              id: grip

              visible: tile._card && area.enabled
              text: "drag_indicator"
              tone: "muted"
            }

            FlatIconButton {
              id: eye

              visible: tile._hideable
              size: Widget.smallHeight
              iconText: tile._hidden ? "visibility_off" : "visibility"
              tooltipText: tile._hidden ? root.showTooltip : root.hideTooltip
              onClicked: root.hiddenToggled(tile.modelData, !tile._hidden)
            }
          }
        }
      }
    }
  }

  ColumnLayout {
    anchors.fill: parent
    spacing: Style.cardGap

    ToolBar {
      id: bar

      // A nested layout stretches by default
      Layout.fillHeight: false
      // The room the page's bar's label row reaches into above the line
      Layout.topMargin: root.leadTop
      searchable: true
      searchPlaceholder: root.searchPlaceholder
      searchWidth: root.searchWidth
      searchCentered: root.searchCentered
      count: root.sections.length > 0 && !root._narrowed ? -1 : root.count
      total: root.total
      countWithFilters: true
      // The first line's width: the page's bar, search, tail, Save and Discard while dirty, and the gaps between
      // Centred, the wider side counts twice: the search sits mid-line, clear of both
      wrapAt: root.searchCentered ? bar.searchWidth + 2 * Math.max(root.leadSize.width, trailingRow.implicitWidth + (root.dirty ? actions.implicitWidth + Widget.spacing : 0)) + Widget.spacing * 4 : root.leadSize.width + bar.searchWidth + trailingRow.implicitWidth + Widget.spacing * 3 + (root.dirty ? actions.implicitWidth + Widget.spacing : 0)
      onSearchEdited: root._searchEdited()
      Component.onCompleted: bar.searchText = root.searchText
      Connections {
        target: root
        function onSearchTextChanged() {
          if (bar.searchText !== root.searchText)
            bar.searchText = root.searchText;
        }
      }

      leading: [
        // Where the page draws its bar
        Item {
          id: leadSlot
          visible: root.leadSize.width > 0
          Layout.preferredWidth: root.leadSize.width
          Layout.preferredHeight: Widget.height
        }
      ]

      trailing: [
        RowLayout {
          id: trailingRow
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
          model: root.filterChips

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

      // Carries a tile within its section's block: only the carried tile's section
      // takes it, and only with the pointer inside the list (a block runs past the view's edges)
      InlineDragLayer {
        id: carrier
        accepts: (target, drag, point) => target.targetKind === drag.section && list.contains(carrier.mapToItem(list, point))
        onDropped: (drag, target, index) => root.moveRequested(drag.id, index)
      }

      MotionListView {
        id: list
        anchors.fill: parent
        visible: root.count > 0
        clip: true
        // Each row keeps a focus ring's width free around its tiles
        spacing: Style.cardGap - 2 * Style.focusWidth
        boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel {
          values: root._rows
          objectProp: "key"
        }
        Controls.ScrollIndicator.vertical: StyledScrollIndicator {}

        delegate: RowDelegate {}

        ScrollMemory {
          flickable: list
          key: root.scrollKey
        }
      }

      PaneEmptyState {
        visible: root.count === 0
        icon: root.emptyIcon
        text: root.emptyText
        hint: root.emptyHint
        actionText: root.emptyActionText
        onTriggered: root.emptyTriggered()
      }
    }

    // Under the list, outside the scroll: no height (and no gap) while nothing in it shows
    Column {
      id: footerColumn

      Layout.fillWidth: true
      Layout.leftMargin: Style.focusWidth
      Layout.rightMargin: Style.focusWidth
      visible: footerColumn.implicitHeight > 0
      spacing: Widget.spacing
    }
  }

  StyledContextMenu {
    id: menu
    objectName: "tileMenu"

    property string entryId: ""
    property string sectionId: ""

    parent: root
    onTriggered: itemId => menu.sectionId !== "" ? root.sectionTriggered(menu.sectionId, itemId) : root.menuTriggered(menu.entryId, itemId)
  }
}
