pragma Singleton
import QtQuick

// Stand-in for qs.config OverlayConfig in the layout harness: the card padding
// and no module info (every module is drawn plain).
QtObject {
  function cardPad(compact, bare) {
    return bare ? 0 : compact ? Widget.cardPadding * 0.75 : Widget.cardPadding * 1.5;
  }

  function moduleInfo(type) {
    return null;
  }
}
