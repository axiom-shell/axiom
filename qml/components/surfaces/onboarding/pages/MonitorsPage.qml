pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

import qs.config
import qs.components.reusable
import qs.components.views.base
import qs.components.views.Monitors

// The monitor layout: the Monitors body as Settings shows it (without its
// links into Settings, which would open the overlay over this), in its own
// frame (title, Apply or Save, Discard), beside a card saying what to do with
// it
OnboardingPage {
  id: root

  property var screen

  cardWidth: root.grid ? root.grid.unit : 0
  title: I18n.tr("Monitors")
  intro: General.outputs.length > 1 ? I18n.tr("Drag the monitors into place as they stand on your desk, then pick each one's resolution, refresh rate and scale. Apply tries it, and asks you to keep it: if the picture goes wrong, it goes back by itself after 15 seconds.") : I18n.tr("Pick your monitor's resolution, refresh rate and scale. Apply tries it, and asks you to keep it: if the picture goes wrong, it goes back by itself after 15 seconds.")

  Notice {
    text: I18n.tr("The primary monitor holds the main bar, and it's where the lock screen and this setup appear. Set it in the monitor's settings.")
  }

  Notice {
    visible: General.outputs.length > 1
    text: I18n.tr("axiom remembers a layout per set of monitors, so plugging a laptop into a dock switches to its own layout.")
  }

  extras: [
    BaseView {
      id: view
      grid: root.grid

      Item {
        implicitWidth: view.cardPageWidth
        implicitHeight: view.pageHeight

        ToolPane {
          id: pane
          anchors.fill: parent
          title: I18n.tr("Monitors")
          headerIcon: "monitor"
          showScrollBar: false
          dirty: body.dirty
          canSave: body.canSave
          canReset: body.canReset
          saveLabel: body.saveLabel
          onSave: body.save()
          onReset: body.reset()

          Monitors {
            id: body
            grid: root.grid
            settingsLinks: false
            Layout.fillWidth: true
            Layout.preferredHeight: pane.bodyHeight
          }
        }
      }
    }
  ]
}
