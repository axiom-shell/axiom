import QtQuick
import QtTest
import qs.config
import qs.components.views.base

// GroupColumns: it flows its units into columns, and a callback queued for it
// does nothing once its Loader has unloaded.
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
}
