pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.components.methods
import qs.components.methods.windowrules
import qs.components.reusable

// What a window rule does, drawn at a tile's size: a mini screen with the
// window where WindowRuleSchematic.place puts it (solid when the rule sets
// its size and spot, a dashed stand-in when the compositor chooses, a dashed
// ghost while the layout does), one emblem centred on it
// (WindowRuleSchematic.emblem: the effect that says most, with its value) and,
// under the screen, one icon per effect (greyed while it doesn't apply here, a
// "+n" for those that don't fit). The top band stays clear for the tile's tag.
// Nothing is live and it takes no input (the tile takes the click).
Item {
  id: root

  // WindowRuleSchematic.effectsOn's entries; null while they aren't known (the screen alone)
  property var effects: null
  // WindowRuleSchematic.emblem's { key, icon, text, applies }, drawn large on the screen; null none
  property var emblem: null
  // The screen drawn, { width, height } px
  required property var screenSize

  // The band the tile's tag sits in, kept clear
  readonly property real tagRoom: Widget.smallHeight + 2 * Style.space1
  // The effects row's height: the icons' size, or the +n label's line when taller (it is at every text size)
  readonly property real _rowHeight: Math.max(Style.iconSm, Math.ceil(moreMetrics.height))
  readonly property real _fitScale: WorkspaceGeometry.fitScale(root.width, root.height - root.tagRoom - root._rowHeight - Style.space1, root.screenSize.width, root.screenSize.height, 0, 1, 1)
  readonly property var _place: root.effects ? WindowRuleSchematic.place(root.effects, root.screenSize) : null
  // The effects through a string: a keystroke that leaves them equal rebuilds no icon
  readonly property string _effectsKey: JSON.stringify(root.effects ?? [])
  // As many icons as fit before the "+n"
  readonly property int _shownCount: {
    const count = (root.effects ?? []).length;
    const cell = Style.iconSm + Style.space1;
    return count * cell - Style.space1 <= screen.width ? count : Math.max(0, Math.floor((screen.width - moreMetrics.width) / cell));
  }

  function _moreText(count) {
    return I18n.tr("+{0}", count);
  }

  enabled: false

  Rectangle {
    id: screen

    objectName: "screen"
    x: (root.width - screen.width) / 2
    y: root.tagRoom
    width: root.screenSize.width * root._fitScale
    height: root.screenSize.height * root._fitScale
    color: Style.surfaceSunken
    border.color: Style.borderStrong
    border.width: Style.hairline
    radius: Style.radiusInner
  }

  Item {
    id: win

    visible: root._place !== null
    x: screen.x + (root._place?.x ?? 0) * screen.width
    y: screen.y + (root._place?.y ?? 0) * screen.height
    width: (root._place?.width ?? 0) * screen.width
    height: (root._place?.height ?? 0) * screen.height

    Rectangle {
      objectName: "window"
      visible: !!(root._place?.sized && root._place?.placed)
      anchors.fill: parent
      color: Style.accentContainer
      border.color: Style.accent
      border.width: Style.hairline
      radius: Style.radiusMin
    }

    Rectangle {
      id: standIn
      objectName: "standIn"
      visible: root._place?.mode === "floating" && !(root._place.sized && root._place.placed)
      anchors.fill: parent
      color: Style.accentContainer
      opacity: Style.opacityDisabled
      radius: Style.radiusMin
    }

    DashedOutline {
      objectName: "outline"
      visible: root._place?.mode === "tiled" || standIn.visible
      anchors.fill: parent
      ink: root._place?.mode === "tiled" ? Style.borderStrong : Style.accent
      radius: Style.radiusMin
    }
  }

  Column {
    objectName: "emblem"
    visible: root.emblem !== null && root._place !== null
    anchors.centerIn: screen
    spacing: 0
    opacity: root.emblem?.applies === false ? Style.opacityDisabled : 1

    StyledIcon {
      anchors.horizontalCenter: parent.horizontalCenter
      text: root.emblem?.icon ?? ""
      size: "lg"
      tone: root._place?.mode === "tiled" ? "text" : "accent"
    }

    StyledText {
      objectName: "emblemText"
      visible: (root.emblem?.text ?? "") !== ""
      anchors.horizontalCenter: parent.horizontalCenter
      width: Math.min(implicitWidth, screen.width - 2 * Style.space2)
      role: "label"
      tone: root._place?.mode === "tiled" ? "text" : "accent"
      text: root.emblem?.text ?? ""
    }
  }

  Row {
    x: screen.x
    y: screen.y + screen.height + Style.space1
    spacing: Style.space1
    visible: root._place !== null

    Repeater {
      model: JSON.parse(root._effectsKey).slice(0, root._shownCount)

      StyledIcon {
        required property var modelData

        objectName: "effect"
        // A cell of exactly iconSm across, one row tall: the row's room is the spec's
        width: Style.iconSm
        height: root._rowHeight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: WindowRuleSchematic.effectIcon(modelData)
        size: "sm"
        tone: "muted"
        opacity: modelData.applies ? 1 : Style.opacityDisabled
      }
    }
  }

  StyledText {
    id: more

    objectName: "more"
    visible: root._place !== null && root._shownCount < (root.effects ?? []).length
    x: screen.x + root._shownCount * (Style.iconSm + Style.space1)
    y: screen.y + screen.height + Style.space1
    height: root._rowHeight
    verticalAlignment: Text.AlignVCenter
    role: "label"
    tone: "muted"
    text: root._moreText((root.effects ?? []).length - root._shownCount)
  }

  // The widest the "+n" gets, for the room it keeps
  TextMetrics {
    id: moreMetrics

    font: more.font
    text: root._moreText((root.effects ?? []).length)
  }
}
