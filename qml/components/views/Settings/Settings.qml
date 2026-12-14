pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services.ui
import qs.components.views.base

// The settings page, generated from the config schema: an entry page
// (docs/recipes/tool-page.md; its flow is EntryPage's) of one leaf. The home
// is a tile per category (SettingsHome), in `x-categories` order; a tile opens
// the category's detail (SettingsDetail: its groups in columns, search, jump
// strip and the switcher), which is built only while it shows. Edits go
// through SettingsManager's draft, which also holds where the page was
// (`page`) and the search. As wide as every tool page.
BaseView {
  id: root

  Component.onCompleted: SettingsManager.ensureLoaded()

  EntryPage {
    page: SettingsManager.page
    tabs: [
      {
        "id": "settings",
        "label": I18n.tr("Settings"),
        "page": SettingsManager.page,
        "homeComponent": homeComp,
        "detailComponent": detailComp,
        "homeLabel": "settings home",
        "detailLabel": "settings category"
      }
    ]
    implicitWidth: root.windowedWidth(root.pageWidth, 0, root.pageWidth, root.grid.roomWidth)
    implicitHeight: root.pageHeight

    Component {
      id: homeComp

      SettingsHome {}
    }

    Component {
      id: detailComp

      SettingsDetail {
        grid: root.grid
      }
    }
  }
}
