import QtQuick
import QtTest
import qs.config
import qs.components.reusable

// PaletteDots: one round dot per colour, each as tall as the row.
TestCase {
  id: root

  name: "PaletteDots"
  when: windowShown
  visible: true
  width: 300
  height: 100

  Harness {
    id: harness
  }

  Component {
    id: dotsComp

    PaletteDots {
      colors: ["#ff0000", "#00ff00", "#0000ff"]
    }
  }

  function init() {
    harness.configure({});
  }

  function dotsOf(row) {
    return row.children[0].children.filter(item => item instanceof Rectangle);
  }

  function test_one_round_dot_per_colour() {
    const row = createTemporaryObject(dotsComp, root);
    const dots = dotsOf(row);
    compare(dots.length, 3);
    compare(dots[0].color, "#ff0000");
    compare(dots[2].color, "#0000ff");
    for (const dot of dots) {
      compare(dot.width, row.height);
      compare(dot.height, row.height);
      compare(dot.radius, row.height / 2);
    }
  }

  function test_dots_follow_the_rows_height_and_spacing() {
    const row = createTemporaryObject(dotsComp, root, {
      "implicitHeight": 12,
      "spacing": 4
    });
    const dots = dotsOf(row);
    compare(row.height, 12);
    compare(dots[0].height, 12);
    compare(dots[1].x - dots[0].x, 12 + 4);
  }

  function test_no_colours_no_dots() {
    const row = createTemporaryObject(dotsComp, root, {
      "colors": []
    });
    compare(dotsOf(row).length, 0);
  }
}
