pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.core
import qs.services.compositor
import qs.services.ui
import qs.components.methods
import qs.components.reusable
import qs.components.forms
import qs.components.views.base

// The body of Settings' detail (SettingsDetail hosts it, which gives the
// header, toolbar and scrolling): the selected category's groups as cards in
// two to four newspaper columns by the page's width (FlowColumns; wide ones
// across them all), split by their measured heights so the columns end
// together, or every setting matching the search, under its category's name.
// Acts as the `form` for its SchemaField rows. It gives its host the detail's
// `title`, `scrollKey`, the cards' `cardLinks` (one per title, for the jump
// strip), the page `links`, and the fold-all state.
// A new category, or entering or leaving search, fades the content in,
// sliding in from the side of the switcher's order it was picked from
// (`_pageIndex`).
// Search results are grouped by category (`blocks`): a heading with the
// category's icon, then its own columns. The search applies once typing
// pauses for 150 ms (`query`, behind SettingsManager.query; clearing it
// applies at once), so a burst of keystrokes builds the results once and the
// old ones stay up meanwhile. What each card and row is found by (title,
// description, section and key, in English and translated) is lowercased once
// on entering search (`_searchIndex`, SettingsSearch.index), and each query
// only filters it. A hit of a hand-built category shows as a card of links
// to its rows (`linksCard`), saved in its body. Each category keeps where it
// was scrolled to (ScrollMemory, `scrollKey` "Settings/<category>"), across
// category switches and the overlay closing; search and the changed list
// start at the top.
// A card link's jump (SettingsManager.jumpTo) is made by `_takeJump` once the
// card is laid out: at once, after the unfold animation, or when its block
// settles and its card and rows are built (SettingsGroupCard.rowsPending;
// rows stream in one job each). A jump made before the page exists still
// lands.
ColumnLayout {
  id: root

  // The detail this is the body of, scrolled to a card or row on a jump
  required property EntryDetail detail
  // The selected entry of `SettingsManager.categories`
  required property var category

  readonly property var schema: ConfigManager.configSchema
  // The search typed, taken once typing pauses (`queryDelay`), so a burst
  // of keystrokes builds the results once; clearing it takes at once
  property string query: ""
  readonly property bool searching: query !== ""
  // Listing matches from every category: a search, or the settings
  // changed from their defaults (SettingsManager.changedOnly), or both
  readonly property bool listing: root.searching || SettingsManager.changedOnly
  // The detail's title: I18n.tr("Search results"), I18n.tr("Changed from
  // default"); category names come from the schema's x-categories
  readonly property string title: root.searching ? I18n.tr("Search results") : SettingsManager.changedOnly ? I18n.tr("Changed from default") : (root.category ? I18n.tr(root.category.name) : "")
  // Each category keeps its own place; search results start at the top
  readonly property string scrollKey: root.listing ? "" : "Settings/" + (root.category?.name ?? "")

  Component.onCompleted: {
    root.query = root._typed;
    root._lastPageIndex = root._pageIndex;
  }

  readonly property string _typed: SettingsManager.query.trim().toLowerCase()
  on_TypedChanged: {
    if (root._typed === "") {
      queryDelay.stop();
      root.query = "";
    } else {
      queryDelay.restart();
    }
  }

  // A quiet spell after a keystroke (a behaviour timing, not an animation)
  Timer {
    id: queryDelay
    interval: 150
    onTriggered: root.query = root._typed
  }

  signal edited(var path, var value)
  onEdited: (path, value) => SettingsManager.setValue(path, value)
  // A row's edit (SchemaField's form)
  function edit(path, value) {
    root.edited(path, value);
  }
  // A text field's keystroke: unsaved at once, applied on its commit
  signal typed(var path, var value)
  onTyped: (path, value) => SettingsManager.setDraftValue(path, value)

  function valueAt(path) {
    return Utils.valueAt(SettingsManager.localConfig, path);
  }

  // Whether an `x-showIf`-style condition holds, its plain keys being
  // siblings under `parent` (a key path)
  function conditionHolds(condition, parent) {
    return SchemaLayout.showIfHolds(condition, key => key.startsWith("/") ? SettingsManager.configValueAt(key.slice(1)) : root.valueAt(SchemaLayout.keyPath(parent, key)));
  }

  // A card from an object with `x-showIf` (e.g. managed-only settings), or
  // one whose every row is hidden by its own `x-showIf` or `x-hintedIf`
  // (an `x-group` card; a window look card the compositor can't do)
  function _groupShown(group) {
    if (!root.conditionHolds(group.showIf, group.showIfParent))
      return false;
    return group.kind !== "rows" || group.rows.length === 0 || group.rows.some(row => root.rowShown(row));
  }

  // Whether a row's own conditions hold (a nested object's heading always
  // does)
  function rowShown(row) {
    return row.kind === "group" || (root.conditionHolds(row.schema?.["x-showIf"], row.path.slice(0, -1)) && !root._hintHides(row) && (row.groupShowIf ?? []).every(outer => root.conditionHolds(outer.condition, outer.path)));
  }

  // A row's `x-hintedIf` hides it (SchemaLayout.hintedHides)
  function _hintHides(row) {
    return SchemaLayout.hintedHides(row.schema?.["x-hintedIf"], key => key.startsWith("/") ? SettingsManager.configValueAt(key.slice(1)) : root.valueAt(SchemaLayout.keyPath(row.path.slice(0, -1), key)), capability => CompositorManager.unsupportedHint(capability));
  }

  // Every category's cards with rows, carrying their category's name, as
  // what a search reads (SettingsSearch.index): taken once while listing,
  // again only when the schema, the categories shown or the language
  // change (I18n.tr reads it). Hand-built cards have no rows to search
  readonly property var _searchIndex: {
    if (!root.listing)
      return [];
    const groups = [].concat(...SettingsManager.categories.map(category => SchemaLayout.categoryGroups(root.schema, category).filter(group => group.kind !== "card").map(group => Object.assign({}, group, {
          "category": category.name,
          "categoryIcon": category.icon
        }))));
    return SettingsSearch.index(groups, text => I18n.tr(text));
  }

  // From the schema, category, search and the changed set only: never
  // from config values, so editing doesn't rebuild the cards. Listed
  // results carry their category's name
  readonly property var groups: root.listing ? SettingsSearch.filter(root._searchIndex, root.query, SettingsManager.changedSet, SettingsManager.changedOnly) : SchemaLayout.categoryGroups(root.schema, root.category)

  // Which groups are shown, as a string so it only notifies when that
  // actually changes, not on every edit
  readonly property string _shownKey: root.groups.map(group => root._groupShown(group) ? "1" : "0").join("")

  // The selected category's shown cards
  readonly property var shownGroups: {
    if (root.listing)
      return [];
    const shown = root._shownKey;
    return root.groups.filter((group, i) => shown[i] === "1");
  }
  // One entry per card title, for the jump strip: a section's hand-built card
  // and its fields' card share the section's title
  readonly property var cardLinks: root.shownGroups.filter((card, i) => root.shownGroups.findIndex(other => other.title === card.title) === i)

  // The shown cards that can fold (hand-built ones only with `x-cardFolds`,
  // and none while searching)
  readonly property var foldableKeys: {
    if (root.listing)
      return [];
    const shown = root._shownKey;
    return root.groups.filter((group, i) => shown[i] === "1" && (group.kind === "rows" || group.folds)).map(group => group.key);
  }
  readonly property bool allFolded: root.foldableKeys.length > 0 && root.foldableKeys.every(key => SettingsManager.isCollapsed(key))

  // Lays the columns out again once the cards have folded. Folding one
  // card doesn't, so it never moves the cards across columns
  signal relayout

  function setAllFolded(value) {
    SettingsManager.setCollapsed(root.foldableKeys, value);
    root.relayout();
  }

  // The shown groups as blocks: one per category while
  // searching (`name`, its heading), else one for the selected category
  readonly property var blocks: {
    const shown = root._shownKey;
    const blocks = [];
    root.groups.forEach((group, i) => {
      if (shown[i] !== "1")
        return;
      const name = group.category ?? "";
      if (blocks.length === 0 || blocks[blocks.length - 1].name !== name)
        blocks.push({
          "name": name,
          "icon": group.categoryIcon ?? "",
          "groups": []
        });
      blocks[blocks.length - 1].groups.push(group);
    });
    return blocks;
  }

  // The card each group key is drawn by, to scroll to
  property var _cards: ({})

  Connections {
    target: SettingsManager
    function onJumpRequested(key, unfolded) {
      jumpDelay.interval = unfolded ? Appearance.animNormal : 0;
      jumpDelay.restart();
    }
  }

  // Waits for an unfolding card to open, so the page is long enough to
  // bring it to the top
  Timer {
    id: jumpDelay
    onTriggered: root._takeJump()
  }

  // Makes SettingsManager's pending jump once its card is laid out: now,
  // or when its block settles (the page was just built, or the category
  // just changed). Its row centred and outlined, else the card at the top
  function _takeJump() {
    const jump = SettingsManager.pendingJump;
    if (!jump)
      return;
    const card = root._cards[jump.key];
    if (card?.settling)
      return;
    // No such card shown (hidden, or listing results): nothing to wait for once
    // every block has settled
    if (!card) {
      for (let i = 0; i < blocksRepeater.count; i++)
        if (blocksRepeater.itemAt(i)?.settling)
          return;
      SettingsManager.jumpDone();
      return;
    }
    SettingsManager.jumpDone();
    const row = jump.row ? card.rowItem(jump.row) : null;
    if (row && row.visible) {
      root.detail.scrollTo(row, true);
      row.flash();
    } else {
      root.detail.scrollTo(card);
      card.flash();
    }
  }

  // Pages the category links to that lead anywhere
  readonly property var links: root.listing ? [] : (root.category?.links ?? []).filter(link => OverlayManager.pageLinkAvailable(link))

  // The category's place in the switcher's order (-1 while searching): a new
  // one slides in from the side it was picked from
  readonly property int _pageIndex: root.listing ? -1 : SettingsManager.categories.indexOf(root.category)
  property int _lastPageIndex: -1

  on_PageIndexChanged: {
    slide.from = (root._pageIndex > root._lastPageIndex ? 1 : -1) * Widget.spacing * 4;
    root._lastPageIndex = root._pageIndex;
    pageIn.restart();
  }

  ParallelAnimation {
    id: pageIn

    NumberAnimation {
      id: slide
      target: pageShift
      property: "y"
      to: 0
      duration: Appearance.animNormal
      easing.type: Appearance.easing
    }

    NumberAnimation {
      target: pageBody
      property: "opacity"
      from: 0
      to: 1
      duration: Appearance.animNormal
      easing.type: Appearance.easing
    }
  }

  // The page, which moves as one when it changes
  ColumnLayout {
    id: pageBody
    Layout.fillWidth: true
    spacing: Widget.spacing * 2
    transform: Translate {
      id: pageShift
    }

    StyledText {
      overflow: "wrap"
      visible: root.listing && root.groups.length === 0
      text: root.searching ? I18n.tr("No settings match \"{0}\"", SettingsManager.query) : I18n.tr("Every setting is at its default")
      tone: "muted"
      Layout.fillWidth: true
      Layout.topMargin: Widget.padding
    }

    Repeater {
      id: blocksRepeater
      model: root.blocks

      delegate: ColumnLayout {
        id: block
        required property var modelData
        Layout.fillWidth: true
        spacing: Widget.spacing

        readonly property real gap: Style.cardGap
        // How many columns the page holds (its width, never a card's)
        readonly property int count: FlowColumns.count(cards.width, Style.columnTarget, Style.columnMin, Style.columnMax, block.gap, Style.columnLeast)
        // Which cards span every column (from the schema only)
        readonly property var wide: block.modelData.groups.map(group => group.wide === true)
        readonly property bool settling: columns.settling

        // Positions follow the cards' heights live; the splits follow
        // them only while settling (after a build, a resize or fold all)
        SettledColumns {
          id: columns
          count: block.count
          gap: block.gap
          wide: block.wide
          heights: block.modelData.groups.map(() => 0)
          // Split by a card's measured height once it's built, and until
          // then by an estimate from its schema, so a card still to come
          // doesn't count as 0 and shift the built ones at each arrival
          splitHeights: block.modelData.groups.map((group, i) => columns.heights[i] > 0 ? columns.heights[i] : ColumnSplit.estimateHeight(group, Style.rowHeight, Style.rowHeight + Style.space3 * 2, 3))
          onSettled: root._takeJump()
        }

        Connections {
          target: root
          function onRelayout() {
            columns.relayout();
          }
        }

        // A search result's category: its icon and name, then a rule.
        // Names come from the schema's x-categories
        SectionHeading {
          visible: block.modelData.name !== ""
          Layout.topMargin: Widget.spacing
          icon: block.modelData.icon
          title: I18n.tr(block.modelData.name)
          rule: true
        }

        // The block's cards, each run between wide ones split in columns
        Item {
          id: cards
          Layout.fillWidth: true
          implicitHeight: columns.placed.height
          onWidthChanged: columns.relayout()

          Repeater {
            model: block.modelData.groups

            // A hand-built card (`x-card`: settings/<name>Card.qml) or rows,
            // streamed in on opening a category or on a search (one letter
            // matches most of the page), the ones in view first
            delegate: StreamedLoader {
              id: card
              always: true
              rise: false
              label: `settings card ${card.modelData.key}`
              required property var modelData
              required property int index
              readonly property var place: columns.placed.cards[card.index] ?? ({
                  "column": 0,
                  "columns": 1,
                  "y": 0
                })
              readonly property real columnWidth: (cards.width - (card.place.columns - 1) * block.gap) / card.place.columns
              width: card.place.column === -1 ? cards.width : card.columnWidth
              x: card.place.column === -1 ? 0 : card.place.column * (card.columnWidth + block.gap)
              y: card.place.y
              onImplicitHeightChanged: columns.setHeight(card.index, card.implicitHeight)
              Component.onCompleted: {
                if (!root.listing)
                  root._cards[card.modelData.key] = card;
                // Its title from the schema (`x-card.title`, or the
                // category's card's `title`), as the jump strip names it
                if (card.modelData.kind === "card")
                  card.setSource(Qt.resolvedUrl(card.modelData.card + "Card.qml"), Object.assign({
                    "title": I18n.tr(card.modelData.title)
                  }, card.modelData.folds ? {
                    "foldKey": card.modelData.key
                  } : {}));
                else
                  card.sourceComponent = card.showsLinks ? linksCard : rowsCard;
                columns.setHeight(card.index, card.implicitHeight);
              }
              Component.onDestruction: {
                if (root._cards[card.modelData.key] === card)
                  delete root._cards[card.modelData.key];
              }

              // A search hit of a hand-built category (its rows save in its
              // body): links to the rows, not rows to edit
              readonly property bool showsLinks: root.listing && (SettingsManager.categories.find(c => c.name === card.modelData.category)?.detail ?? "") !== ""

              // Its block's columns are still settling, or it or its rows
              // aren't built yet: a jump to it waits, or it would scroll to
              // where the card was
              readonly property bool settling: block.settling || (card.item === null && card.status !== Loader.Error) || card.item?.rowsPending === true
              onSettlingChanged: if (!card.settling)
                root._takeJump()
              onLoaded: if (!columns.settling)
                columns.relayout()

              // Outlines the card for a moment (jumped to from the
              // jump strip)
              function flash() {
                outline.flash();
              }

              // The row showing a setting (a key path), or null
              function rowItem(path) {
                return card.item?.rowItem?.(path) ?? null;
              }

              FlashOutline {
                id: outline
                anchors.fill: parent
              }

              Component {
                id: linksCard
                PageCard {
                  title: I18n.tr(card.modelData.title)
                  description: card.modelData.description === "" ? "" : I18n.tr(card.modelData.description)
                  section: I18n.tr(SettingsSearch.listedSection(card.modelData))

                  FieldLinks {
                    Layout.fillWidth: true
                    links: card.modelData.rows.filter(row => row.kind !== "group").map(row => ({
                          "setting": row.path.join(".")
                        }))
                  }
                }
              }

              Component {
                id: rowsCard
                SettingsGroupCard {
                  group: card.modelData
                  form: root
                  showSection: root.listing
                }
              }
            }
          }
        }
      }
    }
  }
}
