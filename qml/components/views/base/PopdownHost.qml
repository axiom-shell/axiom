pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.reusable

// What a canvas row's popdown needs to host its InspectorSheet (`popdown:
// true`), over the work surface (declare it after it, a sibling filling the
// same parent): the sheet built only while `open` and `available`, placed under
// `anchorRect` when it opens, then dragged by its header, closed by Close,
// Escape or a click outside (the sheet's) (`close()`: the work surface handed its keys back by
// `returnKeys`), closed too when its context goes (`available` false), and
// the keys given to the sheet when a user opens it (`focusSheet()`). The sheet
// takes its `title`, `anchorRect` and `maxWidth` from here, its form from
// `content`, which a Loader sizes to the sheet's width. z 2: above an
// InspectorHost's sheet (z 1).
Item {
  id: root

  // -- Public API --
  // The popdown is open (the host's, not remembered)
  property bool open: false
  // Its context exists; it closes when it goes and stays closed without
  property bool available: true
  property string title: ""
  // The opener's place, read when it opens, in the host's coordinates
  property rect anchorRect: Qt.rect(0, 0, 0, 0)
  property real maxWidth: Style.columnTarget
  // The loader's name in the log
  property string label: ""
  // Hands the work surface its keys back
  property var returnKeys: () => {}
  // The form, built at the sheet's width
  default property Component content

  // Closes the popdown and hands the work surface its keys back (Close, Escape)
  function close() {
    root.open = false;
    root.returnKeys();
  }

  // The sheet takes the keys (a user opened it): at once, or once built
  function focusSheet() {
    loader.focusItem();
  }

  anchors.fill: parent
  z: 2

  onAvailableChanged: {
    if (!root.available && root.open)
      root.close();
  }

  // Built only while it shows
  StreamedLoader {
    id: loader
    anchors.fill: parent
    wanted: root.open && root.available
    label: root.label

    sourceComponent: InspectorSheet {
      popdown: true
      maxWidth: root.maxWidth
      title: root.title
      anchorRect: root.anchorRect
      onCloseRequested: root.close()

      Loader {
        id: body
        Layout.fillWidth: true
        Layout.preferredHeight: (body.item as Item)?.implicitHeight ?? 0
        sourceComponent: root.content
      }
    }
  }
}
