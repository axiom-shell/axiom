pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.core
import qs.services.ui
import qs.components.reusable
import qs.components.views.base

// An open category's detail in the Settings page: its cards (SettingsContent)
// under a toolbar of the search, the jump strip to the cards, the Changed
// from default chip and the links to other pages, with Fold all and
// Save/Discard in its header (an EntryDetail over SettingsManager; Settings
// hosts it). A category with a `detail` shows that hand-built body
// (views/<detail>/<detail>.qml: an Item with `settingsLinks` and `grid`
// inputs, a save model of `dirty`, `canSave`, `canReset`, `saveLabel`,
// `save()` and `reset()`, and optionally `takeJump(jump)`, `searchPlaceholder`
// and `searchText` (a body with a placeholder takes the toolbar's search: its
// text is the body's `searchText`, never SettingsManager.query) and
// `toolbarTrailing`, a Component of controls at the toolbar's trailing start)
// under the same toolbar, with the header's Save/Discard calling the body's, in
// place of the cards; a search or the changed list (`shownDetail` "") shows the
// results in SettingsContent either way, and clearing it builds the body
// again. The strip, More in and Fold all read the loaded SettingsContent, so
// they hide with a body, and so does the Changed chip (it lists generated
// settings). Dev mode's banner sits fixed above the toolbar. The
// keys go to the search while a search is typed on the home, which was opened
// by it.
EntryDetail {
  id: root

  // The open category (the first until one is picked: it may not show yet)
  readonly property var category: SettingsManager.categories.find(c => c.name === SettingsManager.page.detailId) ?? SettingsManager.categories[0]
  // The page's grid, passed to a hand-built body
  property var grid
  // The hand-built body showing: the category's `detail`, "" while listing
  // results or for a generated category
  readonly property string shownDetail: SettingsManager.shownDetail
  // What is loaded: the generated cards, or the hand-built body (untyped: its
  // members are by convention)
  readonly property SettingsContent _content: contentLoader.item as SettingsContent
  readonly property var _body: bodyLoader.item
  // The body takes the toolbar's search
  readonly property bool _bodySearch: (root._body?.searchPlaceholder ?? "") !== ""

  title: root.shownDetail !== "" ? I18n.tr(root.category.name) : root._content?.title ?? ""
  icon: root.category?.icon ?? ""
  entryId: SettingsManager.page.detailId
  siblings: SettingsManager.categories.map(c => ({
        "id": c.name,
        "title": I18n.tr(c.name),
        "icon": c.icon
      }))
  switcherTooltip: I18n.tr("Switch category")
  scrollKey: root.shownDetail !== "" ? "" : root._content?.scrollKey ?? ""
  showScrollBar: root.shownDetail === ""
  dirty: root.shownDetail !== "" ? root._body?.dirty ?? false : SettingsManager.dirty
  canSave: root._body?.canSave ?? true
  canReset: root._body?.canReset ?? true
  saveLabel: root._body?.saveLabel ?? I18n.tr("Save")
  focusHolder: SettingsManager.query !== "" ? bar.searchInput : null
  onOpenRequested: SettingsManager.clearSearch()
  onSave: root.shownDetail !== "" ? root._body?.save() : SettingsManager.saveChanges()
  onReset: root.shownDetail !== "" ? root._body?.reset() : SettingsManager.resetChanges()

  headerTools: [
    StyledTextButton {
      visible: (root._content?.foldableKeys ?? []).length > 0
      text: root._content?.allFolded ? I18n.tr("Unfold all") : I18n.tr("Fold all")
      iconText: root._content?.allFolded ? "unfold_more" : "unfold_less"
      onClicked: root._content?.setAllFolded(!root._content.allFolded)
    }
  ]

  toolbar: ColumnLayout {
    Layout.fillWidth: true
    spacing: 0

    // Dev mode is on: which tree and config the page edits (DevBanner)
    Loader {
      Layout.fillWidth: true
      Layout.bottomMargin: active ? Widget.spacing : 0
      active: DevManager.enabled
      visible: active
      sourceComponent: DevBanner {}
    }

    ToolBar {
      id: bar
      searchable: true
      searchPlaceholder: root._bodySearch ? root._body.searchPlaceholder : I18n.tr("Search settings")
      onSearchEdited: {
        if (root._bodySearch)
          root._body.searchText = bar.searchText;
        else
          SettingsManager.query = bar.searchText;
      }

      // The cards, one per title, a click scrolls to one
      leading: JumpStrip {
        visible: (root._content?.cardLinks ?? []).length > 1
        items: (root._content?.cardLinks ?? []).map(card => ({
              "id": card.key,
              "label": I18n.tr(card.title)
            }))
        onJumpRequested: id => SettingsManager.jumpTo(id)
      }

      trailing: [
        // The body's own controls
        Loader {
          active: root._body?.toolbarTrailing != null
          visible: active
          sourceComponent: root._body?.toolbarTrailing ?? null
        },
        // Every setting off its default, from every category; a click while
        // it shows takes the set again
        ToggleChip {
          visible: root.shownDetail === ""
          text: I18n.tr("Changed from default ({0})", SettingsManager.nonDefaultPaths.length)
          checked: SettingsManager.changedOnly
          onToggled: SettingsManager.showChanged()
        },
        StyledLabel {
          visible: (root._content?.links ?? []).length > 0
          text: I18n.tr("More in")
          tone: "muted"
        },
        Repeater {
          model: root._content?.links ?? []

          delegate: StyledTextButton {
            required property string modelData
            text: OverlayManager.pageLinkLabel(modelData)
            iconText: OverlayManager.pageLinkIcon(modelData)
            onClicked: OverlayManager.followPageLink(modelData)
          }
        }
      ]
    }
  }

  // The bar's text from the owner of the search (the body's, else the settings')
  function _pushSearch() {
    const text = root._bodySearch ? root._body.searchText : SettingsManager.query;
    if (bar.searchText !== text)
      bar.searchText = text;
  }

  Component.onCompleted: root._pushSearch()
  on_BodyChanged: root._pushSearch()
  on_BodySearchChanged: root._pushSearch()

  Connections {
    target: SettingsManager
    function onQueryChanged() {
      root._pushSearch();
    }
  }

  Connections {
    target: root._body
    ignoreUnknownSignals: true
    function onSearchTextChanged() {
      root._pushSearch();
    }
  }

  // The jump a hand-built body takes (its optional takeJump), once built or
  // when it already is; a body without one just has it marked done
  function _takeJump() {
    if (!SettingsManager.pendingJump)
      return;
    root._body?.takeJump?.(SettingsManager.pendingJump);
    SettingsManager.jumpDone();
  }

  Connections {
    target: SettingsManager
    enabled: root.shownDetail !== ""
    function onJumpRequested() {
      if (root._body)
        root._takeJump();
    }
  }

  Loader {
    id: contentLoader
    Layout.fillWidth: true
    active: root.shownDetail === ""
    visible: active

    sourceComponent: SettingsContent {
      detail: root
      category: root.category
    }
  }

  // The source is set once per detail, before the loader goes active for it;
  // a search cleared reloads the kept source (the loader went inactive)
  StreamedLoader {
    id: bodyLoader
    Layout.fillWidth: true
    Layout.preferredHeight: root.bodyHeight
    always: true
    rise: false
    label: "settings detail " + root.shownDetail
    wanted: root.shownDetail !== "" && bodyLoader._sourceDetail === root.shownDetail

    property string _sourceDetail: ""

    function _setBody() {
      if (root.shownDetail !== "" && bodyLoader._sourceDetail !== root.shownDetail) {
        bodyLoader._sourceDetail = root.shownDetail;
        bodyLoader.setSource(Paths.viewUrl(root.shownDetail), {
          "settingsLinks": true,
          "grid": root.grid
        });
      }
    }

    Component.onCompleted: bodyLoader._setBody()
    onLoaded: root._takeJump()

    Connections {
      target: root
      function onShownDetailChanged() {
        bodyLoader._setBody();
      }
    }
  }
}
