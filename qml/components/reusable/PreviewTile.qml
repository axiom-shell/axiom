pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.components.methods

// A clickable tile, a Surface and a Pressable: a picture, template or
// choice. Two looks. With an `icon` or `description` it is a card: the
// icon, the `title` with its tag chip and the description. Otherwise it is a `preview` over the `title` (`previewHeight`
// tall, 0 for none, the content `inset` from the tile's edges, in a box that `previewTone` fills) and under it a
// muted `caption` (wrapping, at most `captionLines`; while set the tile
// reserves all those lines, so tiles in a row stay even; `contentHeight` is
// the height that holds them all, for a host sizing the tile from its preview). A `tag` (a StatusChip in `tagTone`) shows by a card's title or on the preview box's top-left corner (a tile with neither shows none). Titles are names: plain text, never markup. `selected` fills it with the accent container and rings
// it in the accent (an unselected one tints under the pointer); a non-empty
// `disabledReason` ignores clicks and says why: a card greys its content and
// shows the reason under the description (a warning line), a preview tile greys and says it in a tooltip
// on hover. `clicked` on a click or Space/Enter; `menus` makes a right click
// `menuRequested(x, y)` (off, the click is left to what is under the tile). `tabStop: false` leaves the Tab stop
// to a host that moves between tiles itself (ChoiceTiles, which sets `ringed`
// on the tile its keys are on; `pressed` shows it pressed for a host's own press area over it). `marked` puts an UnsavedDot after the title
// (unsaved edits); `dimmed` greys the content like a disabled tile does and
// still takes clicks (an entry that does nothing yet). `outward` puts an
// arrow_outward icon after a card's title and tag (a card that follows a link
// off the page); the preview look draws nothing for it. `titleIcon` is the
// preview look's icon before its title (a card draws `icon` there).
Surface {
  id: root

  // -- Public API --
  property string title: ""
  property string icon: ""
  // The preview look's icon before the title ("" none)
  property string titleIcon: ""
  property string description: ""
  property string tag: ""
  // The preview look's muted line under the title, and how many lines it
  // reserves and shows at most (elided after)
  property string caption: ""
  property int captionLines: 2
  // StatusChip's tone for the tag
  property string tagTone: "accent"
  property bool selected: false
  // Unsaved edits: a dot after the title
  property bool marked: false
  // Content greyed, clicks still taken
  property bool dimmed: false
  // Follows a link off the page: an arrow_outward icon after a card's title
  property bool outward: false
  property string disabledReason: ""
  // A Component drawn over the title, made once from the build queue (a
  // StreamedLoader with `always`; it fades in in place, never rising) with `previewProperties` (its root declares
  // them as `required property`s) and kept up to date in place: only a
  // property that differs is set, so handing equal ones again redraws nothing
  property Component preview: null
  property var previewProperties: ({})
  property real previewHeight: Widget.px(36)
  // The preview look's margin around its content
  property real inset: Widget.smallPadding / 2
  // The preview look's box gets this Surface tone's fill, a frame ("" none)
  property string previewTone: ""
  // The Tab stop and the keyboard ring (a host that owns the keys: `ringed`)
  property bool tabStop: true
  property bool ringed: false
  // Shown pressed by a host's own press area over the tile (EntryHome's drag area); its own press shows anyway
  property bool pressed: false
  // A right click asks for a menu (`menuRequested`)
  property bool menus: false
  // The height its content needs (a host may stretch it with `height`)
  readonly property bool card: root.icon !== "" || root.description !== ""
  readonly property bool disabled: root.disabledReason !== ""
  // On the selected tile's accent container an accent chip would vanish
  readonly property string _tagTone: root.selected && root.tagTone === "accent" ? "neutral" : root.tagTone
  readonly property bool _faded: root.disabled || root.dimmed
  // The room the caption reserves (its lines, while it is set)
  readonly property real captionRoom: root.caption === "" ? 0 : root.captionLines * captionMetrics.lineSpacing
  readonly property real contentHeight: root.card ? cardRow.implicitHeight + Widget.padding * 2 : (root.previewHeight > 0 ? root.previewHeight + root.inset * 2 : 0) + Widget.height + root.captionRoom

  signal clicked
  signal menuRequested(real x, real y)

  // -- Implementation --
  implicitHeight: root.contentHeight
  tone: root.selected ? "accentContainer" : "surface"
  outlined: true
  border.width: root.selected ? Style.focusWidth : hover.hovered && !root.disabled ? Style.hairline : 0
  border.color: root.selected ? Style.accent : Style.borderSubtle

  Pressable {
    id: press
    enabled: !root.disabled
    tabStop: root.tabStop
    tinted: false
    acceptedButtons: root.menus ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton
    onClicked: root.clicked()
    onMenuRequested: (x, y) => root.menuRequested(x, y)
  }

  StateLayer {
    visible: !root.selected
    hovered: hover.hovered && !root.disabled
    pressed: press.pressed || root.pressed
  }

  FocusRing {
    shown: root.ringed
  }

  FontMetrics {
    id: captionMetrics
    font.family: Appearance.fontFamily
    font.pixelSize: Style.typeCaption
  }

  // The card look
  RowLayout {
    id: cardRow
    visible: root.card
    anchors.fill: parent
    anchors.margins: Widget.padding
    spacing: Widget.padding

    StyledIcon {
      Layout.alignment: Qt.AlignTop
      opacity: root._faded ? Style.opacityDisabled : 1
      visible: root.icon !== ""
      text: root.icon
      size: "lg"
      tone: root.selected ? "accent" : ""
    }

    ColumnLayout {
      Layout.fillWidth: true
      // At the top when the tile is stretched taller than its text
      Layout.alignment: Qt.AlignTop
      spacing: Widget.spacing / 2

      RowLayout {
        spacing: Widget.spacing
        opacity: root._faded ? Style.opacityDisabled : 1

        StyledLabel {
          text: root.title
          textFormat: Text.PlainText
          role: "label"
        }

        UnsavedDot {
          objectName: "unsavedDot"
          Layout.alignment: Qt.AlignVCenter
          shown: root.marked
        }

        StatusChip {
          visible: root.tag !== ""
          text: root.tag
          tone: root._tagTone
        }

        StyledIcon {
          objectName: "outwardIcon"
          Layout.alignment: Qt.AlignVCenter
          visible: root.outward
          text: "arrow_outward"
          tone: "muted"
        }
      }

      StyledText {
        Layout.fillWidth: true
        visible: root.description !== ""
        text: root.description
        role: "caption"
        tone: "muted"
        opacity: root._faded ? Style.opacityDisabled : 1
      }

      // Why it can't be picked, not greyed
      RowLayout {
        objectName: "disabledReason"
        Layout.fillWidth: true
        visible: root.card && root.disabled
        spacing: Widget.spacing / 2

        StyledIcon {
          Layout.alignment: Qt.AlignTop
          text: "block"
          tone: "warning"
        }

        StyledText {
          Layout.fillWidth: true
          text: root.disabledReason
          role: "caption"
          tone: "warning"
        }
      }
    }
  }

  // The preview-over-title look
  Item {
    id: content
    visible: !root.card
    anchors.fill: parent
    anchors.margins: root.inset
    opacity: root._faded ? Style.opacityDisabled : 1

    Glide on opacity {}

    // The preview sits in a box, which `previewTone` fills (a frame)
    Item {
      readonly property var inkScope: root.previewTone !== "" ? Style.inkOf(root.previewTone) : root.ink

      visible: root.previewHeight > 0
      anchors.top: parent.top
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.topMargin: root.previewTone !== "" ? 0 : Widget.smallPadding / 2
      height: root.previewHeight

      Surface {
        objectName: "previewFrame"
        anchors.fill: parent
        visible: root.previewTone !== ""
        tone: root.previewTone !== "" ? root.previewTone : "page"
        radius: Style.concentric(root.radius, root.inset)
      }

      StreamedLoader {
        id: slot

        always: true
        rise: false
        label: "preview tile"
        wanted: root.previewHeight > 0 && root.preview !== null
        anchors.fill: parent
        clip: true

        sourceComponent: Item {
          id: holder
          property Item made: null

          function make() {
            if (holder.made)
              holder.made.destroy();
            holder.made = root.preview ? root.preview.createObject(holder, root.previewProperties) : null;
            if (holder.made)
              holder.made.anchors.fill = holder;
          }

          function set() {
            if (!holder.made)
              return;
            for (const key in root.previewProperties)
              if (!Utils.deepEqual(holder.made[key], root.previewProperties[key]))
                holder.made[key] = root.previewProperties[key];
          }

          Component.onCompleted: holder.make()

          Connections {
            target: root
            function onPreviewChanged() {
              holder.make();
            }
            function onPreviewPropertiesChanged() {
              holder.set();
            }
          }
        }
      }

      StatusChip {
        objectName: "previewTag"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: Style.space1
        visible: root.tag !== ""
        text: root.tag
        tone: root._tagTone
      }

      // The preview takes no pointer input: the tile stays hovered and clickable over it
      // not Pressable: takes only the hover, so the preview never gets it; clicks and the wheel pass to the tile
      MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        cursorShape: root.disabled ? Qt.ArrowCursor : Qt.PointingHandCursor
      }
    }

    StyledLabel {
      id: previewTitle
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      anchors.leftMargin: titleMark.visible ? titleMark.width + Widget.spacing / 2 : 0
      anchors.bottomMargin: root.captionRoom
      height: Widget.height - Widget.smallPadding
      textFormat: Text.PlainText
      horizontalAlignment: Text.AlignHCenter
      verticalAlignment: Text.AlignVCenter
      role: "label"
      overflow: "line"
      text: root.title
      textColor: root.selected ? Style.inkAccentContainer.text : Style.inkSurface.text
    }

    // Before the title's text, the pair centred in the tile
    StyledIcon {
      id: titleMark
      anchors.verticalCenter: previewTitle.verticalCenter
      x: previewTitle.x - width - Widget.spacing / 2 + (previewTitle.width - Math.min(previewTitle.width, previewTitle.implicitWidth)) / 2
      visible: root.titleIcon !== ""
      text: root.titleIcon
    }

    // After the centred title's text, never past the tile
    UnsavedDot {
      objectName: "unsavedDot"
      anchors.verticalCenter: previewTitle.verticalCenter
      x: Math.min(content.width - width, previewTitle.x + (previewTitle.width + previewTitle.implicitWidth) / 2 + Style.space1)
      shown: root.marked
    }

    StyledText {
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      height: root.captionRoom
      visible: root.caption !== ""
      horizontalAlignment: Text.AlignHCenter
      verticalAlignment: Text.AlignTop
      role: "caption"
      overflow: "wrap"
      maxLines: root.captionLines
      textFormat: Text.PlainText
      text: root.caption
      textColor: root.selected ? Style.inkAccentContainer.muted : Style.inkSurface.muted
    }
  }

  HoverHandler {
    id: hover
  }

  LazyLoader {
    active: hover.hovered && root.disabled && !root.card
    StyledToolTip {
      target: root
      text: root.disabledReason
    }
  }
}
