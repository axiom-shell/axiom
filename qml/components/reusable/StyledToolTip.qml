pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.config
import qs.services.compositor
import qs.services.ui

// Hover tooltip in a popup window of its own, so it isn't clipped by the
// small layer windows (bars, popouts) buttons live in. Appears after a
// short delay once created; create it only while hovered, e.g.
//   LazyLoader { active: area.containsMouse && tip !== ""; StyledToolTip { target: button; text: tip } }
// Buttons take `tooltipText`; a bar widget's tooltip is a BarToolTip. It stays
// in `reusable/` though it reads services (blur, capture freeze): the buttons
// here use it.
PopupWindow {
  id: root

  required property Item target
  property string text: ""
  // Side of the target to show on
  property int edges: Edges.Bottom
  // Wraps longer text (a help text); 0 keeps it on one line
  property real maxWidth: 0
  // The text is rich text (a script's markup, its line breaks already
  // <br>); else it's drawn as Text reads it (AutoText)
  property bool rich: false

  property bool _delayed: false

  visible: root._delayed && root.text !== "" && !SurfaceManager.popupsHidden
  color: "transparent"
  implicitWidth: box.implicitWidth
  implicitHeight: box.implicitHeight

  anchor.item: root.target
  anchor.edges: root.edges
  anchor.gravity: root.edges
  anchor.margins.top: root.edges === Edges.Bottom ? Widget.spacing : 0
  anchor.margins.bottom: root.edges === Edges.Top ? Widget.spacing : 0
  anchor.margins.left: root.edges === Edges.Right ? Widget.spacing : 0
  anchor.margins.right: root.edges === Edges.Left ? Widget.spacing : 0

  Timer {
    interval: 500
    running: true
    onTriggered: root._delayed = true
  }

  // Where the compositor blurs only what a window asks: the box, as
  // Hyprland blurs layers' popups
  // (attached only there: attached at all, it claims the window's blur, and
  // Hyprland's layer rules no longer blur it)
  Component.onCompleted: if (CompositorManager.supports.blurRegion === true)
    BackgroundEffect.blurRegion = Qt.binding(() => BlurManager.regionsOn(root.screen) ? boxBlur : null)
  BoxBlurRegion {
    id: boxBlur
    target: box
    opacity: box.opacity
  }

  Surface {
    id: box
    anchors.fill: parent
    implicitWidth: label.width + Widget.padding * 2
    implicitHeight: label.height + Widget.spacing * 2
    tone: "raised"
    outlined: true
    // Fades in as the window appears
    opacity: root.visible ? 1 : 0

    Glide on opacity {}

    StyledLabel {
      id: label
      anchors.centerIn: parent
      // Wrapped at `maxWidth`, when set
      width: root.maxWidth > 0 ? Math.min(implicitWidth, root.maxWidth) : implicitWidth
      role: "caption"
      overflow: root.maxWidth > 0 ? "wrap" : "none"
      textFormat: root.rich ? Text.RichText : Text.AutoText
      text: root.text
    }
  }
}
