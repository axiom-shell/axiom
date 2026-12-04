import QtQuick
import QtTest
import qs.components.methods.bar
import "bar/Fixtures.js" as Fixtures

// A section's widgets along the bar and the room they keep (BarSizes)
TestCase {
  name: "BarSizes"

  function test_span() {
    compare(BarSizes.lengthOf([], 4), 0);
    compare(BarSizes.lengthOf([10], 4), 10);
    compare(BarSizes.lengthOf([10, 20, 30], 4), 68);
    // Zero sizes take no spacing
    compare(BarSizes.lengthOf([10, 0, 30, 0], 4), 44);
  }

  function test_span_spacers() {
    // A spacer lies in the gap between two widgets: collapsed, one gap
    compare(BarSizes.lengthOf([10, 0, 30], 4, [false, true, false]), 44);
    compare(BarSizes.lengthOf([10, 20, 30], 4, [false, true, false]), 64);
    // At an end it takes its own size, no gap
    compare(BarSizes.lengthOf([5, 10], 4, [true, false]), 15);
    compare(BarSizes.lengthOf([10, 0], 4, [false, true]), 10);
  }

  function test_edge_hang() {
    // Dividers at each end, with the spacing on their inner side
    compare(BarSizes.edgeHang([10, 50, 8, 12], [true, false, true, true], 4), {
      "lead": 14,
      "trail": 28
    });
    // Zero sizes are passed over; none at the ends
    compare(BarSizes.edgeHang([0, 50, 10, 50], [true, false, true, false], 4), {
      "lead": 0,
      "trail": 0
    });
    // Nothing but dividers: they're the content
    compare(BarSizes.edgeHang([10, 10], [true, true], 4), {
      "lead": 0,
      "trail": 0
    });
  }

  function test_allocate_fits() {
    const a = BarSizes.allocate({
      "measures": [Fixtures.measure(40), Fixtures.measure(60)],
      "shown": [true, true],
      "maxLength": 200,
      "spacing": 4
    });
    compare(a.sizes, [40, 60]);
    compare(a.offsets, [0, 44]);
    compare(a.visible, [true, true]);
  }

  function test_allocate_squeezes_elastic() {
    // 100 preferred + spacing 0 in 80: the elastic one gives 20 of its 50
    const a = BarSizes.allocate({
      "measures": [Fixtures.measure(50), Fixtures.measure(50, 0)],
      "shown": [true, true],
      "maxLength": 80,
      "spacing": 0
    });
    compare(a.sizes, [50, 30]);
  }

  function test_allocate_hides_lowest_priority() {
    const a = BarSizes.allocate({
      "measures": [Fixtures.measure(50, 50, 1), Fixtures.measure(50, 50, 0)],
      "shown": [true, true],
      "maxLength": 60,
      "spacing": 0
    });
    compare(a.visible, [true, false]);
    compare(a.sizes, [50, 0]);
  }

  function test_allocate_respects_shown() {
    const a = BarSizes.allocate({
      "measures": [Fixtures.measure(40), Fixtures.measure(60), Fixtures.measure(20)],
      "shown": [true, false, true],
      "maxLength": 200,
      "spacing": 4
    });
    compare(a.sizes, [40, 0, 20]);
    compare(a.offsets, [0, 44, 44]);
  }

  function test_allocate_spacers_take_the_room() {
    // 200 for 40 + 60 and one gap: the spacer between takes the other 96,
    // in the gap after the first widget
    const a = BarSizes.allocate({
      "measures": [Fixtures.measure(40), Fixtures.spacer(), Fixtures.measure(60)],
      "shown": [true, true, true],
      "maxLength": 200,
      "spacing": 4
    });
    compare(a.sizes, [40, 96, 60]);
    compare(a.offsets, [0, 44, 140]);
    // Two share it, the remainder to the last
    const two = BarSizes.allocate({
      "measures": [Fixtures.spacer(), Fixtures.measure(40), Fixtures.spacer(), Fixtures.measure(60)],
      "shown": [true, true, true, true],
      "maxLength": 200,
      "spacing": 4
    });
    compare(two.sizes, [48, 40, 48, 60]);
    compare(two.offsets, [0, 48, 92, 140]);
    const odd = BarSizes.allocate({
      "measures": [Fixtures.spacer(), Fixtures.measure(40), Fixtures.spacer()],
      "shown": [true, true, true],
      "maxLength": 101,
      "spacing": 4
    });
    compare(odd.sizes, [30, 40, 31]);
    compare(odd.offsets, [0, 30, 70]);
  }

  function test_allocate_collapsed_spacer_leaves_one_gap() {
    // Crowded: the spacer keeps its minimum gap (0), one gap between
    const a = BarSizes.allocate({
      "measures": [Fixtures.measure(40, 20), Fixtures.spacer(), Fixtures.measure(60)],
      "shown": [true, true, true],
      "maxLength": 90,
      "spacing": 4
    });
    compare(a.visible, [true, true, true]);
    compare(a.sizes[1], 0);
    compare(a.offsets[2], a.sizes[0] + 4);
    // A spacer is never the one hidden
    const b = BarSizes.allocate({
      "measures": [Fixtures.measure(40), Fixtures.spacer(10), Fixtures.measure(60, 60, 1)],
      "shown": [true, true, true],
      "maxLength": 80,
      "spacing": 4
    });
    compare(b.visible, [false, true, true]);
  }

  function test_runs() {
    compare(BarSizes.runs([]), []);
    compare(BarSizes.runs([false, false]), []);
    compare(BarSizes.runs([true, true, false, true]), [
      {
        "start": 0,
        "count": 2,
        "members": [0, 1]
      },
      {
        "start": 3,
        "count": 1,
        "members": [3]
      }
    ]);
  }

  // A widget showing nothing (null) leaves a run whole; one shown without
  // a background (false) still ends it
  function test_runs_pass_over_widgets_showing_nothing() {
    compare(BarSizes.runs([null, true, null, true, false, true, null]), [
      {
        "start": 1,
        "count": 2,
        "members": [1, 3]
      },
      {
        "start": 5,
        "count": 1,
        "members": [5]
      }
    ]);
    compare(BarSizes.runs([null, null]), []);
  }

  function test_run_places() {
    const places = BarSizes.runPositions([true, false, true, true]);
    compare(places[1], null);
    compare(places[0], {
      "run": 0,
      "index": 0,
      "count": 1
    });
    compare(places[3], {
      "run": 1,
      "index": 1,
      "count": 2
    });
  }

  function test_run_places_skip_widgets_showing_nothing() {
    const places = BarSizes.runPositions([true, null, true]);
    compare(places[1], null);
    compare(places[2], {
      "run": 0,
      "index": 1,
      "count": 2
    });
  }

  // A section end joining the next section's run: the run reaching it
  // counts one more member there, so its widget takes a middle place
  function test_run_places_joined_ends() {
    const places = BarSizes.runPositions([null, true, true, false, true, null], true, true);
    compare(places[1], {
      "run": 0,
      "index": 1,
      "count": 3
    });
    compare(places[2].index, 2);
    compare(places[4], {
      "run": 1,
      "index": 0,
      "count": 2
    });
    // A run not reaching the joined end (a widget with no background
    // faces it) stays as it is
    const loose = BarSizes.runPositions([false, true, true, false], true, true);
    compare(loose[1], {
      "run": 0,
      "index": 0,
      "count": 2
    });
  }

  // runPlacesIgnoreSizes places what runPositions does from the flags and
  // the joins, each place with its rule and a widget showing nothing none
  function test_run_places_ignore_sizes() {
    const flags = [null, true, true, false, true];
    const places = BarSizes.runPlacesIgnoreSizes({
      "flags": flags,
      "joinBefore": true,
      "joinAfter": false
    });
    compare(places[0], null);
    compare(places[3], null);
    compare(places[1], {
      "rule": "runPlacesIgnoreSizes",
      "run": 0,
      "index": 1,
      "count": 3
    });
    places.filter(place => place !== null).forEach(place => compare(place.rule, "runPlacesIgnoreSizes"));
    const positions = BarSizes.runPositions(flags, true, false);
    compare(places.map(place => place === null ? null : [place.run, place.index, place.count]), positions.map(place => place === null ? null : [place.run, place.index, place.count]));
  }

  // Which center group stays centered: between the outer spacers, else
  // the group with more widgets (the first on a tie)
  function test_center_split() {
    compare(BarSizes.centerSplit([Fixtures.measure(10), Fixtures.measure(10)]), {
      "start": 0,
      "end": 1,
      "leadFills": 0,
      "trailFills": 0
    });
    compare(BarSizes.centerSplit([Fixtures.measure(10), Fixtures.measure(10), Fixtures.measure(10), Fixtures.spacer(), Fixtures.measure(10)]), {
      "start": 0,
      "end": 2,
      "leadFills": 0,
      "trailFills": 1
    });
    compare(BarSizes.centerSplit([Fixtures.measure(10), Fixtures.spacer(), Fixtures.measure(10), Fixtures.measure(10)]), {
      "start": 2,
      "end": 3,
      "leadFills": 1,
      "trailFills": 0
    });
    compare(BarSizes.centerSplit([Fixtures.measure(10), Fixtures.spacer(), Fixtures.measure(10)]).trailFills, 1);
    compare(BarSizes.centerSplit([Fixtures.measure(10), Fixtures.spacer(), Fixtures.measure(10), Fixtures.spacer(), Fixtures.measure(10)]), {
      "start": 2,
      "end": 2,
      "leadFills": 1,
      "trailFills": 1
    });
  }

  function test_center_parts() {
    // [40 40 spacer(4) 40], spacing 5: the pair pinned, then the 5 gap and the
    // spacer's 4 before the last
    const measures = [Fixtures.measure(40), Fixtures.measure(40), Fixtures.spacer(4), Fixtures.measure(40)];
    compare(BarSizes.centerParts(measures, [true, true, true, true], 5, "pref"), {
      "lead": 0,
      "core": 85,
      "trail": 49,
      "leadFills": 0,
      "trailFills": 1
    });
    // Its spacers' weights: the share after the pinned group to the spacer
    // after it
    compare(BarSizes.centerFillWeights(measures, 0, 300), [0, 0, 300, 0]);
  }

  function test_allocate_weights() {
    const a = BarSizes.allocate({
      "measures": [Fixtures.measure(10), Fixtures.spacer(), Fixtures.measure(10), Fixtures.spacer(), Fixtures.measure(10)],
      "shown": [true, true, true, true, true],
      "maxLength": 130,
      "spacing": 0,
      "weights": [0, 30, 0, 70, 0]
    });
    compare(a.sizes, [10, 30, 10, 70, 10]);
    // No weight: no room
    compare(BarSizes.allocate({
      "measures": [Fixtures.measure(10), Fixtures.spacer(), Fixtures.measure(10)],
      "shown": [true, true, true],
      "maxLength": 100,
      "spacing": 0,
      "weights": [0, 0, 0]
    }).sizes, [10, 0, 10]);
  }

  function test_insets() {
    const c = Fixtures.runLook("slant", "powerline");
    const section = {
      "first": 0,
      "last": 2,
      "startJoined": false,
      "endJoined": false
    };
    const place = {
      "index": 0,
      "count": 2
    };
    const s = BarShapes.segment({
      "shape": c.shape,
      "grouping": "powerline",
      "opaque": false,
      "index": 0,
      "count": 2,
      "thickness": 30,
      "content": 14
    });
    compare(BarSizes.insets({
      "runLook": c,
      "place": place,
      "host": {
        "background": true,
        "segments": false,
        "fills": false,
        "contentDepth": 14
      },
      "index": 0,
      "section": section
    }), {
      "lead": s.lead,
      "trail": s.trail
    }, "a background: its caps' room");
    compare(BarSizes.insets({
      "runLook": c,
      "place": place,
      "host": {
        "background": true,
        "segments": true,
        "fills": false
      },
      "index": 0,
      "section": section
    }), {
      "lead": 0,
      "trail": 0
    }, "its parts as segments keep their own");
    // A widget whose icon is drawn larger (Battery's 1.1) keeps its caps'
    // room at the icon's height: a capsule's curve is further in there
    const capsule = Fixtures.runLook("capsule", "separate");
    const tall = {
      "background": true,
      "segments": false,
      "fills": false,
      "contentDepth": 14 * 1.1
    };
    compare(BarSizes.insets({
      "runLook": capsule,
      "place": null,
      "host": tall,
      "index": 0,
      "section": section
    }), {
      "lead": 3,
      "trail": 3
    }, "a larger icon: its caps' room at its height");
    compare(BarSizes.insets({
      "runLook": capsule,
      "place": null,
      "host": Object.assign({}, tall, {
        "contentDepth": 14
      }),
      "index": 0,
      "section": section
    }), {
      "lead": 2,
      "trail": 2
    }, "at the bar's font size");
    // Workspaces with its Background on: its cells fill the bar across
    // but for its box's inset (the inner gap), so at an arrow's point
    // (26 thick, a 14 px font) they keep the room their height needs, not
    // a label's
    const arrow = Fixtures.runLook("arrow", "separate", false, 26);
    const cells = gap => ({
          "background": true,
          "segments": false,
          "fills": false,
          "contentDepth": 26 - 2 * gap
        });
    compare(BarSizes.insets({
      "runLook": arrow,
      "place": null,
      "host": cells(0),
      "index": 0,
      "section": section
    }), {
      "lead": 13,
      "trail": 13
    }, "cells the bar's whole thickness: clear of the point's side");
    compare(BarSizes.insets({
      "runLook": arrow,
      "place": null,
      "host": cells(2),
      "index": 0,
      "section": section
    }), {
      "lead": 13,
      "trail": 11
    }, "cells inset by an inner gap of 2");
    compare(BarSizes.insets({
      "runLook": arrow,
      "place": null,
      "host": Object.assign({}, cells(0), {
        "contentDepth": 14
      }),
      "index": 0,
      "section": section
    }).trail, 7, "a label at the font size: less");
    // On a vertical bar a label is turned along it: one line across, as
    // on a horizontal bar, so a capsule's end keeps what it keeps there
    const capsule26 = Fixtures.runLook("capsule", "separate", false, 26);
    const label = {
      "background": true,
      "segments": false,
      "fills": false,
      "contentDepth": 14
    };
    compare(BarSizes.insets({
      "runLook": capsule26,
      "place": null,
      "host": label,
      "index": 0,
      "section": section
    }), {
      "lead": 3,
      "trail": 3
    }, "a vertical bar's label: a horizontal one's room, not the thickness's");
    // A display style's graphic reaching further across than a line
    // (ValueGraphics.depth, as BarWidget's contentDepth takes it)
    // keeps its caps' room at its extent: 26 px bars at a 14 px font
    const graphic = style => Object.assign({}, label, {
        "contentDepth": Math.max(14, ValueGraphics.depth({
          "style": style,
          "vertical": false,
          "thickness": 26,
          "fontSize": 14,
          "room": 26
        }))
      });
    compare(BarSizes.insets({
      "runLook": arrow,
      "place": null,
      "host": graphic("fill"),
      "index": 0,
      "section": section
    }).trail, 7, "a fill: no taller than a line, a label's room");
    compare(BarSizes.insets({
      "runLook": arrow,
      "place": null,
      "host": graphic("ring"),
      "index": 0,
      "section": section
    }).trail, 9, "a ring, 0.62 of the thickness: clear of the arrow's side");
    compare(BarSizes.insets({
      "runLook": arrow,
      "place": null,
      "host": graphic("sparkline"),
      "index": 0,
      "section": section
    }).trail, 8, "a sparkline, inset 0.2 either side");
    compare(BarSizes.insets({
      "runLook": arrow,
      "place": null,
      "host": graphic("stacked"),
      "index": 0,
      "section": section
    }).trail, 12, "stacked's two lines");
    compare(BarSizes.insets({
      "runLook": capsule26,
      "place": null,
      "host": graphic("stacked"),
      "index": 0,
      "section": section
    }), {
      "lead": 8,
      "trail": 8
    }, "stacked's two lines at a capsule's curve: further in than a label's 3");
    // A module declaring nothing fills the thickness (BarWidgetHost's
    // fallback): the capsule's whole curve
    compare(BarSizes.insets({
      "runLook": capsule26,
      "place": null,
      "host": Object.assign({}, label, {
        "contentDepth": undefined
      }),
      "index": 0,
      "section": section
    }), {
      "lead": 13,
      "trail": 13
    }, "none given: the bar's thickness");
    const loose = {
      "background": false,
      "segments": false,
      "fills": false
    };
    compare(BarSizes.insets({
      "runLook": c,
      "place": null,
      "host": loose,
      "index": 1,
      "section": section
    }), {
      "lead": 6,
      "trail": 6
    }, "no background in a powerline: the loose gap");
    compare(BarSizes.insets({
      "runLook": c,
      "place": null,
      "host": loose,
      "index": 0,
      "section": section
    }), {
      "lead": 0,
      "trail": 6
    }, "none at the section's start");
    compare(BarSizes.insets({
      "runLook": c,
      "place": null,
      "host": loose,
      "index": 0,
      "section": Object.assign({}, section, {
        "startJoined": true
      })
    }), {
      "lead": 6,
      "trail": 6
    }, "unless it joins there");
    compare(BarSizes.insets({
      "runLook": c,
      "place": null,
      "host": Object.assign({}, loose, {
        "fills": true
      }),
      "index": 1,
      "section": section
    }), {
      "lead": 0,
      "trail": 0
    }, "a spacer keeps none");
    compare(BarSizes.insets({
      "runLook": Fixtures.runLook("slant", "merged"),
      "place": null,
      "host": loose,
      "index": 1,
      "section": section
    }), {
      "lead": 0,
      "trail": 0
    }, "no loose gap off a powerline");
  }

  function test_drop_order() {
    // Lowest priority first; ties right, left, center, the last listed
    // first; a spacer (null) never goes
    compare(BarSizes.dropOrder([[0, 0], [5, null], [0, -1]]), [[4, 3], [5, 0], [2, 1]]);
    compare(BarSizes.dropOrder([[1], [1], [1]], [0, 1, 2]), [[1], [2], [3]]);
  }

  function test_lowest_priority_drops_answers_the_order_with_its_rule() {
    const sections = [[0, 0], [5, null], [0, -1]];
    compare(BarSizes.lowestPriorityDrops({
      "sections": sections
    }), {
      "orders": BarSizes.dropOrder(sections),
      "rule": "lowestPriorityDrops"
    });
  }
}
