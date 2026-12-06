import QtQuick
import QtTest
import qs.components.methods

TestCase {
  name: "SchemaRefs"

  RepoFiles {
    id: repo
  }

  readonly property var schema: ({
      "definitions": {
        "Keybind": {
          "type": "object",
          "properties": {
            "argument": {
              "type": "string",
              "x-ref": {
                "kind": "specialWorkspace",
                "when": {
                  "action": ["toggleSpecial"]
                },
                "usedBy": "Used by keybind {0}",
                "name": "key"
              }
            },
            "key": {
              "type": "string"
            }
          }
        }
      },
      "properties": {
        "Keybinds": {
          "type": "object",
          "properties": {
            "binds": {
              "type": "array",
              "items": {
                "$ref": "#/definitions/Keybind"
              }
            },
            "presets": {
              "type": "array",
              "items": {
                "type": "object",
                "properties": {
                  "binds": {
                    "type": "array",
                    "items": {
                      "$ref": "#/definitions/Keybind"
                    }
                  }
                }
              }
            }
          }
        },
        "WindowRules": {
          "type": "object",
          "properties": {
            "rules": {
              "type": "array",
              "items": {
                "type": "object",
                "properties": {
                  "id": {
                    "type": "string"
                  },
                  "name": {
                    "type": "string"
                  },
                  "windows": {
                    "type": "array",
                    "items": {
                      "type": "object",
                      "properties": {
                        "inner": {
                          "type": "string",
                          "x-ref": {
                            "kind": "specialWorkspace",
                            "usedBy": "no",
                            "name": "name"
                          }
                        }
                      }
                    }
                  },
                  "window": {
                    "type": "object",
                    "properties": {
                      "special": {
                        "type": "object",
                        "properties": {
                          "id": {
                            "type": "string",
                            "x-ref": {
                              "kind": "specialWorkspace",
                              "usedBy": "Used by window rule {0}",
                              "name": "name"
                            }
                          }
                        }
                      }
                    }
                  },
                  "shell": {
                    "type": "object",
                    "properties": {
                      "pauseBinds": {
                        "type": "object",
                        "properties": {
                          "binds": {
                            "type": "array",
                            "items": {
                              "type": "string"
                            },
                            "x-ref": {
                              "kind": "keybind",
                              "usedBy": "Used by window rule {0}",
                              "name": "name"
                            }
                          }
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        },
        "Nested": {
          "type": "object",
          "properties": {
            "inner": {
              "type": "object",
              "properties": {
                "list": {
                  "type": "array",
                  "items": {
                    "type": "object",
                    "properties": {
                      "target": {
                        "type": "string",
                        "x-ref": {
                          "kind": "other",
                          "usedBy": "Used by {0}",
                          "name": "id"
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    })

  function test_sites() {
    compare(SchemaRefs.sites(schema, "specialWorkspace"), [
      {
        "path": ["Keybinds", "binds"],
        "field": ["argument"],
        "many": false,
        "key": "argument",
        "when": {
          "action": ["toggleSpecial"]
        },
        "usedBy": "Used by keybind {0}",
        "name": "key",
        "nameLabels": {}
      },
      {
        "path": ["WindowRules", "rules"],
        "field": ["window", "special", "id"],
        "many": false,
        "key": "window.special.id",
        "when": {},
        "usedBy": "Used by window rule {0}",
        "name": "name",
        "nameLabels": {}
      }
    ], "a $ref'd item and a nested field, not the lists inside lists nor arrays of objects");
    compare(SchemaRefs.sites(schema, "keybind"), [
      {
        "path": ["WindowRules", "rules"],
        "field": ["shell", "pauseBinds", "binds"],
        "many": true,
        "key": "shell.pauseBinds.binds",
        "when": {},
        "usedBy": "Used by window rule {0}",
        "name": "name",
        "nameLabels": {}
      }
    ], "an array of ids");
    compare(SchemaRefs.sites(schema, "other").map(s => s.path), [["Nested", "inner", "list"]], "through nested objects");
    compare(SchemaRefs.sites(schema, "none"), []);
    compare(SchemaRefs.sites(null, "specialWorkspace"), []);
  }

  function test_references() {
    const sites = SchemaRefs.sites(schema, "keybind").concat(SchemaRefs.sites(schema, "specialWorkspace").slice(1));
    const config = {
      "WindowRules": {
        "rules": [
          {
            "id": "a",
            "name": "Games",
            "shell": {
              "pauseBinds": {
                "binds": ["x", "", "y", 5]
              }
            },
            "window": {
              "special": {
                "id": "gaming"
              }
            }
          },
          {
            "id": "b",
            "name": "",
            "window": {
              "special": {
                "id": ""
              }
            }
          },
          {
            "id": "c",
            "name": "",
            "shell": {
              "pauseBinds": {
                "binds": ["z"]
              }
            }
          }
        ]
      }
    };
    compare(SchemaRefs.references(config, sites).map(r => r.id + "@" + r.name), ["x@Games", "y@Games", "z@c", "gaming@Games"], "an array's ids, a nested field, the id for an empty name");
    compare(SchemaRefs.references({}, sites), []);
    compare(SchemaRefs.references(null, null), []);
  }

  // A bar's widgets, a page's modules and the lock screen's modules: `oneOf` items holding a nested `x-ref`
  readonly property var nestedSchema: ({
      "definitions": {
        "Widget": {
          "oneOf": [
            {
              "type": "object",
              "properties": {
                "type": {
                  "const": "Custom"
                },
                "properties": {
                  "type": "object",
                  "properties": {
                    "definition": {
                      "type": "string",
                      "x-ref": {
                        "kind": "customWidget",
                        "nested": true,
                        "usedBy": "Used on {0}",
                        "name": "name"
                      }
                    }
                  }
                }
              }
            },
            {
              "type": "object",
              "properties": {
                "type": {
                  "const": "Clock"
                },
                "properties": {
                  "type": "object",
                  "properties": {
                    "definition": {
                      "type": "string"
                    }
                  }
                }
              }
            }
          ]
        }
      },
      "properties": {
        "Bars": {
          "type": "object",
          "title": "Bars",
          "properties": {
            "items": {
              "type": "array",
              "items": {
                "type": "object",
                "properties": {
                  "name": {
                    "type": "string"
                  },
                  "widgets": {
                    "type": "object",
                    "properties": {
                      "left": {
                        "type": "array",
                        "items": {
                          "$ref": "#/definitions/Widget"
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        },
        "Lockscreen": {
          "type": "object",
          "title": "Lock screen",
          "properties": {
            "modules": {
              "type": "array",
              "items": {
                "$ref": "#/definitions/Widget"
              }
            }
          }
        },
        "Keybinds": {
          "type": "object",
          "properties": {
            "binds": {
              "type": "array",
              "items": {
                "type": "object",
                "properties": {
                  "argument": {
                    "type": "string",
                    "x-ref": {
                      "kind": "customWidget",
                      "usedBy": "Used by {0}",
                      "name": "key"
                    }
                  },
                  "inner": {
                    "type": "array",
                    "items": {
                      "type": "object",
                      "properties": {
                        "argument": {
                          "type": "string",
                          "x-ref": {
                            "kind": "customWidget",
                            "usedBy": "no",
                            "name": "key"
                          }
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    })

  function test_nested_sites() {
    const sites = SchemaRefs.sites(nestedSchema, "customWidget");
    compare(sites.map(s => s.path.join(".") + ":" + s.key), ["Bars.items.[].widgets.left:properties.definition", "Lockscreen.modules:properties.definition", "Keybinds.binds:argument"], "a widget in a bar's section, a module on the lock screen, a plain ref beside them, no list inside a list");
    compare(sites[0].type, "Custom");
    compare(sites[0].sectionTitle, "Bars");
    compare(sites[1].sectionTitle, "Lock screen");
    compare(sites[2].type, undefined, "a plain site gains nothing");
    compare(Object.keys(sites[2]).length, 8);
  }

  function test_nested_references() {
    const sites = SchemaRefs.sites(nestedSchema, "customWidget");
    const config = {
      "Bars": {
        "items": [
          {
            "id": "b1",
            "name": "Top",
            "widgets": {
              "left": [
                {
                  "type": "Custom",
                  "properties": {
                    "definition": "w1"
                  }
                },
                {
                  "type": "Clock",
                  "properties": {
                    "definition": "w1"
                  }
                },
                {
                  "type": "Custom",
                  "properties": {
                    "definition": ""
                  }
                }
              ]
            }
          },
          {
            "id": "b2",
            "name": "",
            "widgets": {
              "left": [
                {
                  "type": "Custom",
                  "properties": {
                    "definition": "w1"
                  }
                }
              ]
            }
          }
        ]
      },
      "Lockscreen": {
        "modules": [
          {
            "type": "Custom",
            "place": {
              "x": 1,
              "y": 2,
              "w": 4,
              "h": 3
            },
            "properties": {
              "definition": "w2"
            }
          }
        ]
      }
    };
    const refs = SchemaRefs.references(config, sites);
    compare(refs.map(r => r.id + "@" + r.name + ":" + r.translate), ["w1@Top:false", "w1@b2:false", "w2@Lock screen:true"], "the type's items only, the outermost item's name or id, the section's title when no item names the place");
    compare(refs.map(r => r.place), [null, null,
      {
        "x": 1,
        "y": 2,
        "w": 4,
        "h": 3
      }
    ], "a module's grid place, null for a bar widget");
  }

  // The built schema's sites: the keybinds' and hot corners' argument, a rule's special workspace; a rule's paused shortcuts
  function test_built_schema() {
    const built = repo.json("qml/config/json/config.schema.json");
    compare(SchemaRefs.sites(built, "specialWorkspace").map(s => s.path.join(".") + ":" + s.key), ["Keybinds.binds:argument", "WindowRules.rules:window.special.id", "HotCorners.items:argument"]);
    compare(SchemaRefs.sites(built, "keybind").map(s => s.path.join(".") + ":" + s.key), ["WindowRules.rules:shell.pauseBinds.binds"]);
    compare(SchemaRefs.sites(built, "specialWorkspace").map(s => s.nameLabels.topLeft ?? ""), ["", "", "Top left"], "the hot corner's titles, not its raw key");
  }

  // The built schema's customWidget sites: every place a widget is used
  function test_built_schema_custom_widget() {
    const built = repo.json("qml/config/json/config.schema.json");
    compare(SchemaRefs.sites(built, "customWidget").map(s => s.path.join(".") + ":" + s.type), ["Lockscreen.layout.modules:CustomWidget", "Greeter.layout.modules:CustomWidget", "Overlay.items.[].layout.modules:CustomWidget", "Bars.items.[].widgets.left:CustomWidget", "Bars.items.[].widgets.center:CustomWidget", "Bars.items.[].widgets.right:CustomWidget", "Menus.items.[].layout.modules:CustomWidget", "Desktop.items.[].modules:CustomWidget"]);
    const sites = SchemaRefs.sites(built, "customWidget");
    const config = {
      "Bars": {
        "items": [
          {
            "id": "b1",
            "name": "Top",
            "widgets": {
              "left": [
                {
                  "id": "customWidget",
                  "type": "CustomWidget",
                  "properties": {
                    "definition": "w1"
                  }
                }
              ]
            }
          }
        ]
      },
      "Lockscreen": {
        "layout": {
          "modules": [
            {
              "type": "CustomWidget",
              "properties": {
                "definition": "w2"
              }
            }
          ]
        }
      }
    };
    compare(SchemaRefs.references(config, sites).map(r => [r.id, r.name, r.translate]), [["w2", "Lockscreen", true], ["w1", "Top", false]], "a widget placed on a bar and on the lock screen is found in the built schema");
  }
}
