import QtQuick
import QtTest
import qs.components.methods.bar
import "bar/Fixtures.js" as Fixtures

// BarSections' pure rules: the sections' places, joins, rooms and what hides
// when the bar overflows
TestCase {
  name: "BarSections"

  function test_layout_sections_uneven_margins() {
    // A bar whose end makes way for another keeps more clear there
    const s = BarSections.layoutSections({
      "pref": [100, 200, 100],
      "min": [50, 200, 50],
      "length": 1000,
      "margin": [10, 60],
      "gap": 5,
      "lockCenter": false
    });
    compare(s[0].offset, 10);
    compare(s[2].offset, 1000 - 60 - 100);
    compare(s[1].offset, 400, "the center stays centered on the bar");
    // Squeezed into what both margins leave
    const t = BarSections.layoutSections({
      "pref": [300, 0, 300],
      "min": [100, 0, 100],
      "length": 600,
      "margin": [10, 70],
      "gap": 0,
      "lockCenter": false
    });
    compare(t[0].length + t[2].length, 520);
    compare(t[2].offset + t[2].length, 530);
    // Overflow measures the same room
    compare(BarSections.overflowHidden({
      "measures": [[Fixtures.measure(300)], [], [Fixtures.measure(230)]],
      "length": 600,
      "margin": [10, 70],
      "gap": 0,
      "spacing": 0,
      "lockCenter": false
    })[2].length, 1);
    compare(BarSections.overflowHidden({
      "measures": [[Fixtures.measure(300)], [], [Fixtures.measure(230)]],
      "length": 600,
      "margin": 10,
      "gap": 0,
      "spacing": 0,
      "lockCenter": false
    })[2].length, 0);
  }

  // The locked center is _lockedCenter's, with the rule that names it: a
  // 200 center on 1000 with margin 10 sits at 400, a half each side of it
  function test_center_locked_answers_the_frame_with_its_rule() {
    const frame = BarSections.centerLocked({
      "center": 200,
      "length": 1000,
      "margin": 10,
      "gap": 5,
      "hang": {
        "lead": 0,
        "trail": 0
      },
      "centerParts": null
    });
    compare(frame.rule, "centerLocked");
    compare(frame.start, 400);
    compare(frame.length, 200);
    compare(frame.halves, [390, 390]);
    compare(frame.gaps, [5, 5]);
  }

  function test_layout_sections_fits() {
    // 1000 long, margin 10, gap 5: ends hug the margins, center centered
    const s = BarSections.layoutSections({
      "pref": [100, 200, 100],
      "min": [100, 200, 100],
      "length": 1000,
      "margin": 10,
      "gap": 5,
      "lockCenter": false
    });
    compare(s[0].offset, 10);
    compare(s[0].length, 100);
    compare(s[1].offset, 400);
    compare(s[1].length, 200);
    compare(s[2].offset, 890);
    compare(s[2].length, 100);
  }

  function test_layout_sections_center_slides() {
    // A long left side pushes the center right (not locked)
    const s = BarSections.layoutSections({
      "pref": [500, 200, 0],
      "min": [500, 200, 0],
      "length": 1000,
      "margin": 0,
      "gap": 10,
      "lockCenter": false
    });
    compare(s[1].offset, 510);
  }

  function test_layout_sections_lock_center() {
    // Locked, the center stays dead center and the left squeezes instead
    const s = BarSections.layoutSections({
      "pref": [500, 200, 0],
      "min": [100, 200, 0],
      "length": 1000,
      "margin": 0,
      "gap": 10,
      "lockCenter": true
    });
    compare(s[1].offset, 400);
    compare(s[0].length, 390);
  }

  function test_layout_sections_spacers_reach_the_center() {
    // A left side with a spacer stretches to a gap short of the center;
    // the right one without keeps its own length
    const s = BarSections.layoutSections({
      "pref": [100, 200, 100],
      "min": [100, 200, 100],
      "length": 1000,
      "margin": 10,
      "gap": 5,
      "lockCenter": true,
      "centerHang": undefined,
      "fills": [1, 0, 0]
    });
    compare(s[0].offset, 10);
    compare(s[0].length, 385);
    compare(s[1].offset, 400);
    compare(s[2].offset, 890);
    compare(s[2].length, 100);
    // Both sides: each reaches the center
    const both = BarSections.layoutSections({
      "pref": [100, 200, 100],
      "min": [100, 200, 100],
      "length": 1000,
      "margin": 10,
      "gap": 5,
      "lockCenter": true,
      "centerHang": undefined,
      "fills": [1, 0, 2]
    });
    compare(both[0].length, 385);
    compare(both[2].offset, 605);
    compare(both[2].length, 385);
  }

  // Unlocked, with spacers: nothing is centered; every spacer on the bar
  // takes an equal share of its free room, the sections packed end to end
  function test_layout_sections_unlocked_spacers_share_the_bar() {
    // 1000 - 2 × 10 margin - 400 - 2 × 5 gap = 570 free: 190 each
    const s = BarSections.layoutSections({
      "pref": [100, 200, 100],
      "min": [100, 200, 100],
      "length": 1000,
      "margin": 10,
      "gap": 5,
      "lockCenter": false,
      "centerHang": undefined,
      "fills": [1, 1, 1]
    });
    compare(s[0].length, 290);
    compare(s[1].offset, 305);
    compare(s[1].length, 390);
    compare(s[2].offset, 700);
    compare(s[2].offset + s[2].length, 990);
    // No spacers: the center is centered as ever
    compare(BarSections.layoutSections({
      "pref": [100, 200, 100],
      "min": [100, 200, 100],
      "length": 1000,
      "margin": 10,
      "gap": 5,
      "lockCenter": false,
      "centerHang": undefined,
      "fills": [0, 0, 0]
    })[1].offset, 400);
  }

  function test_layout_sections_spacers_never_move_the_center() {
    // Laid out at their minimum gaps first: the locked center stays put,
    // the side only reaching it
    const s = BarSections.layoutSections({
      "pref": [300, 200, 0],
      "min": [300, 200, 0],
      "length": 1000,
      "margin": 0,
      "gap": 10,
      "lockCenter": true,
      "centerHang": undefined,
      "fills": [1, 0, 0]
    });
    compare(s[1].offset, 400);
    compare(s[0].length, 390);
    // Unlocked, nothing is centered: the left spacer takes the room and
    // the center packs against the end
    const t = BarSections.layoutSections({
      "pref": [500, 200, 0],
      "min": [500, 200, 0],
      "length": 1000,
      "margin": 0,
      "gap": 10,
      "lockCenter": false,
      "centerHang": undefined,
      "fills": [1, 0, 0]
    });
    compare(t[1].offset, 800);
    compare(t[0].length, 790);
  }

  function test_layout_sections_spacers_share_with_no_center() {
    // 1000 - 2 × 10 margin - 100 - 100 - a 5 gap = 775 free: one spacer
    // left and three right share it 1:3
    const s = BarSections.layoutSections({
      "pref": [100, 0, 100],
      "min": [100, 0, 100],
      "length": 1000,
      "margin": 10,
      "gap": 5,
      "lockCenter": false,
      "centerHang": undefined,
      "fills": [1, 0, 3]
    });
    compare(s[0].length, 100 + 775 / 4);
    compare(s[2].offset, 10 + 100 + 775 / 4 + 5);
    compare(s[2].offset + s[2].length, 990);
    // A spacer on one side only: that side takes it all
    const one = BarSections.layoutSections({
      "pref": [100, 0, 100],
      "min": [100, 0, 100],
      "length": 1000,
      "margin": 10,
      "gap": 5,
      "lockCenter": false,
      "centerHang": undefined,
      "fills": [0, 0, 1]
    });
    compare(one[0].length, 100);
    compare(one[2].offset, 115);
    compare(one[2].length, 875);
  }

  function test_section_rooms() {
    // Unlocked: what the others and the gaps leave, 1000 less 10 each end
    compare(BarSections.sectionRooms({
      "pref": [100, 200, 100],
      "length": 1000,
      "margin": 10,
      "gap": 5,
      "lockCenter": false
    }), [980 - 300 - 10, 980 - 200 - 10, 980 - 300 - 10]);
    // An empty side takes no gap from the others
    compare(BarSections.sectionRooms({
      "pref": [100, 200, 0],
      "length": 1000,
      "margin": 10,
      "gap": 5,
      "lockCenter": false
    }), [980 - 200 - 5, 980 - 100 - 5, 980 - 300 - 10]);
    // Locked: a side gets its half beside the centered center
    compare(BarSections.sectionRooms({
      "pref": [100, 200, 100],
      "length": 1000,
      "margin": 10,
      "gap": 5,
      "lockCenter": true
    }), [400 - 10 - 5, 980, 1000 - 10 - 600 - 5]);
  }

  function test_layout_sections_center_hang() {
    // A 20 px divider (and 10 spacing) trailing the center: its 170 px of
    // content stays centered, the divider sitting in the gap after it
    const hang = {
      "lead": 0,
      "trail": 30
    };
    const s = BarSections.layoutSections({
      "pref": [0, 200, 100],
      "min": [0, 200, 100],
      "length": 1000,
      "margin": 0,
      "gap": 10,
      "lockCenter": false,
      "centerHang": hang
    });
    compare(s[1].offset, 415);
    compare(s[2].offset, 900);
    // Locked: centered too, the right half losing the divider's room
    const locked = BarSections.layoutSections({
      "pref": [0, 200, 600],
      "min": [0, 200, 0],
      "length": 1000,
      "margin": 0,
      "gap": 10,
      "lockCenter": true,
      "centerHang": hang
    });
    compare(locked[1].offset, 415);
    compare(locked[2].length, 375);
  }

  function test_layout_sections_squeeze_and_scale() {
    // 300 of room: 400 preferred squeezed halfway to the 200 minimum
    const squeezed = BarSections.layoutSections({
      "pref": [200, 0, 200],
      "min": [100, 0, 100],
      "length": 300,
      "margin": 0,
      "gap": 0,
      "lockCenter": false
    });
    compare(squeezed[0].length, 150);
    compare(squeezed[2].length, 150);
    // 100 of room: even the minimums don't fit, so they're scaled down
    const scaled = BarSections.layoutSections({
      "pref": [200, 0, 200],
      "min": [100, 0, 100],
      "length": 100,
      "margin": 0,
      "gap": 0,
      "lockCenter": false
    });
    compare(scaled[0].length, 50);
  }

  function test_overflow_hidden_nothing_when_it_fits() {
    const hidden = BarSections.overflowHidden({
      "measures": [[Fixtures.measure(100)], [Fixtures.measure(100)], [Fixtures.measure(100)]],
      "length": 1000,
      "margin": 0,
      "gap": 10,
      "spacing": 4,
      "lockCenter": false
    });
    compare(hidden, [[], [], []]);
  }

  function test_overflow_hidden_key_is_equal_for_equal_membership() {
    // A widget growing by 9 px with room to spare hides no one else: the
    // key BarContainer follows is the same string
    const key = pref => JSON.stringify(BarSections.overflowHidden({
        "measures": [[Fixtures.measure(100)], [Fixtures.measure(pref)], [Fixtures.measure(100, 100, 5)]],
        "length": 1000,
        "margin": 0,
        "gap": 10,
        "spacing": 4,
        "lockCenter": false
      }));
    compare(key(100), key(109));
    verify(key(100) !== key(900), "a widget crowded out changes it");
  }

  function test_overflow_hidden_drops_lowest_priority() {
    // 250 of room for 300: the priority-0 widget goes, wherever it is
    const hidden = BarSections.overflowHidden({
      "measures": [[Fixtures.measure(100, 100, 5)], [Fixtures.measure(100, 100, 0)], [Fixtures.measure(100, 100, 5)]],
      "length": 250,
      "margin": 0,
      "gap": 0,
      "spacing": 0,
      "lockCenter": false
    });
    compare(hidden, [[], [0], []]);
  }

  function test_overflow_hidden_ties_go_right_left_center() {
    // Equal priorities: the right section first, its last widget first
    const hidden = BarSections.overflowHidden({
      "measures": [[Fixtures.measure(100)], [Fixtures.measure(100)], [Fixtures.measure(50), Fixtures.measure(50)]],
      "length": 250,
      "margin": 0,
      "gap": 0,
      "spacing": 0,
      "lockCenter": false
    });
    compare(hidden, [[], [], [1]]);
    // ...then the left, the center last
    const more = BarSections.overflowHidden({
      "measures": [[Fixtures.measure(100)], [Fixtures.measure(100)], [Fixtures.measure(100)]],
      "length": 150,
      "margin": 0,
      "gap": 0,
      "spacing": 0,
      "lockCenter": false
    });
    compare(more, [[0], [], [0]]);
  }

  function test_overflow_hidden_restores_what_fits() {
    // Dropping the big priority-1 widget leaves room to bring back the
    // priority-0 one dropped before it
    const hidden = BarSections.overflowHidden({
      "measures": [[Fixtures.measure(100, 100, 0), Fixtures.measure(300, 300, 1)], [], [Fixtures.measure(100, 100, 2)]],
      "length": 350,
      "margin": 0,
      "gap": 0,
      "spacing": 0,
      "lockCenter": false
    });
    compare(hidden, [[1], [], []]);
  }

  function test_overflow_hidden_never_drops_spacers() {
    // A spacer's minimum gap counts, but a widget goes instead of it
    const hidden = BarSections.overflowHidden({
      "measures": [[Fixtures.measure(100), Fixtures.spacer(50), Fixtures.measure(100, 100, 1)], [], []],
      "length": 220,
      "margin": 0,
      "gap": 0,
      "spacing": 10,
      "lockCenter": false
    });
    compare(hidden, [[0], [], []]);
    // Collapsed spacers take no room: 100 + a gap + 100 fits 210
    compare(BarSections.overflowHidden({
      "measures": [[Fixtures.measure(100), Fixtures.spacer(), Fixtures.measure(100)], [], []],
      "length": 210,
      "margin": 0,
      "gap": 0,
      "spacing": 10,
      "lockCenter": false
    }), [[], [], []]);
  }

  function test_overflow_hidden_lock_center_only_the_overflowing_half() {
    // Center 200 in 1000 leaves 400 each side; only the left overflows
    const hidden = BarSections.overflowHidden({
      "measures": [[Fixtures.measure(300), Fixtures.measure(300)], [Fixtures.measure(200)], [Fixtures.measure(300)]],
      "length": 1000,
      "margin": 0,
      "gap": 0,
      "spacing": 0,
      "lockCenter": true
    });
    compare(hidden, [[1], [], []]);
  }

  function test_overflow_hidden_lock_center_center_alone_overflows() {
    // The center can't fit the bar even alone: it loses its own widgets,
    // and the sides keep theirs
    const hidden = BarSections.overflowHidden({
      "measures": [[Fixtures.measure(50)], [Fixtures.measure(300), Fixtures.measure(300), Fixtures.measure(300)], [Fixtures.measure(50)]],
      "length": 800,
      "margin": 0,
      "gap": 0,
      "spacing": 0,
      "lockCenter": true
    });
    compare(hidden, [[], [2], []]);
    // A center that fits alone is never touched for a crowded side
    const side = BarSections.overflowHidden({
      "measures": [[Fixtures.measure(500)], [Fixtures.measure(600)], []],
      "length": 800,
      "margin": 0,
      "gap": 0,
      "spacing": 0,
      "lockCenter": true
    });
    compare(side, [[0], [], []]);
  }

  function test_overflow_hidden_lock_center_center_hang() {
    // A 30 px divider trailing the 200 px center: centered on its 170 px of
    // content it starts at 415, leaving 415 on the left and 385 on the right
    const divider = Object.assign(Fixtures.measure(30), {
      "divides": true
    });
    const hidden = BarSections.overflowHidden({
      "measures": [[Fixtures.measure(410)], [Fixtures.measure(170), divider], [Fixtures.measure(390)]],
      "length": 1000,
      "margin": 0,
      "gap": 0,
      "spacing": 0,
      "lockCenter": true
    });
    compare(hidden, [[], [], [0]]);
  }

  function divider() {
    return {
      "pref": 4,
      "min": 4,
      "priority": 0,
      "divides": true
    };
  }

  // Joined where a side's spacer pushed a widget against the next section
  function test_section_joins() {
    // left [m m spacer m], center [m spacer m], right [m spacer m m]
    const example = [[Fixtures.measure(40), Fixtures.measure(40), Fixtures.spacer(), Fixtures.measure(40)], [Fixtures.measure(40), Fixtures.spacer(4), Fixtures.measure(40)], [Fixtures.measure(40), Fixtures.spacer(), Fixtures.measure(40), Fixtures.measure(40)]];
    compare(BarSectionLayout.sectionJoins(example), {
      "leftCenter": true,
      "centerRight": true,
      "leftRight": false
    });
    // A spacer at the side's end facing the center: its widgets are away
    const away = [[Fixtures.measure(40), Fixtures.spacer()], [Fixtures.measure(40)], [Fixtures.spacer(), Fixtures.measure(40)]];
    compare(BarSectionLayout.sectionJoins(away), {
      "leftCenter": false,
      "centerRight": false,
      "leftRight": false
    });
    // No spacer: never joined, however close the side is crowded
    const crowded = [[Fixtures.measure(400)], [Fixtures.measure(200)], [Fixtures.measure(400)]];
    compare(BarSectionLayout.sectionJoins(crowded).leftCenter, false);
    // A Separator facing the boundary keeps it split
    const divided = [[Fixtures.spacer(), Fixtures.measure(40), divider()], [Fixtures.measure(40)], []];
    compare(BarSectionLayout.sectionJoins(divided).leftCenter, false);
    // A widget showing nothing is passed over: the one before it faces
    compare(BarSectionLayout.sectionJoins([[Fixtures.spacer(), Fixtures.measure(40), Fixtures.measure(0)], [Fixtures.measure(40)], []]).leftCenter, true);
    compare(BarSectionLayout.sectionJoins([[Fixtures.measure(40), Fixtures.spacer(), Fixtures.measure(0)], [Fixtures.measure(40)], []]).leftCenter, false);
    // No center: the sides join where either has a spacer
    compare(BarSectionLayout.sectionJoins([[Fixtures.measure(40)], [], [Fixtures.spacer(), Fixtures.measure(40)]]).leftRight, false);
    compare(BarSectionLayout.sectionJoins([[Fixtures.measure(40)], [], [Fixtures.measure(40), Fixtures.spacer()]]).leftRight, true);
    compare(BarSectionLayout.sectionJoins([[Fixtures.measure(40)], [], [Fixtures.measure(40)]]).leftRight, false);
  }

  // A joined boundary keeps its own gap; the locked center never moves
  function test_layout_sections_joined_gaps() {
    const gaps = BarSections.boundaryGaps({
      "leftCenter": true,
      "centerRight": false,
      "leftRight": false
    }, 10, 0);
    compare(gaps, {
      "lc": 0,
      "cr": 10,
      "lr": 10
    });
    const s = BarSections.layoutSections({
      "pref": [300, 200, 100],
      "min": [300, 200, 100],
      "length": 1000,
      "margin": 0,
      "gap": gaps,
      "lockCenter": true,
      "centerHang": undefined,
      "fills": [1, 0, 1]
    });
    compare(s[1].offset, 400);
    compare(s[0].length, 400);
    compare(s[2].offset, 610);
    compare(BarSections.sectionRooms({
      "pref": [300, 200, 100],
      "length": 1000,
      "margin": 0,
      "gap": gaps,
      "lockCenter": true
    }), [400, 1000, 390]);
    // A number is every boundary's gap, as before
    compare(BarSections.layoutSections({
      "pref": [300, 200, 100],
      "min": [300, 200, 100],
      "length": 1000,
      "margin": 0,
      "gap": 10,
      "lockCenter": true,
      "centerHang": undefined,
      "fills": [1, 0, 1]
    })[0].length, 390);
  }

  // A center spacer pushes the center's outer group to the side; the
  // pinned group stays dead center
  function test_layout_sections_center_spacers() {
    const centerParts = {
      "lead": 0,
      "core": 120,
      "trail": 40,
      "leadFills": 0,
      "trailFills": 1
    };
    const s = BarSections.layoutSections({
      "pref": [100, 160, 100],
      "min": [100, 160, 100],
      "length": 1000,
      "margin": 0,
      "gap": 10,
      "lockCenter": true,
      "centerHang": undefined,
      "fills": [0, 0, 0],
      "centerParts": centerParts
    });
    compare(s[0].length, 100);
    compare(s[1].offset, 440);
    compare(s[1].trailShare, 290);
    compare(s[1].length, 450);
    compare(s[2].offset, 900);
    // The editor's rooms: each side's half beside the pinned group and the
    // outer group pushed onto it
    compare(BarSections.sectionRooms({
      "pref": [100, 160, 100],
      "length": 1000,
      "margin": 0,
      "gap": 10,
      "lockCenter": true,
      "centerHang": undefined,
      "centerParts": centerParts
    }), [430, 1000, 390]);
    // Unlocked: the center's spacer shares the bar's room with any others
    const u = BarSections.layoutSections({
      "pref": [100, 160, 100],
      "min": [100, 160, 100],
      "length": 1000,
      "margin": 0,
      "gap": 10,
      "lockCenter": false,
      "centerHang": undefined,
      "fills": [0, 1, 0],
      "centerParts": centerParts
    });
    compare(u[1].offset, 110);
    compare(u[1].length, 780);
    compare(u[1].leadShare, undefined);
    compare(u[2].offset, 900);
  }

  // A side's spacer and the center's beside it share the half equally
  function test_layout_sections_center_and_side_spacers_share() {
    const centerParts = {
      "lead": 0,
      "core": 100,
      "trail": 0,
      "leadFills": 1,
      "trailFills": 0
    };
    const s = BarSections.layoutSections({
      "pref": [100, 100, 0],
      "min": [100, 100, 0],
      "length": 1000,
      "margin": 0,
      "gap": 10,
      "lockCenter": true,
      "centerHang": undefined,
      "fills": [1, 0, 0],
      "centerParts": centerParts
    });
    compare(s[0].length, 270);
    compare(s[1].offset, 280);
    compare(s[1].leadShare, 170);
    compare(s[1].offset + s[1].leadShare, 450);
  }

  // A center spacer pushing its outer group out joins it to the side
  function test_section_joins_center_spacers() {
    const joins = BarSectionLayout.sectionJoins([[Fixtures.measure(40)], [Fixtures.measure(40), Fixtures.spacer(), Fixtures.measure(40), Fixtures.spacer(), Fixtures.measure(40)], [Fixtures.measure(40)]]);
    compare(joins.leftCenter, true);
    compare(joins.centerRight, true);
    // The pinned group isn't pushed: no join on its side
    compare(BarSectionLayout.sectionJoins([[Fixtures.measure(40)], [Fixtures.measure(40), Fixtures.measure(40), Fixtures.spacer(), Fixtures.measure(40)], [Fixtures.measure(40)]]).leftCenter, false);
    // Unlocked, a spacer anywhere packs the sections: every boundary joins
    compare(BarSectionLayout.sectionJoins([[Fixtures.measure(40)], [Fixtures.measure(40), Fixtures.measure(40), Fixtures.spacer(), Fixtures.measure(40)], [Fixtures.measure(40)]], false).leftCenter, true);
    compare(BarSectionLayout.sectionJoins([[Fixtures.measure(40)], [Fixtures.measure(40)], [Fixtures.measure(40)]], false).leftCenter, false);
  }

  // A joined boundary's gap counts towards what fits
  function test_overflow_hidden_joined_gap() {
    // 495 + 500 + a 10 gap overflows 1000; joined (gap 0) it fits
    const measures = [[Fixtures.measure(495, 495, 0), Fixtures.spacer(0)], [], [Fixtures.measure(500, 500, 1)]];
    compare(BarSections.overflowHidden({
      "measures": measures,
      "length": 1000,
      "margin": 0,
      "gap": 10,
      "spacing": 0,
      "lockCenter": false
    }), [[0], [], []]);
    const joined = [[Fixtures.spacer(0), Fixtures.measure(495, 495, 0)], [], [Fixtures.measure(500, 500, 1)]];
    compare(BarSections.overflowHidden({
      "measures": joined,
      "length": 1000,
      "margin": 0,
      "gap": BarSections.boundaryGaps(BarSectionLayout.sectionJoins(joined, false), 10, 0),
      "spacing": 0,
      "lockCenter": false
    }), [[], [], []]);
  }

  // Locked with no center, a side's gap is the left|right one, as the
  // layout takes it: joined (gap 0), 495 and 500 fit their halves
  function test_locked_no_center_joined_gap() {
    const measures = [[Fixtures.spacer(0), Fixtures.measure(495)], [], [Fixtures.measure(500)]];
    const gaps = BarSections.boundaryGaps(BarSectionLayout.sectionJoins(measures, true), 10, 0);
    compare(gaps.lr, 0);
    const s = BarSections.layoutSections({
      "pref": [495, 0, 500],
      "min": [495, 0, 500],
      "length": 1000,
      "margin": 0,
      "gap": gaps,
      "lockCenter": true,
      "centerHang": undefined,
      "fills": [1, 0, 0]
    });
    compare([s[0].length, s[2].length], [500, 500]);
    compare(BarSections.overflowHidden({
      "measures": measures,
      "length": 1000,
      "margin": 0,
      "gap": gaps,
      "spacing": 0,
      "lockCenter": true
    }), [[], [], []]);
    compare(BarSections.sectionRooms({
      "pref": [495, 0, 500],
      "length": 1000,
      "margin": 0,
      "gap": gaps,
      "lockCenter": true
    }), [500, 1000, 500]);
  }

  // A locked center's outer group keeps its full size on its half (the
  // center is never squeezed), so the side beside it must fit at its
  // minimum in what's left, else a widget is hidden
  function test_overflow_hidden_center_outer_group_at_full_size() {
    // Pinned [100 100] centered at 400; the left half's 400 holds the
    // outer 200 and a 10 gap, leaving 190 for a side of minimum 300
    const measures = [[Fixtures.measure(380, 300, 0)], [Fixtures.measure(200, 40, 1), Fixtures.spacer(), Fixtures.measure(100, 100, 1), Fixtures.measure(100, 100, 1)], []];
    compare(BarSections.overflowHidden({
      "measures": measures,
      "length": 1000,
      "margin": 0,
      "gap": 10,
      "spacing": 0,
      "lockCenter": true
    }), [[0], [], []]);
  }
}
