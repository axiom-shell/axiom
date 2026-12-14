pragma ComponentBehavior: Bound
import QtQuick
import qs.config

// The Overlay & Popouts tile's picture: the overlay as a box in the middle
// of the screen and a mark in each screen corner that has a hot corner
// (PlacementSample).
PlacementSample {
  id: root

  readonly property var _corners: ({
      "topLeft": {
        "edge": "top",
        "along": 0
      },
      "topRight": {
        "edge": "top",
        "along": 1
      },
      "bottomLeft": {
        "edge": "bottom",
        "along": 0
      },
      "bottomRight": {
        "edge": "bottom",
        "along": 1
      }
    })

  places: [
    {
      "edge": "top",
      "along": 0.5,
      "distance": 0.5,
      "width": 0.5,
      "height": 0.6
    }
  ].concat(HotCornersConfig.items.map(item => Object.assign({
      "distance": 0,
      "width": 0.1,
      "height": 0.14
    }, root._corners[item.corner])))
}
