pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.ui
import qs.components.reusable

// A link to where something else is set: a setting on the settings page
// (`setting`, a key path: opens its card and outlines its row), another
// overlay page (`page`, a view type, or "Layouts:lockscreen": see
// OverlayManager.followPageLink), or what a bar widget opens (`widget`:
// its edge menu or page, selected in the layouts editor; see
// OverlayManager.openedBy), or anything else (`run`, a function, named by
// `text` with `icon`: a form field's action, SchemaPropertiesForm's
// fieldAction). A page link ends in ↗ (it leaves this page), the others in →.
// Named from what it leads to unless `text` is set. Followed as a link, so
// the navigator offers the way back.
// Hidden when the setting has no card (hidden by the compositor, say), the
// page isn't in the overlay or the widget opens nothing (`available`).
Item {
  id: root

  // A key path ("Appearance.font.size") or a section ("BarStyle")
  property string setting: ""
  // Or a page link ("Themes", "Layouts:greeter")
  property string page: ""
  // Or a bar widget's config: what it opens
  property var widget: null
  // Or a function run on a click
  property var run: null
  property string text: ""
  // Its icon, over the one for what it leads to
  property string icon: ""

  readonly property var target: root.setting !== "" ? SettingsManager.locate(root.setting) : null
  readonly property var opens: root.widget !== null ? OverlayManager.openedBy(root.widget) : null
  // What it leads to, the first of: "run", "setting", "widget", "page", else ""
  readonly property string _kind: root.run ? "run" : root.target ? "setting" : root.opens ? "widget" : root.page !== "" ? "page" : ""
  readonly property string label: {
    if (root.text !== "")
      return root.text;
    if (root.target)
      return I18n.tr("{0} in {1}", I18n.tr(root.target.title), I18n.tr(root.target.category));
    if (root.opens)
      return I18n.tr("Edit {0} in Layouts", root.opens.label);
    return root.page !== "" ? OverlayManager.pageLinkLabel(root.page) : "";
  }

  signal followed

  function follow() {
    if (root._kind === "run")
      root.run();
    else if (root._kind === "setting")
      SettingsManager.openSetting(root.setting, true);
    else if (root._kind === "widget")
      OverlayManager.editOpenedBy(root.widget);
    else if (root._kind === "page")
      OverlayManager.followPageLink(root.page);
    root.followed();
  }

  // Whether it leads anywhere (a host that hides it on a condition of its
  // own binds `visible` to this as well)
  readonly property bool available: root.run !== null || root.target !== null || root.opens !== null || (root.setting === "" && root.page !== "" && OverlayManager.pageLinkAvailable(root.page))

  visible: root.available
  implicitWidth: content.implicitWidth
  implicitHeight: content.implicitHeight

  RowLayout {
    id: content
    // Never wider than the room it is given, so a long label elides (the
    // implicit sizes stay the label's whole: no loop)
    width: Math.min(root.width, content.implicitWidth)
    spacing: Widget.spacing / 2

    StyledIcon {
      text: root.icon !== "" ? root.icon : root.target ? "settings" : root.opens ? "edit" : OverlayManager.pageLinkIcon(root.page)
      size: "xs"
      tone: "accent"
    }

    StyledLabel {
      Layout.fillWidth: true
      text: root.label
      role: "caption"
      tone: "accent"
      font.underline: area.containsMouse
      overflow: "line"
    }

    StyledIcon {
      text: root._kind === "page" ? "arrow_outward" : "arrow_forward"
      size: "xs"
      tone: "accent"
    }
  }

  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.follow()
  }
}
