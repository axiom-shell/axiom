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
// the room left) and, once a screen is picked, the Screen and Show when
// buttons, which open small popdowns under them (not pinned; they close on
// Close, Escape or a click outside, and the canvas gets its keys back); Module
// settings and Add element sit at the row's right end. The module's box fits
// the elements of every layer; the base is drawn dimmed under a screen being
// edited. The previews (the module as it's drawn, at a size picked from
// chips) float over the canvas's top-right corner and draw the edited screen's
// sample (kept in the definition, else the last one seen live:
// CustomWidgetsEditor.previewFields), so every screen can be designed before
// the script reaches it.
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
  // The screen whose button a menu is open for
  property int menuView: 0
  // The open popdown: "" none, "screen" or "when" (the tab's, not remembered)
  property string popdown: ""
  // A button opened the popdown before it was built: it takes the keys once built
  property bool _focusOnLoad: false

  // The popdown takes the keys (a button opened it): at once, or once built
  function _focusPopdown() {
    const sheet = popdownLoader.item as InspectorSheet;
    if (sheet)
      sheet.forceActiveFocus();
    else
      root._focusOnLoad = true;
  }

  // No screen picked (the base, or the screen went): no popdown
  onViewChanged: {
    if (root.view === null)
      root.popdown = "";
  }

  // "+" and Rename (both raise this flag) open the Screen popdown; its form
  // focuses the Name, so the sheet is not given the keys here
  Connections {
    target: root.editor

    function onFocusScreenNameChanged() {
      if (root.editor.focusScreenName)
        root.popdown = "screen";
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

    // The screen chips scroll in the room the header leaves; Screen and Show
    // when show with a screen picked
    canvasExtras: RowLayout {
      id: screenRow

      spacing: Widget.spacing / 2
      Layout.fillWidth: false
      Layout.preferredWidth: Math.min(screenRow.implicitWidth, layout.canvasExtrasRoom)
      // the buttons that show and their gaps: a preferred width under them would leave the buttons running over the tools
      Layout.minimumWidth: (screenButton.visible ? screenButton.implicitWidth + screenRow.spacing : 0) + (whenButton.visible ? whenButton.implicitWidth + screenRow.spacing : 0)

      ScreenStrip {
        views: root.views
        onMenuRequested: (index, item, x, y) => {
          root.menuView = index;
          chipMenu.openAt(item, x, y);
        }
      }
      StyledTextButton {
        id: screenButton
        visible: root.view !== null
        text: I18n.tr("Screen")
        iconText: "arrow_drop_down"
        iconAfter: true
        kind: root.popdown === "screen" ? "primary" : "tonal"
        onClicked: {
          root.popdown = "screen";
          root._focusPopdown();
        }
      }
      StyledTextButton {
        id: whenButton
        visible: root.view !== null
        text: I18n.tr("Show when")
        iconText: "arrow_drop_down"
        iconAfter: true
        kind: root.popdown === "when" ? "primary" : "tonal"
        onClicked: {
          root.popdown = "when";
          root._focusPopdown();
        }
      }
    }

    // A screen button's menu (menuView: the screen)
    StyledContextMenu {
      id: chipMenu
      parent: layout
      items: [
        {
          "id": "rename",
          "icon": "edit",
          "text": I18n.tr("Rename")
        },
        {
          "id": "duplicate",
          "icon": "content_copy",
          "text": I18n.tr("Duplicate")
        },
        {
          "id": "left",
          "icon": "arrow_back",
          "text": I18n.tr("Move left"),
          "enabled": root.menuView > 0
        },
        {
          "id": "right",
          "icon": "arrow_forward",
          "text": I18n.tr("Move right"),
          "enabled": root.menuView < root.views.length - 1
        },
        {
          "id": "remove",
          "icon": "delete",
          "text": I18n.tr("Remove"),
          "danger": true
        }
      ]
      onTriggered: id => {
        const index = root.menuView;
        if (id === "rename") {
          root.editor.selectView(index);
          root.editor.focusScreenName = true;
        } else if (id === "duplicate") {
          root.editor.duplicateView(index);
        } else if (id === "left") {
          root.editor.moveView(index, index - 1);
        } else if (id === "right") {
          root.editor.moveView(index, index + 1);
        } else if (id === "remove") {
          root.editor.removeView(index);
        }
      }
    }
  }

  // The Screen and Show when popdowns, under their buttons, built only while open
  StreamedLoader {
    id: popdownLoader
    anchors.fill: parent
    z: 2
    wanted: root.popdown !== "" && root.view !== null
    label: "screen popdown"
    onLoaded: {
      if (root._focusOnLoad) {
        root._focusOnLoad = false;
        root._focusPopdown();
      }
    }
    onWantedChanged: {
      if (!popdownLoader.wanted)
        root._focusOnLoad = false;
    }

    sourceComponent: InspectorSheet {
      pinnable: false
      maxWidth: Style.columnTarget
      title: root.popdown === "when" ? I18n.tr("Show when") : I18n.tr("Screen")
      // The button's place; the width, the room and the row's width are read so a resize, the pin or the strip growing re-reads it
      anchorRect: {
        const button = root.popdown === "when" ? whenButton : screenButton;
        void (root.width + layout.canvasExtrasRoom + screenRow.width + button.x);
        return button.mapToItem(root, 0, 0, button.width, button.height);
      }
      onCloseRequested: {
        root.popdown = "";
        layout.focusCanvas();
      }

      ScreenForm {
        section: root.popdown
      }
    }
  }
}
