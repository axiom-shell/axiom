pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services.apps
import qs.services.ui
import qs.components.methods
import qs.components.reusable
import qs.components.views.base
import qs.components.content.parts.custom

// Custom widgets page, Module tab: the previews, floating over the canvas's
// top-right corner (the canvas's well, through ElementEditorLayout's
// `cornerContent`): one card holding a header line (what the previews draw
// with, Keep, the Test actions chip, the fold button) and the module as it's
// drawn at the size picked from the chips (Placed, the size the widget sits at
// on a page, first while it is on one; then Popout, the design size, and the
// sizes a page may give it), zoomed into the card's room. Folded, only a small
// button is built and the canvas under the corner stays reachable. Test mode
// makes the shown size live, with its actions on, and the log of what it ran
// under it; the header never moves. The previews draw the edited screen's
// sample (CustomWidgetsEditor.previewFields). The card takes presses and hover
// itself (the sink before it), so none reach the canvas under it. The fold and
// the picked size are EditsManager's, kept across restarts.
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
  // The live output the test preview draws (null before the script's first
  // output: the previewed sample then)
  readonly property var liveFields: CustomWidgetsManager.fields[root.editor.selectedId] ?? null
  // Why the live sample can't be kept (its count or size limit), or ""
  readonly property string keepReason: root.editor.keepRefused === "count" ? I18n.tr("{0} samples are kept: remove one first", root.editor.sampleLimits.entries) : root.editor.keepRefused === "size" ? I18n.tr("The samples are over {0} KB: remove one first", root.editor.sampleLimits.bytes / 1024) : ""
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
    },
    {
      "key": "square",
      "label": "Square",
      "size": [4, 4]
    },
    {
      "key": "wide",
      "label": "Wide",
      "size": [8, 2]
    },
    {
      "key": "large",
      "label": "Large",
      "size": [8, 4]
    },
    {
      "key": "strip",
      "label": "Strip",
      "size": [4, 1]
    }
  ])
  // The shown size: the picked chip, else the start one (the first)
  readonly property var picked: root.previews.find(p => p.key === EditsManager.previewPick) ?? root.previews[0]
  // The shown size fits 40 % of the canvas each way, never past its real size
  readonly property real zoom: CustomWidgetData.fitZoom(root.picked.size, root.card, root.width * 0.4, root.height * 0.4)

  anchors.fill: parent

  SquareIconButton {
    visible: EditsManager.previewsFolded
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.margins: Widget.spacing
    iconText: "preview"
    tooltipText: I18n.tr("Show the previews")
    onClicked: EditsManager.setPreviewsFolded(false)
  }

  // The open panel, built only while open (folded, only the button above is)
  StreamedLoader {
    id: boxLoader
    anchors.fill: parent
    wanted: !EditsManager.previewsFolded
    label: "module previews"

    sourceComponent: Item {
      // Takes presses and hover on the box, so none reach the canvas under it
      MouseArea {
        visible: box.visible
        hoverEnabled: true
        anchors.fill: box
        cursorShape: Qt.ArrowCursor
      }

      InspectorCard {
        id: box

        scrolls: false
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: Widget.spacing
        width: Math.min(root.width - 2 * Widget.spacing, Widget.padding * 2 + Math.max(headerRow.implicitWidth, body.implicitWidth))
        height: Widget.padding * 2 + headerRow.implicitHeight + Widget.spacing + body.implicitHeight

        header: RowLayout {
          id: headerRow
          Layout.fillWidth: true
          spacing: Widget.spacing

          StyledText {
            Layout.alignment: Qt.AlignVCenter
            text: I18n.tr("Previews")
            role: "label"
          }
          StatusChip {
            Layout.alignment: Qt.AlignVCenter
            text: root.editor.sampleSource === "saved" ? I18n.tr("Previewing: saved") : root.editor.sampleSource === "live" ? I18n.tr("Previewing: live") : I18n.tr("Previewing: none")
            tone: root.editor.sampleSource === "saved" ? "success" : root.editor.sampleSource === "live" ? "info" : "neutral"
          }
          // Keeps the live sample as the edited screen's
          StyledTextButton {
            visible: root.editor.sampleSource === "live"
            Layout.alignment: Qt.AlignVCenter
            implicitHeight: Widget.height
            kind: "text"
            enabled: root.editor.liveSample !== null && root.keepReason === ""
            iconText: "bookmark_add"
            text: I18n.tr("Keep")
            tooltipText: root.keepReason
            onClicked: root.editor.keepSample()
          }
          Item {
            Layout.fillWidth: true
          }
          // Test mode: not saved, off each time the page opens
          ToggleChip {
            Layout.alignment: Qt.AlignVCenter
            text: I18n.tr("Test actions")
            checked: root.editor.testMode
            onToggled: root.editor.testMode = !root.editor.testMode
          }
          StatusChip {
            visible: root.editor.testMode
            Layout.alignment: Qt.AlignVCenter
            text: I18n.tr("Runs real commands")
            tone: "warning"
          }
          SquareIconButton {
            iconText: "expand_less"
            tooltipText: I18n.tr("Hide the previews")
            onClicked: EditsManager.setPreviewsFolded(true)
          }
        }

        ColumnLayout {
          id: body
          Layout.fillWidth: true
          spacing: Widget.spacing

          SegmentTabs {
            Layout.fillWidth: true
            count: root.previews.length
            current: root.previews.indexOf(root.picked)
            labelAt: i => I18n.tr(root.previews[i].label)
            onPicked: i => EditsManager.setPreviewPick(root.previews[i].key)
          }

          // A module card sits on the overlay's page colour, as on a real page. In
          // test mode the same preview is live: its actions and Entries on (they
          // run the real commands), the live output, the screen a Go to action chose
          ZoomFrame {
            id: preview
            Layout.preferredWidth: GridPlacement.span(root.picked.size[0], root.card) * root.zoom
            Layout.preferredHeight: GridPlacement.span(root.picked.size[1], root.card) * root.zoom
            naturalWidth: GridPlacement.span(root.picked.size[0], root.card)
            naturalHeight: GridPlacement.span(root.picked.size[1], root.card)
            minZoom: 0.05

            Surface {
              anchors.fill: parent
              tone: "page"

              HoverHandler {
                id: previewHover
              }
              LazyLoader {
                active: previewHover.hovered && !root.editor.testMode
                StyledToolTip {
                  target: preview
                  text: I18n.tr("Turn on Test actions to click")
                }
              }

              CustomLayout {
                anchors.fill: parent
                anchors.margins: Widget.cardPadding
                definition: root.definition
                fields: root.editor.testMode ? (root.liveFields ?? root.editor.previewFields ?? root.noSample) : (root.editor.previewFields ?? root.noSample)
                history: CustomWidgetsManager.history[root.editor.selectedId] ?? ({})
                actionsEnabled: root.editor.testMode
                keysHost: root.editor.testMode
                viewIndex: root.editor.testMode && root.liveFields ? CustomWidgetData.pickView(root.definition?.module, root.liveFields, CustomWidgetsManager.viewChoices[root.editor.selectedId] ?? null).index : root.editor.viewIndex
              }
            }
          }

          // What the test ran, under the preview, in a box that scrolls (built
          // only in test mode)
          StreamedLoader {
            id: logLoader
            wanted: root.editor.testMode
            visible: root.editor.testMode
            label: "previews log"
            Layout.fillWidth: true
            // Its width is the box's: its implicit width would feed body's back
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
  }
}
