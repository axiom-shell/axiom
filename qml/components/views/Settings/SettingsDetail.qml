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
// hosts it). Dev mode's banner sits fixed above the toolbar. The keys go to
// the search while a search is typed on the home, which was opened by it.
EntryDetail {
  id: root

  // The open category (the first until one is picked: it may not show yet)
  readonly property var category: SettingsManager.categories.find(c => c.name === SettingsManager.page.detailId) ?? SettingsManager.categories[0]

  title: body.title
  icon: root.category?.icon ?? ""
  entryId: SettingsManager.page.detailId
  siblings: SettingsManager.categories.map(c => ({
        "id": c.name,
        "title": I18n.tr(c.name),
        "icon": c.icon
      }))
  switcherTooltip: I18n.tr("Switch category")
  scrollKey: body.scrollKey
  dirty: SettingsManager.dirty
  focusHolder: SettingsManager.query !== "" ? bar.searchInput : null
  onOpenRequested: SettingsManager.clearSearch()
  onSave: SettingsManager.saveChanges()
  onReset: SettingsManager.resetChanges()

  headerTools: [
    StyledTextButton {
      visible: body.foldableKeys.length > 0
      text: body.allFolded ? I18n.tr("Unfold all") : I18n.tr("Fold all")
      iconText: body.allFolded ? "unfold_more" : "unfold_less"
      onClicked: body.setAllFolded(!body.allFolded)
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
      searchPlaceholder: I18n.tr("Search settings")
      searchText: SettingsManager.query
      onSearchEdited: SettingsManager.query = bar.searchText

      // The cards, one per title, a click scrolls to one
      leading: JumpStrip {
        visible: body.cardLinks.length > 1 && !body.listing
        items: body.cardLinks.map(card => ({
              "id": card.key,
              "label": I18n.tr(card.title)
            }))
        onJumpRequested: id => SettingsManager.jumpTo(id)
      }

      trailing: [
        // Every setting off its default, from every category; a click while
        // it shows takes the set again
        ToggleChip {
          text: I18n.tr("Changed from default ({0})", SettingsManager.nonDefaultPaths.length)
          checked: SettingsManager.changedOnly
          onToggled: SettingsManager.showChanged()
        },
        StyledLabel {
          visible: body.links.length > 0
          text: I18n.tr("More in")
          tone: "muted"
        },
        Repeater {
          model: body.links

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

  SettingsContent {
    id: body
    Layout.fillWidth: true
    detail: root
    categories: SettingsManager.categories
    category: root.category
  }
}
