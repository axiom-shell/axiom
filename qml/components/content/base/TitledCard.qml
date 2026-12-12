pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.reusable

// A titled, scrolling panel card (settings, theme, bar editor panels):
// header with optional Save/Discard, divider (unless `rule` is off), optional
// fixed extras (e.g. a tab strip), then the scrolling body that children go
// into, then an optional `footer`: a fixed row under the body.
Card {
  id: root

  property alias title: header.title
  // An accent icon before the title
  property alias headerIcon: header.icon
  property alias dirty: header.dirty
  property alias showActions: header.showActions
  property alias canSave: header.canSave
  property alias canReset: header.canReset
  // The header's count (-1 hides it) and its ⓘ tooltip
  property alias count: header.count
  property alias help: header.help
  // Controls just after the title, within `titleExtrasRoom` (`headerExtras`
  // is the row under the line)
  property alias titleExtras: header.extras
  readonly property alias titleExtrasRoom: header.extrasRoom
  property alias saveLabel: header.saveLabel
  // Controls at the header's left, before the icon (a Back button)
  property alias headerLeadingTools: header.leadingTools
  // Controls at the header's right, before Save and Discard (an Undo/Redo
  // pair)
  property alias headerTools: header.trailingTools
  // Fixed content between the divider and the scrolling body
  property alias headerExtras: extras.data
  // The footer is a fixed row under the scrolling body (a ToolPane's): nothing
  // in it and it takes no room
  property alias footer: footerColumn.data
  // The scrolling body's height (set by the layout, not by what's in it):
  // a body holding one tall work surface sizes it from this
  readonly property alias bodyHeight: scroll.availableHeight
  // The most height the extras can take: the room under the header with the
  // body at none (the extras' gaps and a shown footer taken off)
  readonly property real extrasMaxHeight: Math.max(0, column.height - header.height - (root.rule ? headerRule.height + Widget.spacing : 0) - Widget.spacing * 3 - (footerColumn.visible ? footerColumn.height + Widget.spacing : 0))
  // Hides the extras with their space (hiding only what's inside can
  // leave the column its old height)
  property bool showExtras: true
  // The line under the header; off, the extras or the body follow the header
  // directly
  property bool rule: true
  property alias contentSpacing: scroll.spacing
  // The body's scroll bar and its lane; off for a body that never scrolls
  property alias showScrollBar: scroll.showScrollBar
  // Children go into the scrolling body (Card's own `content` holds this
  // file's column)
  default property alias bodyContent: scroll.content
  // Remembers where the body was scrolled to under this key (ScrollMemory),
  // so it comes back there when the overlay reopens; empty keeps nothing
  property alias scrollKey: scrollMemory.key

  // Extras with nothing showing take no gaps
  readonly property bool _extrasShown: extras.visible && extras.implicitHeight > 0

  signal save
  signal reset

  // Scrolls the body so `item` (one of its descendants) sits at the top,
  // or in the middle with `center`, as near as the body's length allows
  function scrollTo(item, center) {
    scrollMemory.cancel();
    // Lays out rows built or shown this frame before measuring
    scroll.body.ensurePolished();
    const top = item.mapToItem(scroll.body, 0, 0).y - (center === true ? Math.max(0, (scroll.availableHeight - item.height) / 2) : 0);
    scrollAnimation.to = Math.max(0, Math.min(top, scroll.contentHeight - scroll.availableHeight));
    scrollAnimation.restart();
  }

  ScrollMemory {
    id: scrollMemory
    flickable: scroll.flickable as Flickable
  }

  NumberAnimation {
    id: scrollAnimation
    target: scroll.flickable
    property: "contentY"
    duration: Appearance.animNormal
    easing.type: Appearance.easing
  }

  // Hidden by Card while its compactContent shows
  ColumnLayout {
    id: column
    anchors.fill: parent
    anchors.margins: Widget.padding
    spacing: 0

    CardHeader {
      id: header
      onSave: root.save()
      onReset: root.reset()
    }

    StyledSeparator {
      id: headerRule
      objectName: "headerRule"
      visible: root.rule
      Layout.fillWidth: true
      Layout.topMargin: Widget.spacing / 2
      Layout.bottomMargin: Widget.spacing / 2
    }

    // Not fillHeight (a layout's default): with its children all hidden it
    // has no maximum, and would take spare height from the body. Its
    // margins are every panel's gaps around the extras, the one below the
    // body's own spacing (the body's top margin when none show): extras
    // add none
    ColumnLayout {
      id: extras
      Layout.fillWidth: true
      Layout.fillHeight: false
      Layout.topMargin: root._extrasShown ? Widget.spacing : 0
      Layout.bottomMargin: root._extrasShown ? Widget.spacing * 2 : 0
      visible: root.showExtras && children.length > 0
      spacing: Widget.spacing
    }

    CardScroll {
      id: scroll
      Layout.fillWidth: true
      Layout.fillHeight: true
      Layout.topMargin: root._extrasShown ? 0 : Widget.spacing
    }

    // Takes its own height, never the body's
    ColumnLayout {
      id: footerColumn
      Layout.fillWidth: true
      Layout.fillHeight: false
      Layout.topMargin: Widget.spacing
      visible: children.length > 0
      spacing: Widget.spacing
    }
  }
}
