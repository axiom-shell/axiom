pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services.ui
import qs.components.reusable

// Fixed page navigator for the overlay's pages: arrows at the ends and a tab
// per page (icon and name), the current one under a sliding accent
// pill.
// Tool pages follow the user's own after a divider, as icons (named in a
// tooltip), even when current. When every name doesn't fit `maxWidth`, the
// other tabs drop to their icons too; `labels` can keep them there, or
// every tab. Scrolling over it steps through the pages.
// Pages with unsaved edits get a dot, and while a draft whose own Save isn't
// on screen has some, Save all / Discard all follow the arrows (EditsManager:
// a reminder, as drafts survive leaving a page or closing the overlay).
// After a link took the user to another page (ShellManager.followLink), a
// back chip leads the arrows: back arrow and that page's icon.
// Kept as its own item, pinned to the edge, not the box: anchored directly
// to the overlay's screen edge, so it doesn't move when the current page's
// content height changes.
Surface {
  id: root

  required property int currentIndex
  // [{ type, icon, label, tool }], one per page (OverlayPages.pages)
  required property var pages
  // The widest it may get; 0 for no limit
  property real maxWidth: 0
  // Which tabs show their names (Overlay.navigatorLabels): "auto" (all
  // while they fit, else the current one), "current" or "icons" (none)
  property string labels: "auto"

  signal previous
  signal next
  signal select(int index)

  readonly property real inset: Widget.px(6)
  // Extra room at the ends, so the end buttons clear the rounded border
  readonly property real endInset: Widget.spacing / 2
  readonly property real controlHeight: root.height - root.inset * 2
  readonly property real innerRadius: Math.max(0, Style.radius - root.inset / 2)
  readonly property real tabPadding: Widget.padding * 1.5
  readonly property real iconSize: Style.iconMd
  readonly property real labelSpacing: Widget.spacing / 2
  readonly property real tabSpacing: Widget.spacing
  readonly property string currentType: root.pages[root.currentIndex]?.type ?? ""
  // Save all / Discard all: while a draft they'd act on has edits and the
  // current page doesn't show its own Save (EditsManager.ownSaveShown)
  readonly property bool showEditActions: EditsManager.canActOnAll && EditsManager.unsaved.some(type => !EditsManager.separate.includes(type) && !EditsManager.ownSaveShown(type, root.currentType))
  // The page a link was followed from, while it isn't the current one: an
  // overlay page, or a page window ("window:<type>")
  readonly property string _windowOrigin: ShellManager.linkOrigin.startsWith("window:") ? ShellManager.linkOrigin.slice("window:".length) : ""
  readonly property var backPage: root._windowOrigin !== "" ? {
    "type": root._windowOrigin,
    "icon": OverlayConfig.viewIcon(root._windowOrigin),
    "label": OverlayConfig.viewLabel({
      "type": root._windowOrigin
    }, 0)
  } : ShellManager.linkOrigin === "" || ShellManager.linkOrigin === root.currentType ? null : root.pages.find(page => page.type === ShellManager.linkOrigin) ?? null
  // The current page can open in a window of its own (PageWindowManager),
  // and isn't in one
  readonly property bool canPopOut: PageWindowManager.canOpen(root.currentType) && !PageWindowManager.isOpen(root.currentType)
  // The pop-out button keeps its place while any page can pop out (dimmed
  // on the others), so moving between pages doesn't resize the navigator
  readonly property bool hasPopOut: root.pages.some(page => PageWindowManager.canOpen(page.type))
  // Everything but the tabs: arrows, the gaps beside them and the insets,
  // the back chip, the pop-out button and the edit actions while they show
  readonly property real chrome: root.controlHeight * 2 + row.spacing * 2 + (root.inset + root.endInset) * 2 + (root.showEditActions ? editActions.implicitWidth + row.spacing : 0) + (root.hasPopOut ? popOut.implicitWidth + row.spacing : 0) + (root.backPage ? backChip.implicitWidth + backChip.Layout.leftMargin + row.spacing : 0)
  // Only the current tab keeps its name when all of them don't fit
  readonly property bool compact: root.maxWidth > 0 && root.chrome + measureRow.fullWidth > root.maxWidth
  // What reads on the current page's pill
  readonly property color currentInk: Style.inkAccent.text

  width: row.implicitWidth + (root.inset + root.endInset) * 2
  height: OverlayConfig.navigatorHeight
  tone: "page"

  NotchWheel {
    onStepped: direction => {
      if (direction > 0)
        root.next();
      else
        root.previous();
    }
  }

  // Every tab with its name, never shown: how wide the full row would be.
  // Summed here: a hidden Row is never laid out, so its width stays 0
  Item {
    id: measureRow
    visible: false
    readonly property real fullWidth: {
      let width = Math.max(0, measures.count - 1) * root.tabSpacing;
      for (let i = 0; i < measures.count; i++)
        width += measures.itemAt(i)?.implicitWidth ?? 0;
      return width;
    }
    Repeater {
      id: measures
      model: root.pages
      Item {
        required property var modelData
        implicitWidth: root.tabPadding * 2 + root.iconSize + (modelData.tool ? 0 : root.labelSpacing + measureLabel.implicitWidth) + (EditsManager.isUnsaved(modelData.type) ? root.labelSpacing + Widget.px(8) : 0) + (PageWindowManager.isOpen(modelData.type) ? root.labelSpacing + root.iconSize * 0.7 : 0)
        StyledText {
          id: measureLabel
          text: parent.modelData.label
        }
      }
    }
  }

  // An icon button in the pill (the arrows, the edit actions), named in a
  // tooltip when `tooltipText` is set; dimmed while disabled
  component ArrowButton: StyledIconButton {
    kind: "text"
    size: root.controlHeight
    iconSize: root.iconSize * 1.2
    borderRadius: root.innerRadius
    tooltipEdges: Edges.Top
  }

  // A thin divider between groups of controls
  component Divider: StyledSeparator {
    backTone: "page"
    Layout.preferredWidth: Style.dividerWidth
    Layout.preferredHeight: root.controlHeight * 0.6
  }

  RowLayout {
    id: row
    anchors.centerIn: parent
    spacing: root.tabSpacing

    // Back to the page a link was followed from
    Rectangle {
      id: backChip
      visible: root.backPage !== null
      implicitWidth: backContent.implicitWidth + root.tabPadding * 2
      Layout.preferredWidth: backChip.implicitWidth
      Layout.preferredHeight: root.controlHeight
      // Clear of the navigator's rounded left end
      Layout.leftMargin: Widget.spacing
      radius: root.innerRadius
      color: "transparent"
      border.color: Style.borderStrong
      border.width: Style.hairline

      StateLayer {
        hovered: backArea.containsMouse
        pressed: backArea.pressed
      }

      Row {
        id: backContent
        anchors.centerIn: parent
        spacing: root.labelSpacing

        StyledIcon {
          anchors.verticalCenter: parent.verticalCenter
          text: "arrow_back"
          textSize: root.iconSize
          tone: "accent"
        }

        StyledIcon {
          anchors.verticalCenter: parent.verticalCenter
          text: root.backPage?.icon ?? ""
          textSize: root.iconSize
        }
      }

      MouseArea {
        id: backArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ShellManager.followLinkBack()
      }

      LazyLoader {
        active: backArea.containsMouse
        StyledToolTip {
          target: backChip
          text: I18n.tr("Back to {0}", root.backPage?.label ?? "")
          edges: Edges.Top
        }
      }
    }

    ArrowButton {
      iconText: "chevron_left"
      onClicked: root.previous()
    }

    Item {
      Layout.preferredWidth: tabRow.implicitWidth
      Layout.preferredHeight: root.controlHeight

      // itemAt() isn't a notifying read: `count` re-evaluates it once the
      // tabs exist
      readonly property var currentTab: tabs.count > root.currentIndex ? tabs.itemAt(root.currentIndex) : null

      Rectangle {
        id: pill
        x: (parent.currentTab?.x ?? 0) + (parent.currentTab?.divider ?? 0)
        width: parent.currentTab?.tabWidth ?? 0
        height: parent.height
        radius: root.innerRadius
        color: Style.accent
        visible: parent.currentTab !== null

        Glide on x {
          duration: Appearance.animNormal
        }
        Glide on width {
          duration: Appearance.animNormal
        }
      }

      Row {
        id: tabRow
        height: parent.height
        spacing: root.tabSpacing

        Repeater {
          id: tabs
          model: root.pages

          // The tab, after a divider where the tool pages start
          Item {
            id: tab
            required property int index
            required property var modelData
            readonly property bool isCurrent: index === root.currentIndex
            readonly property bool showLabel: !tab.modelData.tool && root.labels !== "icons" && (tab.isCurrent || (root.labels === "auto" && !root.compact))
            readonly property color ink: tab.isCurrent ? root.currentInk : Style.text
            readonly property bool firstTool: tab.modelData.tool === true && tab.index > 0 && root.pages[tab.index - 1]?.tool !== true
            readonly property real divider: tab.firstTool ? root.tabSpacing + Style.dividerWidth : 0
            readonly property real tabWidth: root.tabPadding * 2 + content.implicitWidth

            width: tab.divider + tab.tabWidth
            height: parent.height

            StyledSeparator {
              visible: tab.firstTool
              backTone: "page"
              x: root.tabSpacing / 2 - width
              anchors.verticalCenter: parent.verticalCenter
              width: Style.dividerWidth
              height: root.controlHeight * 0.6
            }

            Item {
              id: tabBox
              x: tab.divider
              width: tab.tabWidth
              height: parent.height

              StateLayer {
                radius: root.innerRadius
                hovered: !tab.isCurrent && tabArea.containsMouse
                pressed: tabArea.pressed
                onAccent: tab.isCurrent
              }

              Row {
                id: content
                anchors.centerIn: parent
                spacing: root.labelSpacing

                StyledIcon {
                  anchors.verticalCenter: parent.verticalCenter
                  text: tab.modelData.icon
                  textSize: root.iconSize
                  fill: tab.isCurrent ? 1 : 0
                  textColor: tab.ink
                }

                StyledLabel {
                  anchors.verticalCenter: parent.verticalCenter
                  text: tab.modelData.label
                  visible: tab.showLabel
                  font.weight: tab.isCurrent ? Style.weightStrong : Style.weightNormal
                  textColor: tab.ink
                }

                UnsavedDot {
                  anchors.verticalCenter: parent.verticalCenter
                  shown: EditsManager.isUnsaved(tab.modelData.type)
                  tone: tab.isCurrent ? "accent" : ""
                }

                // In a window of its own
                StyledIcon {
                  anchors.verticalCenter: parent.verticalCenter
                  visible: PageWindowManager.isOpen(tab.modelData.type)
                  text: "open_in_new"
                  textSize: root.iconSize * 0.7
                  textColor: tab.ink
                }
              }

              MouseArea {
                id: tabArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.select(tab.index)
              }

              LazyLoader {
                active: !tab.showLabel && tabArea.containsMouse
                StyledToolTip {
                  target: tabBox
                  text: tab.modelData.label
                  edges: Edges.Top
                }
              }
            }
          }
        }
      }
    }

    // The current page into a window of its own, between dividers
    RowLayout {
      id: popOut
      visible: root.hasPopOut
      spacing: root.tabSpacing

      Divider {}

      ArrowButton {
        enabled: root.canPopOut
        iconText: "open_in_new"
        tooltipText: I18n.tr("Open in a window")
        onClicked: PageWindowManager.popOut(root.currentType)
      }

      Divider {}
    }

    ArrowButton {
      iconText: "chevron_right"
      onClicked: root.next()
    }

    RowLayout {
      id: editActions
      visible: root.showEditActions
      spacing: root.tabSpacing / 2

      Divider {
        Layout.rightMargin: root.tabSpacing / 2
      }

      ArrowButton {
        iconText: "save"
        iconColor: Style.textAccent
        tooltipText: I18n.tr("Save all unsaved changes")
        onClicked: EditsManager.saveAll()
      }

      ArrowButton {
        iconText: "undo"
        tooltipText: I18n.tr("Discard all unsaved changes")
        onClicked: EditsManager.discardAll()
      }
    }
  }
}
