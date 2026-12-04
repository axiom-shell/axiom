pragma ComponentBehavior: Bound

import QtQuick

import qs.config
import qs.services.system
import qs.services.ui
import qs.components.hosts.popout
import qs.components.surfaces.bar.widgets.base

// The notification bell: a count badge on the icon's corner (the base's, a
// ring on a fill) or the count / newest alert's app as the label; the
// do-not-disturb icon while it's on. Click toggles do-not-disturb, middle
// click clears every notification; hovering opens the notification list.
BarWidget {
  id: root

  icon: NotificationManager.dnd ? "notifications_off" : "notifications"
  text: root.properties.label === "count" ? (NotificationManager.count > 0 ? NotificationManager.countLabel : "") : root.properties.label === "lastApp" ? NotificationManager.alerts[0]?.appName ?? "" : ""
  // With nothing to say (no alerts) it shows the bell alone
  showText: root.properties.label !== "none" && text !== ""
  minimumText: root.properties.label === "count" ? "00" : ""
  textFormat: Text.PlainText
  iconField: NotificationManager.dnd ? "dndColor" : ""

  // News: the unread count rose, with do-not-disturb off
  attentionLevel: NotificationManager.count
  attentionMuted: NotificationManager.dnd

  clickable: true
  acceptedButtons: Qt.LeftButton | Qt.MiddleButton
  onClicked: button => {
    if (button === Qt.MiddleButton)
      ActionsManager.run("clearNotifications");
    else {
      ActionsManager.run("toggleDnd", {
        "fromScreen": true
      });
    }
  }

  badge: root.properties.showCount && root.properties.label !== "count" && NotificationManager.count > 0 ? ({
      "text": NotificationManager.countLabel,
      "field": "badgeColor"
    }) : null

  PopoutAnchor {
    hitArea: root.hitArea
    popoutName: "Notifications"
    active: MenusConfig.opensOwnPopout(root.properties)
    openDelay: 150
  }
}
