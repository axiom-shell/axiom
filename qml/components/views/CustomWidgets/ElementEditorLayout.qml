pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.core
import qs.services.apps
import qs.services.ui
import qs.components.methods
import qs.components.reusable
import qs.components.forms
import qs.components.content.parts.custom
import qs.components.views.Layouts
import qs.components.views.base
import qs.components.surfaces.wallpaper.design

// Custom widgets page, Module tab: the layouts editor's canvas filling the tab, unboxed,
// in one GridDragLayer (as LayoutsEditorLayout holds the layouts editor's), so
// elements are carried from the library onto the module. The canvas's own
// header row holds what the host puts after "Module" (`canvasExtras`, within
// `canvasExtrasRoom`) and, at the right end, Module settings and Add element;
// what the host floats over its top-right corner is `cornerContent`. The
// selected element's settings, the module's own and the element library open
// in an InspectorSheet over it (one target at a time,
// CustomWidgetsManager.page.inspector; InspectorHost holds the plumbing), the
// canvas live under it.
GridDragLayer {
  id: root

  // The selected definition's elements, and whether there's one
  property var elements: []
  property bool editable: false
  // The base elements, drawn dimmed under the canvas while a screen is edited
  // ([{ place, label, element }])
  property var underlay: []
  // One grid unit in pixels at the module's design size: an element is drawn
  // at the size it has there and scaled into its tile
  property real card: Widget.px(400)
  // What the host puts in the canvas's header row after "Module", and the
  // width it may take
  property alias canvasExtras: canvas.extras
  readonly property alias canvasExtrasRoom: canvas.extrasRoom
  // What floats over the canvas's well (the previews): a Component whose root
  // fills it and takes no input outside what it draws; null for none
  property Component cornerContent: null
  // The primary monitor (a ShellScreen, or null): the screen the canvas
  // frames, its size, bars and wallpaper
  readonly property var screen: General.screensNamed(General.primaryMonitor)[0] ?? null

  // The sheet's width by what it holds: two columns of the cards
  // (Style.twoColumnSheetMin), up to 0.6 of the page (tests/tst_FlowColumns.qml
  // restates this at the overlay's widths), for an element with more than one
  // card
  // (CustomWidgetData.cardsOf, which ElementInspector's cards read too); else
  // one column
  readonly property real _sheetWidth: inspectorHost.key === "element" && CustomWidgetData.cardsOf(CustomWidgetsConfig.elementKind(CustomWidgetsManager.editor.element?.type ?? "")).length > 1 ? Math.min(Style.twoColumnSheetMin, Math.round(root.width * 0.6)) : Style.columnTarget

  // What the lock screen does to the selected definition, while it is offered
  // there ("" when it holds nothing affected): CustomWidgetData.lockIssues
  readonly property string lockWarning: {
    const definition = CustomWidgetsManager.editor.selected;
    const issues = definition?.module?.lockscreen ? CustomWidgetData.lockIssues(definition) : [];
    const parts = [];
    if (issues.some(i => i === "actions" || i === "entry"))
      parts.push(I18n.tr("Actions and entries do nothing there."));
    if (issues.includes("text"))
      parts.push(I18n.tr("Text the script prints is readable by anyone who sees the lock screen."));
    return parts.join(" ");
  }

  // The canvas takes the keys: for a host handing them back
  function focusCanvas() {
    canvas.takeFocus();
  }

  // Base is empty and the sample picks no screen: nothing to draw (the module
  // is read from the custom widget editor: `root.editor` is the GridEditor)
  readonly property bool nothingDrawn: {
    const e = CustomWidgetsManager.editor;
    return e.viewIndex < 0 && (e.selected?.module?.views ?? []).length > 0 && e.layerElements.length === 0 && CustomWidgetData.pickView(e.selected?.module, CustomWidgetsManager.fields[e.selectedId] ?? null, null).index < 0;
  }

  // "Copy to screen ▸": the base, then each screen but the one edited
  readonly property var copyTargets: {
    const editor = CustomWidgetsManager.editor;
    const views = editor.selected?.module?.views ?? [];
    const targets = [];
    if (editor.viewIndex >= 0)
      targets.push({
        "id": "to:-1",
        "text": I18n.tr("Base")
      });
    views.forEach((view, i) => {
      if (i !== editor.viewIndex)
        targets.push({
          "id": "to:" + i,
          "text": view.name || view.id
        });
    });
    return targets;
  }

  // The selected element's settings, in the sheet (the canvas's ⚙ and the
  // element menu's Settings)
  function openElementSettings() {
    CustomWidgetsManager.page.openInspector("element");
    inspectorHost.focusSheet();
  }

  // The selected elements copied to the element clipboard, and it pasted at
  // the first free spot
  function copySelection() {
    const layer = CustomWidgetsManager.editor.layerElements;
    CustomWidgetsManager.editor.copyElements(root.editor.selection().map(i => layer[i]));
  }

  function paste() {
    root.editor.pasteModules(CustomWidgetsManager.editor.copiedElements, 1, null);
  }

  // Escape closes an open inspector; with none open it goes on to the detail
  Keys.onEscapePressed: event => inspectorHost.takeEscape(event)

  editor: CustomWidgetsManager.editor.elements
  // Element kinds, not module types (schema labels)
  describe: type => {
    const kind = CustomWidgetsConfig.elementKind(type);
    return kind ? {
      "icon": kind.icon,
      "label": I18n.tr(kind.label)
    } : null;
  }
  // In grid units (4 sub-cells each)
  sizeLabel: (w, h, realSize) => realSize ? I18n.tr("{0} × {1} · {2} × {3} px", w / CustomWidgetData.subCells, h / CustomWidgetData.subCells, Math.round(realSize.width), Math.round(realSize.height)) : I18n.tr("{0} × {1}", w / CustomWidgetData.subCells, h / CustomWidgetData.subCells)
  countLabel: n => I18n.tr("{0} elements", n)

  // Offered while the module has no elements and no screens (the library's
  // and the module's settings both show it)
  component DefaultLayoutButton: StyledTextButton {
    visible: CustomWidgetsManager.editor.layerElements.length === 0 && (CustomWidgetsManager.editor.selected?.module?.views ?? []).length === 0
    Layout.topMargin: Style.space2
    implicitHeight: Widget.height
    iconText: "auto_awesome"
    text: I18n.tr("Start from the default layout")
    onClicked: CustomWidgetsManager.editor.useDefaultElements()
  }

  // An element drawn in its tile (GridCanvas.tileContent): the real element
  // on the previewed sample, at the size it has in the module and scaled to
  // the tile, with its name (else its kind) in a chip while it is hovered or
  // selected; one the sample's `showWhen` hides is dimmed and says so. Never runs anything
  Component {
    id: elementTile

    Item {
      id: tile

      // The element (the tile's module, or an underlay item's element)
      property var module: null
      readonly property var fields: CustomWidgetsManager.editor.previewFields ?? ({})
      readonly property bool hidden: !tileElement.shown
      readonly property real designWidth: Math.max(1, (tile.module?.place?.w ?? 1) / CustomWidgetData.subCells * root.card)
      readonly property real designHeight: Math.max(1, (tile.module?.place?.h ?? 1) / CustomWidgetData.subCells * root.card)
      readonly property string title: tile.module ? (tile.module.name || I18n.tr(CustomWidgetsConfig.elementKind(tile.module.type)?.label ?? tile.module.type)) : ""
      // Room above the tile inside the canvas, for the name chip (it re-reads
      // when the element moves or resizes: the place is read for that)
      readonly property real roomAbove: {
        const place = tile.module?.place;
        return place && tile.height >= 0 ? tile.mapToItem(canvasHolder, 0, 0).y : 0;
      }
      opacity: tile.hidden ? Style.opacityDisabled : 1

      // Centred in the tile, cut to it, scaled up as well as down
      ZoomFrame {
        anchors.fill: parent
        naturalWidth: tile.designWidth
        naturalHeight: tile.designHeight
        maxZoom: Infinity

        CustomElement {
          id: tileElement
          anchors.fill: parent
          anchors.margins: Widget.px(3)
          element: tile.module ?? ({})
          fields: tile.fields
          history: CustomWidgetsManager.history[CustomWidgetsManager.editor.selectedId] ?? ({})
          widgetId: CustomWidgetsManager.editor.selectedId
          actionsEnabled: false
          fallbackIcon: CustomWidgetsManager.editor.selected?.icon || "widgets"
          moduleFont: CustomWidgetsManager.editor.selected?.module?.font ?? ""
        }
      }

      HoverHandler {
        id: tileHover
      }

      // Its name, while the pointer is on it or it is the selected element:
      // on the tile's top edge, outside it, so it never covers the element
      // (inside, at the top, only where the canvas has no room above)
      Row {
        id: chips
        readonly property bool above: tile.roomAbove >= chips.height + Widget.px(2)
        visible: (tileHover.hovered || (tile.module?.id ?? "") === (CustomWidgetsManager.editor.element?.id ?? null)) && tile.width > Widget.px(56) && tile.height > Widget.px(28)
        x: Widget.px(2)
        y: chips.above ? -chips.height - Widget.px(1) : Widget.px(2)
        z: 3
        spacing: Widget.px(2)

        StatusChip {
          text: tile.title
          tone: "neutral"
        }
        StatusChip {
          visible: tile.hidden
          text: I18n.tr("hidden")
          tone: "warning"
        }
      }
    }
  }

  // An element's menu (a right click selects it, or keeps its group):
  // `source` the element it was opened on, `others` the rest of its group
  ModuleContextMenu {
    id: elementMenu
    parent: root
    dragLayer: root
    canPaste: CustomWidgetsManager.editor.copiedElements.length > 0
    replaceTypes: CustomWidgetsConfig.elementKinds
    leadItems: elementMenu.others.length > 0 ? [
      {
        "id": "look",
        "icon": "format_paint",
        "text": I18n.tr("Copy look to the selected")
      }
    ] : []
    extraItems: [
      {
        "id": "copyTo",
        "icon": "move_item",
        "text": I18n.tr("Copy to screen"),
        "enabled": root.copyTargets.length > 0,
        "submenu": root.copyTargets
      }
    ]
    onSettingsRequested: root.openElementSettings()
    onCopyRequested: root.copySelection()
    onPasteRequested: root.paste()
    onTriggered: id => {
      const editor = CustomWidgetsManager.editor;
      if (id === "look") {
        editor.copyLook(elementMenu.source, elementMenu.others);
      } else if (id.startsWith("to:")) {
        // The others of a group are left: the element acts alone
        editor.elements.select(elementMenu.source);
        editor.copyElementToView(Number(id.slice(3)));
      }
    }
  }

  // GridCanvas anchors itself to what holds it
  Item {
    id: canvasHolder
    anchors.fill: parent

    GridCanvas {
      id: canvas
      embedded: true
      dragLayer: root
      modules: root.editable ? root.elements : null
      // The frame every tab fits: the primary monitor, in places, centred on
      // the lattice the history began with (so Base and each screen share
      // it; the lattice itself with no monitor), as every layer's elements have moved together since (GridEditor.viewShift)
      fitBox: {
        const size = canvas.screenSize && canvas.realStep > 0 ? {
          "w": canvas.screenSize.width / canvas.realStep,
          "h": canvas.screenSize.height / canvas.realStep
        } : {
          "w": root.editor.startBounds.cols,
          "h": root.editor.startBounds.rows
        };
        return GridPlacement.shiftedBox(GridPlacement.centeredBox(root.editor.startBounds, size.w, size.h), root.editor.viewShift);
      }
      // The primary monitor's size, and its wallpaper (dimmed) behind the frame
      screenSize: root.screen ? ({
          "width": root.screen.width,
          "height": root.screen.height
        }) : null
      backdropBox: canvas.fitBox
      barInsets: ScreenEdgeManager.barInsetsOn(root.screen)
      backdrop: Component {
        ScreenBackground {
          anchors.fill: parent
          wallpaper: root.screen ? ThemeManager.wallpaperFor(root.screen.name) : ""
        }
      }
      subCells: CustomWidgetData.subCells
      // The card: the cover of every layer's elements, which sits at 0, 0 (the lattice its box fits)
      box: {
        const lattice = CustomWidgetsManager.editor.lattice;
        return {
          "x": 0,
          "y": 0,
          "w": lattice.cols,
          "h": lattice.rows
        };
      }
      boxColor: Style.surface
      realGrid: ({
          "unit": root.card,
          "gap": GridPlacement.cardSpacing,
          "zoom": 1
        })
      // The sizes a page may give the widget, and the one it is placed at, centred on the held frame (as fitBox)
      // I18n.tr("Placed") I18n.tr("Square") I18n.tr("Wide") I18n.tr("Large") I18n.tr("Strip")
      outlines: {
        const placed = CustomWidgetsManager.editor.placedSize(CustomWidgetsManager.editor.selectedIndex);
        return (placed ? [
            {
              "key": "placed",
              "label": "Placed",
              "size": placed
            }
          ] : []).concat(CustomWidgetData.pageSizes).map(o => ({
              "key": o.key,
              "label": I18n.tr(o.label),
              "box": GridPlacement.shiftedBox(GridPlacement.centeredBox(root.editor.startBounds, o.size[0] * CustomWidgetData.subCells, o.size[1] * CustomWidgetData.subCells), root.editor.viewShift)
            }));
      }
      underlay: root.underlay
      tileContent: elementTile
      showActions: false
      contextKeepsGroup: true
      showUndo: false
      showMargins: false
      showSettings: true
      onSettingsRequested: index => root.openElementSettings()
      onCopyRequested: root.copySelection()
      onPasteRequested: root.paste()
      onTileContext: (index, tile, x, y) => {
        elementMenu.source = index;
        elementMenu.others = CustomWidgetsManager.editor.elements.group.filter(i => i !== index);
        elementMenu.openAt(tile, x, y);
      }
      title: I18n.tr("Module")
      icon: "widgets"
      emptyText: I18n.tr("Press Add element to put elements here: the module's box fits them.")
      emptyHint: root.nothingDrawn ? I18n.tr("No screen for this sample: the base elements are empty, so pick a screen to design it.") : I18n.tr("An empty module: press Add element, then drag an element here or click it to add it where there's room.")

      // Module settings, then Add element, at the row's right end
      tools: [
        FlatIconButton {
          id: moduleSettingsButton
          iconText: "settings"
          size: Widget.height
          tooltipText: I18n.tr("Module settings")
          Layout.minimumWidth: moduleSettingsButton.implicitWidth
          onClicked: CustomWidgetsManager.page.openInspector("module")
        },
        StyledTextButton {
          id: addElementButton
          iconText: "add"
          text: I18n.tr("Add element")
          implicitHeight: Widget.height
          onClicked: CustomWidgetsManager.page.openInspector("library")
        }
      ]

      // Floats over the well
      Loader {
        id: cornerLoader
        anchors.fill: parent
        z: 2
        active: root.cornerContent !== null
        sourceComponent: root.cornerContent
      }
    }
  }

  // The selected element's cards
  Component {
    id: elementBody

    ElementInspector {
      width: parent?.width ?? 0
      dragLayer: root
    }
  }

  // The module's own settings
  Component {
    id: moduleBody

    FieldGroup {
      width: parent?.width ?? 0
      title: I18n.tr("Module")

      SchemaPropertiesForm {
        Layout.fillWidth: true
        propertiesSchema: Utils.pick(ConfigManager.configSchema.definitions.CustomWidget.properties.module.properties, ["lockscreen", "font"])
        order: ["lockscreen", "font"]
        values: CustomWidgetsManager.editor.selected?.module ?? ({})
        onEdited: (path, value) => CustomWidgetsManager.editor.set(["module"].concat(path), value)
        changedAt: path => CustomWidgetsManager.editor.changedAt(["module"].concat(path))
        onDiscardAt: path => CustomWidgetsManager.editor.discardAt(["module"].concat(path))
      }
      // Offered on the lock screen: what doesn't work there
      Notice {
        visible: root.lockWarning !== ""
        Layout.fillWidth: true
        Layout.topMargin: Style.space2
        status: "warning"
        title: I18n.tr("On the lock screen")
        text: root.lockWarning
      }
      DefaultLayoutButton {}
    }
  }

  // The element library: carried onto the canvas, or clicked to add
  Component {
    id: libraryBody

    ColumnLayout {
      width: parent?.width ?? 0
      spacing: Widget.spacing

      // Kind labels are the schema's; kinds have no groups
      EditorLibrary {
        id: library
        icon: "category"
        title: I18n.tr("Elements")
        caption: I18n.tr("Drag one onto the module, or click it to add it where there's room.")
        types: CustomWidgetsConfig.elementKinds
        groupable: false
        fitsContent: true

        delegate: ModuleChip {
          required property var modelData
          implicitWidth: library.tileWidth
          dragLayer: root
          typeInfo: modelData
          onClicked: root.editor.addModule(modelData.type)
        }
      }

      DefaultLayoutButton {}
    }
  }

  // The inspector sheet over the canvas (InspectorHost: key, Close, focus,
  // Escape); the bodies above are its
  InspectorHost {
    id: inspectorHost
    page: CustomWidgetsManager.page
    selectionTarget: "element"
    hasSelection: root.editor.selected >= 0
    returnKeys: () => root.focusCanvas()
    maxWidth: root._sheetWidth
    bodies: ({
        "element": elementBody,
        "module": moduleBody,
        "library": libraryBody
      })
    title: inspectorHost.key === "element" ? I18n.tr("Element settings") : inspectorHost.key === "module" ? I18n.tr("Module settings") : I18n.tr("Add element")
    icon: inspectorHost.key === "element" ? (CustomWidgetsConfig.elementKind(CustomWidgetsManager.editor.element?.type ?? "")?.icon ?? "widgets") : inspectorHost.key === "module" ? "settings" : "add"
    scrollKey: "CustomWidgets/inspector/" + inspectorHost.key
    // Add element and Module settings: flush right, just under the row's tools
    anchorRect: inspectorHost.key === "element" ? canvas.mapToItem(root, canvas.tileRect(root.editor.selected)) : Qt.rect(root.width, addElementButton.mapToItem(root, 0, addElementButton.height).y + Widget.spacing, 0, 0)
  }
}
