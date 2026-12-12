pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

import qs.config

// A screen layout's background (ScreenLayoutView's, and what the layouts
// editor's canvas draws behind a screen's grid): a colour or the
// wallpaper, blurred, under a black veil at the layout's Dim. It fills
// what holds it; WallpaperView decodes at that size.
Item {
  id: root

  // "wallpaper" | "color"
  property string source: "wallpaper"
  // The colour shown when `source` is "color"
  property color color: "transparent"
  // The wallpaper's URL, when `source` is "wallpaper"
  property string wallpaper: ""
  // Whether the wallpaper is blurred, and how much (0-1)
  property bool blur: false
  property real blurAmount: 0
  // The black veil over it (0-1)
  property real dim: 0

  Rectangle {
    anchors.fill: parent
    color: root.source === "color" ? root.color : Style.surfacePage
  }

  // With the same transitions as the wallpaper window, when the
  // wallpaper changes while it shows (a light/dark switch while locked)
  WallpaperView {
    anchors.fill: parent
    visible: root.source === "wallpaper"
    source: visible ? root.wallpaper : ""
    layer.enabled: root.blur // style-exempt: no text
    layer.effect: MultiEffect { // style-exempt: no text
      blurEnabled: true
      blur: root.blurAmount
      blurMax: 64
      autoPaddingEnabled: false
    }
  }

  Rectangle {
    anchors.fill: parent
    color: "black" // style-exempt: the layout's backdrop dim, a black veil at its Dim %
    opacity: root.dim
  }
}
