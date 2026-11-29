pragma ComponentBehavior: Bound
import QtQuick

import qs.config
import qs.components.reusable
import qs.services.core
import qs.services.session
import qs.components.content.parts
import qs.components.surfaces.screenlayout
import qs.services.ui

// What one screen of the greeter shows (greetd's login screen, run from
// greeter.qml), or the layouts editor's preview of it: the layout's
// background and modules (ScreenLayoutView).
//
// The login box lives on the target screen (`Greeter.screen`: the primary,
// the monitor in focus when the greeter starts, or the first chosen one
// connected; a Login module, else a box of its own, so no layout can keep
// anyone out); other screens show the modules without it, or the
// background only (`otherScreens`). Greeter modules are the ones whose
// x-hosts list "greeter".
ScreenLayoutView {
  id: root

  // The editor's preview: the box and every action are inert
  property bool preview: false

  // The preview shows on one screen, which is its target
  readonly property bool isTarget: root.preview || General.targetingFor(GreeterConfig.screen, Paths.greeter ? GreetdManager.initialFocusedOutput : "").targetScreenName === root.screen.name
  readonly property var allModules: root.layout?.modules ?? []
  // Where this surface's Login module reports itself
  // (SurfaceManager.requiredFields): set once on creation
  property string loginKey: ""

  // The layout shown: the saved one, or the layouts editor's draft in its
  // preview
  layout: GreeterConfig.layout
  modules: root.isTarget ? root.allModules : root.layout?.otherScreens === "layout" ? root.allModules.filter(module => module?.type !== "Login") : []
  wallpaper: ThemeManager.wallpaperFor(root.screen.name)
  // The login screen is solid (CompositorManager keeps the greeter's
  // surfaces opaque): no frosting, in the editor's preview either
  frost: false
  host: ({
      "kind": "greeter",
      "target": root.isTarget,
      "preview": root.preview,
      "key": root.loginKey,
      "bare": !(root.layout?.moduleBorders ?? false),
      "passwordBorder": root.layout?.borders?.password ?? false,
      "greetingBorder": root.layout?.borders?.greeting ?? false
    })

  // The fallback box waits a tick, so a Login module can report first
  property bool _settled: false
  Component.onCompleted: {
    root.loginKey = SurfaceManager.newSurfaceKey(root.preview ? "preview" : "greeter");
    Qt.callLater(() => root._settled = true);
  }

  // No Login module shows on the target screen: a box of its own, over
  // whatever else is there, near the bottom
  Loader {
    z: 1
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: parent.height / 6
    width: Math.min(parent.width * 0.6, Appearance.fontSize * 28)
    active: root.isTarget && root._settled && SurfaceManager.requiredFields[root.loginKey] !== true
    sourceComponent: Surface {
      tone: "page"
      implicitHeight: fallback.implicitHeight + Widget.padding * 2

      LoginField {
        id: fallback
        anchors.fill: parent
        anchors.margins: Widget.padding
        active: !root.preview && Paths.greeter
      }
    }
  }
}
