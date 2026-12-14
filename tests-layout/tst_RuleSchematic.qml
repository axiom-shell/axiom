import QtQuick
import QtTest
import qs.config
import qs.components.methods.windowrules
import qs.components.views.WindowRules

// RuleSchematic: the mini screen, the window at the place the helper gives
// (solid, stand-in or ghost), and the effects row, inside the narrowest
// tile's preview box, at the default font and a large one.
TestCase {
  id: root

  name: "RuleSchematic"
  when: windowShown
  visible: true
  width: 400
  height: 300

  readonly property var screenSize: ({
      "width": 1920,
      "height": 1080
    })

  Harness {
    id: harness
  }

  FontMetrics {
    id: captionMetrics

    font.family: Appearance.fontFamily
    font.pixelSize: Style.typeCaption
  }

  Component {
    id: schematicComp

    RuleSchematic {
      emblem: null
      screenSize: root.screenSize
    }
  }

  function initTestCase() {
    harness.configure({});
  }

  // The narrowest tile's preview box, as EntryHome sizes it (a tile's width
  // less the insets, its height less the title and one caption line)
  function boxSize() {
    const tile = Widget.textPx(228);
    const inset = Style.space3;
    return {
      "width": tile - 2 * inset,
      "height": tile - 2 * inset - Widget.height - captionMetrics.lineSpacing
    };
  }

  function entry(key, value, applies) {
    return {
      "group": "window",
      "key": key,
      "value": value ?? true,
      "applies": applies ?? true
    };
  }

  function make(effects) {
    const box = root.boxSize();
    return createTemporaryObject(schematicComp, root, {
      "effects": effects,
      "width": box.width,
      "height": box.height
    });
  }

  function named(item, name) {
    return harness.findAll(item, it => it.objectName === name);
  }

  function inside(inner, outer, what) {
    const at = inner.mapToItem(outer, 0, 0);
    verify(at.x >= -0.5 && at.y >= -0.5 && at.x + inner.width <= outer.width + 0.5 && at.y + inner.height <= outer.height + 0.5, what + " lies in the box");
  }

  // More effects than the row holds (12 fit the narrowest row at the default
  // font, so the test sets every key a rule has)
  function manyEffects() {
    return WindowRuleSchematic.windowKeys.concat(WindowRuleSchematic.shellKeys).map((key, i) => root.entry(key, key === "size" ? {
        "width": 800,
        "height": 600
      } : true, i % 3 !== 0));
  }

  function checkOverflow() {
    const all = root.manyEffects();
    const item = root.make(all);
    const screen = root.named(item, "screen")[0];
    verify(screen.y >= item.tagRoom - 0.5, "the screen starts under the tag band");
    root.inside(screen, item, "screen");
    root.inside(root.named(item, "window")[0], screen, "window");
    const effects = root.named(item, "effect");
    const more = root.named(item, "more")[0];
    verify(effects.length > 0 && effects.length < all.length, "some effects shown");
    for (const icon of effects) {
      root.inside(icon, item, "effect");
      fuzzyCompare(icon.width, Style.iconSm, 0.5);
      fuzzyCompare(icon.height, more.height, 0.5);
    }
    verify(more.visible);
    compare(more.text, "+" + (all.length - effects.length));
    root.inside(more, item, "more");
    verify(more.implicitHeight <= more.height + 0.5, "the +n's text fits its row");
    verify(more.mapToItem(item, 0, 0).y + (more.height + more.implicitHeight) / 2 <= item.height + 0.5, "the +n's text ends inside the box");
    const last = effects[effects.length - 1].mapToItem(item, 0, 0).x + effects[effects.length - 1].width;
    verify(last + Style.space1 <= more.mapToItem(item, 0, 0).x + 0.5, "the more sits a gap after the last effect");
  }

  function test_every_effect_overflows_into_a_count() {
    root.checkOverflow();
  }

  function test_every_effect_overflows_into_a_count_at_a_large_font() {
    harness.configure({
      "fontSize": 22
    });
    root.checkOverflow();
    harness.configure({});
  }

  function test_fullscreen_covers_the_screen() {
    const item = root.make([root.entry("fullscreen")]);
    const screen = root.named(item, "screen")[0];
    const win = root.named(item, "window")[0];
    verify(win.visible);
    const at = win.mapToItem(screen, 0, 0);
    fuzzyCompare(at.x, 0, 0.5);
    fuzzyCompare(at.y, 0, 0.5);
    fuzzyCompare(win.width, screen.width, 0.5);
    fuzzyCompare(win.height, screen.height, 0.5);
  }

  function test_maximized_is_the_work_area() {
    const item = root.make([root.entry("maximize")]);
    const screen = root.named(item, "screen")[0];
    const win = root.named(item, "window")[0];
    const m = WindowRuleSchematic.workInset;
    const at = win.mapToItem(screen, 0, 0);
    fuzzyCompare(at.x, m * screen.width, 0.5);
    fuzzyCompare(at.y, m * screen.height, 0.5);
    fuzzyCompare(win.width, (1 - 2 * m) * screen.width, 0.5);
    fuzzyCompare(win.height, (1 - 2 * m) * screen.height, 0.5);
  }

  function test_unset_size_draws_a_stand_in() {
    const item = root.make([root.entry("float")]);
    verify(root.named(item, "standIn")[0].visible);
    verify(!root.named(item, "window")[0].visible);
    verify(root.named(item, "outline")[0].visible);
    compare(root.named(item, "outline")[0].ink, Style.accent);
  }

  function test_a_sized_and_centred_float_is_solid() {
    const item = root.make([root.entry("float"), root.entry("size", {
        "width": 960,
        "height": 540
      }), root.entry("center")]);
    verify(root.named(item, "window")[0].visible);
    verify(!root.named(item, "standIn")[0].visible);
    verify(!root.named(item, "outline")[0].visible);
  }

  function test_no_effects_draws_only_the_ghost() {
    const item = root.make([]);
    verify(root.named(item, "outline")[0].visible);
    compare(root.named(item, "outline")[0].ink, Style.borderStrong);
    verify(!root.named(item, "window")[0].visible);
    verify(!root.named(item, "standIn")[0].visible);
    compare(root.named(item, "effect").length, 0);
  }

  function test_unknown_effects_draw_the_screen_alone() {
    const item = root.make(null);
    verify(root.named(item, "screen")[0].visible);
    verify(!root.named(item, "window")[0].visible);
    verify(!root.named(item, "standIn")[0].visible);
    verify(!root.named(item, "outline")[0].visible);
    compare(root.named(item, "effect").length, 0);
    verify(!root.named(item, "more")[0].visible);
  }

  function test_an_effect_that_does_not_apply_is_greyed() {
    const item = root.make([root.entry("fullscreen"), root.entry("maximize", true, false)]);
    const effects = root.named(item, "effect");
    compare(effects.length, 2);
    compare(effects[0].opacity, 1);
    compare(effects[1].opacity, Style.opacityDisabled);
    // place ignores it: fullscreen's rect, not the work area
    const screen = root.named(item, "screen")[0];
    fuzzyCompare(root.named(item, "window")[0].width, screen.width, 0.5);
  }

  function test_takes_no_input() {
    compare(root.make([]).enabled, false);
  }

  function makeEmblem(emblem, screenSize = root.screenSize) {
    const box = root.boxSize();
    return createTemporaryObject(schematicComp, root, {
      "effects": [],
      "emblem": emblem,
      "screenSize": screenSize,
      "width": box.width,
      "height": box.height
    });
  }

  function checkEmblemCentred(screenSize) {
    const item = root.makeEmblem({
      "key": "workspace",
      "icon": "send",
      "text": "workspace-with-a-very-long-name",
      "applies": true
    }, screenSize);
    const screen = root.named(item, "screen")[0];
    const emblem = root.named(item, "emblem")[0];
    const text = root.named(item, "emblemText")[0];
    verify(emblem.visible && text.visible);
    const centre = emblem.mapToItem(screen, emblem.width / 2, emblem.height / 2);
    // anchors.centerIn pixel-aligns (alignWhenCentered): the emblem's centre is within 1 px of the screen's, whichever way the font's heights round
    fuzzyCompare(centre.x, screen.width / 2, 1);
    fuzzyCompare(centre.y, screen.height / 2, 1);
    root.inside(emblem, screen, "emblem");
    root.inside(text, screen, "emblemText");
    verify(text.width <= screen.width - 2 * Style.space2 + 0.5, "the emblem text is elided to the screen");
    verify(text.truncated, "the long text is elided");
  }

  function test_the_emblem_is_centred_on_the_screen_and_inside_it_data() {
    return [
      {
        "tag": "1920x1080",
        "screenSize": ({
            "width": 1920,
            "height": 1080
          })
      },
      {
        "tag": "2560x1080",
        "screenSize": ({
            "width": 2560,
            "height": 1080
          })
      },
      {
        "tag": "5120x1440",
        "screenSize": ({
            "width": 5120,
            "height": 1440
          })
      },
      {
        "tag": "1080x1920",
        "screenSize": ({
            "width": 1080,
            "height": 1920
          })
      }
    ];
  }

  function test_the_emblem_is_centred_on_the_screen_and_inside_it(data) {
    root.checkEmblemCentred(data.screenSize);
    harness.configure({
      "fontSize": 22
    });
    root.checkEmblemCentred(data.screenSize);
    harness.configure({});
  }

  function test_an_emblem_that_does_not_apply_is_greyed() {
    const item = root.makeEmblem({
      "key": "special",
      "icon": "star",
      "text": "games",
      "applies": false
    });
    compare(root.named(item, "emblem")[0].opacity, Style.opacityDisabled);
  }

  function test_no_emblem_draws_none() {
    verify(!root.named(root.makeEmblem(null), "emblem")[0].visible);
  }
}
