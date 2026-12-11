import QtQuick
import QtTest
import qs.services.ui

// BarManager's widget selection: a switch the user makes commits the typed text in the selected widget's form first, while that widget is still selected (as GridEditor's, tst_InspectorHost); the service's own re-selects don't.
TestCase {
  id: root

  name: "BarManager"

  function test_a_widget_switch_commits_typed_text_while_the_old_one_is_selected() {
    const component = Qt.createComponent(Qt.resolvedUrl("../qml/services/ui/BarManager.qml"));
    compare(component.status, Component.Ready, component.errorString());
    const bars = createTemporaryObject(component, root);
    bars.selectWidget("left", 0);
    const field = createTemporaryQmlObject("import QtQuick; QtObject { property var bars: null; property string at: \"none\"; function commitTyped() { at = bars.selectedWidget.zone + \":\" + bars.selectedWidget.index; } }", root);
    field.bars = bars;
    try {
      EditsManager.typingField = field;
      bars.selectWidget("left", 1);
      compare(field.at, "left:0", "one widget → another: committed while the one typed in was selected");
      compare(bars.selectedWidget.index, 1);
      for (const [verb, call] of [["move", () => bars.moveWidget("left", 0, "left", 2)], ["remove", () => bars.removeWidget("left", 0)], ["duplicate", () => bars.duplicateWidget("left", 1)], ["add", () => bars.addWidget("left", "Clock")]]) {
        field.at = "none";
        call();
        compare(field.at, "left:1", verb + ": committed first");
      }
    } finally {
      EditsManager.typingField = null;
    }
  }
}
