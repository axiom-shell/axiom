import QtQuick
import QtTest
import qs.components.methods
import qs.components.methods.windowrules

// What a window rule's tile draws (WindowRuleSchematic)
TestCase {
  id: test
  name: "WindowRuleSchematic"

  RepoFiles {
    id: files
  }

  readonly property var schema: files.json("qml/config/json/config.schema.json")
  readonly property var definition: schema.definitions.WindowRule
  readonly property var screen: ({
      "width": 1920,
      "height": 1080
    })
  readonly property real m: WindowRuleSchematic.workInset

  function allSupported(name) {
    return true;
  }

  function effects(rule, valueOf) {
    return WindowRuleSchematic.effectsOn(rule, test.definition, valueOf ?? test.allSupported);
  }

  function keysOf(list) {
    return list.map(e => e.key);
  }

  function placeWindow(window, valueOf) {
    return WindowRuleSchematic.place(test.effects({
      "window": window
    }, valueOf), test.screen);
  }

  function near(rect, x, y, width, height, message) {
    fuzzyCompare(rect.x, x, 1e-9, message + " x");
    fuzzyCompare(rect.y, y, 1e-9, message + " y");
    fuzzyCompare(rect.width, width, 1e-9, message + " width");
    fuzzyCompare(rect.height, height, 1e-9, message + " height");
  }

  function test_a_rule_with_only_conditions() {
    const on = test.effects({
      "windows": [
        {
          "conditions": []
        }
      ]
    });
    compare(on.length, 0);
    const spot = WindowRuleSchematic.place(on, test.screen);
    compare(spot.mode, "tiled");
    test.near(spot, test.m, test.m, 1 - 2 * test.m, 1 - 2 * test.m, "the work area");
    verify(!spot.sized && !spot.placed);
    compare(test.effects(null).length, 0, "no rule");
  }

  // model.go WindowEffects.has: a row per window key, one on and one off
  function test_each_window_effect_is_on_as_go_has_it_data() {
    return [
      {
        "key": "float",
        "on": {
          "float": true
        },
        "off": {
          "float": false
        },
        "value": true
      },
      {
        "key": "size",
        "on": {
          "size": {
            "width": 800,
            "height": 600
          }
        },
        "off": {
          "size": {
            "width": 0,
            "height": 0
          }
        },
        "value": {
          "width": 800,
          "height": 600
        }
      },
      {
        "key": "center",
        "on": {
          "center": true
        },
        "off": {
          "center": false
        },
        "value": true
      },
      {
        "key": "workspace",
        "on": {
          "workspace": "2"
        },
        "off": {
          "workspace": ""
        },
        "value": "2"
      },
      {
        "key": "follow",
        "on": {
          "workspace": "2",
          "follow": true
        },
        "off": {
          "workspace": "2",
          "follow": false
        },
        "value": true
      },
      {
        "key": "special",
        "on": {
          "special": {
            "id": "games"
          }
        },
        "off": {
          "special": {
            "id": "",
            "silent": true
          }
        },
        "value": "games"
      },
      {
        "key": "monitor",
        "on": {
          "monitor": "DP-1"
        },
        "off": {
          "monitor": ""
        },
        "value": "DP-1"
      },
      {
        "key": "fullscreen",
        "on": {
          "fullscreen": true
        },
        "off": {
          "fullscreen": false
        },
        "value": true
      },
      {
        "key": "maximize",
        "on": {
          "maximize": true
        },
        "off": {
          "maximize": false
        },
        "value": true
      },
      {
        "key": "pin",
        "on": {
          "pin": true
        },
        "off": {
          "pin": false
        },
        "value": true
      },
      {
        "key": "opacity",
        "on": {
          "opacity": 80
        },
        "off": {
          "opacity": 0
        },
        "value": 80
      },
      {
        "key": "noBlur",
        "on": {
          "noBlur": true
        },
        "off": {
          "noBlur": false
        },
        "value": true
      },
      {
        "key": "noFocus",
        "on": {
          "noFocus": true
        },
        "off": {
          "noFocus": false
        },
        "value": true
      },
      {
        "key": "noScreenShare",
        "on": {
          "noScreenShare": true
        },
        "off": {
          "noScreenShare": false
        },
        "value": true
      },
      {
        "key": "tearing",
        "on": {
          "tearing": true
        },
        "off": {
          "tearing": false
        },
        "value": true
      }
    ];
  }

  function test_each_window_effect_is_on_as_go_has_it(row) {
    const on = test.effects({
      "window": row.on
    }).filter(e => e.key === row.key);
    compare(on.length, 1, row.key + " on");
    compare(on[0].group, "window");
    compare(on[0].value, row.value);
    verify(on[0].applies);
    compare(test.effects({
      "window": row.off
    }).filter(e => e.key === row.key).length, 0, row.key + " off");
  }

  function test_each_shell_effect_is_on_only_when_enabled() {
    for (const key of WindowRuleSchematic.shellKeys) {
      const off = {
        "shell": {}
      };
      off.shell[key] = {
        "enabled": false
      };
      compare(test.effects(off).length, 0, key + " off");
      const on = {
        "shell": {}
      };
      on.shell[key] = {
        "enabled": true
      };
      const found = test.effects(on);
      compare(found.length, 1, key + " on");
      compare(found[0].group, "shell");
      compare(found[0].key, key);
    }
    compare(test.effects({
      "shell": {
        "powerProfile": {
          "enabled": true,
          "profile": "powerSaver"
        }
      }
    })[0].value, "powerSaver");
  }

  function test_size_needs_both() {
    compare(test.effects({
      "window": {
        "size": {
          "width": 800,
          "height": 0
        }
      }
    }).length, 0);
    compare(test.effects({
      "window": {
        "size": {
          "width": 0,
          "height": 600
        }
      }
    }).length, 0);
    compare(test.effects({
      "window": {
        "size": {
          "width": 800,
          "height": 600
        }
      }
    })[0].value, {
      "width": 800,
      "height": 600
    });
  }

  function test_follow_only_with_a_workspace() {
    compare(test.effects({
      "window": {
        "follow": true
      }
    }).length, 0);
    compare(test.keysOf(test.effects({
      "window": {
        "follow": true,
        "workspace": "3"
      }
    })), ["workspace", "follow"]);
  }

  // A rule with both fullscreen and maximize leaves the outcome to the
  // compositor; the drawing shows fullscreen
  function test_fullscreen_is_drawn_over_maximize_and_float() {
    const spot = test.placeWindow({
      "float": true,
      "maximize": true,
      "fullscreen": true
    });
    compare(spot.mode, "fullscreen");
    test.near(spot, 0, 0, 1, 1, "the whole screen");
    verify(spot.sized && spot.placed);
  }

  function test_maximize_wins_over_float() {
    const spot = test.placeWindow({
      "float": true,
      "maximize": true
    });
    compare(spot.mode, "maximized");
    test.near(spot, test.m, test.m, 1 - 2 * test.m, 1 - 2 * test.m, "the work area");
    verify(spot.sized && spot.placed);
  }

  function test_float_sized_and_centred() {
    const spot = test.placeWindow({
      "float": true,
      "center": true,
      "size": {
        "width": 960,
        "height": 540
      }
    });
    compare(spot.mode, "floating");
    test.near(spot, 0.25, 0.25, 0.5, 0.5, "half the screen, centred");
    verify(spot.sized && spot.placed);
  }

  function test_float_without_size_or_center_is_a_stand_in() {
    const spot = test.placeWindow({
      "float": true
    });
    compare(spot.mode, "floating");
    test.near(spot, 0.25, 0.25, 0.5, 0.5, "unsetSize, centred");
    verify(!spot.sized && !spot.placed);
  }

  function test_float_with_center_only_is_centred_and_unsized() {
    const spot = test.placeWindow({
      "float": true,
      "center": true
    });
    test.near(spot, 0.25, 0.25, 0.5, 0.5, "the same rect");
    verify(spot.placed && !spot.sized);
  }

  function test_size_is_clamped_to_the_work_area_and_never_vanishes() {
    const big = test.placeWindow({
      "float": true,
      "size": {
        "width": 20000,
        "height": 20000
      }
    });
    fuzzyCompare(big.width, 1 - 2 * test.m, 1e-9);
    fuzzyCompare(big.height, 1 - 2 * test.m, 1e-9);
    const small = test.placeWindow({
      "float": true,
      "size": {
        "width": 10,
        "height": 10
      }
    });
    fuzzyCompare(small.width, WindowRuleSchematic.minShown, 1e-9);
    fuzzyCompare(small.height, WindowRuleSchematic.minShown, 1e-9);
  }

  function test_size_and_center_on_a_tiled_window_leave_the_rect() {
    const spot = test.placeWindow({
      "center": true,
      "size": {
        "width": 400,
        "height": 300
      }
    });
    compare(spot.mode, "tiled");
    test.near(spot, test.m, test.m, 1 - 2 * test.m, 1 - 2 * test.m, "the work area");
    verify(!spot.sized && !spot.placed);
  }

  function test_unsupported_effects_are_marked() {
    const noMaximize = name => name !== "/$supports.ruleMaximize";
    const on = test.effects({
      "window": {
        "float": true,
        "maximize": true
      }
    }, noMaximize);
    compare(on.map(e => e.applies), [true, false]);
    compare(WindowRuleSchematic.place(on, test.screen).mode, "floating", "place skips what doesn't apply");
    const special = test.effects({
      "window": {
        "special": {
          "id": "games"
        }
      }
    }, name => name !== "/$supports.namedSpecial");
    compare(special[0].key, "special");
    verify(!special[0].applies, "special is gated on its id");
    compare(WindowRuleSchematic.place(test.effects({
      "window": {
        "maximize": true
      }
    }, noMaximize), test.screen).mode, "tiled");
  }

  function test_effects_in_inspector_order() {
    const on = test.effects({
      "window": {
        "tearing": true,
        "monitor": "DP-1",
        "float": true,
        "opacity": 50
      },
      "shell": {
        "hideBar": {
          "enabled": true
        },
        "dnd": {
          "enabled": true
        }
      }
    });
    compare(test.keysOf(on), ["float", "monitor", "opacity", "tearing", "dnd", "hideBar"]);
  }

  function tr(text, ...args) {
    return text.replace(/\{(\d+)\}/g, (match, index) => args[index]);
  }

  function caption(entries) {
    return WindowRuleSchematic.captionText(entries, test.definition, test.tr);
  }

  function test_every_schema_effect_has_an_icon_and_a_caption() {
    const window = Object.keys(test.definition.properties.window.properties);
    const shell = Object.keys(test.definition.properties.shell.properties);
    compare(window, WindowRuleSchematic.windowKeys, "window keys");
    compare(shell, WindowRuleSchematic.shellKeys, "shell keys");
    for (const key of window.concat(shell)) {
      const entry = {
        "group": window.includes(key) ? "window" : "shell",
        "key": key,
        "value": key === "size" ? {
          "width": 1,
          "height": 2
        } : key === "powerProfile" ? "performance" : true,
        "applies": true
      };
      verify(WindowRuleSchematic.effectIcon(entry) !== "", key + " icon");
      verify(test.caption([entry]) !== "", key + " caption");
    }
  }

  function test_schema_defaults_set_no_effect() {
    compare(WindowRuleSchematic.effectsOn(SchemaValidation.applyDefaults({
      "id": "r"
    }, test.definition, test.schema), test.definition, test.allSupported), []);
  }

  function test_power_profile_icon_follows_the_profile() {
    compare(WindowRuleSchematic.effectIcon({
      "key": "powerProfile",
      "value": "performance"
    }), "speed");
    compare(WindowRuleSchematic.effectIcon({
      "key": "powerProfile",
      "value": "powerSaver"
    }), "energy_savings_leaf");
    compare(test.caption([
      {
        "group": "shell",
        "key": "powerProfile",
        "value": "powerSaver",
        "applies": true
      }
    ]), "Power saver");
  }

  function test_captions_carry_values() {
    function one(group, key, value) {
      return test.caption([
        {
          "group": group,
          "key": key,
          "value": value,
          "applies": true
        }
      ]);
    }
    compare(one("window", "workspace", "2"), "Workspace 2");
    compare(one("window", "size", {
      "width": 800,
      "height": 600
    }), "800 × 600");
    compare(one("window", "opacity", 80), "Opacity 80 %");
    compare(one("window", "monitor", "DP-1"), "Monitor DP-1");
    compare(one("window", "special", "games"), "Special games");
    compare(one("window", "float", true), "Float");
  }

  function test_a_caption_is_the_schema_title_unless_a_short_word_is_listed() {
    compare(test.caption([
      {
        "group": "window",
        "key": "float",
        "value": true,
        "applies": true
      }
    ]), test.definition.properties.window.properties.float.title);
    compare(test.caption([
      {
        "group": "window",
        "key": "pin",
        "value": true,
        "applies": true
      }
    ]), "On every workspace");
  }

  function test_caption_joins_what_applies() {
    const float = {
      "group": "window",
      "key": "float",
      "value": true,
      "applies": true
    };
    const center = {
      "group": "window",
      "key": "center",
      "value": true,
      "applies": true
    };
    const off = {
      "group": "window",
      "key": "maximize",
      "value": true,
      "applies": false
    };
    compare(test.caption([float, center]), "Float · Center");
    compare(test.caption([]), "Nothing set yet");
    compare(test.caption([off]), "Doesn't apply here");
    compare(test.caption([float, off, center]), "Float · Center");
  }

  function emblemOf(rule, icon, valueOf) {
    return WindowRuleSchematic.emblem(test.effects(rule, valueOf), icon, test.definition, test.tr);
  }

  function test_the_emblem_is_the_first_effect_the_window_cant_show() {
    let e = test.emblemOf({
      "window": {
        "workspace": "3",
        "follow": true
      }
    }, "");
    compare(e.key, "workspace");
    compare(e.icon, "send");
    compare(e.text, "3");
    e = test.emblemOf({
      "window": {
        "float": true,
        "size": {
          "width": 800,
          "height": 600
        },
        "center": true,
        "workspace": "2",
        "opacity": 90
      }
    }, "");
    compare(e.key, "workspace");
    compare(e.text, "2");
    e = test.emblemOf({
      "window": {
        "opacity": 80
      }
    }, "");
    compare(e.key, "opacity");
    compare(e.text, "80 %");
    e = test.emblemOf({
      "window": {
        "monitor": "DP-1"
      }
    }, "");
    compare(e.text, "DP-1");
    e = test.emblemOf({
      "shell": {
        "dnd": {
          "enabled": true
        }
      }
    }, "");
    compare(e.icon, "do_not_disturb_on");
    compare(e.text, "");
    e = test.emblemOf({
      "shell": {
        "powerProfile": {
          "enabled": true,
          "profile": "powerSaver"
        }
      }
    }, "");
    compare(e.icon, "energy_savings_leaf");
    compare(e.text, "Power saver");
  }

  function test_an_effect_that_does_not_apply_is_skipped_for_one_that_does() {
    const e = test.emblemOf({
      "window": {
        "special": {
          "id": "games"
        },
        "workspace": "3"
      }
    }, "", name => name !== "/$supports.namedSpecial");
    compare(e.key, "workspace");
    verify(e.applies);
  }

  function test_the_emblem_falls_back_to_the_rules_icon_then_the_placement() {
    const float = {
      "window": {
        "float": true
      }
    };
    let e = test.emblemOf(float, "select_window");
    compare(e.key, "float");
    compare(e.icon, "picture_in_picture");
    compare(e.text, "");
    compare(test.emblemOf(float, "").icon, "picture_in_picture");
    e = test.emblemOf(float, "tune");
    compare(e.key, "");
    compare(e.icon, "tune");
    verify(e.applies);
    compare(test.emblemOf({
      "window": {
        "fullscreen": true,
        "float": true
      }
    }, "").key, "fullscreen");
    compare(test.emblemOf({
      "window": {
        "maximize": true
      }
    }, "").icon, "fit_screen");
    compare(test.emblemOf({
      "window": {
        "size": {
          "width": 800,
          "height": 600
        }
      }
    }, "").icon, "open_in_full");
  }

  function test_an_emblem_that_does_not_apply_is_greyed() {
    const e = test.emblemOf({
      "window": {
        "special": {
          "id": "games"
        }
      }
    }, "", name => name !== "/$supports.namedSpecial");
    compare(e.icon, "star");
    compare(e.text, "games");
    verify(!e.applies);
  }

  function test_no_effects_and_the_default_icon_have_no_emblem() {
    compare(test.emblemOf({}, "select_window"), null);
    compare(test.emblemOf({}, ""), null);
    const e = test.emblemOf({}, "tune");
    compare(e.icon, "tune");
    compare(e.key, "");
  }
}
