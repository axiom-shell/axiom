pragma ComponentBehavior: Bound
import QtQuick

// The composite wiring of a window's chrome: every shape's fill and stroke in
// painter's order as the two captures ChromeComposite reads, the colour
// premultiplied and the alpha in grey, each stroke blended over what is under
// it. BlurBackingWindow draws it, and tests-layout/tst_ChromePixels reads the
// same wiring as pixels. Sampled 1:1: the host's buffer in device pixels.
Item {
  id: root
  required property var shapes
  // The screen its fills are drawn for (BlurManager.fillOn)
  required property var screen
  // The host window's device pixel ratio: the captures' scale
  required property real devicePixelRatio
  // A copy came, went, moved, resized, showed or hid
  signal changed
  readonly property alias colorCopies: colorCopies

  Copies {
    id: colorCopies
    screen: root.screen
    shapes: root.shapes
    draws: "chrome"
    onChanged: root.changed()
  }
  Copies {
    id: alphaCopies
    screen: root.screen
    shapes: root.shapes
    draws: "chrome"
    asAlpha: true
  }
  ShaderEffectSource {
    id: colorCapture
    anchors.fill: parent
    visible: false
    sourceItem: root.shapes.length > 0 ? colorCopies : null
    hideSource: true
    smooth: false
    textureSize: Qt.size(Math.ceil(root.width * root.devicePixelRatio), Math.ceil(root.height * root.devicePixelRatio))
  }
  ShaderEffectSource {
    id: alphaCapture
    anchors.fill: parent
    visible: false
    sourceItem: root.shapes.length > 0 ? alphaCopies : null
    hideSource: true
    smooth: false
    textureSize: colorCapture.textureSize
  }
  ChromeComposite {
    anchors.fill: parent
    colorSource: colorCapture
    alphaSource: alphaCapture
  }
}
