import QtQuick
import QtQuick.Layouts
import QtTest
import qs.config
import qs.components.forms
import qs.components.reusable
import qs.components.views.base

// GroupColumns: it flows its units into columns, and a callback queued for it
// does nothing once its Loader has unloaded. Built, it is drawn at its settled
// height in its first frame, so a sheet sized by it (the element settings)
// opens at its full height, as a sheet holding a plain group does. The
// first-frame cases read `frameSwapped` on the GUI thread, so they rely on the
// offscreen platform's non-threaded render loop (`scripts/run_tests.sh` runs
// non-pixel tests offscreen).
TestCase {
  id: root

  name: "GroupColumns"
  when: windowShown
  visible: true
  width: 1400
  height: 400

  Harness {
    id: harness
  }

  Component {
    id: unitComp

    Item {
      implicitHeight: 40
    }
  }

  Component {
    id: loaderComp

    Loader {
      width: 2 * Style.columnTarget + Style.cardGap
      sourceComponent: GroupColumns {
        Item {
          implicitHeight: 40
        }
        Item {
          implicitHeight: 40
        }
      }
    }
  }

  // Two groups, as the element settings holds
  Component {
    id: groupsComp

    GroupColumns {
      width: 2 * Style.columnTarget + Style.cardGap

      FieldGroup {
        title: "One"

        FormRow {
          bodyHeight: Widget.height
        }
        FormRow {
          bodyHeight: Widget.height
        }
      }
      FieldGroup {
        title: "Two"

        FormRow {
          bodyHeight: Widget.height
        }
      }
    }
  }

  Component {
    id: columnsSheetComp

    InspectorSheet {
      width: 1000
      height: 600
      title: "Title"
      maxWidth: 2 * Style.columnTarget + Style.cardGap + Widget.padding * 2 + Widget.px(12)

      GroupColumns {
        Layout.fillWidth: true

        FieldGroup {
          title: "One"

          FormRow {
            bodyHeight: Widget.height
          }
          FormRow {
            bodyHeight: Widget.height
          }
        }
        FieldGroup {
          title: "Two"

          FormRow {
            bodyHeight: Widget.height
          }
        }
      }
    }
  }

  Component {
    id: plainSheetComp

    InspectorSheet {
      width: 1000
      height: 600
      title: "Title"

      FieldGroup {
        title: "One"

        FormRow {
          bodyHeight: Widget.height
        }
        FormRow {
          bodyHeight: Widget.height
        }
      }
    }
  }

  // The height `watched` reports at each frame drawn
  property var watched: null
  property var drawn: []

  Connections {
    target: root.Window.window
    function onFrameSwapped() {
      if (root.watched)
        root.drawn.push(root.watched());
    }
  }

  // Builds `comp`, and returns the height drawn in its first frame and the one it settled at
  function framesOf(comp, measure) {
    root.drawn = [];
    root.watched = null;
    const item = createTemporaryObject(comp, root);
    verify(item);
    root.watched = () => measure(item);
    tryVerify(() => root.drawn.length > 0);
    wait(200);
    const result = {
      first: root.drawn[0],
      settled: measure(item)
    };
    root.watched = null;
    return result;
  }

  function initTestCase() {
    harness.configure({});
  }

  function test_places_two_units_in_two_columns() {
    const loader = createTemporaryObject(loaderComp, root);
    verify(loader);
    const columns = loader.item;
    tryVerify(() => columns.placed.cards.length === 2);
    tryVerify(() => columns.all[1].x > 0);
  }

  function test_unloading_in_the_tick_a_child_is_added_warns_nothing() {
    failOnWarning(/relayout|invalid context/);
    const loader = createTemporaryObject(loaderComp, root);
    verify(loader);
    wait(50);
    unitComp.createObject(loader.item.all[0].parent);
    loader.active = false;
    wait(50);
  }

  function test_the_first_frame_drawn_has_the_settled_height() {
    const r = root.framesOf(groupsComp, it => it.implicitHeight);
    verify(r.settled > 0);
    compare(r.first, r.settled);
  }

  function test_a_sheet_holding_it_opens_at_its_full_height_as_a_plain_one_does() {
    const measure = sheet => harness.cardOf(sheet).height;
    const columns = root.framesOf(columnsSheetComp, measure);
    verify(columns.settled > 0);
    compare(columns.first, columns.settled);
    const plain = root.framesOf(plainSheetComp, measure);
    verify(plain.settled > 0);
    compare(plain.first, plain.settled);
  }
}
