pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services.ui
import qs.components.reusable
import qs.components.views.base

// The bar editor page: the bars on the left; on the right the selected bar's
// sections drawn as a board across the full height, whatever the bar's edge
// (drag widgets within and between them), with its widget, bar and library
// sheets over it (BarBoardLayout). Edits go through BarManager's draft and
// show live on the running bars. A link into the bar's settings opens Bar
// settings (BarManager.page).
BaseView {
  id: root

  Component.onCompleted: BarManager.ensureLoaded()

  // Each panel is built a moment after the page (StreamedLoader), at its
  // size from the start
  StreamedLoader {
    Layout.preferredWidth: root.sideWidth
    Layout.preferredHeight: root.pageHeight
    label: "bars panel"
    sourceComponent: BarsPanel {}
  }

  StreamedLoader {
    Layout.preferredWidth: root.editorWidth
    Layout.preferredHeight: root.pageHeight
    label: "bar board"
    sourceComponent: BarBoardLayout {
      page: BarManager.page
    }
  }
}
