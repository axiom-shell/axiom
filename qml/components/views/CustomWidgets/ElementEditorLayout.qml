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

// Custom widgets page, Module tab: the layouts editor's canvas filling the tab,
// in one GridDragLayer (as LayoutsEditorLayout holds the layouts editor's), so
// elements are carried from the library onto the module. The canvas's own
// header row holds what the host puts after "Module" (`canvasExtras`, within
// `canvasExtrasRoom`) and, at the right end, Module settings and Add element;
// what the host floats over its top-right corner is `cornerContent`. The
// selected element's settings, the module's own and the element library open
// in an InspectorSheet over it (one target at a time,
// CustomWidgetsManager.page.inspector), docked at its right while pinned.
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

  // What the inspector sheet shows ("" none): the open target, unless it is
  // an element's with nothing selected; else, while pinned, the selected
  // element, or the library with nothing selected
  readonly property string _inspectorTarget: {
    const key = CustomWidgetsManager.page.inspector;
    if (key !== "" && !(key === "element" && root.editor.selected < 0))
      return key;
    if (!EditsManager.inspectorPinned)
      return "";
    return root.editor.selected >= 0 ? "element" : "library";
  }
  // The sheet was opened by the user before it was built: it takes the keys
  // once its loader builds it
  property bool _focusOnLoad: false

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

  // An element's inspector key has no element once the selection is gone (a tab hop clears it as the tab rebuilds)
  function _dropStaleInspector() {
    if (root.editor.selected < 0 && CustomWidgetsManager.page.inspector === "element")
      CustomWidgetsManager.page.closeInspector();
  }

  // The canvas takes the keys: for a host handing them back
  function focusCanvas() {
    canvas.takeFocus();
  }

  // Closes the open inspector and hands the canvas its keys back (Close, Escape)
  function _closeInspector() {
    CustomWidgetsManager.page.closeInspector();
    root.focusCanvas();
  }

  // The inspector takes the keys (a user opened it): at once, or once built
  function focusInspector() {
    const sheet = inspectorLoader.item as InspectorSheet;
    if (sheet)
      sheet.forceActiveFocus();
    else
      root._focusOnLoad = true;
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

  // Escape closes an open inspector while its sheet shows Close; otherwise
  // (none open, or a pinned column with no Close) it goes on to the detail
  Keys.onEscapePressed: event => {
    if (CustomWidgetsManager.page.inspector !== "" && ((inspectorLoader.item as InspectorSheet)?.closable ?? true)) {
      root._closeInspector();
    } else {
      event.accepted = false;
    }
  }
  Component.onCompleted: root._dropStaleInspector()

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
  sizeLabel: (w, h) => I18n.tr("{0} × {1}", w / CustomWidgetData.subCells, h / CustomWidgetData.subCells)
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

  // A selection: nothing selected drops an element's key; pinned, a selected
  // element replaces an open Add element or Module settings. It never gives
  // the sheet the keys (the canvas keeps its arrows, Delete and Escape)
  Connections {
    target: root.editor

    function onSelectedChanged() {
      const key = CustomWidgetsManager.page.inspector;
      root._dropStaleInspector();
      if (root.editor.selected >= 0 && EditsManager.inspectorPinned && (key === "module" || key === "library"))
        CustomWidgetsManager.page.closeInspector();
    }
  }

  // Add element and Module settings (the canvas's tools) give the sheet the keys
  Connections {
    target: CustomWidgetsManager.page

    function onInspectorChanged() {
      const key = CustomWidgetsManager.page.inspector;
      if (key === "module" || key === "library")
        root.focusInspector();
    }
  }

  // An element's menu (a right click selects it, or keeps its group):
  // `source` the element it was opened on, `others` the rest of its group
  StyledContextMenu {
    id: elementMenu
    parent: root
    property int source: -1
    property var others: []
    items: (elementMenu.others.length > 0 ? [
        {
          "id": "look",
          "icon": "format_paint",
          "text": I18n.tr("Copy look to the selected")
        }
      ] : []).concat([
      {
        "id": "duplicate",
        "icon": "content_copy",
        "text": I18n.tr("Duplicate")
      },
      {
        "id": "copy",
        "icon": "move_item",
        "text": I18n.tr("Copy to screen"),
        "enabled": root.copyTargets.length > 0,
        "submenu": root.copyTargets
      },
      {
        "id": "remove",
        "icon": "delete",
        "text": I18n.tr("Remove"),
        "danger": true
      }
    ])
    onTriggered: id => {
      const editor = CustomWidgetsManager.editor;
      const grid = editor.elements;
      if (id === "look") {
        editor.copyLook(elementMenu.source, elementMenu.others);
        return;
      }
      // The others of a group are left: the element acts alone
      grid.select(elementMenu.source);
      if (id === "duplicate")
        grid.duplicateModule(grid.selected);
      else if (id === "remove")
        grid.removeModule(grid.selected);
      else if (id.startsWith("to:"))
        CustomWidgetsManager.editor.copyElementToView(Number(id.slice(3)));
    }
  }

  RowLayout {
    anchors.fill: parent
    spacing: Widget.spacing * 3

    // GridCanvas anchors itself to what holds it
    Item {
      id: canvasHolder
      Layout.fillWidth: true
      Layout.fillHeight: true

      GridCanvas {
        id: canvas
        dragLayer: root
        modules: root.editable ? root.elements : null
        underlay: root.underlay
        tileContent: elementTile
        showActions: false
        contextKeepsGroup: true
        showUndo: false
        showMargins: false
        showSettings: true
        onSettingsRequested: index => {
          CustomWidgetsManager.page.openInspector("element");
          root.focusInspector();
        }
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
            tooltipText: I18n.tr("Module settings")
            Layout.minimumWidth: moduleSettingsButton.implicitWidth
            onClicked: CustomWidgetsManager.page.openInspector("module")
          },
          StyledTextButton {
            id: addElementButton
            iconText: "add"
            text: I18n.tr("Add element")
            onClicked: CustomWidgetsManager.page.openInspector("library")
          }
        ]

        // Floats over the well, so it moves left with the canvas when the column is pinned
        Loader {
          id: cornerLoader
          anchors.fill: parent
          z: 2
          active: root.cornerContent !== null
          sourceComponent: root.cornerContent
        }
      }
    }

    // The docked column's room, reserved whatever is selected while pinned, so
    // a selection never resizes the canvas
    Item {
      id: inspectorSlot
      visible: EditsManager.inspectorPinned
      // Two columns of the cards (FlowColumns.widthFor), the sheet's padding either side
      // and its body's scroll lane, up to 0.6 of the page
      Layout.preferredWidth: Math.min(FlowColumns.widthFor(2, Style.columnTarget, Style.columnMin, Style.cardGap) + Widget.padding * 2 + Widget.px(12), Math.round(root.width * 0.6))
      Layout.fillHeight: true
    }
  }

  // The inspector sheet, built only while it shows. z 1: above the row, below
  // the drag ghost (GridDragLayer, z 10), so an element carried from the
  // library shows over the sheet
  StreamedLoader {
    id: inspectorLoader
    anchors.fill: parent
    z: 1
    wanted: root._inspectorTarget !== ""
    label: "module inspector"
    onLoaded: {
      if (root._focusOnLoad) {
        root._focusOnLoad = false;
        root.focusInspector();
      }
    }
    onWantedChanged: {
      if (!inspectorLoader.wanted)
        root._focusOnLoad = false;
    }

    sourceComponent: InspectorSheet {
      pinned: EditsManager.inspectorPinned
      maxWidth: inspectorSlot.Layout.preferredWidth
      dockedWidth: inspectorSlot.Layout.preferredWidth
      title: root._inspectorTarget === "element" ? I18n.tr("Element settings") : root._inspectorTarget === "module" ? I18n.tr("Module settings") : I18n.tr("Add element")
      icon: root._inspectorTarget === "element" ? (CustomWidgetsConfig.elementKind(CustomWidgetsManager.editor.element?.type ?? "")?.icon ?? "widgets") : root._inspectorTarget === "module" ? "settings" : "add"
      scrollKey: "CustomWidgets/inspector/" + root._inspectorTarget
      // Close goes back to the element or the library only over Add element or
      // Module settings while pinned: the column otherwise holds what it
      // shows, and Unpin takes it away
      closable: !EditsManager.inspectorPinned || CustomWidgetsManager.page.inspector === "module" || CustomWidgetsManager.page.inspector === "library"
      // Add element and Module settings: flush right, just under the row's tools
      anchorRect: root._inspectorTarget === "element" ? canvas.mapToItem(root, canvas.tileRect(root.editor.selected)) : Qt.rect(root.width, addElementButton.mapToItem(root, 0, addElementButton.height).y + Widget.spacing, 0, 0)
      onPinRequested: pinned => EditsManager.setInspectorPinned(pinned)
      onCloseRequested: root._closeInspector()

      KeyedLoader {
        id: inspectorBody
        Layout.fillWidth: true
        Layout.preferredHeight: inspectorBody.childrenRect.height
        key: root._inspectorTarget
        sourceComponent: root._inspectorTarget === "element" ? elementBody : root._inspectorTarget === "module" ? moduleBody : libraryBody
      }

      // The selected element's cards
      Component {
        id: elementBody

        ElementInspector {
          width: inspectorBody.width
          dragLayer: root
        }
      }

      // The module's own settings
      Component {
        id: moduleBody

        FieldGroup {
          width: inspectorBody.width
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
          width: inspectorBody.width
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
    }
  }
}
