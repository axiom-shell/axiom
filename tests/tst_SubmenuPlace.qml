import QtQuick
import QtTest
import qs.components.methods.bar
import qs.components.methods.chrome
import qs.components.methods.placement
import "bar/Fixtures.js" as BarFixtures
import "placement/Fixtures.js" as Fixtures

// How a submenu is placed on its parent's side (SubmenuPlace): its join on the
// parent's bar side, its place along the side, the stretch it asks of the
// parent's box, and its record when there is no parent
TestCase {
  name: "SubmenuPlace"

  // A submenu joined at its parent's bar side, opening toward the end
  // (radius 14, so a fillet and its corner take 28): the parent's island
  // runs 400..600 as its box stretches it, its neighbour 700..900
  function test_submenu_join_data() {
    const pills = [
      {
        "start": 100,
        "length": 200
      },
      {
        "start": 420,
        "length": 160
      },
      {
        "start": 700,
        "length": 200
      }
    ];
    const own = {
      "index": 1,
      "start": 400,
      "end": 600
    };
    const base = {
      "pills": pills,
      "own": own,
      "radius": 14,
      "stroke": 2,
      "merge": 16,
      "stretchFrom": 0,
      "stretchTo": 1000
    };
    const row = (tag, extra, fillet, end, endSquare) => ({
          "tag": tag,
          "p": Object.assign({}, base, extra),
          "fillet": fillet,
          "end": end,
          "endSquare": endSquare
        });
    return [
      // Short of the neighbour by more than the merge: straight, squared
      row("straight to the wall", {
        "wall": 650
      }, false, 650, true),
      // The wall lands on the neighbour: the fillet and its corner curve
      // into it, the island carried on to merge with it (the 90° corner)
      row("lands on the neighbour", {
        "wall": 750
      }, true, 778, false),
      // Within the merge of the neighbour: it'd merge, so fillet too
      row("within merge of the neighbour", {
        "wall": 690
      }, true, 718, false),
      // Further than the merge, but within the fillet, its corner and the
      // merge: carried on, as a pill bar's joined end is
      // (EdgeAttach.pillJoinFilleted)
      row("within the fillet and merge of the neighbour", {
        "wall": 670
      }, true, 698, false),
      // ...and just past that: straight
      row("past the fillet and merge of the neighbour", {
        "wall": 655
      }, false, 655, true),
      // Near the neighbour's far end: carried on past it for the fillet
      row("past most of the neighbour", {
        "wall": 890
      }, true, 918, false),
      // Its own island already carries on past the wall a little: carried
      // on past the fillet, never a bare T
      row("own island past the wall", {
        "wall": 590
      }, true, 618, false),
      // ...and well past it: the same, inside what it already covers
      row("own island well past the wall", {
        "wall": 500
      }, true, 600, false),
      // No room to grow past the wall: straight at the limit
      row("fillet past the limit", {
        "wall": 750,
        "stretchTo": 760
      }, false, 750, true),
      // Toward the start: mirrored, the first island its neighbour (its
      // start: test_submenu_join_before_reaches); its end stays put
      row("before: straight", {
        "wall": 350,
        "before": true
      }, false, 600, false), row("before: lands on the neighbour", {
        "wall": 250,
        "before": true
      }, true, 600, false)];
  }

  function test_submenu_join(data) {
    const j = SubmenuPlace.joinOf(data.p);
    compare(j.fillet, data.fillet);
    compare(j.stretch.end, data.end);
    compare(j.stretch.endSquare, data.endSquare);
    compare(j.stretch.index, 1);
  }

  function test_submenu_join_before_reaches() {
    const pills = [
      {
        "start": 100,
        "length": 200
      },
      {
        "start": 420,
        "length": 160
      }
    ];
    const p = {
      "pills": pills,
      "own": {
        "index": 1,
        "start": 400,
        "end": 600
      },
      "radius": 14,
      "stroke": 2,
      "merge": 16,
      "stretchFrom": 0,
      "stretchTo": 1000,
      "before": true
    };
    const straight = SubmenuPlace.joinOf(Object.assign({}, p, {
      "wall": 350
    }));
    compare(straight.stretch.start, 350);
    verify(straight.stretch.startSquare);
    const landed = SubmenuPlace.joinOf(Object.assign({}, p, {
      "wall": 250
    }));
    compare(landed.stretch.start, 222);
    verify(!landed.stretch.startSquare);
  }

  function test_submenu_join_off_a_pill() {
    // On the border's or a solid bar's stroke: a fillet where the stroke
    // runs on past it, nothing stretched
    const p = {
      "own": null,
      "radius": 14,
      "stroke": 2,
      "strokeFrom": 0,
      "strokeTo": 1000
    };
    const fits = SubmenuPlace.joinOf(Object.assign({}, p, {
      "wall": 900
    }));
    verify(fits.fillet);
    compare(fits.stretch, null);
    verify(!SubmenuPlace.joinOf(Object.assign({}, p, {
      "wall": 990
    })).fillet);
    verify(SubmenuPlace.joinOf(Object.assign({}, p, {
      "wall": 40,
      "before": true
    })).fillet);
  }

  // A submenu along its parent's side (100..500 at rest; radius 14, so a
  // fillet and the parent's corner take `need`), on a screen 0..1000
  function test_submenu_place() {
    const need = ChromeEngine.filletMargin({
      "strokeWidth": 2,
      "radius": 14
    }).margin + 14;
    const at = extra => SubmenuPlace.place(Object.assign({
        "attach": {
          "start": 100,
          "length": 400
        },
        "wanted": 200,
        "length": 100,
        "screenFrom": 0,
        "screenTo": 1000,
        "gap": 24,
        "stroke": 2,
        "radius": 14
      }, extra));
    // Level with its item
    compare(at({}).start, 200);
    compare(at({}).end, 300);
    // Near a cornered end, it keeps its fillet clear of the parent's corner
    const cornered = at({
      "wanted": 380
    });
    compare(cornered.end, 500 - need);
    verify(!cornered.endFlush);
    // Just short of a free end, nudged up to it, running flush (further
    // short, nudged back for its fillet, whichever is nearer)
    const free = at({
      "wanted": 395,
      "freeBottom": true
    });
    compare(free.end, 500);
    verify(free.endFlush);
    compare(free.grow, 0);
    const back = at({
      "wanted": 380,
      "freeBottom": true
    });
    compare(back.end, 500 - need);
    verify(!back.endFlush);
    // Joined at the bar side, it reaches the stroke there
    const joined = at({
      "wanted": 110,
      "joinTop": true,
      "joinLine": 60
    });
    verify(joined.startJoined);
    compare(joined.start, 60);
    // Kept on the screen
    compare(at({
      "attach": {
        "start": 800,
        "length": 400
      },
      "wanted": 950
    }).start, 900);
    // Longer than the side, growing up it hangs past the side's top
    const up = at({
      "attach": {
        "start": 600,
        "length": 100
      },
      "wanted": 600,
      "length": 300,
      "growsUp": true
    });
    compare(up.end, 700 - need);
    verify(up.start < 600);
    // With radius 0, at a free end it runs flush, its wall continuing the
    // parent's edge there (not cut short by its backfill)
    const sharp = at({
      "wanted": 100,
      "freeTop": true,
      "radius": 0
    });
    compare(sharp.start, 100);
    verify(sharp.startFlush);
  }

  // What a submenu asks of its parent's box: the corners it squares are the
  // ones of the side it opens on (the far one, and off a side edge the near
  // one); beside a side edge's parent the stretch's top and bottom flags
  function test_parent_stretch_corners() {
    const stretch = flags => Object.assign({
        "start": 100,
        "end": 450,
        "startSquare": false,
        "endSquare": false
      }, flags);
    const asked = (edgeName, side, flags) => SubmenuPlace.parentStretchOf({
        "parent": {
          "edgeName": edgeName,
          "box": {
            "y": 100,
            "height": 300
          }
        },
        "side": side
      }, {
        "startJoined": true,
        "endJoined": false,
        "stretch": stretch(flags)
      });
    // A top edge's parent: opening right with a bottom stretch squares the end corner, left the start corner
    const right = asked("top", "right", {
      "endSquare": true
    });
    verify(right.endSquareCorner);
    verify(!right.startSquareCorner);
    verify(!right.startSquareNear && !right.endSquareNear);
    compare(right.bottom, 50);
    compare(right.top, 0);
    verify(right.joined);
    const left = asked("top", "left", {
      "endSquare": true
    });
    verify(left.startSquareCorner);
    verify(!left.endSquareCorner);
    // ...and its near corner is the top one, on the side it opens on
    const near = asked("top", "right", {
      "startSquare": true
    });
    verify(near.endSquareNear);
    verify(!near.startSquareNear && !near.endSquareCorner);
    verify(asked("top", "left", {
      "startSquare": true
    }).startSquareNear);
    // A left edge's parent: the stretch's top squares the start corner, its bottom the end one, whichever side, and no near corner
    const edge = asked("left", "right", {
      "startSquare": true
    });
    verify(edge.startSquareCorner);
    verify(!edge.endSquareCorner);
    verify(!edge.startSquareNear && !edge.endSquareNear);
    verify(!edge.joined);
    verify(asked("left", "left", {
      "endSquare": true
    }).endSquareCorner);
    // A bottom edge's far corner is the top one
    verify(asked("bottom", "right", {
      "startSquare": true
    }).endSquareCorner);
  }

  // A submenu whose parent isn't known yet (its adapter's first evaluation may come before its parent's) answers what it does without content, on the right, and throws nothing
  function test_submenu_without_a_parent() {
    for (const parent of [null, undefined])
      for (const content of [
        {
          "length": 120,
          "depth": 150
        },
        null]) {
        const input = Fixtures.submenuRightSolve();
        input.request = Object.assign({}, input.request, {
          "parent": parent,
          "content": content
        });
        const result = PlacementEngine.solve(input);
        const tag = `${parent} ${JSON.stringify(content)}`;
        compare(result.side, "right", tag);
        compare(result.slideEdge, {
          "edgeName": "left"
        }, tag);
        compare(result.attach.barId, "", tag);
        compare(result.room.across, 0, tag);
        verify(result.room.along > 0, tag);
        for (const path of ["box", "join", "parentStretch", "outline", "footprint", "window"])
          compare(result[path], null, tag + " " + path);
        compare(result.ends.start.outcome, "free", tag);
        compare(result.ends.end.outcome, "free", tag);
        compare(result.ends.start.fillet, input.env.radius, tag);
        compare(result.rules.box, null, tag);
        compare(result.rules.side, "sideByRoom", tag);
      }
  }
}
