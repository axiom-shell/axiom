pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.ui
import qs.components.reusable
import qs.components.forms

// The edited entry's own settings, the "target" body of the layouts detail's
// sheet (the sheet scrolls it): a page's name and icon and what opens it, a
// tool page's, a menu's settings in groups (from the schema's Menu
// definition, led by Show other menus and what opens it; an edge menu's place
// along its edge and its Grid offset under Placement), the desktop's (led
// by which monitor's layout is edited) or the screen layouts' (led by what
// the screen is); anything that blocks saving is the footer.
ColumnLayout {
  id: root

  spacing: Widget.spacing

  // What's being edited (Layouts): a page (`view`), a `menu` or a screen
  // layout (`screenTarget`: the desktop's, the lock screen's or the login
  // screen's ScreenLayoutTarget); the others are null
  required property var view
  required property var menu
  required property var screenTarget
  // The EditTarget being edited: the lines under its Size rows
  required property var target
  readonly property var screenLayout: root.screenTarget?.layout ?? null
  readonly property bool isDesktop: OverlayManager.editTarget === "desktop"
  readonly property bool isCustom: root.view?.type === "Custom"
  // What blocks saving, as IssueList's items (LayoutsEditorLayout's)
  required property var issues

  // Group titles (the Menu definition's `x-group`s and the screen layouts'):
  // I18n.tr("General") I18n.tr("Placement") I18n.tr("Size") I18n.tr("Look")
  // I18n.tr("Style") I18n.tr("Behaviour") I18n.tr("Motion") I18n.tr("Closing")
  // I18n.tr("Other") I18n.tr("Grid") I18n.tr("Background")

  Connections {
    target: OverlayManager

    function onSelectedViewIndexChanged() {
      // Another page selected shows its name even while the entry is
      // focused (CommitEntry only takes a pushed name while unfocused)
      nameEntry.text = OverlayManager.selectedView()?.name ?? "";
    }
  }

  // A Custom page
  FieldGroup {
    visible: root.isCustom
    title: I18n.tr("Page")
    description: I18n.tr("Its name and icon show in the page navigator.")

    // Only typing renames (live), never a name pushed in
    FormRow {
      bodyHeight: nameEntry.implicitHeight

      CommitEntry {
        id: nameEntry
        width: parent.width
        live: true
        value: OverlayManager.selectedView()?.name ?? ""
        placeholderText: I18n.tr("Page name")
        onEdited: text => OverlayManager.renameView(OverlayManager.selectedViewIndex, text)
      }
    }

    SchemaPropertiesForm {
      Layout.fillWidth: true
      // Under the name row
      follows: true
      propertiesSchema: ({
          "icon": OverlayConfig.customViewSchema.icon,
          "fineGrid": OverlayConfig.customViewSchema.layout.properties.grid.properties.fine,
          "sizing": OverlayConfig.customViewSchema.sizing
        })
      order: ["icon", "fineGrid", "sizing"]
      // fineGrid stands for layout.grid.fine (updateViewField rescales the
      // modules with it)
      values: Object.assign({}, root.view ?? {}, {
        "fineGrid": root.view?.layout?.grid?.fine ?? false
      })
      fieldNote: root.target.sizingNote
      onEdited: (path, value) => OverlayManager.updateViewField(OverlayManager.selectedViewIndex, path[0], value)
    }

    SettingsLink {
      Layout.fillWidth: true
      Layout.topMargin: Style.space2
      setting: "Overlay.navigator"
    }
  }

  // A tool page
  FieldGroup {
    visible: root.view !== null && !root.isCustom
    title: I18n.tr("Tool page")
    description: I18n.tr("A page of its own, with no layout to edit. Tools show as icons after your pages in the navigator.")

    SwitchRow {
      label: I18n.tr("Show in the navigator")
      checked: root.view?.visible !== false
      onToggled: newValue => OverlayManager.setViewVisible(OverlayManager.selectedViewIndex, newValue)
    }

    // How big it draws: its Content size zooms the whole page
    SchemaPropertiesForm {
      Layout.fillWidth: true
      // Under the switch
      follows: true
      propertiesSchema: root.view !== null && !root.isCustom ? ({
          "sizing": OverlayConfig.viewSchema(root.view.type).sizing
        }) : ({})
      order: ["sizing"]
      values: root.view ?? ({})
      fieldNote: root.target.sizingNote
      onEdited: (path, value) => OverlayManager.updateViewField(OverlayManager.selectedViewIndex, path[0], value)
    }

    // Goes to it (only while it's shown)
    SettingsLink {
      Layout.fillWidth: true
      Layout.topMargin: Style.space2
      page: root.view?.type ?? ""
    }
  }

  // How a page opens besides the navigator
  FieldGroup {
    visible: root.view !== null
    title: I18n.tr("Opening")
    description: I18n.tr("A bar button or keybind that opens the overlay on this page.")

    OpenerButtons {
      saved: OverlayManager.isSaved(root.view)
      unsavedHint: I18n.tr("Name and save the page to add a bar button or keybind for it.")
      onBarButtonRequested: barIndex => OverlayManager.addBarButton(barIndex, "right")
      onKeybindRequested: OverlayManager.addKeybind()
    }
  }

  // An edge menu's opening: Show other menus, what opens it, a bar button
  // or keybind that does (open.onHover is among the Behaviour fields)
  FieldGroup {
    visible: root.menu !== null
    title: I18n.tr("Opening")

    MenuOpening {
      menu: root.menu
    }
  }

  // An edge menu. A ColumnLayout's Repeater re-runs its model on every
  // draft edit: the condition keeps the model the same while one is
  // selected
  Repeater {
    model: root.menu !== null ? MenusConfig.fieldGroups : []

    delegate: FieldGroup {
      id: group
      required property var modelData
      title: I18n.tr(group.modelData.title)

      SchemaPropertiesForm {
        Layout.fillWidth: true
        propertiesSchema: group.modelData.schema
        order: group.modelData.keys
        // The whole menu, so x-showIf sees keys from other groups
        values: root.menu ?? ({})
        fieldNote: root.target.sizingNote
        onEdited: (path, value) => OverlayManager.menus.updateMenuField(path[0], value)
      }

      // Under Placement: the arrows moving it along its edge, then the px
      // its lattice is moved (an edge menu on its lattice: EditTarget's
      // nudge fields; "" nudgeText for anything else)
      ColumnLayout {
        visible: group.modelData.title === "Placement" && root.target.nudgeText !== ""
        Layout.fillWidth: true
        Layout.topMargin: Style.space2
        spacing: Widget.spacing

        RowLayout {
          spacing: 0

          FlatIconButton {
            iconText: root.target.nudgeVertical ? "keyboard_arrow_up" : "chevron_left"
            tooltipText: root.target.nudgeVertical ? I18n.tr("Move up") : I18n.tr("Move left")
            enabled: root.target.canNudgeBack
            onClicked: root.target.nudge(-1)
          }
          FlatIconButton {
            iconText: root.target.nudgeVertical ? "keyboard_arrow_down" : "chevron_right"
            tooltipText: root.target.nudgeVertical ? I18n.tr("Move down") : I18n.tr("Move right")
            enabled: root.target.canNudgeForward
            onClicked: root.target.nudge(1)
          }
          StyledLabel {
            Layout.leftMargin: Widget.spacing / 2
            text: root.target.nudgeText
            role: "caption"
            tone: "muted"
          }
          FlatIconButton {
            visible: root.target.canCentre
            iconText: root.target.nudgeVertical ? "align_vertical_center" : "align_horizontal_center"
            tooltipText: I18n.tr("Centre")
            onClicked: root.target.centre()
          }
        }

        SchemaNumberField {
          label: I18n.tr("Grid")
          mode: "stepper"
          unit: "px"
          minimum: -root.target.gridOffsetLimit
          maximum: root.target.gridOffsetLimit
          currentConfigValue: root.target.gridOffset
          // It outlives the menu it edits when another is selected
          debounced: false
          onCommitted: value => root.target.setGridOffset(value)
        }
      }
    }
  }

  // A screen layout (`screenTarget`) other than the desktop (its description
  // is in the monitor popdown, DesktopMonitorForm): what it is (its editor's
  // name and description), then its fields. As for the menu, the condition
  // keeps the model the same while it's selected
  FieldGroup {
    visible: root.screenLayout !== null && !root.isDesktop
    title: root.screenTarget?.screenEditor.name ?? ""
    description: root.screenTarget?.description ?? ""
  }

  Repeater {
    model: root.screenLayout !== null ? root.screenTarget.fieldGroups : []

    delegate: FieldGroup {
      id: screenGroup
      required property var modelData
      title: I18n.tr(screenGroup.modelData.title)

      SchemaPropertiesForm {
        Layout.fillWidth: true
        propertiesSchema: screenGroup.modelData.schema
        order: screenGroup.modelData.keys
        values: root.screenLayout ?? ({})
        fieldNote: root.target.sizingNote
        onEdited: (path, value) => root.screenTarget.screenEditor.updateLayoutField(path[0], value)
      }
    }
  }

  FieldGroup {
    visible: root.issues.length > 0
    title: I18n.tr("Can't save yet")
    // A blocker stays visible
    foldable: false

    IssueList {
      issues: root.issues
    }
  }
}
