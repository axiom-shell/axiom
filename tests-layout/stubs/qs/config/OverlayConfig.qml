pragma Singleton
import QtQuick
import qs.components.methods

// Stand-in for qs.config OverlayConfig in the layout harness: the card padding and
// spacing, and no module info (every module is drawn plain); a test sets
// `requiredTypes`, `hostsOf` (type: hosts, absent: every host) and
// `moduleTypes` ([{ type, label, group }]).
QtObject {
  property var requiredTypes: []
  property var hostsOf: ({})
  property var moduleTypes: []
  property var libraryGroups: []
  readonly property int cardSpacing: GridPlacement.cardSpacing

  function isRequired(type) {
    return requiredTypes.includes(type);
  }

  function allowedIn(type, host) {
    return !(type in hostsOf) || hostsOf[type].includes(host);
  }

  function modulesFor(host) {
    return moduleTypes.filter(t => allowedIn(t.type, host));
  }

  function viewLabel(view, index) {
    return view.name;
  }

  function cardPad(compact, bare) {
    return bare ? 0 : compact ? Widget.cardPadding * 0.75 : Widget.cardPadding * 1.5;
  }

  function moduleInfo(type) {
    return null;
  }
}
