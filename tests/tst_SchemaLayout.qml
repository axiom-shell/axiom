import QtQuick
import QtTest
import qs.components.methods
import qs.components.methods.bar

TestCase {
  id: test
  name: "SchemaLayout"

  RepoFiles {
    id: files
  }

  // Records showIfHolds' calls as shared fixtures (Shared.qml), which Go's
  // schema.Holds replays
  Shared {
    id: shared
    testCase: test
  }

  property var schema

  function initTestCase() {
    schema = files.json("qml/config/json/config.schema.json");
  }

  function test_rows_flatten_and_skip_hidden() {
    const rows = SchemaLayout.rows({
      "properties": {
        "a": {
          "type": "string",
          "title": "A"
        },
        "hidden": {
          "type": "string",
          "x-settings": false
        },
        "group": {
          "type": "object",
          "properties": {
            "b": {
              "type": "boolean"
            }
          }
        },
        "empty": {
          "type": "object",
          "properties": {}
        },
        "list": {
          "type": "array",
          "items": {
            "properties": {
              "x": {
                "type": "string"
              }
            }
          }
        },
        "tags": {
          "type": "array",
          "items": {
            "type": "string"
          }
        },
        "amount": {
          "type": "number"
        }
      }
    }, ["S"]);
    compare(rows.map(r => r.kind + ":" + r.path.join(".")), ["field:S.a", "group:S.group", "field:S.group.b", "array:S.list", "field:S.tags", "field:S.amount"]);
  }

  // A nested object's rows go in its `x-order`; one marked `x-fold` folds
  // its rows behind its group row (the Keyboard card's Input method
  // options)
  function test_rows_order_and_fold() {
    const rows = SchemaLayout.rows({
      "properties": {
        "kb": {
          "type": "object",
          "x-order": ["enabled", "method", "a"],
          "properties": {
            "a": {
              "type": "string"
            },
            "enabled": {
              "type": "boolean"
            },
            "method": {
              "type": "object",
              "x-fold": true,
              "properties": {
                "b": {
                  "type": "boolean"
                },
                "inner": {
                  "type": "object",
                  "properties": {
                    "c": {
                      "type": "string"
                    }
                  }
                }
              }
            }
          }
        }
      }
    }, ["S"]);
    compare(rows.map(r => r.path.join(".")), ["S.kb", "S.kb.enabled", "S.kb.method", "S.kb.method.b", "S.kb.method.inner", "S.kb.method.inner.c", "S.kb.a"]);
    compare(rows.map(r => r.fold === true), [false, false, true, false, false, false, false], "only the folding object's row heads a fold");
    compare(rows.map(r => r.foldedBy ?? ""), ["", "", "", "S.kb.method", "S.kb.method", "S.kb.method", ""]);
  }

  // A field's `x-rowDraws` marks the rows it draws (the layouts row
  // drawing the input method switch): `drawnBy` its path
  function test_rows_row_draws() {
    const rows = SchemaLayout.rows({
      "properties": {
        "kb": {
          "type": "object",
          "properties": {
            "sources": {
              "type": "array",
              "items": {
                "type": "object",
                "properties": {
                  "id": {
                    "type": "string"
                  }
                }
              },
              "x-row": "Field",
              "x-rowDraws": ["method.enabled"]
            },
            "method": {
              "type": "object",
              "properties": {
                "enabled": {
                  "type": "boolean"
                },
                "other": {
                  "type": "boolean"
                }
              }
            }
          }
        }
      }
    }, ["S"]);
    compare(rows.map(r => r.path.join(".") + ":" + (r.drawnBy ?? "")), ["S.kb:", "S.kb.sources:", "S.kb.method:", "S.kb.method.enabled:S.kb.sources", "S.kb.method.other:"]);
  }

  // An object with `x-row` is one row drawing everything under it: its
  // `object` row, then every row inside `drawnBy` its path (groups too),
  // with no `foldedBy` and its `x-showIf` as their `groupShowIf`
  function test_rows_object_row() {
    const rows = SchemaLayout.rows({
      "properties": {
        "on": {
          "type": "boolean"
        },
        "style": {
          "type": "object",
          "title": "Style",
          "x-row": "Block",
          "x-showIf": {
            "on": true
          },
          "x-order": ["a", "inner"],
          "properties": {
            "a": {
              "type": "string",
              "title": "A"
            },
            "inner": {
              "type": "object",
              "x-fold": true,
              "properties": {
                "b": {
                  "type": "boolean"
                }
              }
            },
            "hidden": {
              "type": "string",
              "x-settings": false
            }
          }
        }
      }
    }, ["S"]);
    compare(rows.map(r => r.kind + ":" + r.path.join(".") + ":" + (r.drawnBy ?? "")), ["field:S.on:", "object:S.style:", "field:S.style.a:S.style", "group:S.style.inner:S.style", "field:S.style.inner.b:S.style"]);
    compare(rows[1].title, "Style");
    compare(rows[1].schema["x-row"], "Block");
    compare(rows.map(r => r.foldedBy ?? ""), ["", "", "", "", ""], "its folds aren't drawn");
    compare(rows.map(r => (r.groupShowIf ?? []).map(outer => JSON.stringify(outer.condition) + "@" + outer.path.join(".")).join(",")), ["", "", "{\"on\":true}@S", "{\"on\":true}@S", "{\"on\":true}@S"]);
  }

  // A nested object's `x-enabledIf` (and its `x-disabledNote`) goes on every
  // row inside it as `groupEnabledIf`, in both an `x-row` object and a plain one
  function test_rows_group_enabled_if() {
    const rows = SchemaLayout.rows({
      "properties": {
        "plain": {
          "type": "object",
          "x-enabledIf": {
            "$k": {
              "not": false
            }
          },
          "x-disabledNote": "Off.",
          "properties": {
            "a": {
              "type": "string"
            }
          }
        },
        "drawn": {
          "type": "object",
          "x-row": "Block",
          "x-enabledIf": {
            "on": true
          },
          "properties": {
            "b": {
              "type": "string"
            }
          }
        }
      }
    }, ["S"]);
    compare(rows.map(r => r.path.join(".") + ":" + (r.groupEnabledIf ?? []).map(outer => JSON.stringify(outer.condition) + "@" + outer.path.join(".") + "#" + outer.note).join(",")), ["S.plain:", "S.plain.a:{\"$k\":{\"not\":false}}@S#Off.", "S.drawn:", "S.drawn.b:{\"on\":true}@S#undefined"]);
  }

  // A picker's value naming nothing, or something that's off (`x-mustExist`)
  function test_option_problem() {
    const options = ["", "a", "b"];
    const enabled = ["", "a"];
    const rows = [["", "", "empty"], ["a", "", "listed and on"], ["gone", "missing", "not listed"], ["b", "off", "listed, not on"]];
    for (const [value, expected, message] of rows)
      compare(SchemaLayout.optionProblem(value, options, enabled), expected, message);
  }

  // An icon field's `x-iconText` draws its mode and text siblings: their
  // rows are `drawnBy` it, and drawnKeys names them
  function test_rows_icon_text() {
    const icon = {
      "type": "string",
      "x-control": "icon",
      "x-iconText": {
        "mode": "show",
        "text": "text"
      }
    };
    const rows = SchemaLayout.rows({
      "x-order": ["show", "icon", "text"],
      "properties": {
        "icon": icon,
        "show": {
          "type": "string",
          "enum": ["icon", "text", "both"]
        },
        "text": {
          "type": "string"
        }
      }
    }, []);
    compare(rows.map(r => r.path.join(".") + ":" + (r.drawnBy ?? "")), ["show:icon", "icon:", "text:icon"]);
    compare(SchemaLayout.drawnKeys(icon), ["show", "text"]);
    compare(SchemaLayout.iconTextKeys(icon), ["show", "text"]);
    compare(SchemaLayout.iconTextKeys({
      "x-rowDraws": ["a.b"]
    }), [], "an x-row's keys aren't an icon field's");
    compare(SchemaLayout.drawnKeys({
      "x-rowDraws": ["a.b"]
    }), ["a.b"]);
    compare(SchemaLayout.drawnKeys(undefined), []);
  }

  // formRows: keys an icon field draws are left out, `order` goes first,
  // group and object rows are dropped
  function test_form_rows() {
    const props = {
      "icon": {
        "type": "string",
        "x-iconText": {
          "mode": "show",
          "text": "text"
        }
      },
      "show": {
        "type": "string"
      },
      "text": {
        "type": "string"
      },
      "a": {
        "type": "string"
      },
      "b": {
        "type": "string"
      }
    };
    const paths = order => SchemaLayout.formRows(props, order).map(r => r.path.join("."));
    compare(paths([]), ["icon", "a", "b"], "mode and text keys are drawn by icon");
    compare(paths(["b", "icon"]), ["b", "icon", "a"], "order first");
    compare(Object.keys(SchemaLayout.widgetCards({
      "a": {},
      "popout": {}
    }).options), ["a"]);
    compare(Object.keys(SchemaLayout.widgetCards({
      "a": {},
      "popout": {}
    }).popout), ["popout"]);
  }

  // A `$ref` property's fields are rows once the schema is resolved (the
  // settings page's Changed from default and /config list Bars.style.*)
  function test_rows_of_a_resolved_ref() {
    const refSchema = {
      "definitions": {
        "Style": {
          "type": "object",
          "properties": {
            "size": {
              "type": "integer"
            }
          }
        }
      },
      "properties": {
        "S": {
          "type": "object",
          "properties": {
            "style": {
              "$ref": "#/definitions/Style",
              "title": "Style"
            }
          }
        }
      }
    };
    compare(SchemaLayout.rows(SchemaLayout.resolved(refSchema, refSchema), []).map(r => r.kind + ":" + r.path.join(".")), ["group:S", "group:S.style", "field:S.style.size"]);
    const resolved = SchemaLayout.resolved(schema, schema);
    verify(SchemaLayout.rows(resolved, []).some(r => r.path.join(".") === "Bars.style.textScale"), "the real schema's bar style");
    // /config (SettingsManager.settingPaths) walks the resolved schema to
    // keep them too
    verify(SchemaLayout.compositorAllows(resolved, ["Bars", "style", "textScale"], key => undefined), "the bar style passes compositorAllows");
  }

  // `x-placeUnder`: a row moves under the sibling it names, past the rows
  // beside it and those placed under it before; one naming a key not
  // there, or a placed one, stays put
  function test_placed_under() {
    const properties = {
      "style": {},
      "shape": {},
      "grouping": {
        "x-beside": true
      },
      "options": {},
      "sides": {
        "x-placeUnder": "shape"
      },
      "ends": {
        "x-placeUnder": "shape"
      },
      "lost": {
        "x-placeUnder": "missing"
      },
      "chained": {
        "x-placeUnder": "sides"
      }
    };
    compare(SchemaLayout.placedUnder(["style", "shape", "grouping", "options", "sides", "ends"], properties), ["style", "shape", "grouping", "sides", "ends", "options"]);
    compare(SchemaLayout.placedUnder(["sides", "style", "shape", "options"], properties), ["style", "shape", "sides", "options"], "from above it too");
    compare(SchemaLayout.placedUnder(["lost", "style", "sides"], properties), ["lost", "style", "sides"], "its sibling isn't there");
    compare(SchemaLayout.placedUnder(["shape", "options", "sides", "chained"], properties), ["shape", "sides", "options", "chained"], "under a placed row");
    compare(SchemaLayout.placedUnder([], properties), []);
    const bar = schema.definitions.BarStyle.properties;
    const look = ["widgetStyle", "widgetShape", "widgetGrouping", "tabCorners", "widgetEnds"];
    compare(SchemaLayout.placedUnder(look, bar), look, "BarStyle's tab sides and ends under the shape and grouping");
  }

  // `x-control: tiles`: every option, one whose `x-enumShowIf` fails (the
  // chosen one too) with its `x-tileHint`, "" without one; a string hint
  // is the whole field's
  function test_tile_options() {
    const field = {
      "type": "string",
      "enum": ["a", "b", "c"],
      "x-control": "tiles",
      "x-enumShowIf": {
        "b": {
          "mode": "x"
        },
        "c": {
          "mode": ["x", "y"]
        }
      },
      "x-tileHint": {
        "b": "Only in x"
      }
    };
    const values = {
      "mode": "z"
    };
    compare(SchemaLayout.tileOptions(field, field.enum, key => values[key]), [
      {
        "value": "a",
        "hint": null
      },
      {
        "value": "b",
        "hint": "Only in x"
      },
      {
        "value": "c",
        "hint": ""
      }
    ]);
    values.mode = "x";
    compare(SchemaLayout.tileOptions(field, field.enum, key => values[key]).map(option => option.hint), [null, null, null]);
    compare(SchemaLayout.tileOptions({}, ["a"], key => undefined), [
      {
        "value": "a",
        "hint": null
      }
    ], "no conditions");
    compare(SchemaLayout.tileOptions(field, undefined, key => undefined), []);
    compare(SchemaLayout.tileHint(field), "", "a map is per option");
    compare(SchemaLayout.tileHint({
      "x-tileHint": "Outline only"
    }), "Outline only");
    compare(SchemaLayout.tileHint({
      "x-tileHint": "Outline only"
    }, "a"), "", "a string is the whole field's");
    compare(SchemaLayout.tileHint(undefined), "");
    // A map's "*" is the whole field's, beside its options'
    const both = {
      "x-tileHint": {
        "*": "No box",
        "b": "Only in x"
      }
    };
    compare(SchemaLayout.tileHint(both), "No box");
    compare(SchemaLayout.tileHint(both, "b"), "Only in x");
    compare(SchemaLayout.tileHint(both, "a"), "");
  }

  function test_waits_for_user() {
    verify(SchemaLayout.waitsForUser({
      "type": "string",
      "x-applyOnSave": true
    }), "Hyprland's mode waits for Save");
    verify(SchemaLayout.waitsForUser({
      "type": "boolean",
      "x-takeover": true
    }), "a takeover setting (Polkit.enabled) waits too");
    verify(!SchemaLayout.waitsForUser({
      "type": "boolean"
    }));
    verify(!SchemaLayout.waitsForUser(undefined));
    // The real schema's takeover switches shown as plain rows
    for (const path of [["Polkit", "enabled"], ["Idle", "enabled"], ["Lockscreen", "mode"], ["Compositor", "mode"]]) {
      const prop = schema.properties[path[0]].properties[path[1]];
      verify(SchemaLayout.waitsForUser(prop), path.join("."));
    }
  }

  function test_default_at() {
    const objectSchema = {
      "properties": {
        "size": {
          "type": "integer",
          "default": 4
        },
        "open": {
          "type": "object",
          "properties": {
            "onHover": {
              "type": "boolean",
              "default": false
            }
          }
        }
      }
    };
    const rows = [[["size"], 4, "a top-level default"], [["open", "onHover"], false, "a nested default, falsy kept"], [["open"], undefined, "an object with no default"], [["missing", "x"], undefined, "past a missing property"]];
    for (const [path, expected, message] of rows)
      compare(SchemaLayout.defaultAt(objectSchema, path), expected, message);
  }

  function test_failing_key() {
    const values = {
      "/$supports.blur": false,
      "/$compositor": "sway",
      "on": true
    };
    const valueOf = key => values[key];
    compare(SchemaLayout.failingKey(null, valueOf), "");
    compare(SchemaLayout.failingKey({
      "on": true,
      "/$supports.blur": true
    }, valueOf), "/$supports.blur");
    compare(SchemaLayout.failingKey({
      "/$compositor": "hyprland"
    }, valueOf), "/$compositor");
    compare(SchemaLayout.failingKey({
      "on": true,
      "/$compositor": "sway"
    }, valueOf), "");
  }

  // `{ not: false }` on a form context key that isn't there holds (every
  // other form than the bar editor's widget options, which sets
  // `$widget.opensOwnPopout`)
  function test_failing_key_absent_not_false() {
    const condition = {
      "$widget.opensOwnPopout": {
        "not": false
      }
    };
    compare(SchemaLayout.failingKey(condition, key => undefined), "");
    compare(SchemaLayout.failingKey(condition, key => true), "");
    compare(SchemaLayout.failingKey(condition, key => false), "$widget.opensOwnPopout");
  }

  function test_show_if_holds() {
    const values = {
      "mode": "grid",
      "on": true,
      "list": [1],
      "none": [],
      "empty": "",
      "name": "x",
      "unset": null
    };
    const valueOf = key => values[key];
    verify(shared.showIfHolds(null, valueOf));
    verify(shared.showIfHolds({
      "mode": "grid"
    }, valueOf));
    verify(!shared.showIfHolds({
      "mode": "standard"
    }, valueOf));
    verify(shared.showIfHolds({
      "mode": ["standard", "grid"]
    }, valueOf));
    verify(!shared.showIfHolds({
      "mode": {
        "not": "grid"
      }
    }, valueOf));
    verify(!shared.showIfHolds({
      "mode": "grid",
      "on": false
    }, valueOf));
    // notEmpty: a list with something in it
    verify(shared.showIfHolds({
      "list": {
        "notEmpty": true
      }
    }, valueOf));
    verify(!shared.showIfHolds({
      "none": {
        "notEmpty": true
      }
    }, valueOf));
    // anyOf: one of its conditions holds, alongside the other keys
    verify(shared.showIfHolds({
      "anyOf": [
        {
          "mode": "standard"
        },
        {
          "mode": "grid",
          "on": true
        }
      ]
    }, valueOf));
    verify(!shared.showIfHolds({
      "anyOf": [
        {
          "mode": "standard"
        },
        {
          "on": false
        }
      ]
    }, valueOf));
    verify(!shared.showIfHolds({
      "on": false,
      "anyOf": [
        {
          "mode": "grid"
        }
      ]
    }, valueOf));
    // A missing key, a null value and a list value, in every form
    verify(!shared.showIfHolds({
      "missing": "grid"
    }, valueOf));
    verify(shared.showIfHolds({
      "missing": {
        "not": "grid"
      }
    }, valueOf));
    verify(!shared.showIfHolds({
      "missing": ["grid", null]
    }, valueOf));
    verify(!shared.showIfHolds({
      "missing": {
        "notEmpty": true
      }
    }, valueOf));
    verify(shared.showIfHolds({
      "unset": null
    }, valueOf));
    verify(!shared.showIfHolds({
      "unset": {
        "not": null
      }
    }, valueOf));
    verify(shared.showIfHolds({
      "unset": ["a", null]
    }, valueOf));
    verify(!shared.showIfHolds({
      "unset": {
        "notEmpty": true
      }
    }, valueOf));
    verify(!shared.showIfHolds({
      "list": 1
    }, valueOf));
    verify(!shared.showIfHolds({
      "list": [1]
    }, valueOf), "a list value is never one of the listed values");
    verify(shared.showIfHolds({
      "list": {
        "not": 1
      }
    }, valueOf));
    // notEmpty on a string
    verify(shared.showIfHolds({
      "name": {
        "notEmpty": true
      }
    }, valueOf));
    verify(!shared.showIfHolds({
      "empty": {
        "notEmpty": true
      }
    }, valueOf));
    // A boolean against a list, and anyOf with nothing in it
    verify(shared.showIfHolds({
      "on": [true]
    }, valueOf));
    verify(!shared.showIfHolds({
      "anyOf": []
    }, valueOf));
    verify(shared.showIfHolds({}, valueOf));
    // includes: a list holding that value
    verify(shared.showIfHolds({
      "list": {
        "includes": 1
      }
    }, valueOf));
    verify(!shared.showIfHolds({
      "list": {
        "includes": 2
      }
    }, valueOf));
    verify(!shared.showIfHolds({
      "none": {
        "includes": 1
      }
    }, valueOf));
    verify(!shared.showIfHolds({
      "name": {
        "includes": "x"
      }
    }, valueOf), "not a list");
    verify(!shared.showIfHolds({
      "missing": {
        "includes": 1
      }
    }, valueOf));
  }

  // The real settings page: every category has cards, and every
  // `x-showIf` names a sibling or a config path that exists
  function test_intro_on_the_sections_own_card() {
    const groups = SchemaLayout.groups({
      "properties": {
        "S": {
          "type": "object",
          "title": "Sec",
          "x-intro": "Status",
          "properties": {
            "a": {
              "type": "boolean",
              "title": "A"
            },
            "b": {
              "type": "boolean",
              "title": "B",
              "x-group": "Other"
            }
          }
        }
      }
    }, "S");
    compare(groups.length, 2, "no separate card");
    compare(groups[0].title, "Sec");
    compare(groups[0].intro, "Status");
    compare(groups[1].intro, "");
  }

  // `x-intro: { file, setup }`: the setup rows stay under the intro, the
  // rest sits behind one fold row (`<card key>:settings`) on the same card
  function test_intro_setup_and_its_fold() {
    const object = {
      "properties": {
        "S": {
          "type": "object",
          "title": "Sec",
          "x-intro": {
            "file": "Status",
            "setup": ["on"]
          },
          "properties": {
            "on": {
              "type": "boolean",
              "title": "On"
            },
            "a": {
              "type": "string",
              "title": "A"
            },
            "n": {
              "type": "object",
              "title": "Nested",
              "x-group": "Sec",
              "properties": {
                "b": {
                  "type": "boolean",
                  "title": "B"
                }
              }
            },
            "other": {
              "type": "boolean",
              "title": "Other",
              "x-group": "Elsewhere"
            }
          }
        }
      }
    };
    const groups = SchemaLayout.groups(object, "S");
    compare(groups.map(group => group.title), ["Sec", "Elsewhere"], "one card, the intro's");
    compare(groups[0].intro, "Status");
    const rows = groups[0].rows;
    compare(rows.map(row => row.path.join(".")), ["S.on", "S:settings", "S.a", "S.n", "S.n.b"]);
    compare(rows.map(row => row.kind), ["field", "group", "field", "group", "field"]);
    compare(rows[1].fold, true);
    compare(rows[1].foldRows.map(row => row.path.join(".")), ["S.a", "S.n", "S.n.b"]);
    compare(rows.map(row => row.foldedBy ?? ""), ["", "", "S:settings", "S:settings", "S:settings"], "the setup row and the fold row stay out");
    compare(groups[1].rows.length, 1, "another card has no fold");
    // The string form is unchanged, and no row left over means no fold
    object.properties.S["x-intro"] = "Status";
    compare(SchemaLayout.groups(object, "S")[0].rows.map(row => row.path.join(".")), ["S.on", "S.a", "S.n", "S.n.b"]);
    object.properties.S["x-intro"] = {
      "file": "Status",
      "setup": ["on", "a"]
    };
    object.properties.S.properties.n["x-settings"] = false;
    compare(SchemaLayout.groups(object, "S")[0].rows.map(row => row.path.join(".")), ["S.on", "S.a"]);
  }

  // A row inside the fold is located with the fold to open; the setup row
  // and the card itself are not
  function test_locate_a_row_in_an_intros_fold() {
    const object = {
      "properties": {
        "S": {
          "type": "object",
          "title": "Sec",
          "x-intro": {
            "file": "Status",
            "setup": ["on"]
          },
          "properties": {
            "on": {
              "type": "boolean",
              "title": "On"
            },
            "a": {
              "type": "string",
              "title": "A"
            }
          }
        }
      }
    };
    compare(SchemaLayout.locate(object, "S.a"), {
      "category": "Sec",
      "key": "S",
      "title": "A",
      "row": ["S", "a"],
      "folds": ["S:settings"]
    });
    compare(SchemaLayout.locate(object, "S.on").folds, []);
    compare(SchemaLayout.locate(object, "S").folds, []);
  }

  // A row inside an `x-fold` of a card with an intro fold names both folds
  function test_locate_a_row_in_both_folds() {
    const object = {
      "properties": {
        "Sec": {
          "type": "object",
          "title": "Sec",
          "properties": {
            "S": {
              "type": "object",
              "title": "S",
              "x-intro": {
                "file": "Status",
                "setup": ["on"]
              },
              "properties": {
                "on": {
                  "type": "boolean",
                  "title": "On"
                },
                "o": {
                  "type": "object",
                  "title": "Opts",
                  "x-fold": true,
                  "properties": {
                    "b": {
                      "type": "string",
                      "title": "B"
                    }
                  }
                }
              }
            }
          }
        }
      }
    };
    compare(SchemaLayout.locate(object, "Sec.S.o.b").folds, ["Sec.S.o", "Sec.S:settings"]);
  }

  function test_intro_on_a_nested_objects_own_card() {
    const groups = SchemaLayout.groups({
      "properties": {
        "S": {
          "type": "object",
          "title": "Sec",
          "properties": {
            "a": {
              "type": "boolean",
              "title": "A"
            },
            "n": {
              "type": "object",
              "title": "Nested",
              "x-intro": "Status",
              "properties": {
                "b": {
                  "type": "boolean",
                  "title": "B"
                },
                "c": {
                  "type": "boolean",
                  "title": "C",
                  "x-group": "Other"
                }
              }
            }
          }
        }
      }
    }, "S");
    compare(groups.map(group => group.title), ["Sec", "Nested", "Other"]);
    compare(groups.map(group => group.intro), ["", "Status", ""]);
  }

  // A nested object with `x-group` joins that card under its own title,
  // its `x-showIf` on its group row and (from its parent) on its rows
  function test_object_joins_group_card() {
    const groups = SchemaLayout.groups({
      "properties": {
        "S": {
          "type": "object",
          "title": "Sec",
          "properties": {
            "a": {
              "type": "boolean",
              "title": "A"
            },
            "n": {
              "type": "object",
              "title": "Nested",
              "x-group": "Sec",
              "x-showIf": {
                "a": true
              },
              "properties": {
                "b": {
                  "type": "boolean",
                  "title": "B"
                }
              }
            },
            "m": {
              "type": "object",
              "title": "More",
              "x-group": "Elsewhere",
              "properties": {
                "c": {
                  "type": "boolean",
                  "title": "C"
                }
              }
            }
          }
        }
      }
    }, "S");
    compare(groups.map(group => group.title), ["Sec", "Elsewhere"]);
    compare(groups[0].rows.map(row => row.kind), ["field", "group", "field"]);
    compare(groups[0].rows[1].showIf, {
      "a": true
    });
    compare(groups[0].rows[2].groupShowIf, [
      {
        "condition": {
          "a": true
        },
        "path": ["S"]
      }
    ]);
    compare(groups[1].key, "S:Elsewhere");
    compare(groups[1].rows.map(row => row.title), ["More", "C"]);
  }

  // Durations are stored in ms and shown in their unit
  function test_unit_scale() {
    compare(SchemaLayout.unitScale("s"), 1000);
    compare(SchemaLayout.unitScale("min"), 60000);
    compare(SchemaLayout.unitScale("d"), 86400000);
    compare(SchemaLayout.unitScale("ms"), 1);
    compare(SchemaLayout.unitScale("px"), 1);
    compare(SchemaLayout.unitScale(""), 1);
  }

  // A condition key may be dotted and climb with `../`
  function test_key_path() {
    compare(SchemaLayout.keyPath(["A", "b"], "c"), ["A", "b", "c"]);
    compare(SchemaLayout.keyPath(["A", "b"], "open.onHover"), ["A", "b", "open", "onHover"]);
    compare(SchemaLayout.keyPath(["A", "b"], "../c"), ["A", "c"]);
    compare(SchemaLayout.keyPath(["A", "b"], "../../c.d"), ["c", "d"]);
  }

  // `x-card.perField`: the section's description, then a card per direct
  // field by title (with its description, a switch's row labelled
  // "Enabled"), then nested objects
  function test_card_per_field() {
    const groups = SchemaLayout.groups({
      "properties": {
        "S": {
          "type": "object",
          "title": "Sec",
          "description": "About",
          "x-card": {
            "perField": true
          },
          "properties": {
            "z": {
              "type": "boolean",
              "title": "Beta",
              "description": "B"
            },
            "a": {
              "type": "boolean",
              "title": "Alpha",
              "description": "A"
            },
            "g": {
              "type": "string",
              "title": "Gamma"
            },
            "n": {
              "type": "object",
              "title": "Nested",
              "properties": {
                "c": {
                  "type": "boolean",
                  "title": "C"
                }
              }
            }
          }
        }
      }
    }, "S");
    compare(groups.map(group => group.title), ["Sec", "Alpha", "Beta", "Gamma", "Nested"]);
    compare(groups.map(group => group.description), ["About", "A", "B", "", ""]);
    compare(groups.map(group => group.key), ["S", "S:Alpha", "S:Beta", "S:Gamma", "S.n"]);
    compare(groups[1].rows[0].label, "Enabled");
    compare(groups[1].rows[0].title, "Alpha", "still found by its name");
    compare(groups[3].rows[0].label, undefined, "only a switch is relabelled");
    compare(groups[4].rows[0].label, undefined);
  }

  // A `perField` field with `x-hookup` gives its card `hookup`: its key
  function test_card_per_field_hookup() {
    const groups = SchemaLayout.groups({
      "properties": {
        "S": {
          "type": "object",
          "title": "Sec",
          "x-card": {
            "perField": true
          },
          "properties": {
            "a": {
              "type": "boolean",
              "title": "Alpha",
              "x-hookup": {}
            },
            "b": {
              "type": "boolean",
              "title": "Beta"
            }
          }
        }
      }
    }, "S");
    compare(groups.find(g => g.title === "Alpha").hookup, "a");
    compare(groups.find(g => g.title === "Beta").hookup, undefined);
    const real = SchemaLayout.groups(schema, "ThemeIntegrations");
    const cards = real.filter(g => g.path.length === 1 && g.kind === "rows" && g.rows.length > 0);
    verify(cards.length > 0);
    for (const card of cards)
      verify(card.hookup, card.title);
  }

  // A hand-built card goes first; with `x-card.folds` it folds, and the
  // real cards that fold take their key as `foldKey` (EntryListCards do)
  function test_card_folds() {
    const groups = SchemaLayout.groups({
      "properties": {
        "S": {
          "type": "object",
          "x-card": {
            "file": "List",
            "folds": true
          },
          "properties": {}
        }
      }
    }, "S");
    compare(groups[0].kind, "card");
    compare(groups[0].key, "S:List");
    verify(groups[0].folds);
    for (const key in schema.properties) {
      const section = schema.properties[key];
      if (section["x-card"]?.folds)
        verify(/^EntryListCard \{|property string foldKey/m.test(files.text("qml/components/views/Settings/" + section["x-card"].file + "Card.qml")), key);
    }
  }

  // `x-card.wide` widens a hand-built card; a field's `x-wide` the
  // generated card it lands on, and only that one
  function test_wide() {
    const groups = SchemaLayout.groups({
      "properties": {
        "S": {
          "type": "object",
          "title": "S",
          "x-card": {
            "file": "List",
            "wide": true
          },
          "properties": {
            "a": {
              "type": "string"
            },
            "b": {
              "type": "array",
              "x-group": "B",
              "x-wide": true,
              "items": {
                "type": "object",
                "properties": {
                  "c": {
                    "type": "string"
                  }
                }
              }
            }
          }
        }
      }
    }, "S");
    compare(groups.map(group => [group.title, group.wide]), [["S", true], ["S", false], ["B", true]]);
  }

  // A nested object with `x-row` is a card of its own, titled by it, its
  // one row and the rows it draws; `x-wide` on it widens that card
  function test_object_row_card() {
    const groups = SchemaLayout.groups({
      "properties": {
        "S": {
          "type": "object",
          "title": "S",
          "properties": {
            "a": {
              "type": "string"
            },
            "style": {
              "type": "object",
              "title": "Style",
              "description": "How it looks",
              "x-row": "Block",
              "x-wide": true,
              "properties": {
                "b": {
                  "type": "string",
                  "x-group": "B"
                },
                "c": {
                  "type": "string",
                  "x-group": "C",
                  "x-wide": false
                }
              }
            },
            "other": {
              "type": "object",
              "title": "Other",
              "properties": {
                "d": {
                  "type": "string"
                }
              }
            }
          }
        }
      }
    }, "S");
    compare(groups.map(group => [group.key, group.title, group.wide]), [["S", "S", false], ["S.style", "Style", true], ["S.other", "Other", false]], "its fields' `x-group`s make no cards");
    compare(groups[1].description, "How it looks");
    compare(groups[1].rows.map(row => row.kind + ":" + row.path.join(".") + ":" + (row.drawnBy ?? "")), ["object:S.style:", "field:S.style.b:S.style", "field:S.style.c:S.style"]);
  }

  // Bars.style is one card in the columns, the Bar style block, drawing
  // every style setting
  function test_real_schema_bar_style_block() {
    const groups = SchemaLayout.groups(schema, "Bars");
    compare(groups.map(group => [group.key, group.title, group.wide]), [["Bars.style", "Widget style", false]]);
    compare(groups[0].rows[0].kind, "object");
    compare(groups[0].rows[0].schema["x-row"], "BarStyleBlock");
    compare(groups[0].rows.slice(1).filter(row => row.drawnBy !== "Bars.style"), [], "every row under it is drawn by it");
    verify(groups[0].rows.some(row => row.path.join(".") === "Bars.style.shadow.size"), "the nested shadow's too");
  }

  // Wide cards ahead of every narrow one stay first, the rest go last;
  // the category's own card is wide, after its sections'
  function test_category_groups_order() {
    const wide = {
      "type": "array",
      "x-wide": true,
      "items": {
        "type": "object",
        "properties": {
          "c": {
            "type": "string"
          }
        }
      }
    };
    const schema = {
      "properties": {
        "S": {
          "type": "object",
          "title": "S",
          "x-card": {
            "file": "Status",
            "wide": true
          },
          "properties": {
            "a": {
              "type": "string",
              "x-group": "A"
            },
            "w": Object.assign({
              "x-group": "W"
            }, wide),
            "b": {
              "type": "string",
              "x-group": "B"
            }
          }
        }
      }
    };
    const groups = SchemaLayout.categoryGroups(schema, {
      "name": "Cat",
      "sections": ["S"],
      "cards": [
        {
          "card": "Own",
          "title": "Own card"
        },
        {
          "card": "Second",
          "title": ""
        }
      ]
    });
    compare(groups.map(group => group.title), ["S", "A", "B", "W", "Own card", "Cat"]);
    compare(groups[4].key, "Cat:Own");
    compare(groups[5].key, "Cat:Second");
    compare(groups[5].card, "Second");
    compare(groups.map(group => group.wide), [true, false, false, true, true, true]);
    // `first` cards lead, in their order, ahead of the sections' wide ones
    const led = SchemaLayout.categoryGroups(schema, {
      "name": "Cat",
      "sections": ["S"],
      "cards": [
        {
          "card": "Own",
          "title": "Own card"
        },
        {
          "card": "Info",
          "title": "Info",
          "first": true
        },
        {
          "card": "More",
          "title": "More",
          "first": true
        }
      ]
    });
    compare(led.map(group => group.title), ["Info", "More", "S", "A", "B", "W", "Own card"]);
  }

  // A hand-built card is titled by `x-card.title`, which every real one has
  // (its QML sets none)
  function test_card_titles() {
    const groups = SchemaLayout.groups({
      "properties": {
        "S": {
          "type": "object",
          "title": "Section",
          "x-card": {
            "file": "List",
            "title": "Entries"
          },
          "properties": {}
        }
      }
    }, "S");
    compare(groups[0].title, "Entries");
    for (const key in schema.properties) {
      const section = schema.properties[key];
      if (section["x-card"]?.file)
        verify(typeof section["x-card"].title === "string" && section["x-card"].title !== "", key);
    }
  }

  function test_object_groups() {
    const groups = SchemaLayout.objectGroups({
      "x-order": ["b", "a"],
      "properties": {
        "a": {
          "x-group": "One"
        },
        "b": {
          "x-group": "Two"
        },
        "c": {},
        "skip": {
          "x-group": "One"
        },
        "hidden": {
          "x-group": "One",
          "x-settings": false
        }
      }
    }, ["skip"]);
    compare(groups.map(g => g.title + ":" + g.keys.join(",")), ["Two:b", "One:a", "Other:c"]);
    compare(Object.keys(groups[1].schema), ["a"]);
    const bar = SchemaLayout.objectGroups(schema.definitions.Bar, ["widgets", "style"]);
    compare(bar.map(g => g.title), ["Placement", "Size", "Surface", "Behaviour"]);
    const style = SchemaLayout.objectGroups(schema.definitions.BarStyle, []);
    compare(style.map(g => g.title), ["Size", "Look", "Colors", "Accents", "Shadow"]);
    const menu = SchemaLayout.objectGroups(schema.definitions.Menu, ["layout.modules"]);
    compare(menu.map(g => g.title), ["General", "Placement", "Size", "Look", "Behaviour", "Closing", "Motion"]);
    const osd = SchemaLayout.objectGroups(schema.definitions.OSDEntry, ["systems", "barLayout"]);
    compare(osd.slice(0, 2).map(g => g.title), ["Placement", "Content"]);
  }

  function test_real_schema_intros_exist() {
    for (const key in schema.properties) {
      const declared = schema.properties[key]["x-intro"];
      const intro = declared?.file ?? declared;
      if (intro)
        verify(files.text("qml/components/views/Settings/" + intro + ".qml").includes("x-intro"), intro);
    }
  }

  // A section whose own `x-showIf` fails (the compositor can't do what it
  // sets) is left out, and its category with it; without `valueOf`, kept
  function test_categories_section_show_if() {
    const field = {
      "type": "string",
      "default": ""
    };
    const schema = {
      "properties": {
        "Hypr": {
          "type": "object",
          "x-category": "Compositor",
          "x-showIf": {
            "/$supports.configModes": true
          },
          "properties": {
            "f": field
          }
        },
        "Look": {
          "type": "object",
          "x-category": "Compositor",
          "properties": {
            "f": field
          }
        }
      }
    };
    const on = SchemaLayout.categories(schema, key => key === "/$supports.configModes");
    compare(on[0].sections, ["Hypr", "Look"]);
    const off = SchemaLayout.categories(schema, key => false);
    compare(off[0].sections, ["Look"]);
    compare(SchemaLayout.categories(schema)[0].sections, ["Hypr", "Look"]);
  }

  // Only the compositor's (`/$`) conditions count, on the section, the
  // objects on the way and the field; the config's are ignored
  function test_compositor_allows() {
    const schema = {
      "properties": {
        "Hypr": {
          "type": "object",
          "x-showIf": {
            "/$supports.configModes": true
          },
          "properties": {
            "f": {
              "type": "string"
            }
          }
        },
        "Look": {
          "type": "object",
          "properties": {
            "inner": {
              "type": "object",
              "properties": {
                "blur": {
                  "type": "boolean",
                  "x-showIf": {
                    "/$supports.blur": true,
                    "opacity": {
                      "not": 100
                    }
                  }
                }
              }
            },
            "plain": {
              "type": "boolean",
              "x-showIf": {
                "gaps": true
              }
            }
          }
        }
      }
    };
    const none = key => false;
    const all = key => true;
    verify(!SchemaLayout.compositorAllows(schema, ["Hypr", "f"], none));
    verify(SchemaLayout.compositorAllows(schema, ["Hypr", "f"], all));
    verify(!SchemaLayout.compositorAllows(schema, ["Look", "inner", "blur"], none));
    verify(SchemaLayout.compositorAllows(schema, ["Look", "inner", "blur"], key => key === "/$supports.blur"));
    verify(SchemaLayout.compositorAllows(schema, ["Look", "plain"], none));
    // Greyed out (x-enabledIf) counts as not settable
    const greyed = {
      "properties": {
        "Look": {
          "properties": {
            "round": {
              "type": "integer",
              "x-enabledIf": {
                "/$supports.windowRounding": true
              }
            }
          }
        }
      }
    };
    verify(!SchemaLayout.compositorAllows(greyed, ["Look", "round"], none));
    verify(SchemaLayout.compositorAllows(greyed, ["Look", "round"], all));
    verify(!SchemaLayout.compositorAllows(schema, ["Look", "missing"], all));
    // So does hidden or greyed by x-hintedIf
    const hinted = {
      "properties": {
        "Look": {
          "properties": {
            "dim": {
              "type": "boolean",
              "x-hintedIf": {
                "/$supports.windowDim": true
              }
            }
          }
        }
      }
    };
    verify(!SchemaLayout.compositorAllows(hinted, ["Look", "dim"], none));
    verify(SchemaLayout.compositorAllows(hinted, ["Look", "dim"], all));
  }

  // `x-hintedIf`: hidden while it fails, unless every failing key is a
  // capability the backend names an upgrade for (then greyed, failingKey)
  function test_hinted_hides_data() {
    const sway = capability => ["windowRounding", "windowDim"].includes(capability) ? "SwayFX can." : "";
    const none = capability => "";
    return [
      {
        "tag": "no condition",
        "condition": undefined,
        "supports": [],
        "hint": none,
        "hides": false
      },
      {
        "tag": "holds",
        "condition": {
          "/$supports.windowDim": true
        },
        "supports": ["windowDim"],
        "hint": none,
        "hides": false
      },
      {
        "tag": "fails, no upgrade (niri)",
        "condition": {
          "/$supports.windowDim": true
        },
        "supports": [],
        "hint": none,
        "hides": true
      },
      {
        "tag": "fails, an upgrade can (plain sway)",
        "condition": {
          "/$supports.windowDim": true
        },
        "supports": [],
        "hint": sway,
        "hides": false
      },
      {
        "tag": "one failing key without an upgrade hides",
        "condition": {
          "/$supports.windowShape": true,
          "/$supports.windowRounding": true
        },
        "supports": [],
        "hint": sway,
        "hides": true
      },
      {
        "tag": "only the failing key's upgrade counts",
        "condition": {
          "/$supports.windowShape": true,
          "/$supports.windowRounding": true
        },
        "supports": ["windowShape"],
        "hint": sway,
        "hides": false
      },
      {
        "tag": "a compositor key always hides",
        "condition": {
          "/$compositor": "hyprland"
        },
        "supports": [],
        "hint": capability => "SwayFX can.",
        "hides": true
      }
    ];
  }

  function test_hinted_hides(data) {
    const valueOf = key => key === "/$compositor" ? "sway" : data.supports.includes(key.slice("/$supports.".length));
    compare(SchemaLayout.hintedHides(data.condition, valueOf, data.hint), data.hides);
  }

  // `x-categories` orders them and names their icon and page; others
  // follow in schema order; an empty declared one is left out unless it
  // has a page
  function test_categories_order_icon_page() {
    const field = {
      "type": "string",
      "default": ""
    };
    const categories = SchemaLayout.categories({
      "x-categories": [
        {
          "name": "B",
          "icon": "star",
          "summary": ["Two.f"],
          "detail": "Own"
        },
        {
          "name": "Empty"
        },
        {
          "name": "Tools",
          "icon": "build",
          "cards": [
            {
              "card": "Tools",
              "title": "Tool card"
            }
          ]
        }
      ],
      "properties": {
        "One": {
          "type": "object",
          "x-category": "A",
          "properties": {
            "f": field
          }
        },
        "Two": {
          "type": "object",
          "x-category": "B",
          "x-links": ["Themes"],
          "properties": {
            "f": field
          }
        },
        "Three": {
          "type": "object",
          "title": "Three",
          "properties": {
            "f": field
          }
        }
      }
    });
    compare(categories.map(c => c.name), ["B", "Tools", "A", "Three"]);
    compare(categories[0].icon, "star");
    compare(categories[0].summary, ["Two.f"]);
    compare(categories[1].summary, [], "none declared");
    compare(categories[0].detail, "Own", "a declared detail is carried");
    compare(categories[1].detail, "", "none declared");
    compare(categories[2].detail, "", "a category no x-categories entry declares");
    compare(categories[0].sections, ["Two"]);
    compare(categories[0].links, ["Themes"]);
    compare(categories[1].cards, [
      {
        "card": "Tools",
        "title": "Tool card"
      }
    ]);
    compare(categories[1].sections, []);
    compare(categories[2].icon, "settings");
    compare(categories[2].cards, []);
  }

  // A declared category's `cards` ([{ card, title }]) are its own cards in
  // order; `showIf` (`/`-rooted keys, as a section's) leaves it out, with
  // any section naming it, and without `valueOf` it's kept
  function test_categories_cards_and_show_if() {
    const schema = {
      "x-categories": [
        {
          "name": "Dev",
          "icon": "code",
          "showIf": {
            "/$devOptions": true
          },
          "cards": [
            {
              "card": "Tree",
              "title": "Dev tree"
            },
            {
              "card": "Diff"
            }
          ]
        }
      ],
      "properties": {
        "Extra": {
          "type": "object",
          "x-category": "Dev",
          "properties": {
            "f": {
              "type": "string",
              "default": ""
            }
          }
        }
      }
    };
    const on = SchemaLayout.categories(schema, key => key === "/$devOptions");
    compare(on.map(c => c.name), ["Dev"]);
    compare(on[0].cards, [
      {
        "card": "Tree",
        "title": "Dev tree"
      },
      {
        "card": "Diff",
        "title": ""
      }
    ]);
    compare(on[0].sections, ["Extra"]);
    compare(SchemaLayout.categoryGroups(schema, on[0]).map(group => [group.kind, group.title]), [["rows", "Extra"], ["card", "Dev tree"], ["card", "Dev"]]);
    compare(SchemaLayout.categories(schema, key => false), []);
    compare(SchemaLayout.categories(schema).map(c => c.name), ["Dev"]);
  }

  // A category with a `showIf` on a `$supports` key and its section are left
  // out while the capability is false and kept while true: the one gate
  function test_categories_show_if_supports() {
    const schema = {
      "x-categories": [
        {
          "name": "Own",
          "icon": "monitor",
          "detail": "Own",
          "showIf": {
            "/$supports.x": true
          }
        }
      ],
      "properties": {
        "Own": {
          "type": "object",
          "x-category": "Own",
          "properties": {
            "f": {
              "type": "string",
              "default": ""
            }
          }
        }
      }
    };
    const withSupport = on => key => key === "/$supports.x" ? on : undefined;
    compare(SchemaLayout.categories(schema, withSupport(false)), []);
    const on = SchemaLayout.categories(schema, withSupport(true));
    compare(on.map(c => c.name), ["Own"]);
    compare(on[0].sections, ["Own"]);
    compare(on[0].detail, "Own");
  }

  function test_categories_detail_without_sections() {
    const schema = {
      "x-categories": [
        {
          "name": "Own",
          "icon": "monitor",
          "detail": "Own"
        },
        {
          "name": "Bare",
          "icon": "monitor"
        },
        {
          "name": "Hidden",
          "icon": "monitor",
          "detail": "Hidden",
          "showIf": {
            "/$supports.x": true
          }
        }
      ],
      "properties": {}
    };
    const result = SchemaLayout.categories(schema, key => key === "/$supports.x" ? false : undefined);
    compare(result.map(c => c.name), ["Own"]);
    compare(result[0].sections, []);
    compare(result[0].detail, "Own");
  }

  // A marking translator, as I18n.tr fills `{n}` from its arguments
  function mark(text, ...args) {
    return "«" + text.replace(/\{(\d+)\}/g, (m, i) => args[i]) + "»";
  }

  function test_option_labels_data() {
    return [
      {
        "tag": "enum as words",
        "schema": {
          "enum": ["top", "accentText"]
        },
        "labels": {
          "top": "«Top»",
          "accentText": "«Accent text»"
        }
      },
      {
        "tag": "x-enumLabels over the words",
        "schema": {
          "enum": ["a", "b"],
          "x-enumLabels": {
            "a": "Alpha"
          }
        },
        "labels": {
          "a": "«Alpha»",
          "b": "«B»"
        }
      },
      {
        "tag": "items.enum",
        "schema": {
          "type": "array",
          "items": {
            "enum": ["x"],
            "x-enumLabels": {
              "x": "Ex"
            }
          }
        },
        "labels": {
          "x": "«Ex»"
        }
      },
      {
        "tag": "x-emptyLabel names the empty value",
        "schema": {
          "enum": ["a"],
          "x-emptyLabel": "Auto"
        },
        "labels": {
          "a": "«A»",
          "": "«Auto»"
        }
      },
      {
        "tag": "no options",
        "schema": {
          "type": "string"
        },
        "labels": {}
      }
    ];
  }

  function test_option_labels(data) {
    compare(SchemaLayout.optionLabels(data.schema, test.mark), data.labels);
  }

  function test_value_text_data() {
    const enumSchema = {
      "enum": ["a", "b"]
    };
    return [
      {
        "tag": "true",
        "schema": {},
        "value": true,
        "text": "«On»"
      },
      {
        "tag": "false",
        "schema": {},
        "value": false,
        "text": "«Off»"
      },
      {
        "tag": "number",
        "schema": {},
        "value": 7,
        "text": "7"
      },
      {
        "tag": "number with a unit",
        "schema": {
          "x-unit": "px"
        },
        "value": 680,
        "text": "«680 «px»»"
      },
      {
        "tag": "a duration shown in its unit",
        "schema": {
          "x-unit": "s"
        },
        "value": 5000,
        "text": "«5 «s»»"
      },
      {
        "tag": "enum label",
        "schema": enumSchema,
        "labels": {
          "a": "Alpha"
        },
        "value": "a",
        "text": "Alpha"
      },
      {
        "tag": "enum without a label",
        "schema": enumSchema,
        "labels": {},
        "value": "b",
        "text": "«b»"
      },
      {
        "tag": "empty",
        "schema": {},
        "value": "",
        "text": "«Empty»"
      },
      {
        "tag": "free string",
        "schema": {},
        "value": "monospace",
        "text": "monospace"
      },
      {
        "tag": "string array",
        "schema": {},
        "labels": {
          "x": "Ex"
        },
        "value": ["x", "y"],
        "text": "Ex, y"
      },
      {
        "tag": "empty array",
        "schema": {},
        "value": [],
        "text": "«None»"
      },
      {
        "tag": "object",
        "schema": {},
        "value": {
          "a": 1
        },
        "text": ""
      }
    ];
  }

  function test_value_text(data) {
    compare(SchemaLayout.valueText(data.schema, data.value, data.labels ?? {}, test.mark), data.text);
  }

  // Every `summary` path of a category's tile is a setting its detail
  // shows, with a value a tile can print: a plain field (no `x-options`, a
  // value a condition could hide, or an object) in a section that is
  // always shown, whose default has a text
  function test_real_schema_summaries_show() {
    const bad = [];
    for (const category of SchemaLayout.categories(schema)) {
      for (const path of category.summary) {
        const target = path.split(".");
        const rows = Array.prototype.reduce.call(SchemaLayout.categoryGroups(schema, category), (all, group) => all.concat(group.rows), []);
        const row = rows.find(row => row.kind === "field" && row.path.join(".") === path);
        if (!row) {
          bad.push(`${category.name}: ${path} is no setting of its category`);
          continue;
        }
        const section = schema.properties[target[0]];
        if (row.schema["x-options"] !== undefined || row.schema.items?.["x-options"] !== undefined)
          bad.push(`${path}: x-options`);
        if (row.schema["x-showIf"] || row.schema["x-hintedIf"] || (row.groupShowIf ?? []).length > 0 || section["x-showIf"])
          bad.push(`${path}: a condition may hide it`);
        if (SchemaLayout.valueText(row.schema, row.schema.default, SchemaLayout.optionLabels(row.schema, text => text), text => text) === "")
          bad.push(`${path}: its default has no text`);
      }
    }
    compare(bad, []);
  }

  function test_real_schema_categories() {
    const categories = SchemaLayout.categories(schema);
    verify(categories.length > 3);
    const declared = schema["x-categories"].map(c => c.name);
    for (const category of categories) {
      verify(declared.includes(category.name), "declared in x-categories: " + category.name);
      for (const own of category.cards)
        verify(files.text("qml/components/views/Settings/" + own.card + "Card.qml").length > 0, own.card);
      // A hand-built detail (Window rules) may have no section
      if (category.cards.length > 0 || (category.detail !== "" && category.sections.length === 0))
        continue;
      verify(category.sections.length > 0, category.name);
      for (const key of category.sections)
        verify(SchemaLayout.groups(schema, key).length > 0, key);
    }
    // The bars themselves are the bar editor's; their shared style is here
    verify(!SchemaLayout.groups(schema, "Bars").some(group => group.rows.some(row => row.path[1] === "items")), "Bars.items is edited by the bar editor");
  }

  function test_real_schema_show_if_targets_exist() {
    const bad = [];
    const resolve = node => node?.$ref ? schema.definitions[node.$ref.replace("#/definitions/", "")] : node;
    // `parents`: the objects holding `node`, outermost first, for `../`
    const visit = (node, parents, where) => {
      if (!node || typeof node !== "object" || node.$ref)
        return;
      for (const key in node.properties ?? {}) {
        const prop = node.properties[key];
        // `x-enabledIf` names its targets the same way
        const conditions = [prop["x-showIf"] ?? {}, prop["x-enabledIf"] ?? {}];
        const targets = [].concat(...conditions.map(condition => [].concat(Object.keys(condition).filter(target => target !== "anyOf"), ...(condition.anyOf ?? []).map(any => Object.keys(any)))));
        for (const target of targets) {
          // The running compositor's, not the config's (SettingsManager.configValueAt)
          if (target.startsWith("/$"))
            continue;
          // The look of the bar a widget sits on (BarsConfig.lookContext): only
          // a bar widget's options have it, and it names a BarStyle field
          // or a trait the look gives (BarLookContext.contextTraits), never the
          // style's name: what a style shows is its traits'
          // (and `$widget.opensOwnPopout`, the widget's own: WidgetInspector)
          if (target.startsWith("$")) {
            const name = target.slice(5);
            const known = target === "$widget.opensOwnPopout" ? /^\w+Widget\.properties(\.|$)/.test(where) : /^\w+Widget\.properties$/.test(where) && target.startsWith("$bar.") && name !== "widgetStyle" && (name in schema.definitions.BarStyle.properties || name in BarLookContext.contextTraits);
            if (!known)
              bad.push(`${where}.${key}: ${target}`);
            continue;
          }
          let found;
          if (target.startsWith("/")) {
            found = target.slice(1).split(".").reduce((s, part) => resolve(s)?.properties?.[part], schema);
          } else {
            // A sibling, dotted into one, or (`../`) the parent's
            let base = node;
            let rest = target;
            let up = parents.length;
            while (rest.startsWith("../")) {
              base = parents[--up];
              rest = rest.slice(3);
            }
            found = rest.split(".").reduce((s, part) => resolve(s)?.properties?.[part], base);
          }
          if (!found)
            bad.push(`${where}.${key}: ${target}`);
        }
        visit(prop, parents.concat([node]), `${where}.${key}`);
        visit(prop.items, [], `${where}.${key}[]`);
      }
    };
    visit(schema, [], "");
    for (const name in schema.definitions)
      visit(schema.definitions[name], [], name);
    compare(bad, []);
  }

  function test_locate() {
    const schema = {
      "x-categories": [
        {
          "name": "Look",
          "icon": "palette"
        }
      ],
      "properties": {
        "Style": {
          "type": "object",
          "title": "Style",
          "x-category": "Look",
          "properties": {
            "size": {
              "type": "integer",
              "title": "Size"
            },
            "shadow": {
              "type": "boolean",
              "title": "Shadow",
              "x-group": "Shadows"
            },
            "font": {
              "type": "object",
              "title": "Font",
              "properties": {
                "family": {
                  "type": "string",
                  "title": "Family"
                }
              }
            }
          }
        },
        "Cards": {
          "type": "object",
          "title": "Cards",
          "x-category": "Look",
          "x-card": {
            "file": "CardList"
          },
          "properties": {
            "on": {
              "type": "boolean",
              "title": "On"
            }
          }
        }
      }
    };
    compare(SchemaLayout.locate(schema, "Style.size"), {
      "category": "Look",
      "key": "Style",
      "title": "Size",
      "row": ["Style", "size"],
      "folds": []
    });
    compare(SchemaLayout.locate(schema, ["Style", "shadow"]).key, "Style:Shadows");
    compare(SchemaLayout.locate(schema, "Style.font.family").key, "Style.font");
    // An object: its card, no row
    compare(SchemaLayout.locate(schema, "Style.font"), {
      "category": "Look",
      "key": "Style.font",
      "title": "Font",
      "row": null,
      "folds": []
    });
    // A section: its first card, the hand-built one when it has one
    compare(SchemaLayout.locate(schema, "Style").key, "Style");
    compare(SchemaLayout.locate(schema, "Cards").key, "Cards:CardList");
    compare(SchemaLayout.locate(schema, "Cards.on").key, "Cards");
    compare(SchemaLayout.locate(schema, "Style.nope"), null);
    compare(SchemaLayout.locate(schema, "Nope"), null);
  }

  // A jump to a row another one draws lands on the drawing row; one inside
  // an `x-fold` names the fold to open (the Keyboard card's input method)
  function test_locate_drawn_and_folded() {
    const drawn = SchemaLayout.locate(schema, "Input.keyboard.method.enabled");
    compare(drawn.row, ["Input", "keyboard", "sources"]);
    const folded = SchemaLayout.locate(schema, "Input.keyboard.method.framework");
    compare([folded.row, folded.folds], [["Input", "keyboard", "method", "framework"], ["Input.keyboard.method"]]);
    compare(SchemaLayout.locate(schema, "Input.keyboard.options").folds, []);
  }

  // A jump to a setting, or an object, inside an `x-row` object lands on
  // that object's row, with no fold to open
  function test_locate_object_row() {
    const schema = {
      "properties": {
        "S": {
          "type": "object",
          "title": "S",
          "properties": {
            "style": {
              "type": "object",
              "title": "Style",
              "x-row": "Block",
              "properties": {
                "a": {
                  "type": "string",
                  "title": "A"
                },
                "inner": {
                  "type": "object",
                  "title": "Inner",
                  "x-fold": true,
                  "properties": {
                    "b": {
                      "type": "boolean",
                      "title": "B"
                    }
                  }
                }
              }
            }
          }
        }
      }
    };
    compare(SchemaLayout.locate(schema, "S.style.a"), {
      "category": "S",
      "key": "S.style",
      "title": "A",
      "row": ["S", "style"],
      "folds": []
    });
    compare(SchemaLayout.locate(schema, "S.style.inner.b"), {
      "category": "S",
      "key": "S.style",
      "title": "B",
      "row": ["S", "style"],
      "folds": []
    });
    compare(SchemaLayout.locate(schema, "S.style.inner").row, ["S", "style"]);
    compare(SchemaLayout.locate(schema, "S.style"), {
      "category": "S",
      "key": "S.style",
      "title": "Style",
      "row": ["S", "style"],
      "folds": []
    });
    compare(SchemaLayout.locate(schema, "S").key, "S.style", "the section: its card");
    // The real Bar style block
    compare(SchemaLayout.locate(test.schema, "Bars.style.outlineWidth").row, ["Bars", "style"]);
    compare(SchemaLayout.locate(test.schema, "Bars.style.shadow.size").row, ["Bars", "style"]);
  }

  // Every `x-link` leads to a setting the settings page shows, or a page
  // the overlay can have; every `x-links` to such a page
  function test_real_schema_links_resolve() {
    const views = schema.definitions.OverlayView.oneOf.map(option => schema.definitions[option.$ref.replace("#/definitions/", "")].properties.type.const);
    const pageOk = link => {
      const parts = link.split(":");
      // Layouts:<what it edits>, Layouts:bar:<a bar's own setting>, Layouts:widgets[:{value}]
      const inside = parts[0] === "Layouts" ? ["lockscreen", "greeter", "desktop", "bar", "widgets"].includes(parts[1]) && (parts[1] !== "bar" || parts[2] === undefined || schema.definitions.Bar.properties[parts[2]] !== undefined) && (parts[1] !== "widgets" || parts[2] === undefined || parts[2] === "{value}") : false;
      // Settings:<detail> (Settings at a hand-built category)
      if (parts[0] === "Settings")
        return parts.length === 2 && schema["x-categories"].some(c => c.detail === parts[1]);
      return (parts[0] === "Layouts" || views.includes(parts[0])) && (parts.length === 1 || inside);
    };
    const bad = [];
    const visit = (node, where) => {
      if (!node || typeof node !== "object")
        return;
      for (const link of [].concat(node["x-link"] ?? [])) {
        if (link.setting !== undefined ? SchemaLayout.locate(schema, link.setting) === null : !pageOk(link.page ?? ""))
          bad.push(`${where}: ${JSON.stringify(link)}`);
      }
      for (const link of node["x-links"] ?? [])
        if (!pageOk(link))
          bad.push(`${where}: x-links ${link}`);
      for (const key in node)
        if (key !== "x-link" && typeof node[key] === "object")
          visit(node[key], `${where}.${key}`);
    };
    visit(schema, "");
    for (const link of schema["x-tools"] ?? [])
      if (!pageOk(link))
        bad.push(`x-tools ${link}`);
    compare(bad, []);
  }

  // Monitors is a Settings category for a compositor that can arrange
  // monitors: its hand-built body in place of the cards, the notification
  // switch locating there, its row the key path Monitors.takeJump joins
  function test_real_schema_monitors_category() {
    const supported = on => key => key === "/$supports.monitors" ? on : false;
    const category = SchemaLayout.categories(schema, supported(true)).find(c => c.name === "Monitors");
    compare(category?.detail, "Monitors");
    compare(category?.sections, ["Monitors"]);
    const found = SchemaLayout.locate(schema, "Monitors.notify", supported(true));
    compare(found?.category, "Monitors");
    compare(found?.row, ["Monitors", "notify"]);
    compare(SchemaLayout.categories(schema, supported(false)).find(c => c.name === "Monitors"), undefined);
    compare(SchemaLayout.locate(schema, "Monitors.notify", supported(false)), null);
  }

  // Window rules is a category with a hand-built detail and no sections (its
  // section shows no settings), left out where the compositor can't set it up
  function test_real_schema_window_rules_category() {
    const supported = on => key => key === "/$supports.configModes" ? on : false;
    const category = SchemaLayout.categories(schema, supported(true)).find(c => c.name === "Window rules");
    compare(category?.detail, "WindowRules");
    compare(category?.sections, []);
    compare(SchemaLayout.categories(schema, supported(false)).find(c => c.name === "Window rules"), undefined);
  }

  // A surface's sizing (a menu's, the desktop's, the lock and login screens')
  // links each of its two sizes to the global one it multiplies onto
  function test_sizing_links_resolve() {
    const sizing = schema.definitions.Layout.properties.sizing.properties;
    compare(sizing.cardSize["x-link"], {
      "setting": "Interface.cardSize"
    });
    compare(sizing.contentSize["x-link"], {
      "setting": "Interface.contentSize"
    });
    for (const link of ["Interface.cardSize", "Interface.contentSize"])
      verify(SchemaLayout.locate(schema, link) !== null, link);
  }

  // The bar editor's links to the shared bar style (BarSettings' style
  // groups, WidgetInspector) find their cards
  function test_bar_style_links_resolve() {
    const targets = ["Bars.style"].concat(SchemaLayout.objectGroups(schema.definitions.BarStyle, []).map(group => "Bars.style." + group.keys[0]));
    compare(targets.filter(target => SchemaLayout.locate(schema, target) === null), []);
    compare(targets.length > 1, true);
  }

  // A field that holds the id of something defined elsewhere (`x-ref`) is
  // drawn as its picker only for the items its `when` matches
  function test_ref_kind() {
    const bind = schema.definitions.Keybind.properties.argument;
    compare(SchemaLayout.refKind(bind, key => ({
          "action": "toggleSpecial"
        })[key]), "specialWorkspace");
    compare(SchemaLayout.refKind(bind, key => ({
          "action": "moveToSpecial"
        })[key]), "specialWorkspace");
    compare(SchemaLayout.refKind(bind, key => ({
          "action": "launcherSearch"
        })[key]), "");
    compare(SchemaLayout.refKind(bind, key => undefined), "");
    compare(SchemaLayout.refKind(schema.definitions.Keybind.properties.key, key => "toggleSpecial"), "", "no x-ref");
    compare(SchemaLayout.refKind(undefined, key => ""), "");
    const corner = schema.properties.HotCorners.properties.items.items.properties.argument;
    compare(SchemaLayout.refKind(corner, key => ({
          "action": "toggleSpecial"
        })[key]), "specialWorkspace");
    compare(SchemaLayout.refKind(corner, key => ({
          "action": "exec"
        })[key]), "");
    compare(SchemaLayout.refKind(corner, key => ({
          "action": "moveToSpecial"
        })[key]), "");
  }

  function test_follows_sibling() {
    verify(!SchemaLayout.followsSibling({}));
    verify(!SchemaLayout.followsSibling(null));
    verify(!SchemaLayout.followsSibling({
      "x-showIf": {
        "/Compositor.mode": "managed"
      }
    }));
    verify(SchemaLayout.followsSibling({
      "x-showIf": {
        "enabled": true
      }
    }));
    verify(SchemaLayout.followsSibling({
      "x-showIf": {
        "/x": 1,
        "mode": "a"
      }
    }));
  }
}
