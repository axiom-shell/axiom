pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.apps
import qs.components.methods
import qs.components.reusable
import qs.components.views.base

// Custom widgets page, Module tab: the layouts editor's canvas filling the
// tab, editing the layer's elements as it edits a submenu's modules (drag in,
// move, resize from any side, push, box-select, guides, undo). Its header row
// holds the screen chips (Base, a tab per screen, "+": they scroll sideways in
// the room left); the selected screen's chip carries a caret and opens one
// popdown under it (name, base, Show when, Duplicate, Move, Remove;
// it closes on Close, Escape or a click outside, and the canvas gets its keys
// back); Module settings and Add element sit at the row's right end. The module's box fits
// the elements of every layer; the base is drawn dimmed under a screen being
// edited. The previews (the module as it's drawn, at a size picked from
// chips) float over the canvas's top-right corner: the widget live, at the
// screen its output picks (ModulePreviews); before the script's first output,
// the edited screen's last seen sample (CustomWidgetsEditor.previewFields),
// else empty values.
Item {
  id: root

  required property var grid
  // The height the tab has (the page's, less its header)
  required property real availableHeight
  readonly property var editor: CustomWidgetsManager.editor
  readonly property var definition: root.editor.selected
  readonly property var views: root.definition?.module?.views ?? []
  readonly property var view: root.views[root.editor.viewIndex] ?? null
  readonly property var designSize: CustomWidgetData.designSize(CustomWidgetData.allElements(root.definition?.module), root.definition?.module?.size)
  // The screen popdown is open (the tab's, not remembered)
  property bool screenOpen: false

  // No screen picked (the base, or the screen went): no popdown, and the canvas takes the keys back
  onViewChanged: {
    if (root.view === null && root.screenOpen) {
      root.screenOpen = false;
      layout.focusCanvas();
    }
  }

  // "+" (it raises this flag) opens the screen popdown; its form focuses the Name, so the sheet is not given the keys here
  Connections {
    target: root.editor

    function onFocusScreenNameChanged() {
      if (root.editor.focusScreenName)
        root.screenOpen = true;
    }
  }

  width: parent?.width ?? 0
  height: root.availableHeight

  ElementEditorLayout {
    id: layout
    anchors.fill: parent
    elements: root.editor.layerElements
    editable: root.definition !== null
    card: root.grid?.unit ?? Widget.px(400)
    underlay: root.view && root.view.base ? (root.definition?.module?.elements ?? []).map(e => ({
          "place": e.place,
          "label": e.name || e.options?.label || e.type,
          "element": e
        })) : []

    // The previews float over the canvas's top-right corner
    cornerContent: Component {
      ModulePreviews {
        definition: root.definition
        card: layout.card
        designSize: root.designSize
      }
    }

    // The screen chips scroll in the room the header leaves
    canvasExtras: RowLayout {
      id: screenRow

      spacing: Widget.spacing / 2
      Layout.fillWidth: false
      Layout.preferredWidth: Math.min(screenRow.implicitWidth, layout.canvasExtrasRoom)

      ScreenStrip {
        id: strip
        views: root.views
        onOpenRequested: {
          root.screenOpen = true;
          popdownLoader.focusItem();
        }
      }
    }
  }

  // The screen popdown, under the selected chip, built only while open
  StreamedLoader {
    id: popdownLoader
    anchors.fill: parent
    z: 2
    wanted: root.screenOpen && root.view !== null
    label: "screen popdown"

    sourceComponent: InspectorSheet {
      popdown: true
      maxWidth: Style.columnTarget
      title: I18n.tr("Screen")
      // The selected chip's place; the width, the room, the strip's scroll and the tab's x are read so a resize or the chips scrolling re-reads it
      anchorRect: {
        const tab = strip.currentTab;
        void (root.width + layout.canvasExtrasRoom + strip.contentX + (tab?.x ?? 0));
        return tab ? tab.mapToItem(root, 0, 0, tab.width, tab.height) : Qt.rect(0, 0, 0, 0);
      }
      onCloseRequested: {
        root.screenOpen = false;
        layout.focusCanvas();
      }

      ScreenForm {}
    }
  }
}
