pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services.compositor
import qs.services.system
import qs.components.reusable

// The pickers of Settings › Window rules: the open windows and the installed
// apps, each a searchable TypePickerPopup under the button that opened it
// (`openWindows(anchor)`, `openApps(anchor)`); a pick is `windowPicked(id)`
// (a window id) or `appPicked(desktopId)`. RuleInspector's Add from open window and Add app buttons
// and the body's New rule menu use it. It draws nothing itself.
Item {
  id: root

  // The open windows and apps the pickers list, taken when one opens
  property var _openWindowTypes: []
  property var _appTypes: []

  signal windowPicked(string id)
  signal appPicked(string desktopId)

  function openWindows(anchor) {
    WindowRulesManager.windows(list => {
      if (!list)
        return;
      root._openWindowTypes = list.map(w => ({
            "type": w.id,
            "label": w.title || w.appId || w.id,
            "image": AppIconManager.resolveWindowIcon(w.appId, w.title),
            "detail": WindowRulesManager.windowDetail(w),
            "keywords": [w.appId, w.process?.name ?? ""]
          }));
      windowPicker.openAt(anchor);
    });
  }

  function openApps(anchor) {
    root._appTypes = WindowRulesManager.apps("").map(o => ({
          "type": o.value,
          "label": o.label,
          "image": o.image
        }));
    appPicker.openAt(anchor);
  }

  // Only its popups show
  visible: false

  // Names and titles aren't translation keys
  TypePickerPopup {
    id: windowPicker
    parent: root
    implicitWidth: Widget.px(420)
    types: root._openWindowTypes
    labelOf: type => type.label
    placeholderText: I18n.tr("Search open windows")
    onTypeSelected: type => root.windowPicked(type)
  }

  TypePickerPopup {
    id: appPicker
    parent: root
    types: root._appTypes
    labelOf: type => type.label
    placeholderText: I18n.tr("Search apps")
    onTypeSelected: type => root.appPicked(type)
  }
}
