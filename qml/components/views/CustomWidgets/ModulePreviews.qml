pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.apps
import qs.services.ui
import qs.components.methods
import qs.components.reusable
import qs.components.views.base
import qs.components.content.parts.custom

// Custom widgets page, Module tab: the previews, floating over the canvas's
// top-right corner (the canvas's well, through ElementEditorLayout's
// `cornerContent`): one card (PreviewCorner) holding a header line (the title, the fold
// button) and the module as it's drawn at the size picked from the chips
// (Placed, the size the widget sits at on a page, first while it is on one;
// then Popout, the design size, and the sizes a page may give it), zoomed into
// the card's room. Folded, only a small button is built and the canvas under
// the corner stays reachable. The preview is always live: the widget's own
// output, its actions and Entries on, and the log of what it ran under it; the
// header never moves. Before the script's first output it draws the edited
// screen's sample (CustomWidgetsEditor.previewFields). The card takes presses
// and hover itself (`takesInput`), so none reach the canvas under it. The fold
// and the picked size are EditsManager's, kept across restarts.
Item {
  id: root

  // The selected definition
  required property var definition
  // One grid unit in px at the design size
  required property real card
  // The module's design size, [w, h] in grid units
  required property var designSize
  readonly property var editor: CustomWidgetsManager.editor
  // What a preview with no sample reads from: unresolved {paths} are empty
  readonly property var noSample: ({
      "noSample": true
    })
  // The live output the preview draws (null before the script's first output:
  // `previewFields` then)
  readonly property var liveFields: CustomWidgetsManager.fields[root.editor.selectedId] ?? null
  // The size the widget is placed at on a page (null: on none)
  readonly property var placedSize: root.editor.placedSize(root.editor.selectedIndex)
  // The size chips: Placed while the widget is on a page, then the popout at
  // the design size and the sizes a page may give it
  // I18n.tr("Placed") I18n.tr("Popout") I18n.tr("Square") I18n.tr("Wide") I18n.tr("Large") I18n.tr("Strip")
  readonly property var previews: (root.placedSize ? [
      {
        "key": "placed",
        "label": "Placed",
        "size": root.placedSize
      }
    ] : []).concat([
    {
      "key": "popout",
      "label": "Popout",
      "size": root.designSize
    }
  ]).concat(CustomWidgetData.pageSizes)
  // The shown size: the picked chip, else the start one (the first)
  readonly property var picked: root.previews.find(p => p.key === EditsManager.previewPick) ?? root.previews[0]
  // The shown size fits 40 % of the canvas each way, never past its real size
  readonly property real zoom: CustomWidgetData.fitZoom({
    "width": GridPlacement.span(root.picked.size[0], root.card),
    "height": GridPlacement.span(root.picked.size[1], root.card)
  }, root.width * 0.4, root.height * 0.4)

  anchors.fill: parent

  PreviewCorner {
    title: I18n.tr("Previews")
    folded: EditsManager.previewsFolded
    setFolded: EditsManager.setPreviewsFolded

    ColumnLayout {
      spacing: Widget.spacing

      SegmentTabs {
        Layout.fillWidth: true
        count: root.previews.length
        current: root.previews.indexOf(root.picked)
        labelAt: i => I18n.tr(root.previews[i].label)
        onPicked: i => EditsManager.setPreviewPick(root.previews[i].key)
      }

      // A module card sits on the overlay's page colour, as on a real page.
      // The preview is live: its actions and Entries on (they run the real
      // commands), the live output, the screen a Go to action chose
      ZoomFrame {
        Layout.preferredWidth: GridPlacement.span(root.picked.size[0], root.card) * root.zoom
        Layout.preferredHeight: GridPlacement.span(root.picked.size[1], root.card) * root.zoom
        naturalWidth: GridPlacement.span(root.picked.size[0], root.card)
        naturalHeight: GridPlacement.span(root.picked.size[1], root.card)
        minZoom: 0.05

        Surface {
          anchors.fill: parent
          tone: "page"

          CustomLayout {
            anchors.fill: parent
            anchors.margins: Widget.cardPadding
            definition: root.definition
            fields: root.liveFields ?? root.editor.previewFields ?? root.noSample
            history: CustomWidgetsManager.history[root.editor.selectedId] ?? ({})
            keysHost: true
            viewIndex: root.liveFields ? CustomWidgetData.pickView(root.definition?.module, root.liveFields, CustomWidgetsManager.viewChoices[root.editor.selectedId] ?? null).index : root.editor.viewIndex
          }
        }
      }

      // What the preview ran, under it, in a box that scrolls
      StreamedLoader {
        id: logLoader
        label: "previews log"
        Layout.fillWidth: true
        // Its width is the box's: its implicit width would feed the card's back
        Layout.preferredWidth: 0
        Layout.preferredHeight: Math.min((logLoader.item as StyledScrollView)?.contentHeight ?? 0, root.height * 0.25)

        sourceComponent: StyledScrollView {
          id: logScroll
          contentPadding: 0
          clip: true

          ActionLog {
            width: logScroll.availableWidth
          }
        }
      }
    }
  }
}
