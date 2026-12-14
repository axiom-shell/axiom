pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.components.methods
import qs.components.methods.windowrules
import qs.components.reusable

// What a window rule does, drawn at a tile's size: a mini screen with the
// window where WindowRuleSchematic.place puts it (solid when the rule sets
// its size and spot, a dashed stand-in when the compositor chooses, a dashed
// ghost while the layout does), the rule's icon in it and, under the screen,
// one small icon per effect (greyed while it doesn't apply here, a "+n" for
// those that don't fit). The top band stays clear for the tile's tag.
// Nothing is live and it takes no input (the tile takes the click).
Item {
  id: root

  // WindowRuleSchematic.effectsOn's entries; null while they aren't known (the screen alone)
  property var effects: null
  // The rule's own icon, drawn in the window
  property string icon: ""
  // The screen drawn, { width, height } px
  required property var screenSize

  // The band the tile's tag sits in, kept clear
  readonly property real tagRoom: Widget.smallHeight + 2 * Style.space1
  readonly property real _fitScale: WorkspaceGeometry.fitScale(root.width, root.height - root.tagRoom - Style.iconXs - Style.space1, root.screenSize.width, root.screenSize.height, 0, 1, 1)
  readonly property var _place: root.effects ? WindowRuleSchematic.place(root.effects, root.screenSize) : null
  // The effects through a string: a keystroke that leaves them equal rebuilds no icon
  readonly property string _effectsKey: JSON.stringify(root.effects ?? [])
  // As many icons as fit before the "+n"
  readonly property int _shownCount: {
    const count = (root.effects ?? []).length;
    const cell = Style.iconXs + Style.space1;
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

    Item {
      objectName: "standIn"
      visible: root._place?.mode === "floating" && !(root._place.sized && root._place.placed)
      anchors.fill: parent

      Rectangle {
        anchors.fill: parent
        color: Style.accentContainer
        opacity: Style.opacityDisabled
        radius: Style.radiusMin
      }

      DashedOutline {
        anchors.fill: parent
        ink: Style.accent
        radius: Style.radiusMin
      }
    }

    DashedOutline {
      objectName: "ghost"
      visible: root._place?.mode === "tiled"
      anchors.fill: parent
      ink: Style.borderStrong
      radius: Style.radiusMin
    }

    StyledIcon {
      visible: win.width >= 2 * Style.iconSm && win.height >= 2 * Style.iconSm
      anchors.centerIn: parent
      text: root.icon
      size: "sm"
      tone: root._place?.mode === "tiled" ? "muted" : "accent"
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
        // A cell of exactly iconXs, so the row's room is the spec's
        width: Style.iconXs
        height: Style.iconXs
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: WindowRuleSchematic.effectIcon(modelData)
        size: "xs"
        tone: "muted"
        opacity: modelData.applies ? 1 : Style.opacityDisabled
      }
    }
  }

  StyledText {
    id: more

    objectName: "more"
    visible: root._place !== null && root._shownCount < (root.effects ?? []).length
    x: screen.x + root._shownCount * (Style.iconXs + Style.space1)
    y: screen.y + screen.height + Style.space1
    height: Style.iconXs
    verticalAlignment: Text.AlignVCenter
    role: "caption"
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
