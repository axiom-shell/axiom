pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls

import qs.config

// A ScrollView with the shell's padding, clipped to itself, and a thin
// scroll bar, asked for, that shows while the content overflows.
// A host of FormRows sets `bleed` to `Style.rowBleed`.
ScrollView {
  id: root

  property int contentPadding: Widget.padding
  property bool showScrollBar: false
  // Room past the content on the left and right, inside the clip, for a
  // row's hover tint. The host sets the view `bleed` further out on both
  // sides (negative margins), so the content stays where it was.
  property int bleed: 0
  // The bar shows while asked for and the content overflows
  readonly property bool scrollBarShown: showScrollBar && contentHeight > availableHeight

  contentWidth: availableWidth
  // Rows scrolled out of view stay inside it, never over what's around it
  clip: true

  topPadding: contentPadding
  bottomPadding: contentPadding
  leftPadding: contentPadding + bleed
  // Room for the bar beside the content while it shows, however little
  // padding the content has
  rightPadding: (showScrollBar ? contentPadding + Math.max(contentPadding, Widget.px(12)) : contentPadding) + bleed

  // A ScrollView's Flickable clips at its padding, so the bleed (in the
  // padding) would be cut: with a bleed the view's own clip (which includes
  // it) is the only one. Content then scrolls into the padding strips, so a
  // bleed host keeps its top and bottom padding at 0 (or the ring's width).
  Binding {
    target: root.contentItem
    property: "clip"
    value: false
    when: root.bleed > 0
  }

  ScrollBar.vertical.policy: ScrollBar.AsNeeded
  ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

  ScrollBar.vertical {
    Glide on opacity {
      duration: Appearance.animNormal
    }

    contentItem: Rectangle {
      implicitWidth: root.showScrollBar ? Widget.px(6) : 0
      radius: width / 2
      color: parent.pressed ? Style.textMuted : Style.textFaint
      visible: root.scrollBarShown

      Glide on opacity {
        duration: Appearance.animNormal
      }
    }

    background: Rectangle {
      implicitWidth: root.showScrollBar ? Widget.px(8) : 0
      color: Style.stateHover
      visible: root.scrollBarShown
      radius: width / 2
    }
  }
}
