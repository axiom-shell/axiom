pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.ui
import qs.components.reusable
import qs.components.forms

// An edge menu's Opening section: Show other menus, what opens it besides
// hovering its edge (links to each, SettingsLink), and buttons that add a bar
// button or a keybind for it.
// What else opens the menu comes from OverlayManager.menus.references: bar
// Buttons and widgets opening it as their menu popout, in the bar editor's
// draft or saved bars, and binds in the keybind editor's draft or
// KeybindsConfig.binds.
ColumnLayout {
  id: root

  required property var menu
  readonly property var references: OverlayManager.menus.references(root.menu?.id ?? "")
  // A free menu has no edge to hover (what else opens it)
  readonly property bool free: MenusConfig.isFree(root.menu)

  Layout.fillWidth: true
  spacing: Widget.spacing

  StyledTextButton {
    Layout.fillWidth: true
    kind: OverlayManager.menus.showingOthers ? "primary" : "tonal"
    iconText: "layers"
    text: OverlayManager.menus.showingOthers ? I18n.tr("Hide other menus") : I18n.tr("Show other menus")
    textPadding: Widget.smallPadding
    onClicked: OverlayManager.menus.toggleShowingOthers()
  }

  SectionHeading {
    Layout.topMargin: Widget.spacing / 2
    title: I18n.tr("Also opened by")
  }

  // Each goes to it: the bar editor, the keybind editor or the menu
  Repeater {
    model: root.references.length

    SettingsLink {
      id: reference
      required property int index
      readonly property var ref: root.references[reference.index] ?? ({})
      Layout.fillWidth: true
      icon: reference.ref.kind === "bind" ? "keyboard" : reference.ref.kind === "submenu" ? "menu_open" : "toolbar"
      text: reference.ref.label ?? ""
      run: () => OverlayManager.menus.goToReference(reference.ref)
    }
  }

  StyledText {
    id: nothingYet
    visible: root.references.length === 0
    Layout.fillWidth: true
    overflow: "wrap"
    readonly property bool opensAnyway: !root.free && (root.menu?.open?.onHover ?? false)
    text: root.free ? I18n.tr("Nothing yet: add a bar button or keybind, make it a bar widget's popout, or pick it in a menu's Submenu module.") : nothingYet.opensAnyway ? I18n.tr("Nothing else yet: it opens when the pointer rests on its edge.") : I18n.tr("Nothing yet: turn on Open on hover, or add a bar button or keybind.")
    role: "caption"
    tone: nothingYet.opensAnyway ? "muted" : "warning"
  }

  OpenerButtons {
    saved: OverlayManager.menus.isSaved(root.menu)
    unsavedHint: I18n.tr("Save the menu to add a bar button or keybind for it.")
    onBarButtonRequested: barIndex => OverlayManager.menus.addBarButton(barIndex, "right")
    onKeybindRequested: OverlayManager.menus.addKeybind()
  }
}
