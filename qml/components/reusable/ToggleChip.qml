pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.methods

// A multi-select filter chip: a pill with a word, outlined with no fill of its
// own on the surface it sits on while off, and in the accent container with no
// outline and a leading check while on (the state is never the colour alone),
// then its own icon (`iconText`) if any. A tap, or Space or Enter on its Tab
// stop, is `toggled`; the page owns `checked`, so a binding on it survives.
Surface {
  id: root

  // -- Public API --
  property string text: ""
  property bool checked: false
  // A Material Symbols name drawn before the label
  property string iconText: ""

  signal toggled

  // -- Implementation --
  tone: {
    if (root.checked)
      return "accentContainer";
    const host = InkHost.find(root.parent);
    return host && host.tone ? host.tone : "surface";
  }
  color: root.checked ? Style.accentContainer : "transparent"
  outlined: !root.checked
  border.color: Style.borderStrong
  radius: height / 2
  implicitWidth: Math.ceil(content.implicitWidth) + Widget.padding * 2
  implicitHeight: Math.max(Widget.smallHeight, Math.ceil(label.implicitHeight) + Widget.px(2))
  Layout.alignment: Qt.AlignVCenter

  Pressable {
    onClicked: root.toggled()
  }

  RowLayout {
    id: content
    anchors.centerIn: parent
    spacing: Widget.spacing / 2

    StyledIcon {
      visible: root.checked
      text: "check"
      size: "xs"
    }

    StyledIcon {
      visible: root.iconText !== ""
      text: root.iconText
      size: "xs"
    }

    StyledLabel {
      id: label
      text: root.text
      role: "label"
      tone: root.checked ? "" : "muted"
      overflow: "none"
    }
  }
}
