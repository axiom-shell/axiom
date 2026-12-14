pragma Singleton
import QtQuick

// Stand-in for the shell's MonitorsConfig in the layout harness: one saved
// profile of two outputs, side by side.
QtObject {
  property var profiles: [
    {
      "id": "p1",
      "name": "Desk",
      "outputs": [
        {
          "output": "DP-1",
          "mode": "preferred",
          "x": 0,
          "y": 0,
          "scale": 1,
          "transform": "normal"
        },
        {
          "output": "DP-2",
          "mode": "2560x1440",
          "x": 1920,
          "y": 0,
          "scale": 1,
          "transform": "normal"
        }
      ]
    }
  ]
}
