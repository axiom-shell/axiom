import QtQuick
import QtTest
import qs.components.reusable
import qs.components.hosts.chrome
import qs.components.methods.bar
import "../tests/bar/Fixtures.js" as Fixtures

// SlideAnimation: the states own where it slides, from its place (slideX,
// slideY) and its opacity, so a surface made hidden follows its size while
// hidden and its first open slides from where every later one does. And
// PillStretch, which gets its pace from the same animations: it registers with
// its bar and publishes by binding.
TestCase {
  id: root

  name: "SlideAnimation"
  when: windowShown
  visible: true
  width: 400
  height: 400

  Harness {
    id: harness
  }

  Component {
    id: slideComp

    SlideAnimation {
      animationDuration: 100
    }
  }

  // A bar's publisher registry, as BarContainer has it
  component PublisherStub: QtObject {
    id: stub

    required property var registry
    readonly property var publishers: stub.registry.values
    function setPublisher(owner, publisher) {
      stub.registry.set(owner, publisher);
    }
    function dropPublisher(owner) {
      stub.registry.drop(owner);
    }
  }

  Component {
    id: stubComp

    PublisherStub {}
  }

  // A bar that draws what its publishers publish, as BarContainer does: the
  // chain pill bar at rest, its `drawn` read over `publishers`
  Component {
    id: barComp

    PublisherStub {
      id: bar

      readonly property var input: Fixtures.drawnInput(Fixtures.twoTop(), "twoTop/inner", Fixtures.chainWidgets())
      readonly property var drawn: BarEngine.drawn(Object.assign({}, bar.input, {
        "state": {
          "requests": bar.publishers.map(publisher => ({
                "stretch": publisher.stretch,
                "openings": publisher.openings,
                "endReaches": publisher.endReaches
              })),
          "covered": []
        }
      }))
    }
  }

  Component {
    id: stretchComp

    PillStretch {
      open: true
    }
  }

  function initTestCase() {
    harness.configure({});
  }

  function make(props) {
    return createTemporaryObject(slideComp, root, props);
  }

  function test_made_hidden() {
    const s = make({
      "slideFromRight": true,
      "width": 100,
      "height": 50
    });
    compare(s.slideX, 100);
    wait(50);
    compare(s.slideX, 100);
  }

  function test_made_shown() {
    const s = make({
      "slideFromRight": true,
      "width": 100,
      "height": 50,
      "active": true
    });
    compare(s.slideX, 0);
    wait(50);
    compare(s.slideX, 0);
  }

  function test_made_hidden_shown_at_once() {
    const s = make({
      "slideFromRight": true,
      "width": 100,
      "height": 50
    });
    s.active = true;
    compare(s.slideX, 100);
    tryCompare(s, "slideX", 0, 1000);
  }

  function growsWhileHidden(props, prop, size, sizeProp) {
    const s = make(Object.assign({
      "width": 0,
      "height": 0
    }, props));
    wait(50);
    s[sizeProp] = size;
    compare(s[prop], size);
    s.active = true;
    compare(s[prop], size);
    tryCompare(s, prop, 0, 1000);
  }

  function test_grows_while_hidden() {
    growsWhileHidden({
      "slideFromRight": true
    }, "slideX", 120, "width");
  }

  function test_grows_while_hidden_bottom() {
    growsWhileHidden({
      "slideFromBottom": true
    }, "slideY", 120, "height");
  }

  function test_grows_while_hidden_fade() {
    const s = make({
      "fade": true,
      "width": 0,
      "height": 0
    });
    wait(50);
    s.width = 120;
    compare(s.shownOpacity, 0);
    compare(s.slideX, 0);
    s.active = true;
    tryCompare(s, "shownOpacity", 1, 1000);
    compare(s.slideX, 0);
    compare(s.slideY, 0);
  }

  function test_side_overflow_data() {
    return [
      {
        "tag": "slides down, room beside it",
        "props": {
          "slideFromTop": true,
          "overflow": 2,
          "startOverflow": 3,
          "endOverflow": 1
        },
        "want": [3, 0, 2, 2]
      },
      {
        "tag": "slides sideways, room above and below",
        "props": {
          "slideFromLeft": true,
          "startOverflow": 1,
          "endOverflow": 1
        },
        "want": [0, 1, 0, 1]
      },
      {
        "tag": "no side room",
        "props": {
          "slideFromBottom": true,
          "overflow": 4
        },
        "want": [4, 4, 4, 0]
      }
    ];
  }
  function test_side_overflow(data) {
    const s = make(data.props);
    compare([s._left, s._top, s._right, s._bottom], data.want);
  }

  function test_first_open_matches_later() {
    const s = make({
      "slideFromRight": true,
      "width": 0,
      "height": 0
    });
    wait(50);
    s.width = 120;
    s.active = true;
    const first = s.slideX;
    compare(first, 120);
    tryCompare(s, "slideX", 0, 1000);
    s.active = false;
    tryCompare(s, "slideX", 120, 1000);
    s.active = true;
    compare(s.slideX, first);
  }

  function _registry() {
    const component = Qt.createComponent(Qt.resolvedUrl("../qml/services/core/OwnerRegistry.qml"));
    compare(component.status, Component.Ready, component.errorString());
    return createTemporaryObject(component, root);
  }

  // A pill publishes to the bar it has, and leaves it with its container
  function test_publisher_registers_with_its_bar() {
    const stub = createTemporaryObject(stubComp, root, {
      "registry": root._registry()
    });
    const stretch = createTemporaryObject(stretchComp, root, {
      "container": stub
    });
    compare(stub.publishers.length, 1);
    verify(stub.publishers[0] === stretch);
    stretch.container = null;
    compare(stub.publishers.length, 0);
    stretch.container = stub;
    compare(stub.publishers.length, 1);
    stretch.destroy();
    tryVerify(() => stub.publishers.length === 0);
  }

  // Its end reach and opening are read by binding, in the pass they change in,
  // so the bar draws them in the frame their surface moves in
  function test_pill_end_reach_and_opening_are_read_by_binding() {
    const stub = createTemporaryObject(stubComp, root, {
      "registry": root._registry()
    });
    const stretch = createTemporaryObject(stretchComp, root, {
      "container": stub
    });
    stretch.endReach = {
      "atStart": true,
      "to": 40
    };
    compare(stub.publishers[0].endReaches[0].to, 40);
    stretch.endReach = {
      "atStart": true,
      "to": 55
    };
    compare(stub.publishers[0].endReaches[0].to, 55);
    stretch.opening = {
      "start": 0,
      "end": 30
    };
    compare(stub.publishers[0].openings[0].end, 30);
  }

  // A stretch that tracks its surface is read in the pass it changes in too,
  // in px from its pill's start
  function test_tracking_stretch_is_read_in_its_pass() {
    const stub = createTemporaryObject(stubComp, root, {
      "registry": root._registry()
    });
    const stretch = createTemporaryObject(stretchComp, root, {
      "container": stub,
      "tracks": true,
      "restPill": {
        "id": "p",
        "start": 100,
        "end": 120
      }
    });
    stretch.restStretch = {
      "pillId": "p",
      "start": -10,
      "end": 30
    };
    verify(stub.publishers[0].stretch);
    compare(stub.publishers[0].stretch.start, -10);
    compare(stub.publishers[0].stretch.end, 30);
  }

  // A real PillStretch on a bar that draws it: it registers, its pill grows
  // out and settles at the stretch, and no binding loops
  function test_publisher_settles_on_a_drawing_bar() {
    failOnWarning(/Binding loop/);
    const bar = createTemporaryObject(barComp, root, {
      "registry": root._registry()
    });
    compare(bar.drawn.stretches.length, 0);
    createTemporaryObject(stretchComp, root, {
      "container": bar,
      "restPill": {
        "id": "center:0",
        "start": 1194,
        "end": 1368
      },
      "restStretch": {
        "barId": "inner",
        "pillId": "center:0",
        "start": -6,
        "end": 30
      }
    });
    compare(bar.publishers.length, 1);
    tryCompare(bar.drawn.stretches, "length", 1, 2000);
    tryCompare(bar.drawn.stretchedRects[1], "start", 1188, 2000);
  }
}
