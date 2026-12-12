pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.components.reusable
import qs.config

// Title row of a TitledCard, with Save and Discard (shown while `dirty`,
// Discard only with `canReset`) buttons for whichever service owns the panel's pending edits. Items
// placed inside sit just after the title (`leadingTools` sit before the icon,
// `trailingTools` at the right, before the buttons). The title elides and the buttons
// drop to icons when the row is too narrow. The buttons take room only while they show.
// `extrasRoom` is the room the extras have before the title elides. The count
// and the ? sit centred on the title's capitals.
Item {
  id: root
  property string title
  // An accent icon before the title (md; lg with `iconSize`), and a count
  // after it (hidden below 0)
  property string icon: ""
  property string iconSize: "md"
  property int count: -1
  property bool dirty: false
  // Hide both buttons for panels with nothing to save
  property bool showActions: true
  // Save stays visible while dirty but is disabled when false
  property bool canSave: true
  // Discard shows while dirty only when true (SaveResetActions.canReset)
  property bool canReset: true
  property string saveLabel: I18n.tr("Save")
  // What the panel is for, shown on hovering a "?" after the title
  property string help: ""
  // Controls before the icon (a Back button, a switcher)
  property alias leadingTools: leadingToolsRow.data
  // Controls beside the title
  default property alias extras: extrasRow.data
  // Controls at the right, just before Save and Discard
  property alias trailingTools: trailingToolsRow.data

  signal save
  signal reset

  // The row's parts but the extras and Save/Discard, at the widths it lays them, and every gap it lays: what `compact` and `extrasRoom` both count
  readonly property real _partsWidth: (leadingToolsRow.visible ? Math.ceil(leadingToolsRow.implicitWidth) : 0) + (root.icon !== "" ? Math.ceil(titleIcon.implicitWidth) : 0) + Math.ceil(titleText.implicitWidth) + (countText.visible ? Math.ceil(countText.implicitWidth) : 0) + (helpIcon.visible ? Math.ceil(helpIcon.implicitWidth) : 0) + (trailingToolsRow.visible ? Math.ceil(trailingToolsRow.implicitWidth) : 0) + headerRow.spacing * (1 + (leadingToolsRow.visible ? 1 : 0) + (root.icon !== "" ? 1 : 0) + (countText.visible ? 1 : 0) + (helpIcon.visible ? 1 : 0) + (extrasRow.visible ? 1 : 0) + (trailingToolsRow.visible ? 1 : 0) + (root.showActions && (actions.shown || !trailingToolsRow.visible) ? 1 : 0))
  // The width the extras can take without the title or any other part going under its preferred width (Save/Discard at `fullWidth`, a label measure), never under 0
  readonly property real extrasRoom: Math.max(0, root.width - root._partsWidth - (root.showActions && actions.shown ? actions.fullWidth : 0))
  // The title's capitals' middle, from the row's top: the count and ? centre on it
  readonly property real _titleMiddle: titleText.y + titleText.figureMiddle

  Layout.fillWidth: true
  Layout.preferredHeight: Math.max(Widget.height + Widget.padding, headerRow.implicitHeight)

  RowLayout {
    id: headerRow
    anchors.fill: parent
    spacing: Widget.spacing

    RowLayout {
      id: leadingToolsRow
      visible: children.length > 0
      spacing: Widget.spacing / 2
    }

    StyledIcon {
      id: titleIcon
      visible: root.icon !== ""
      text: root.icon
      size: root.iconSize
      tone: "accent"
    }

    StyledLabel {
      id: titleText
      Layout.fillWidth: true
      // Shrinks to elide, but doesn't push the extras away from it. In
      // whole pixels: the layout rounds a width it grows down, and a title
      // a fraction short elides its last letters
      Layout.preferredWidth: Math.ceil(implicitWidth)
      Layout.maximumWidth: Math.ceil(implicitWidth)
      role: "headline"
      text: root.title

      HoverHandler {
        id: titleHover
      }
    }

    // The whole title, while the row is too narrow for it
    TruncationTip {
      target: titleText
      text: root.title
      hovered: titleHover.hovered
      maxWidth: Widget.textPx(320)
    }

    StyledLabel {
      id: countText
      Layout.alignment: Qt.AlignTop
      Layout.topMargin: Math.round(root._titleMiddle - countText.figureMiddle)
      visible: root.count >= 0
      role: "caption"
      tone: "muted"
      text: String(root.count)
    }

    // `help`: a "?" telling it on hover
    TipIcon {
      id: helpIcon
      Layout.alignment: Qt.AlignTop
      Layout.topMargin: Math.round(root._titleMiddle - helpIcon.height / 2)
      visible: root.help !== ""
      text: "help"
      size: "sm"
      tip: root.help
      tipWidth: Widget.textPx(320)
      tone: helpIcon.hovered ? "accent" : "muted"
    }

    RowLayout {
      id: extrasRow
      visible: children.length > 0
      spacing: Widget.spacing / 2
    }

    Item {
      Layout.fillWidth: true
    }

    RowLayout {
      id: trailingToolsRow
      visible: children.length > 0
      // The gap before the empty slot taken back (a negative margin on the
      // slot itself is clamped to nothing), only while the slot shows
      Layout.rightMargin: root.showActions && !actions.shown ? -Widget.spacing : 0
      spacing: Widget.spacing / 2
    }

    // As wide as the buttons showing (0 while hidden), so the tools at the right move left when they
    // show and back when they hide. Never hidden on that width: its buttons
    // would read hidden and it would stay so
    Item {
      id: actionsSlot
      visible: root.showActions
      Layout.preferredWidth: actions.implicitWidth
      Layout.preferredHeight: actions.implicitHeight
      implicitWidth: actions.implicitWidth

      SaveResetActions {
        id: actions
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        dirty: root.dirty
        canSave: root.canSave
        canReset: root.canReset
        saveLabel: root.saveLabel
        compact: root.width < root._partsWidth + (extrasRow.visible ? extrasRow.implicitWidth : 0) + fullWidth
        onSave: root.save()
        onReset: root.reset()
      }
    }
  }
}
