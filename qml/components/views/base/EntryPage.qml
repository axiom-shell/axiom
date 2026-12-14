pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services.ui
import qs.components.reusable

// An entry page's frame (docs/recipes/tool-page.md): the home of tiles and,
// over it, the open entry's full detail, and the flow between them. A tile
// grows into the detail (EntryDetail) and Back shrinks it into the tile; the
// home is built only while no detail has settled over it, and Back builds it
// again before the detail shrinks. The page gives its tabs (`tabs`: each leaf
// its own state, an EntryHome and an EntryDetail as Components, a tab with
// `options` a group) and its sheets as children (over both), and sets the
// frame's size; it reads the built home (`home`, for a sheet's anchor),
// detail (null while unbuilt) and the shown leaf (`tabId`). One tab shows no
// bar; with more the page draws its own StyledTabBar over the shown home's
// reserved first line (EntryHome's `leadSize`, `leadTop`, `leadRect`), never
// reparented: it takes the home loader's entrance (`opacity`, `riseOffset`),
// so it holds still across a switch of tab. A coming-soon tab shows the bar and a ComingSoon, nothing else.
// `page` holds the tab shown (`homeTab`, `lastTabs`); each leaf's own `page`
// holds its home's and detail's state. While the page is on screen (its own
// `visible`) its home takes the keys, so typing and arrows reach it.
Item {
  id: root

  // -- Public API --
  required property EntryPageState page
  // [{ id, label, options }]: a group, `options` leaves; or a leaf, { id,
  // label, marked, page, homeComponent, detailComponent, homeLabel,
  // detailLabel } (the labels are the loaders' build labels, --debug); or a
  // coming-soon leaf, { id, label, comingSoon: true }. A leaf's full id is
  // "<group id>/<option id>", a tab without options its `id`
  property var tabs: []
  // The shown leaf's full id ("<group id>/<option id>", or a tab's id)
  readonly property string tabId: root._tabId

  readonly property EntryHome home: homeLoader.item as EntryHome
  readonly property EntryDetail detail: detailLoader.item as EntryDetail

  // The detail has grown over the home, which is then not built
  property bool _settled: false
  // Back is under way: the home is rebuilt, then the detail shrinks into it
  property bool _shrinking: false

  // The shown leaf's full id: set only by _resolveTab()
  property string _tabId: ""
  // The tabs that show a body, in the bar's walk order, each { id: its full id,
  // tab: its object in `tabs` }
  readonly property var _walk: {
    const walk = [];
    for (const tab of root.tabs) {
      for (const option of tab.options ?? [])
        walk.push({
          "id": tab.id + "/" + option.id,
          "tab": option
        });
      if (tab.options === undefined)
        walk.push({
          "id": tab.id,
          "tab": tab
        });
    }
    return walk;
  }
  // The shown leaf, and its own state (null on a coming-soon leaf)
  readonly property var _tab: root._walk.find(entry => entry.id === root._tabId)?.tab ?? null
  readonly property EntryPageState _tabPage: root._tab?.page ?? null
  // Where the shown body reserved the bar's place
  readonly property rect _leadRect: root._leadRectOf(homeLoader.item)

  Component.onCompleted: root._resolveTab()
  onTabsChanged: root._resolveTab()
  // On screen (the overlay open, the page current): the home takes the keys, so typing and arrows work at once
  onVisibleChanged: Qt.callLater(root._takeKeys)

  // The home takes the keys, a tick after the host's own focus on opening and
  // before the bar's own (an arrow on the bar queues that after it selects the
  // tab), unless a detail shows or Back is under way
  function _takeKeys() {
    if (root.visible && root.home && !(root._tabPage?.detailShown ?? false) && !root._shrinking)
      homeLoader.focusItem();
  }

  // The leaf `page.homeTab` names (a group's id: the option it showed last,
  // else its first; unknown or "": the first leaf). A new leaf first gets
  // its own _settled (its detail may be open) and no Back under way, then
  // `_tabId`, so the loaders never see it with the last leaf's; the same id
  // (`tabs` is rebuilt whenever a leaf's `marked` flips) changes nothing
  function _resolveTab() {
    // tabs can be set before page while the page is created; onCompleted resolves
    if (!root.page)
      return;
    const want = root.page.homeTab;
    const group = root.tabs.find(tab => tab.id === want);
    const ids = (group?.options ?? []).map(option => want + "/" + option.id);
    const last = root.page.lastTabs[want];
    let id = ids.includes(last) ? last : ids[0] ?? "";
    if (root._walk.some(entry => entry.id === want))
      id = want;
    if (id === "")
      id = root._walk[0]?.id ?? "";
    if (id === root._tabId)
      return;
    const tab = root._walk.find(entry => entry.id === id)?.tab;
    root._settled = tab?.page?.detailShown ?? false;
    root._shrinking = false;
    root._tabId = id;
  }

  // (untyped: the body is an EntryHome or a ComingSoonHome)
  function _leadRectOf(item) {
    return item?.leadRect ?? Qt.rect(0, 0, 0, 0);
  }

  // Back: the home is built again at its remembered scroll, then the detail
  // shrinks into the tile of the open entry (_collapse)
  function _back() {
    if (!root.detail?.shown || root._shrinking)
      return;
    root._shrinking = true;
    root._settled = false;
    root._collapse();
  }

  function _collapse() {
    if (!root.home || !root.detail)
      return;
    const rect = root.home.rectOf(root._tabPage.detailId);
    root.detail.from = rect.length > 0 ? rect : null;
    root.detail.collapse();
  }

  Connections {
    target: root.page
    function onHomeTabChanged() {
      root._resolveTab();
    }
  }

  Connections {
    target: root._tabPage
    function onDetailShownChanged() {
      if (!root._tabPage.detailShown)
        root._settled = false;
    }
  }

  Connections {
    target: root.home
    function onOpenRequested(id, from) {
      root._tabPage.openDetail(id, from);
    }
  }

  Connections {
    target: root.detail
    function onOpenRequested(id) {
      root._tabPage.openDetail(id, null);
    }
    function onBackRequested() {
      root._back();
    }
    function onSettled() {
      root._settled = root._tabPage.detailShown;
    }
    function onClosed() {
      const id = root._tabPage.detailId;
      const home = root.home;
      root._tabPage.closeDetail();
      root._shrinking = false;
      home?.focusEntry(id);
    }
  }

  // A coming-soon leaf's body: the first line's place for the bar over a
  // ComingSoon centred in the rest
  component ComingSoonHome: Item {
    id: soon

    property size leadSize: Qt.size(0, 0)
    // The room above the slot for the bar's taller half (EntryHome derives it the same)
    readonly property real leadTop: Math.max(0, soon.leadSize.height - Widget.height)
    readonly property rect leadRect: soon.leadSize.width > 0 ? Qt.rect(0, soon.leadTop, soon.leadSize.width, Widget.height) : Qt.rect(0, 0, 0, 0)

    Item {
      anchors.fill: parent
      anchors.topMargin: soon.leadTop + Widget.height + Style.cardGap

      ComingSoon {}
    }
  }

  Component {
    id: comingSoonComp

    ComingSoonHome {}
  }

  // The page's bar, under the home (the Tab chain starts here, the detail
  // covers it) at the shown body's reserved place, and entering with it
  StyledTabBar {
    id: tabBar

    x: root._leadRect.x
    y: root._leadRect.y + root._leadRect.height - tabBar.height
    width: tabBar.implicitWidth
    visible: root._walk.length > 1 && root._leadRect.width > 0
    opacity: homeLoader.opacity
    transform: Translate {
      y: homeLoader.riseOffset
    }
    tabs: root.tabs.map(tab => tab.label)
    tabOptions: root.tabs.map(tab => (tab.options ?? []).map(option => option.label))
    marked: root._walk.map((entry, i) => entry.tab.marked === true ? i : -1).filter(i => i >= 0)
    currentIndex: root._walk.findIndex(entry => entry.id === root._tabId)
    onTabClicked: index => root.page.selectHomeTab(root._walk[index].id)
    onGroupClicked: index => root.page.selectHomeTab(root.tabs[index].id)
  }

  // The body gets the bar's size, to reserve its place
  Binding {
    target: homeLoader.item
    property: "leadSize"
    value: Qt.size(tabBar.implicitWidth, tabBar.implicitHeight)
    when: homeLoader.item !== null && root._walk.length > 1
  }

  StreamedLoader {
    id: homeLoader
    anchors.fill: parent
    wanted: !root._settled
    label: root._tab?.homeLabel ?? ""
    sourceComponent: root._tab?.comingSoon === true ? comingSoonComp : root._tab?.homeComponent ?? null
    // Back is waiting for the home, to shrink into its tile
    onItemChanged: {
      if (root._shrinking)
        Qt.callLater(root._collapse);
      else
        Qt.callLater(root._takeKeys);
    }
  }

  StreamedLoader {
    id: detailLoader
    anchors.fill: parent
    wanted: (root._tabPage?.detailShown ?? false) || root._shrinking
    label: root._tab?.detailLabel ?? ""
    rise: false
    sourceComponent: root._tab?.detailComponent ?? null
    // Grows out of the tile it was opened from; from the whole page when the
    // page was rebuilt with it open
    onItemChanged: {
      (detailLoader.item as EntryDetail)?.open(root._settled ? null : root._tabPage?.detailFrom);
    }
  }
}
