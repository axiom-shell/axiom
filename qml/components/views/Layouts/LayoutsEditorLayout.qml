pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.ui
import qs.components.reusable
import qs.components.hosts.overlay
import qs.components.views.base

// The layouts editor's canvas layout: the modules being edited drawn on a
// GridCanvas filling this item (the layouts detail), in one GridDragLayer so
// modules are carried from the library onto it. The canvas's own header row
// holds what the host puts after the title (`canvasExtras`, within
// `canvasExtrasRoom`) and, at the right end, the entry's settings (greyed, saying why, while it has none), Show on
// screen and Add module; what blocks saving is a line under it. The selected
// module's settings, the entry's own settings and the module library open in
// an InspectorSheet over it (one at a time, OverlayManager.layoutsPage.inspector;
// InspectorHost holds the plumbing), the canvas live under it.
GridDragLayer {
  id: root

  // The overlay page's card grid (BaseView.grid)
  required property OverlayGrid grid
  // What's edited, how it's headed and what its sheets hold (EditTarget)
  required property EditTarget target

  // What the host puts in the canvas's header row after its title, and the
  // width it may take
  property alias canvasExtras: canvas.extras
  readonly property alias canvasExtrasRoom: canvas.extrasRoom

  // What blocks saving, as IssueList's items: the canvas's status line and
  // the settings sheet's "Can't save yet"
  readonly property var _issues: OverlayManager.layoutsProblems.map(text => ({
        "level": "error",
        "text": text
      }))
  // The settings ⚙'s tooltip and its sheet's title, by what is edited
  // I18n.tr("Menu settings") I18n.tr("Screen settings") I18n.tr("Page settings")
  readonly property string _settingsTitle: (root.target as MenuTarget) !== null ? I18n.tr("Menu settings") : (root.target as ScreenLayoutTarget) !== null ? I18n.tr("Screen settings") : I18n.tr("Page settings")

  // The canvas takes the keys: for a host handing them back
  function focusCanvas() {
    canvas.takeFocus();
  }

  // Escape closes an open sheet; with none open it goes on to the detail
  Keys.onEscapePressed: event => inspectorHost.takeEscape(event)

  editor: root.target.editor

  Item {
    anchors.fill: parent

    GridCanvas {
      id: canvas
      dragLayer: root
      // Save and Discard are the detail's
      showActions: false
      showSettings: true
      onSettingsRequested: index => {
        OverlayManager.layoutsPage.openInspector("module");
        inspectorHost.focusSheet();
      }
      modules: root.target.modules
      icon: root.target.icon
      title: root.target.title
      emptyText: root.target.emptyText
      edge: root.target.edge
      screenBox: root.target.screenBox
      screenSize: root.target.screenSize
      reservedDepth: root.target.reservedDepth
      reservedLabel: root.target.reservedLabel
      ghosts: root.target.ghosts
      fitText: root.target.fitText
      fitWarning: root.target.fitWarning
      fitLink: root.target.fitLink
      nudgeText: root.target.nudgeText
      nudgeVertical: root.target.nudgeVertical
      canNudgeBack: root.target.canNudgeBack
      canNudgeForward: root.target.canNudgeForward
      canCentre: root.target.canCentre
      nudge: root.target.nudge
      centre: root.target.centre
      gridOffset: root.target.gridOffset
      gridOffsetLimit: root.target.gridOffsetLimit
      setGridOffset: root.target.setGridOffset
      latticeSpan: root.target.latticeSpan
      issues: root._issues

      // The entry's settings, Show on screen, then Add module, at the row's right end
      tools: [
        FlatIconButton {
          id: settingsButton
          iconText: "settings"
          size: Widget.height
          enabled: root.target.settingsHint === ""
          tooltipText: root.target.settingsHint !== "" ? root.target.settingsHint : root._settingsTitle
          Layout.minimumWidth: settingsButton.implicitWidth
          onClicked: OverlayManager.layoutsPage.openInspector("target")
        },
        StyledIconButton {
          visible: root.target.canPreview
          enabled: root.target.previewHint === ""
          kind: root.target.previewing ? "primary" : "text"
          iconText: root.target.previewing ? "visibility_off" : "visibility"
          size: Widget.height
          tooltipText: root.target.previewHint !== "" ? root.target.previewHint : root.target.previewing ? I18n.tr("Hide from screen") : root.target.previewTooltip
          onClicked: root.target.togglePreviewing()
        },
        StyledTextButton {
          visible: root.target.editable
          iconText: "add"
          text: I18n.tr("Add module")
          implicitHeight: Widget.height
          onClicked: OverlayManager.layoutsPage.openInspector("library")
        }
      ]
    }
  }

  // The selected module's settings
  Component {
    id: moduleBody

    EditorInspector {
      width: parent?.width ?? 0
      dragLayer: root
      moduleNote: root.target.moduleSizingNote
    }
  }

  // The edited entry's own settings
  Component {
    id: targetBody

    TargetSettings {
      width: parent?.width ?? 0
      view: (root.target as PageTarget)?.view ?? null
      menu: (root.target as MenuTarget)?.menu ?? null
      screenTarget: root.target as ScreenLayoutTarget
      target: root.target
      issues: root._issues
    }
  }

  // The modules to add: carried onto the canvas, or clicked to add
  Component {
    id: libraryBody

    ModuleLibrary {
      width: parent?.width ?? 0
      dragLayer: root
      fitsContent: true
    }
  }

  // The inspector sheet over the canvas (InspectorHost: key, Close, focus,
  // Escape); the bodies above are its
  InspectorHost {
    id: inspectorHost
    page: OverlayManager.layoutsPage
    selectionTarget: "module"
    hasSelection: root.editor.selected >= 0 || root.editor.group.length > 0
    returnKeys: () => root.focusCanvas()
    maxWidth: Style.columnTarget
    bodies: Object.assign({
      "module": moduleBody
    }, root.target.settingsHint === "" ? {
      "target": targetBody
    } : {}, root.target.editable ? {
      "library": libraryBody
    } : {})
    title: inspectorHost.key === "module" ? I18n.tr("Module settings") : inspectorHost.key === "target" ? root._settingsTitle : I18n.tr("Add module")
    icon: inspectorHost.key === "library" ? "add" : "settings"
    scrollKey: "Layouts/inspector/" + inspectorHost.key
    // A module's: beside its tile (a group's: its primary one); the entry's settings and
    // Add module: flush right, just under the row's tools
    anchorRect: inspectorHost.key === "module" && root.editor.selected >= 0 ? canvas.mapToItem(root, canvas.tileRect(root.editor.selected)) : Qt.rect(root.width, settingsButton.mapToItem(root, 0, settingsButton.height).y + Widget.spacing, 0, 0)
  }
}
