pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services.ui
import qs.components.hosts.overlay
import qs.components.views.base

// The layouts editor's canvas layout: the modules being edited drawn on a
// GridCanvas filling this item (the layouts detail), unboxed (embedded): its
// count, ⓘ and the entry's tools are the detail header's (Layouts.qml); one
// fixed line under it: the first thing blocking saving, else how it fits (an
// edge menu's nudge and Grid offset are in its settings). The
// selected module's settings, the entry's own settings and the module library
// open in an InspectorSheet over it (one at a time,
// OverlayManager.layoutsPage.inspector; InspectorHost holds the plumbing), the
// canvas live under it, in one GridDragLayer so modules are carried from the
// library onto it.
GridDragLayer {
  id: root

  // The overlay page's card grid (BaseView.grid)
  required property OverlayGrid grid
  // What's edited, how it's headed and what its sheets hold (EditTarget)
  required property EditTarget target

  // The canvas's count and ⓘ, for the detail's header
  readonly property alias canvasCount: canvas.count
  readonly property alias canvasHelp: canvas.help

  // What blocks saving, as IssueList's items: the canvas's status line and
  // the settings sheet's "Can't save yet"
  readonly property var _issues: OverlayManager.layoutsProblems.map(text => ({
        "level": "error",
        "text": text
      }))
  // The canvas takes the keys: for a host handing them back
  function focusCanvas() {
    canvas.takeFocus();
  }

  // The selected module's settings, in the sheet (the canvas's ⚙ and the
  // module menu's Settings)
  function openModuleSettings() {
    OverlayManager.layoutsPage.openInspector("module");
    inspectorHost.focusSheet();
  }

  // The selection copied to the layouts clipboard, and it pasted (at the
  // unit `at`, or the first free spot)
  function copySelection() {
    OverlayManager.copyModules(root.editor.selection().map(i => root.editor.module(i)), root.editor.sizeScale);
  }

  function paste(at) {
    root.editor.pasteModules(OverlayManager.copiedModules, OverlayManager.copiedScale, at);
  }

  // Escape closes an open sheet; with none open it goes on to the detail
  Keys.onEscapePressed: event => inspectorHost.takeEscape(event)

  editor: root.target.editor

  Item {
    anchors.fill: parent

    GridCanvas {
      id: canvas
      dragLayer: root
      embedded: true
      // Save and Discard, undo and redo are the detail's
      showActions: false
      // One fixed caption line under the header, shown or not: the first thing
      // blocking saving, else how it fits; the canvas never moves
      statusLines: 1
      showUndo: false
      showSettings: true
      contextKeepsGroup: true
      onSettingsRequested: index => root.openModuleSettings()
      onCopyRequested: root.copySelection()
      onPasteRequested: root.paste(null)
      onTileContext: (index, tile, x, y) => {
        moduleMenu.source = index;
        moduleMenu.others = root.editor.group.filter(i => i !== index);
        moduleMenu.openAt(tile, x, y);
      }
      onBackgroundContext: (area, x, y, at) => {
        canvasMenu.at = at;
        canvasMenu.openAt(area, x, y);
      }
      modules: root.target.modules
      icon: root.target.icon
      emptyText: root.target.emptyText
      edge: root.target.edge
      fitBox: root.target.fitBox
      screenBox: root.target.screenBox
      box: root.target.box
      realGrid: root.target.realGrid
      outlines: root.target.outlines
      boxColor: root.target.boxColor
      backdropBox: root.target.backdropBox
      backdrop: root.target.backdrop
      backdropDimmed: root.target.backdropDimmed
      screenSize: root.target.screenSize
      barInsets: root.target.barInsets
      reservedDepth: root.target.reservedDepth
      reservedLabel: root.target.reservedLabel
      ghosts: root.target.ghosts
      fitText: root.target.fitText
      fitWarning: root.target.fitWarning
      fitLink: root.target.fitLink
      latticeSpan: root.target.latticeSpan
      issues: root._issues

      // The selected module live, floating over the well
      Loader {
        anchors.fill: parent
        z: 2
        active: root.target.modules !== null && root.target.realGrid !== null
        sourceComponent: (root.target as MenuTarget) !== null ? menuPreview : modulePreview
      }

      Component {
        id: modulePreview
        SelectedModulePreview {
          target: root.target
          dragLayer: root
          realSizeOf: canvas.realSizeOf
        }
      }

      Component {
        id: menuPreview
        MenuPreview {
          target: root.target as MenuTarget
          dragLayer: root
        }
      }
    }
  }

  // A module's (or group's) menu, and the background's
  ModuleContextMenu {
    id: moduleMenu
    parent: root
    dragLayer: root
    target: root.target
    canPaste: OverlayManager.copiedModules.length > 0
    replaceTypes: OverlayConfig.modulesFor(root.editor.host)
    replaceGroups: OverlayConfig.libraryGroups
    onSettingsRequested: root.openModuleSettings()
    onCopyRequested: root.copySelection()
    onPasteRequested: root.paste(null)
  }

  CanvasContextMenu {
    id: canvasMenu
    parent: root
    dragLayer: root
    target: root.target
    gridCanvas: canvas
    canPaste: OverlayManager.copiedModules.length > 0
    onPasteRequested: root.paste(canvasMenu.at)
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
    title: inspectorHost.key === "module" ? I18n.tr("Module settings") : inspectorHost.key === "target" ? root.target.settingsTitle : I18n.tr("Add module")
    icon: inspectorHost.key === "library" ? "add" : "settings"
    scrollKey: "Layouts/inspector/" + inspectorHost.key
    // A module's: beside its tile (a group's: its primary one); the entry's settings and
    // Add module: flush right at the top of the body, just under the detail's header
    anchorRect: inspectorHost.key === "module" && root.editor.selected >= 0 ? canvas.mapToItem(root, canvas.tileRect(root.editor.selected)) : Qt.rect(root.width, 0, 0, 0)
  }
}
