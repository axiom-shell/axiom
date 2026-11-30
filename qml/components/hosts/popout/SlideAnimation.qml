pragma ComponentBehavior: Bound
import QtQuick
import qs.config

// Reusable slide animation container
// Supports sliding from any direction, or fading in place (`fade`)
Item {
  id: root

  property bool active: false

  // Direction flags (only one should be true)
  property bool slideFromRight: false
  property bool slideFromLeft: false
  property bool slideFromTop: false
  property bool slideFromBottom: false

  property int animationDuration: Appearance.animNormal
  // Fades in and out where it sits instead of sliding
  property bool fade: false
  // How far it has faded in
  readonly property real shownOpacity: contentWrapper.opacity

  default property alias content: contentArea.children

  // Room past its bounds where its content may still draw (a shadow), on
  // every side except the one it slides in from: only that side
  // is cut, hiding the content until it has slid out, which also keeps
  // the shadow off the bar the surface grows from
  property real overflow: 0
  // At least this much room past its start or end side beside its slide
  // (left and right when it slides up or down, top and bottom when it
  // slides sideways): a copy's wall standing on that edge, whose
  // anti-aliased fringe lies past it (AttachedSurface)
  property real startOverflow: 0
  property real endOverflow: 0
  // Where the content is, from its place, as it slides (the blur window
  // draws a copy there, see BlurShape)
  readonly property real slideX: contentWrapper.slideX
  readonly property real slideY: contentWrapper.slideY
  readonly property bool _sideways: root.slideFromLeft || root.slideFromRight
  readonly property real _left: root.slideFromLeft ? 0 : Math.max(root.overflow, root._sideways ? 0 : root.startOverflow)
  readonly property real _top: root.slideFromTop ? 0 : Math.max(root.overflow, root._sideways ? root.startOverflow : 0)
  readonly property real _right: root.slideFromRight ? 0 : Math.max(root.overflow, root._sideways ? 0 : root.endOverflow)
  readonly property real _bottom: root.slideFromBottom ? 0 : Math.max(root.overflow, root._sideways ? root.endOverflow : 0)

  Item {
    id: clipper
    clip: true
    x: -root._left
    y: -root._top
    width: root.width + root._left + root._right
    height: root.height + root._top + root._bottom

    Item {
      id: contentWrapper
      width: root.width
      height: root.height
      // Where it slides, from its place in the root
      property real slideX: 0
      property real slideY: 0
      x: root._left + slideX
      y: root._top + slideY

      readonly property real hiddenX: {
        if (root.fade)
          return 0;
        if (root.slideFromRight)
          return root.width;
        if (root.slideFromLeft)
          return -root.width;
        return 0;
      }

      readonly property real hiddenY: {
        if (root.fade)
          return 0;
        if (root.slideFromBottom)
          return root.height;
        if (root.slideFromTop)
          return -root.height;
        return 0;
      }

      states: [
        State {
          name: "visible"
          when: root.active
          PropertyChanges {
            contentWrapper.slideX: 0
            contentWrapper.slideY: 0
            contentWrapper.opacity: 1
          }
        },
        State {
          name: "hidden"
          when: !root.active
          PropertyChanges {
            contentWrapper.slideX: contentWrapper.hiddenX
            contentWrapper.slideY: contentWrapper.hiddenY
            contentWrapper.opacity: root.fade ? 0 : 1
          }
        }
      ]

      transitions: Transition {
        // Between shown and hidden only: entering the first state as it is made
        // (from the base state "") is instant, so a surface made hidden and shown
        // at once slides in from its hidden place. Only the states set where it
        // slides (slideX, slideY) and its opacity, bound, so while hidden the
        // content follows its size.
        from: "visible,hidden"
        to: "visible,hidden"
        NumberAnimation {
          properties: "slideX,slideY,opacity"
          duration: root.animationDuration
          easing.type: Appearance.easing
        }
      }

      Item {
        id: contentArea
        anchors.fill: parent
      }
    }
  }
}
